import SwiftUI

/// 应用内扫码登录页：直接打开平台网页登录页，登录成功后自动检测并返回
struct LoginView: View {
    @EnvironmentObject private var store: AppStore

    let platform: LivePlatform
    var hint: String?
    let onFinish: (Bool) -> Void

    @State private var toastText: String?
    @State private var toastTask: Task<Void, Never>?
    @State private var reloadToken = UUID()
    @State private var detected = false
    @State private var finished = false

    private var loginURL: String { platform.loginPageURL }

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                if loginURL.isEmpty {
                    unsupportedView
                } else {
                    addressBar
                    webArea
                    bottomBar
                }
            }

            if let toastText {
                VStack {
                    Spacer()
                    Text(toastText)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(Capsule().fill(Color.black.opacity(0.9)))
                        .padding(.bottom, 122)
                }
                .transition(.opacity)
            }
        }
        .onAppear {
            if let hint { showToast(hint) }
        }
    }

    // MARK: - 顶栏
    private var header: some View {
        HStack {
            Button {
                finish(false)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .frame(width: 38, height: 38)
            }
            .buttonStyle(.plain)

            Spacer()

            VStack(spacing: 1) {
                Text("登录\(platform.name)")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color.ink)
                Text("应用内网页登录 · 扫码")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.ink2)
            }

            Spacer()

            Button {
                detected = false
                reloadToken = UUID()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(loginURL.isEmpty ? Color.ink3 : Color.ink)
                    .frame(width: 38, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(loginURL.isEmpty)
        }
        .padding(.horizontal, 10)
        .frame(height: 46)
    }

    // MARK: - 地址栏
    private var addressBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.fill")
                .font(.system(size: 10))
            Text(loginURL.replacingOccurrences(of: "https://", with: ""))
                .lineLimit(1)
            Spacer(minLength: 4)
            HStack(spacing: 5) {
                PlatformAvatar(platform: platform, size: 16)
                Text("\(platform.name)网页")
                    .font(.system(size: 10, weight: .bold))
            }
            .foregroundStyle(Color.ink2)
        }
        .font(.system(size: 11.5))
        .foregroundStyle(Color.ink2)
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.appBG))
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    // MARK: - 平台登录网页
    private var webArea: some View {
        LoginWebView(urlString: loginURL, cookieNames: platform.loginCookieNames) {
            loginDetected()
        }
        .id(reloadToken)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.hairline, lineWidth: 1)
        )
        .padding(.horizontal, 14)
    }

    // MARK: - 底部状态 + 手动完成
    private var bottomBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 7) {
                if detected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.okGreen)
                    Text("已检测到登录态，正在返回…")
                        .foregroundStyle(Color.ink)
                } else {
                    ProgressView()
                        .scaleEffect(0.65)
                        .frame(width: 13, height: 13)
                    Text("在页面里扫码登录；检测到登录态会自动返回")
                        .foregroundStyle(Color.ink2)
                }
            }
            .font(.system(size: 11.5, weight: .semibold))
            .frame(maxWidth: .infinity, alignment: .leading)

            PrimaryButton(title: detected ? "已登录 · 返回" : "我已完成登录", systemImage: detected ? "checkmark" : nil) {
                complete()
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 14)
        .background(
            Rectangle()
                .fill(Color.white)
                .overlay(Rectangle().fill(Color.hairline).frame(height: 1), alignment: .top)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - 不支持的平台
    private var unsupportedView: some View {
        VStack(spacing: 12) {
            Spacer()
            PlatformAvatar(platform: platform, size: 52)
            Text("\(platform.name)暂不支持应用内登录")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.ink)
            Text("视频号只能在微信里打开，盯播不再为它做登录。")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.ink2)
                .multilineTextAlignment(.center)
            Spacer()
            PrimaryButton(title: "返回") { finish(false) }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
        }
    }

    // MARK: - 完成登录
    /// 自动检测到登录态：稍等让用户看到反馈，再自动完成
    private func loginDetected() {
        guard !detected, !finished else { return }
        detected = true
        showToast("已检测到 \(platform.name) 登录态")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            complete()
        }
    }

    /// 手动确认（自动识别不出来时的兜底）
    private func complete() {
        guard !finished else { return }
        finished = true
        store.setLoggedIn(platform, true)
        showToast("\(platform.name)登录成功 · 登录态已保存")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            onFinish(true)
        }
    }

    private func finish(_ success: Bool) {
        guard !finished else { return }
        finished = true
        onFinish(success)
    }

    private func showToast(_ message: String) {
        toastTask?.cancel()
        withAnimation(.easeInOut(duration: 0.2)) { toastText = message }
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.2)) { toastText = nil }
        }
    }
}

#Preview {
    LoginView(platform: .xiaohongshu, hint: "登录后自动进入直播间") { _ in }
        .environmentObject(AppStore())
}
