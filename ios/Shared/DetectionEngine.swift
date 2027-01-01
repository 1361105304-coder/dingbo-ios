import Foundation

/// 单帧画面的信号类型（与 Android 1.2.0 的判定语义一致）
enum FrameSignal: String, Codable {
    case ended      // 出现「直播已结束 / 主播已下播 / 感谢观看…」等结束提示
    case live       // 出现「N 人看过 / 观看过 / 观看了直播」等直播信号
    case notLive    // 出现「N 人想看」等未开播信号
    case unclear    // 没读到有效信号
}

/// 文字匹配规则：与 Android 1.2.0 里那几条正则逐字一致
enum DetectionRules {
    static let endedPattern =
        #"(?:(?:本场|此场|该场|本次|这场|本|该|此|当前|本场的|这次)?直播(?:间)?(?:已|已经)?(?:结束|关闭|下播)|(?:该|本场)?主播(?:已|已经)?(?:下播|结束直播|结束了直播|关闭直播|停止直播)|(?:本场|本次)?直播(?:间)?(?:已|已经)?(?:被关闭|被结束)|主播不在播|已下播|已结束直播)(?:了|啦|咯|哦|喽)?(?:感谢(?:您的?|大家的?)?观看|谢谢观看|期待下次相见|去看回放|查看回放|观看回放|看看其他直播|去看看其他直播)?"#

    static let livePattern = #"[0-9]+[万亿wW]?人(?:看过|观看过|观看了直播)"#

    static let wantPattern = #"[0-9]+[万亿wW]?人想看"#

    private static let endedRegex = try! NSRegularExpression(pattern: endedPattern)
    private static let liveRegex = try! NSRegularExpression(pattern: livePattern)
    private static let wantRegex = try! NSRegularExpression(pattern: wantPattern)

    /// 去掉空白与零宽字符，便于跨行匹配（OCR 经常把一句话拆成多行）
    static func normalize(_ lines: [String]) -> String {
        let joined = lines.joined(separator: " ")
        var out = ""
        out.reserveCapacity(joined.count)
        for scalar in joined.unicodeScalars {
            switch scalar.value {
            case 0x20, 0x09, 0x0A, 0x0D, 0x0B, 0x0C, 0x3000, 0xA0,
                 0x200B, 0x200C, 0x200D, 0x2060, 0xFEFF:
                continue
            default:
                out.unicodeScalars.append(scalar)
            }
        }
        return out
    }

    private static func firstMatch(_ regex: NSRegularExpression, in text: String) -> String? {
        let ns = text as NSString
        let range = NSRange(location: 0, length: ns.length)
        guard let m = regex.firstMatch(in: text, options: [], range: range) else { return nil }
        return ns.substring(with: m.range)
    }

    /// 判定顺序：结束提示 > 直播信号 > 未开播信号
    static func classify(_ lines: [String]) -> (signal: FrameSignal, matched: String?) {
        classify(normalized: normalize(lines))
    }

    static func classify(normalized text: String) -> (signal: FrameSignal, matched: String?) {
        guard !text.isEmpty else { return (.unclear, nil) }
        if let hit = firstMatch(endedRegex, in: text) {
            return (.ended, hit)
        }
        if let hit = firstMatch(liveRegex, in: text) {
            return (.live, hit)
        }
        if let hit = firstMatch(wantRegex, in: text) {
            return (.notLive, hit)
        }
        return (.unclear, nil)
    }
}

/// 状态机配置（由宿主 App 下发）
struct EngineConfig: Equatable {
    var confirmCount: Int = 2       // 至少连续 N 次识别到下播提示
    var confirmSeconds: Double = 2  // 且首次命中后持续达到该秒数
}

/// 状态机事件
enum EngineEvent: Equatable {
    case liveStarted               // 首次/再次检测到直播中
    case endCandidate(count: Int)  // 命中下播提示，进入复核
    case endConfirmed              // 复核通过，确认下播
}

/// 屏幕识别状态机：扩展进程与宿主自检共用同一套逻辑
final class DetectionEngine {
    private(set) var config: EngineConfig
    private(set) var hasSeenLive = false
    private(set) var ended = false
    private(set) var pendingCount = 0
    private(set) var pendingFirstAt: Date?
    private(set) var frames = 0
    private(set) var emptyFrames = 0
    private(set) var lastSignal: FrameSignal = .unclear
    private(set) var lastMatched: String?
    private(set) var lastText: String = ""

    init(config: EngineConfig = EngineConfig()) {
        self.config = config
    }

    func setConfig(_ newConfig: EngineConfig) {
        config = EngineConfig(
            confirmCount: max(1, min(newConfig.confirmCount, 6)),
            confirmSeconds: max(0, newConfig.confirmSeconds)
        )
    }

    func reset() {
        hasSeenLive = false
        ended = false
        pendingCount = 0
        pendingFirstAt = nil
        frames = 0
        emptyFrames = 0
        lastSignal = .unclear
        lastMatched = nil
        lastText = ""
    }

    var statusLabel: String {
        if ended { return "已下播" }
        if pendingCount > 0 { return "复核中" }
        if hasSeenLive { return "直播中" }
        if frames == 0 { return "等待画面" }
        if emptyFrames >= 3 { return "未读到文字" }
        return "等待直播画面"
    }

    /// 处理一帧 OCR 文字，返回本帧产生的事件
    func process(lines: [String], at date: Date = Date()) -> [EngineEvent] {
        frames += 1
        let normalized = DetectionRules.normalize(lines)
        lastText = String(normalized.prefix(80))
        if normalized.isEmpty {
            emptyFrames += 1
        } else {
            emptyFrames = 0
        }

        let result = DetectionRules.classify(normalized: normalized)
        lastSignal = result.signal
        lastMatched = result.matched

        var events: [EngineEvent] = []

        switch result.signal {
        case .live:
            pendingCount = 0
            pendingFirstAt = nil
            if ended {
                ended = false
                hasSeenLive = true
                events.append(.liveStarted)
            } else if !hasSeenLive {
                hasSeenLive = true
                events.append(.liveStarted)
            }

        case .ended:
            guard hasSeenLive, !ended else { break }
            if pendingFirstAt == nil { pendingFirstAt = date }
            pendingCount += 1
            events.append(.endCandidate(count: pendingCount))
            let elapsed = date.timeIntervalSince(pendingFirstAt ?? date)
            if pendingCount >= config.confirmCount && elapsed >= config.confirmSeconds {
                ended = true
                events.append(.endConfirmed)
            }

        case .notLive:
            if !ended {
                pendingCount = 0
                pendingFirstAt = nil
            }

        case .unclear:
            // 偶尔一帧没读到字不清零计数，避免 OCR 抖动导致迟迟不确认
            break
        }

        return events
    }
}
