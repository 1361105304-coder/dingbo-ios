import Foundation

/// 扩展进程 → 宿主 App 的轻量消息（走 Darwin 通知，名称里带 base64 负载，不依赖 App Group）
struct BusEvent: Codable {
    var t: String            // 事件类型：start / scan / live / cand / end / stopped / paused / cfg / stop / cfgReq
    var s: String? = nil     // 状态文案（直播中 / 复核中 / 已下播 / …）
    var x: String? = nil     // 最近识别到的文字片段
    var n: Int? = nil        // 次数（检测次数 / 复核次数 / 确认次数配置）
    var f: Double? = nil     // 秒数（确认时间配置）
    var m: String? = nil     // 附加标记，如 empty
    var ts: Double? = nil    // 时间戳
}

enum Bus {
    /// 扩展 → 宿主：检测事件
    static func post(t: String, s: String? = nil, x: String? = nil, n: Int? = nil, m: String? = nil) {
        let evt = BusEvent(t: t, s: s, x: x, n: n, m: m, ts: Date().timeIntervalSince1970)
        DarwinBus.post(prefix: DarwinBus.eventPrefix, payload: DarwinBus.encode(evt))
    }

    /// 宿主 → 扩展：控制指令（配置 / 停止）
    static func control(t: String, n: Int? = nil, f: Double? = nil) {
        let evt = BusEvent(t: t, n: n, f: f, ts: Date().timeIntervalSince1970)
        DarwinBus.post(prefix: DarwinBus.controlPrefix, payload: DarwinBus.encode(evt))
    }
}

enum DarwinBus {
    static let eventPrefix = "gb.dingbo.evt."
    static let controlPrefix = "gb.dingbo.ctl."

    static func encode<T: Encodable>(_ value: T) -> String {
        let encoder = JSONEncoder()
        guard let data = try? encoder.encode(value) else { return "" }
        return data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func decode<T: Decodable>(_ type: T.Type, _ payload: String) -> T? {
        var s = payload
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while s.count % 4 != 0 { s.append("=") }
        guard let data = Data(base64Encoded: s) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func post(prefix: String, payload: String) {
        let full = prefix + payload
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterPostNotification(center, CFNotificationName(full as CFString), nil, nil, true)
    }

    static func observe(prefix: String, handler: @escaping (String) -> Void) -> DarwinObservation {
        let obs = DarwinObservation(prefix: prefix, handler: handler)
        obs.start()
        return obs
    }
}

/// Darwin 通知监听句柄（回调里只提供去掉前缀后的负载）
final class DarwinObservation {
    private let prefix: String
    private let handler: (String) -> Void
    private var registered = false

    init(prefix: String, handler: @escaping (String) -> Void) {
        self.prefix = prefix
        self.handler = handler
    }

    func start() {
        guard !registered else { return }
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterAddObserver(
            center,
            Unmanaged.passUnretained(self).toOpaque(),
            darwinBusCallback,
            nil,
            nil,
            .deliverImmediately
        )
        registered = true
    }

    func invalidate() {
        guard registered else { return }
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterRemoveObserver(
            center,
            Unmanaged.passUnretained(self).toOpaque(),
            nil,
            nil
        )
        registered = false
    }

    fileprivate func receive(_ name: String) {
        guard name.hasPrefix(prefix) else { return }
        handler(String(name.dropFirst(prefix.count)))
    }

    deinit {
        invalidate()
    }
}

private let darwinBusCallback: CFNotificationCallback = { _, observer, name, _, _ in
    guard let observer = observer, let name = name else { return }
    let obs = Unmanaged<DarwinObservation>.fromOpaque(observer).takeUnretainedValue()
    obs.receive(name.rawValue as String)
}
