import SwiftUI
import WebKit

/// App 内嵌直播间网页视图
/// - 注入检测脚本（DetectorScript），通过 JS → 原生 桥回传页面状态
/// - 拦截会跳出 App 的平台客户端 scheme
/// - 保留 Cookie / 登录态（.default() 数据存储）
struct LiveWebView: UIViewRepresentable {
    let urlString: String
    var platform: LivePlatform = .douyin
    /// 检测频率（毫秒）
    var intervalMs: Int = 2000
    /// 每次变化都会让页面立刻执行一次检测（“立即检测”按钮用）
    var probeToken: Int = 0

    var onSignal: (LiveSignal) -> Void = { _ in }
    /// 页面标题变化（用来更新主播名）
    var onTitle: (String) -> Void = { _ in }
    /// 页面加载失败等提示
    var onError: (String) -> Void = { _ in }

    /// 手机 Safari 的 UA：避免被识别为 App 内置浏览器而被强制拉起客户端
    static let mobileSafariUA = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true                       // 内嵌播放，而不是全屏
        config.mediaTypesRequiringUserActionForPlayback = []          // 允许自动播放
        config.websiteDataStore = .default()                          // 持久化 Cookie / 登录态
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        // 桥：JS 通过 window.webkit.messageHandlers.dingbo.postMessage 回传
        let controller = config.userContentController
        let proxy = ScriptMessageProxy(target: context.coordinator)
        controller.add(proxy, name: Coordinator.messageName)

        // 检测脚本（每个平台一份配置，文档结束时注入；脚本内部自带防重复注入）
        let source = DetectorScript.makeSource(platform: platform, intervalMs: intervalMs)
        controller.addUserScript(WKUserScript(
            source: source,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        ))

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.customUserAgent = Self.mobileSafariUA
        webView.backgroundColor = .black
        webView.isOpaque = true
        webView.scrollView.backgroundColor = .black

        context.coordinator.attach(webView: webView, proxy: proxy)

        if let url = URL(string: urlString) {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        // SwiftUI 每次刷新都会给新的闭包，这里同步最新的回调
        context.coordinator.parent = self

        let coordinator = context.coordinator

        // 检测频率变了：通知页面重设定时器
        if coordinator.lastIntervalMs != intervalMs {
            coordinator.lastIntervalMs = intervalMs
            let ms = max(800, intervalMs)
            uiView.evaluateJavaScript("window.__dingboSetInterval ? window.__dingboSetInterval(\(ms)) : null", completionHandler: nil)
        }

        // 手动“立即检测”
        if coordinator.lastProbeToken != probeToken {
            coordinator.lastProbeToken = probeToken
            coordinator.probe(webView: uiView)
        }
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.detach()
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        static let messageName = "dingbo"

        var parent: LiveWebView
        private weak var webView: WKWebView?
        private var proxy: ScriptMessageProxy?
        private var lastErrorText: String?
        var lastIntervalMs: Int
        var lastProbeToken: Int

        /// 会跳出 App 的平台客户端 scheme
        private let blockedSchemes: Set<String> = WebRules.blockedSchemes
        private let blockedHosts: Set<String> = WebRules.blockedHosts

        init(_ parent: LiveWebView) {
            self.parent = parent
            self.lastIntervalMs = parent.intervalMs
            self.lastProbeToken = parent.probeToken
        }

        func attach(webView: WKWebView, proxy: ScriptMessageProxy) {
            self.webView = webView
            self.proxy = proxy
        }

        func detach() {
            webView?.navigationDelegate = nil
            webView?.configuration.userContentController.removeScriptMessageHandler(forName: Self.messageName)
            webView?.configuration.userContentController.removeAllUserScripts()
            proxy = nil
        }

        // MARK: JS → 原生

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == Self.messageName, let body = message.body as? [String: Any] else { return }
            let handler = parent
            switch body["type"] as? String {
            case "signal":
                let signal = LiveSignal(payload: body)
                DispatchQueue.main.async { handler.onSignal(signal) }
            case "meta":
                if let title = body["title"] as? String, !title.isEmpty {
                    DispatchQueue.main.async { handler.onTitle(title) }
                }
            default:
                break
            }
        }

        // MARK: 手动检测

        func probe(webView: WKWebView) {
            lastErrorText = nil
            let js = "window.__dingbo && window.__dingbo.probe ? JSON.stringify(window.__dingbo.probe()) : ''"
            webView.evaluateJavaScript(js) { [weak self] result, error in
                guard let self else { return }
                if let error {
                    let text = "检测脚本未就绪：\(error.localizedDescription)"
                    if text != self.lastErrorText {
                        self.lastErrorText = text
                        let handler = self.parent
                        DispatchQueue.main.async { handler.onError(text) }
                    }
                    return
                }
                guard let json = result as? String, !json.isEmpty,
                      let data = json.data(using: .utf8),
                      let dict = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
                let signal = LiveSignal(payload: dict)
                let handler = self.parent
                DispatchQueue.main.async { handler.onSignal(signal) }
            }
        }

        // MARK: 导航拦截

        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                return decisionHandler(.allow)
            }
            if let scheme = url.scheme?.lowercased(), blockedSchemes.contains(scheme) {
                return decisionHandler(.cancel)   // 拦截“打开 App”
            }
            if let host = url.host?.lowercased(), blockedHosts.contains(host) {
                return decisionHandler(.cancel)   // 拦截跳 App Store
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            report(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            report(error)
        }

        private func report(_ error: Error) {
            let ns = error as NSError
            // 取消/中断属于正常（拦截跳转、重定向），不当作错误
            if ns.domain == NSURLErrorDomain && [NSURLErrorCancelled, NSURLErrorTimedOut].contains(ns.code) { return }
            let text = "页面加载失败：\(ns.localizedDescription)"
            guard text != lastErrorText else { return }
            lastErrorText = text
            let handler = parent
            DispatchQueue.main.async { handler.onError(text) }
        }
    }
}

/// 弱引用代理：避免 WKUserContentController 强持有 Coordinator 造成循环引用
final class ScriptMessageProxy: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?

    init(target: WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}
