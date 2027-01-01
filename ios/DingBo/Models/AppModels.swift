import Foundation

enum AppTab: Hashable {
    case home
    case test
    case settings
}

/// 用户设置（与 Android 1.2.0 对应的开关）
struct DetectionSettings: Codable, Equatable {
    var confirmCount: Int = 2          // 至少连续 N 次识别到下播提示才提醒
    var confirmSeconds: Double = 2     // 下播确认时间：首次命中后持续该秒数
    var notifyLive: Bool = true        // 开播提醒
    var ringEnabled: Bool = true       // 循环响铃
    var vibrateEnabled: Bool = true    // 振动
    var fullScreenAlarm: Bool = true   // 全屏闹钟
    var keepScreenOn: Bool = true      // 盯播时保持亮屏
}

struct LogEntry: Identifiable, Equatable {
    enum Kind {
        case info
        case live
        case candidate
        case ended
        case warning

        var symbol: String {
            switch self {
            case .info: return "circle.fill"
            case .live: return "dot.radiowaves.left.and.right"
            case .candidate: return "exclamationmark.triangle.fill"
            case .ended: return "bell.fill"
            case .warning: return "stop.circle.fill"
            }
        }
    }

    let id = UUID()
    let date: Date
    let kind: Kind
    let title: String
    let detail: String?
}

/// 广播扩展的 Bundle ID（启动系统广播选择器时用）
enum AppConfig {
    static let broadcastExtensionID = "com.example.dingbo.broadcast"
    static let appVersion = "2.0.0"
    static let settingsKey = "dingbo.settings.v2"
}
