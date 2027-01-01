import Foundation

// All coordinates are fractions measured from the top left of the portrait image.
struct ReadLine {
    let text: String
    let x: Double
    let y: Double
    let width: Double
    let confidence: Float
    init(_ text: String, x: Double = 0.5, y: Double = 0.2,
         width: Double = 0.32, confidence: Float = 1) {
        self.text = text
        self.x = x
        self.y = y
        self.width = width
        self.confidence = confidence
    }
}

enum Reading: String {
    case heading, summary, otherText, noText
    var ended: Bool { self == .heading || self == .summary }
    var description: String {
        switch self {
        case .heading: return "识别到下播标题"
        case .summary: return "识别到直播结束页"
        case .otherText: return "读到了文字，未发现下播提示"
        case .noText: return "没有读到清晰的文字"
        }
    }
}

enum Signals {
    private static let endings = #"^(?:(?:本场|此场|该场|本次|这场|本|该|此|当前|这次)?直播(?:间)?(?:已|已经)?(?:结束|关闭|下播|被结束|被关闭)|(?:该|本场)?主播(?:已|已经)?(?:下播|结束直播|结束了直播|关闭直播|停止直播)|已下播|已结束直播)(?:了|啦|咯|哦|喽)?(?:感谢(?:您的?|大家的?)?观看|谢谢观看|期待下次相见|去看回放|查看回放|观看回放|看看其他直播|去看看其他直播)?$"#
    static func clean(_ text: String) -> String {
        var s = text.replacingOccurrences(of: #"[\s\p{Z}，,。.!！~～·、…\-—]+"#, with: "", options: .regularExpression)
        for (src, dst) in [("結","结"),("場","场"),("關","关"),("間","间"),("閉","闭"),("經","经"),("該","该"),("觀","观"),("謝","谢")] {
            s = s.replacingOccurrences(of: src, with: dst)
        }
        return s
    }
    static func evaluate(_ lines: [ReadLine]) -> Reading {
        var any = false
        var views: Double?, reminder: Double?, invite: Double?, interest: Double?
        for line in lines where line.confidence >= 0.42 && line.y < 0.88 {
            let s = clean(line.text)
            if s.count < 2 { continue }
            any = true
            if abs(line.x - 0.5) <= 0.19, line.width >= 0.10, line.confidence >= 0.55,
               s.range(of: endings, options: .regularExpression) != nil {
                return .heading
            }
            guard line.y < 0.55, line.y > 0.025, s.count <= 26 else { continue }
            if line.x < 0.65 && s.range(of: #"^[0-9]+[万亿wW]?人(?:看过|观看过|观看了直播)$"#, options: .regularExpression) != nil { views = line.y }
            if line.x > 0.54 && ["开播通知我", "开播提醒我", "下次开播提醒我"].contains(s) { reminder = line.y }
            if s.contains("下场精彩直播") || (s.contains("提前预约") && s.contains("下场")) { invite = line.y }
            if line.x < 0.5 && s.range(of: #"^[0-9]+[万亿wW]?人想看$"#, options: .regularExpression) != nil { interest = line.y }
        }
        if let views, let reminder, views < reminder, reminder - views < 0.34 {
            if let invite, invite > views, invite <= reminder + 0.02 { return .summary }
            if let interest, abs(interest - reminder) < 0.034 { return .summary }
        }
        return any ? .otherText : .noText
    }
}

struct Confirmation {
    private var first: TimeInterval?
    private var previous: TimeInterval?
    private(set) var fired = false
    mutating func ingest(_ result: Reading, at seconds: TimeInterval) -> Bool {
        guard !fired else { return false }
        guard result.ended else { first = nil; previous = nil; return false }
        if let previous {
            if seconds <= previous { return false }
            if seconds - previous > 8 { first = nil }
        }
        previous = seconds
        guard let first else { first = seconds; return false }
        guard seconds - first >= 1 else { return false }
        fired = true
        return true
    }
}

enum Door {
    // Never hand the system loose share text as an arbitrary URL.
    private static let hosts = ["douyin.com", "iesdouyin.com", "douyin.cn", "kuaishou.com", "gifshow.com", "kuaishou.cn", "xiaohongshu.com", "xhslink.com", "xhs.cn", "tmall.com", "tb.cn", "taobao.com", "taobao.cn", "taobao.live"]
    static func link(in input: String) -> URL? {
        let input = String(input.prefix(12000))
        guard let regex = try? NSRegularExpression(pattern: #"https?://[^\s，。、；！？“”‘’《》【】（）<>"'\\]+"#, options: .caseInsensitive) else { return nil }
        for m in regex.matches(in: input, range: NSRange(input.startIndex..., in: input)) {
            guard let r = Range(m.range, in: input) else { continue }
            let raw = String(input[r]).trimmingCharacters(in: CharacterSet(charactersIn: "),。;!]."))
            guard var u = URLComponents(string: raw), let host = u.host?.lowercased(),
                  u.user == nil, u.password == nil, u.port == nil || u.port == 443,
                  hosts.contains(where: { host == $0 || host.hasSuffix("." + $0) }) else { continue }
            u.scheme = "https"
            return u.url
        }
        return nil
    }
}

