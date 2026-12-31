import SwiftUI

// MARK: - 顶部导航状态
enum AppTab: Hashable {
    case home, accounts, settings
}

// MARK: - 平台
enum LivePlatform: String, CaseIterable, Identifiable, Codable, Hashable {
    case douyin, kuaishou, xiaohongshu, tmall, wechatChannel

    var id: String { rawValue }

    var name: String {
        switch self {
        case .douyin: return "抖音"
        case .kuaishou: return "快手"
        case .xiaohongshu: return "小红书"
        case .tmall: return "天猫"
        case .wechatChannel: return "视频号"
        }
    }

    /// 图标里的单字
    var short: String {
        switch self {
        case .douyin: return "抖"
        case .kuaishou: return "快"
        case .xiaohongshu: return "红"
        case .tmall: return "猫"
        case .wechatChannel: return "视"
        }
    }

    var tint: Color {
        switch self {
        case .douyin: return Color(red: 0.086, green: 0.094, blue: 0.137)
        case .kuaishou: return Color(red: 1.0, green: 0.306, blue: 0.0)
        case .xiaohongshu: return Color(red: 1.0, green: 0.141, blue: 0.259)
        case .tmall: return Color(red: 1.0, green: 0.0, blue: 0.212)
        case .wechatChannel: return Color(red: 0.027, green: 0.757, blue: 0.376)
        }
    }

    var softBackground: Color {
        switch self {
        case .douyin: return Color(red: 0.929, green: 0.929, blue: 0.941)
        case .kuaishou: return Color(red: 1.0, green: 0.941, blue: 0.910)
        case .xiaohongshu: return Color(red: 1.0, green: 0.925, blue: 0.937)
        case .tmall: return Color(red: 1.0, green: 0.925, blue: 0.941)
        case .wechatChannel: return Color(red: 0.914, green: 0.976, blue: 0.941)
        }
    }

    var domain: String {
        switch self {
        case .douyin: return "live.douyin.com"
        case .kuaishou: return "live.kuaishou.com"
        case .xiaohongshu: return "www.xiaohongshu.com"
        case .tmall: return "tbzb.taobao.com"
        case .wechatChannel: return "channels.weixin.qq.com"
        }
    }

    /// 应用内网页登录入口（在自己的 App 里打开平台网页，扫码登录）
    var loginPageURL: String {
        switch self {
        case .douyin: return "https://www.douyin.com/"
        case .kuaishou: return "https://www.kuaishou.com/"
        case .xiaohongshu: return "https://www.xiaohongshu.com/login"
        case .tmall: return "https://login.taobao.com/member/login.jhtml"
        case .wechatChannel: return ""
        }
    }

    /// 登录成功后通常才会出现的 Cookie 名。只用来“自动识别登录完成”，认不出来时可手动点完成
    var loginCookieNames: [String] {
        switch self {
        case .douyin: return ["sessionid", "sessionid_ss", "sid_tt"]
        case .kuaishou: return ["passToken", "kuaishou.web.cp.api_st"]
        case .xiaohongshu: return ["web_session", "galaxy_creator_session_id"]
        case .tmall: return ["unb", "_l_g_"]
        case .wechatChannel: return []
        }
    }

    /// 网页直播间是否必须登录才能看
    var requiresLogin: Bool {
        switch self {
        case .xiaohongshu, .tmall: return true
        default: return false
        }
    }

    /// 视频号只能在微信内打开，App 内嵌不支持
    var isSupported: Bool { self != .wechatChannel }

    /// 原型阶段的占位主播名 / 标题；接入解析后改为真实数据
    var placeholderHost: String {
        switch self {
        case .douyin: return "小鹿家居工厂店"
        case .kuaishou: return "阿泽严选"
        case .xiaohongshu: return "Mia的穿搭日常"
        case .tmall: return "N26官方旗舰店"
        case .wechatChannel: return "—"
        }
    }

    var placeholderTitle: String {
        switch self {
        case .douyin: return "工厂清仓 · 年底福利场"
        case .kuaishou: return "冬季新款 · 每晚直播"
        case .xiaohongshu: return "通勤穿搭分享"
        case .tmall: return "会员日专场直播"
        case .wechatChannel: return "—"
        }
    }

    /// “已下播”的页面文案特征，接入真实页面后需要逐平台校准
    var endedKeywords: [String] {
        switch self {
        case .douyin: return ["直播已结束", "已下播", "直播结束"]
        case .kuaishou: return ["直播已结束", "主播已下播", "直播结束"]
        case .xiaohongshu: return ["直播已结束", "下次直播见", "已结束"]
        case .tmall: return ["直播已结束", "本场直播已结束", "直播已下线"]
        case .wechatChannel: return ["直播已结束"]
        }
    }
}

// MARK: - 监控状态
enum RoomStatus: String, Codable {
    case waiting      // 等待开播
    case live         // 直播中 · 盯播中
    case confirming   // 疑似下播 · 确认中
    case ended        // 已下播

    var label: String {
        switch self {
        case .waiting: return "等待开播"
        case .live: return "直播中"
        case .confirming: return "确认下播…"
        case .ended: return "已下播"
        }
    }
}

// MARK: - 直播间
struct LiveRoom: Identifiable, Codable, Hashable {
    var id = UUID()
    var platform: LivePlatform
    var urlString: String
    var hostName: String
    var title: String
    var roomNumber: String
    var status: RoomStatus = .waiting
    var addedAt: Date = Date()
    var liveStartedAt: Date? = nil
    var liveEndedAt: Date? = nil

    var displayURL: String {
        urlString
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
    }
}

// MARK: - 提醒铃声
enum Ringtone: String, CaseIterable, Identifiable, Codable {
    case alertA, alertB, system

    var id: String { rawValue }

    var name: String {
        switch self {
        case .alertA: return "告警音 A"
        case .alertB: return "告警音 B"
        case .system: return "系统铃声"
        }
    }

    var detail: String {
        switch self {
        case .alertA: return "急促三连音，穿透力强"
        case .alertB: return "低沉钟声，反复鸣响"
        case .system: return "使用系统默认通知音"
        }
    }

    var symbol: String {
        switch self {
        case .alertA: return "speaker.wave.2"
        case .alertB: return "bell"
        case .system: return "iphone.gen3.radiowaves.left.and.right"
        }
    }
}

// MARK: - 设置
struct AppSettings: Codable, Equatable {
    var ringEnabled: Bool = true
    var vibrateEnabled: Bool = true
    var fullScreenAlarm: Bool = true
    var checkInterval: Double = 2      // 秒
    var confirmDelay: Double = 5       // 秒
    var ringtone: Ringtone = .alertA
}

// MARK: - 登录流程上下文
struct LoginContext: Identifiable {
    let id = UUID()
    let platform: LivePlatform
    var hint: String? = nil
    /// 登录完成后要自动进入的直播间（从“添加直播间”进来时有值）
    var afterRoom: LiveRoom? = nil
}

// MARK: - 链接解析
enum LinkParser {
    struct Parsed: Equatable {
        let platform: LivePlatform
        let urlString: String
        let roomNumber: String
    }

    static func detectPlatform(in text: String) -> LivePlatform? {
        let t = text.lowercased()
        if t.contains("douyin.com") || t.contains("iesdouyin") { return .douyin }
        if t.contains("kuaishou.com") || t.contains("gifshow") { return .kuaishou }
        if t.contains("xiaohongshu.com") || t.contains("xhslink") { return .xiaohongshu }
        if t.contains("taobao.com") || t.contains("tmall.com") || t.contains("tb.cn") { return .tmall }
        if t.contains("channels.weixin") || t.contains("weixin.qq.com") || t.contains("finder.video.qq") { return .wechatChannel }
        return nil
    }

    static func extractURL(from text: String) -> String? {
        let pattern = #"https?://[^\s，。、"”'）)】]+"#
        guard let range = text.range(of: pattern, options: .regularExpression) else { return nil }
        return String(text[range])
    }

    /// 返回 nil 表示没识别出平台，或识别到的是不支持的平台（视频号）
    static func parse(_ text: String) -> Parsed? {
        guard let platform = detectPlatform(in: text), platform.isSupported else { return nil }
        let urlString = extractURL(from: text) ?? "https://\(platform.domain)"
        let digits = urlString
            .components(separatedBy: CharacterSet.decimalDigits.inverted)
            .filter { $0.count >= 6 }
            .joined()
        let room: String
        if digits.isEmpty {
            room = "待解析"
        } else if platform == .douyin, digits.count > 4 {
            room = "\(digits.prefix(4)) \(digits.dropFirst(4))"
        } else {
            room = String(digits.prefix(10))
        }
        return Parsed(platform: platform, urlString: urlString, roomNumber: room)
    }
}
