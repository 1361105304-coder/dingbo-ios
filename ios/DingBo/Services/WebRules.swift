import Foundation

/// 共享的“不要跳出 App”规则：平台客户端 scheme + App Store 链接
enum WebRules {
    /// 会拉起平台客户端的 URL scheme
    static let blockedSchemes: Set<String> = [
        "snssdk1128", "kwai", "xhsdiscover", "taobao", "tbopen",
        "weixin", "pinduoduo", "jd", "vipshop", "meituan", "alipay", "alipays"
    ]
    static let blockedHosts: Set<String> = ["apps.apple.com", "itunes.apple.com"]

    static func shouldBlock(_ url: URL) -> Bool {
        if let scheme = url.scheme?.lowercased(), blockedSchemes.contains(scheme) { return true }
        if let host = url.host?.lowercased(), blockedHosts.contains(host) { return true }
        return false
    }
}
