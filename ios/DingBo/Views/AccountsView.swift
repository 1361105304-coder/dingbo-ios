import SwiftUI

struct AccountsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var loginPlatform: LivePlatform?

    var body: some View {
        ZStack {
            Color.appBG.ignoresSafeArea()

            VStack(spacing: 0) {
                LargeHeader(eyebrow: "登录状态", title: "账号")

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("直播间在 App 内嵌页面打开，需要各平台的网页登录态。点“去登录”，用已登录该平台的手机 App 扫码即可，登录一次长期有效。")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color.ink2)
                            .lineSpacing(3)
                            .padding(.horizontal, 4)

                        VStack(spacing: 0) {
                            ForEach(LivePlatform.allCases) { platform in
                                row(platform)
                                if platform != LivePlatform.allCases.last {
                                    Rectangle().fill(Color.hairline).frame(height: 1)
                                }
                            }
                        }
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.card))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.hairline, lineWidth: 1))

                        Text("说明")
                            .font(.system(size: 11.5, weight: .bold))
                            .tracking(1.2)
                            .foregroundStyle(Color.ink3)
                            .padding(.top, 6)
                            .padding(.horizontal, 4)

                        Text("· 抖音、快手直播间多数内容不登录也能看；小红书、天猫的网页直播间需要登录。\n· 登录在 App 内打开平台网页扫码完成，登录态存在本 App 自己的网页存储里，不影响平台 App。\n· 视频号直播间只能在微信内打开，本 App 无法内嵌，暂不支持。")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color.ink3)
                            .lineSpacing(4)
                            .padding(.horizontal, 4)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }
            }
        }
        .fullScreenCover(item: $loginPlatform) { platform in
            LoginView(platform: platform, hint: nil) { _ in
                loginPlatform = nil
            }
            .environmentObject(store)
        }
    }

    @ViewBuilder
    private func row(_ platform: LivePlatform) -> some View {
        HStack(spacing: 12) {
            PlatformAvatar(platform: platform, size: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(platform.name)
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(Color.ink)
                Text(statusLine(platform))
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.ink2)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }

            Spacer(minLength: 6)

            if !platform.isSupported {
                Text("不支持")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.ink3)
            } else if store.isLoggedIn(platform) {
                Text("已登录")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.okGreen)
                Button("退出") {
                    store.setLoggedIn(platform, false)
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color(red: 0.23, green: 0.25, blue: 0.28))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color(red: 0.933, green: 0.941, blue: 0.957)))
            } else {
                Text("未登录")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.ink3)
                Button("去登录") {
                    loginPlatform = platform
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.ink))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
    }

    private func statusLine(_ platform: LivePlatform) -> String {
        guard platform.isSupported else { return "仅能在微信内打开，本 App 不支持" }
        if store.isLoggedIn(platform) { return "已登录 · 登录态保存在本机 App 内" }
        return platform.requiresLogin ? "未登录 · 网页直播间需要登录后查看" : "未登录 · 直播间可直接打开，可选登录"
    }
}

#Preview {
    AccountsView()
        .environmentObject(AppStore())
}
