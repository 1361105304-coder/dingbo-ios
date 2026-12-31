import SwiftUI
import UIKit

struct AddRoomSheet: View {
    @EnvironmentObject private var store: AppStore
    let onStart: (LiveRoom) -> Void

    @State private var text: String = ""
    @State private var parsed: LinkParser.Parsed?
    @State private var errorText: String?

    private let samples: [(title: String, text: String)] = [
        ("抖音", "8- 【小鹿家居工厂店的抖音直播间】工厂清仓 · 年底福利场 https://v.douyin.com/iRNBho6u/ 复制此链接，打开抖音搜索，直接观看直播！"),
        ("快手", "阿泽严选正在直播，快来和我一起围观吧～ https://v.kuaishou.com/2xYzAbC 复制此消息，打开【快手】直接观看！"),
        ("小红书", "Mia的穿搭日常 正在直播：通勤穿搭分享，进来聊聊～ https://xhslink.com/aBcDeFg，复制本条信息，打开【小红书】App查看精彩内容！"),
        ("天猫", "N26官方旗舰店 的直播很精彩，快来围观！https://m.tb.cn/h.Tq7xKpL 点击链接直接打开"),
        ("视频号", "微信视频号直播：N26新品发布 https://channels.weixin.qq.com/live/xxxx 请在微信客户端打开")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(Color(red: 0.85, green: 0.86, blue: 0.89))
                .frame(width: 38, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .padding(.bottom, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("添加直播间")
                        .font(.system(size: 19, weight: .heavy))
                        .foregroundStyle(Color.ink)
                        .padding(.bottom, 4)

                    Text("把抖音 / 快手 / 小红书 / 天猫的直播间分享链接（或整段分享文案）粘贴到下面，会自动识别平台并定位直播间。")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color.ink2)
                        .lineSpacing(3)
                        .padding(.bottom, 14)

                    // 输入框
                    ZStack(alignment: .topLeading) {
                        if text.isEmpty {
                            Text("粘贴直播间分享链接或整段分享文案…")
                                .font(.system(size: 13.5))
                                .foregroundStyle(Color(red: 0.65, green: 0.67, blue: 0.71))
                                .padding(.top, 8)
                                .padding(.leading, 5)
                        }
                        TextEditor(text: $text)
                            .font(.system(size: 13.5))
                            .foregroundStyle(Color.ink)
                            .scrollContentBackground(.hidden)
                            .frame(height: 92)
                            .padding(.horizontal, -5)
                    }
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(red: 0.969, green: 0.973, blue: 0.980)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(text.isEmpty ? Color.hairline : Color.ink.opacity(0.5), lineWidth: 1.5)
                    )
                    .onChange(of: text) { _, newValue in
                        parse(newValue)
                    }

                    // 工具行
                    HStack(spacing: 8) {
                        Button {
                            pasteFromClipboard()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "doc.on.clipboard")
                                    .font(.system(size: 13, weight: .semibold))
                                Text("从剪贴板粘贴")
                                    .font(.system(size: 13.5, weight: .semibold))
                            }
                            .foregroundStyle(Color(red: 0.20, green: 0.22, blue: 0.24))
                            .padding(.horizontal, 16)
                            .frame(height: 46)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)

                        Text("或点右侧示例试试 ↓")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.ink3)
                    }
                    .padding(.top, 10)
                    .padding(.bottom, 12)

                    // 示例
                    HStack(spacing: 6) {
                        ForEach(samples, id: \.title) { sample in
                            Button {
                                text = sample.text
                            } label: {
                                Text(sample.title)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(sample.title == "视频号" ? Color.ink3 : Color(red: 0.25, green: 0.27, blue: 0.30))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(Capsule().fill(Color(red: 0.945, green: 0.953, blue: 0.965)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.bottom, 14)

                    // 错误
                    if let errorText {
                        Text(errorText)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Color(red: 0.70, green: 0.15, blue: 0.12))
                            .lineSpacing(3)
                            .padding(13)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.liveRed.opacity(0.07)))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.liveRed.opacity(0.18), lineWidth: 1))
                            .padding(.bottom, 13)
                    }

                    // 识别结果
                    if let parsed {
                        resultCard(parsed)
                    }

                    PrimaryButton(title: "开始监控", disabled: parsed == nil) {
                        start()
                    }
                    .padding(.bottom, 8)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
        .background(Color.white)
    }

    // MARK: - 结果卡片
    @ViewBuilder
    private func resultCard(_ parsed: LinkParser.Parsed) -> some View {
        let p = parsed.platform
        let needLogin = store.needsLogin(p)
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 11) {
                PlatformAvatar(platform: p)
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.placeholderHost)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color.ink)
                    Text(p.placeholderTitle)
                        .font(.system(size: 12))
                        .foregroundStyle(Color.ink2)
                }
                Spacer(minLength: 6)
                Text(p.name)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.ink2)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color(red: 0.47, green: 0.50, blue: 0.55).opacity(0.12)))
            }

            Rectangle().fill(Color.hairline).frame(height: 1)

            HStack(alignment: .top, spacing: 22) {
                metric("房间号", parsed.roomNumber)
                metric("打开方式", "App 内嵌网页")
                metric("检测内容", "开播 / 下播")
                Spacer(minLength: 0)
            }

            if needLogin {
                noteRow(
                    "该平台直播间需要登录：添加后会先打开扫码登录，登录一次即可长期使用。",
                    color: Color(red: 0.60, green: 0.36, blue: 0.0),
                    background: Color.amber.opacity(0.10)
                )
            } else {
                noteRow(
                    p.requiresLogin ? "该平台已登录，可直接打开直播间。" : "无需登录即可打开直播间。",
                    color: Color(red: 0.094, green: 0.478, blue: 0.231),
                    background: Color.okGreen.opacity(0.10)
                )
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(red: 0.98, green: 0.984, blue: 0.988)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.hairline, lineWidth: 1))
        .padding(.bottom, 13)
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11.5))
                .foregroundStyle(Color.ink2)
            Text(value)
                .font(.system(size: 12.5, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Color.ink)
        }
    }

    private func noteRow(_ message: String, color: Color, background: Color) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .padding(.top, 1)
            Text(message)
                .font(.system(size: 11.5))
                .lineSpacing(2)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(background))
    }

    // MARK: - 解析与操作
    private func parse(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        errorText = nil
        parsed = nil
        guard !trimmed.isEmpty else { return }

        guard let platform = LinkParser.detectPlatform(in: trimmed) else {
            errorText = "没有认出这个链接的平台。目前支持：抖音、快手、小红书、天猫，请粘贴直播间分享链接或完整分享文案。"
            return
        }
        guard platform.isSupported else {
            errorText = "视频号暂不支持：视频号直播间只能在微信内打开，App 无法内嵌其页面，需要留在微信里观看。"
            return
        }
        parsed = LinkParser.parse(trimmed)
    }

    private func pasteFromClipboard() {
        if let clipboard = UIPasteboard.general.string, !clipboard.isEmpty {
            text = clipboard
        } else {
            errorText = "剪贴板里没有文字内容，请先复制直播间链接。"
        }
    }

    private func start() {
        guard let parsed else { return }
        let room = store.addRoom(
            platform: parsed.platform,
            urlString: parsed.urlString,
            roomNumber: parsed.roomNumber
        )
        onStart(room)
    }
}

#Preview {
    Color.appBG.sheet(isPresented: .constant(true)) {
        AddRoomSheet { _ in }
            .environmentObject(AppStore())
    }
}
