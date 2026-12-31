import SwiftUI
import WebKit

/// 登录用内嵌网页：打开平台网页登录页，轮询 Cookie 判断登录态
/// 与 LiveWebView 共用同一个 `.default()` 数据存储，所以这里登录后直播间页面直接带登录态
struct LoginWebView: UIViewRepresentable {
    let urlString: String
    /// 登录后才出现的 Cookie 名，任意一个命中即认为登录成功
    let cookieNames: [String]
    /// 检测到登录态时回调（可能被调用多次，调用方自行去重）
    var onDetected: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()                          // 和直播间共用 Cookie / 登录态
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.allowsInlineMediaPlayback = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.customUserAgent = LiveWebView.mobileSafariUA
        webView.scrollView.keyboardDismissMode = .onDrag
        webView.backgroundColor = .white
        webView.isOpaque = true

        context.coordinator.start(webView: webView)

        if let url = URL(string: urlString) {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.stop()
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var parent: LoginWebView
        private weak var webView: WKWebView?
        private var timer: Timer?
        private var didNotify = false
        private var lastErrorText: String?

        init(_ parent: LoginWebView) {
            self.parent = parent
        }

        func start(webView: WKWebView) {
            self.webView = webView
            let t = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in
                self?.checkCookies()
            }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }

        func stop() {
            timer?.invalidate()
            timer = nil
            webView?.navigationDelegate = nil
        }

        // MARK: 登录态检测

        private func checkCookies() {
            guard !didNotify, !parent.cookieNames.isEmpty else { return }
            let names = Set(parent.cookieNames)
            WKWebsiteDataStore.default().httpCookieStore.getAllCookies { [weak self] cookies in
                guard let self, !self.didNotify else { return }
                let hit = cookies.contains { names.contains($0.name) }
                guard hit else { return }
                DispatchQueue.main.async {
                    guard !self.didNotify else { return }
                    self.didNotify = true
                    self.parent.onDetected()
                }
            }
        }

        // MARK: 导航拦截：不离开 App

        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                return decisionHandler(.allow)
            }
            if WebRules.shouldBlock(url) {
                return decisionHandler(.cancel)   // 拦截“打开 App / 去 App Store”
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
            if ns.domain == NSURLErrorDomain && [NSURLErrorCancelled, NSURLErrorTimedOut].contains(ns.code) { return }
            let text = "页面加载失败：\(ns.localizedDescription)"
            guard text != lastErrorText else { return }
            lastErrorText = text
            // 登录页加载失败不打断流程，用户可点重载或手动完成
            print("[DingBo][Login] \(text)")
        }
    }
}
