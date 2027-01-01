import Combine
import SwiftUI
import PhotosUI
import ReplayKit
import UserNotifications
import CoreImage
import UIKit

struct BroadcastButton: UIViewRepresentable {
    let id: String
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let picker = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 62, height: 62))
        picker.preferredExtension = id
        picker.showsMicrophoneButton = false
        picker.tintColor = UIColor.systemIndigo
        return picker
    }
    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {
        uiView.preferredExtension = id
    }
}

struct Home: View {
    let testAlarm: () -> Void
    @State private var alerts: UNAuthorizationStatus = .notDetermined
    @State private var hasSound = false
    @State private var hasBanners = false
    @State private var shared = UIScreen.main.isCaptured
    @State private var selection: PhotosPickerItem?
    @State private var inspecting = false
    @State private var linkText = ""
    @State private var message = ""
    @State private var showing = false
    @Environment(\.scenePhase) private var phase
    private let violet = Color(red: 0.345, green: 0.267, blue: 0.851)
    private let pale = Color(red: 0.933, green: 0.925, blue: 1.0)
    private let mint = Color(red: 0.70, green: 0.97, blue: 0.855)
    private let ink = Color(red: 0.105, green: 0.095, blue: 0.19)

    // Read the final bundle identifier after local signing instead of assuming it is unchanged.
    private static let broadcastID: String? = {
        guard let dir = Bundle.main.builtInPlugInsURL, let plugins = try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: nil) else { return nil }
        for url in plugins where url.pathExtension == "appex" {
            guard let pack = Bundle(url: url),
                  let info = pack.object(forInfoDictionaryKey: "NSExtension") as? [String: Any],
                  info["NSExtensionPointIdentifier"] as? String == "com.apple.broadcast-services-upload" else { continue }
            return pack.bundleIdentifier
        }
        return nil
    }()
    private var noticeOK: Bool { alerts == .authorized && hasBanners && hasSound }
    private func say(_ text: String) { message = text; showing = true }
    private func settings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
    @MainActor private func refresh() async {
        let state = await UNUserNotificationCenter.current().notificationSettings()
        alerts = state.authorizationStatus
        hasSound = state.soundSetting == .enabled
        hasBanners = state.alertSetting == .enabled
        shared = UIScreen.main.isCaptured
    }
    private func requestNotices() {
        if alerts != .notDetermined { settings();return }
        Task { @MainActor in
            do { _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
            catch { say("未能请求通知权限，请在系统设置中允许盯播发送通知。") }
            await refresh()
        }
    }
    private func goToRoom() {
        guard let url = Door.link(in: linkText) else {
            say("没有识别到支持的链接。也可以直接去直播 App，手动进入房间。")
            return
        }
        UIApplication.shared.open(url, options: [.universalLinksOnly: true]) { success in
            if !success { say("该链接无法直达本机 App。请在平台内打开分享内容或搜索主播，然后回到盯播。") }
        }
    }
    private func inspect(_ item: PhotosPickerItem) {
        inspecting = true
        Task { @MainActor in
            defer { inspecting = false; selection = nil }
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    say("未能读取图片，请选择一张本机截图。");return
                }
                let result = try await Task.detached(priority: .userInitiated) { () throws -> Reading in
                    guard let image = CIImage(data: data, options: [.applyOrientationProperty: true]) else { return .noText }
                    return try PictureReader().inspect(image)
                }.value
                say(result.description + "。自检只分析这一张图片，不会响铃。")
            } catch { say("无法完成自检。请选取包含标题的清晰竖屏截图。") }
        }
    }
    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform.circle.fill").font(.largeTitle).foregroundStyle(violet)
            Text("盯播").font(.largeTitle.bold())
            Spacer()
            Button(action: testAlarm) {
                Label("全屏测试", systemImage: "bell").font(.subheadline.bold())
                    .padding(.vertical, 12).padding(.horizontal, 14).background(pale, in: Capsule())
            }
        }
    }
    private var room: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("1   打开直播间", systemImage: "dot.radiowaves.left.and.right").font(.title3.bold())
            Text("已进入直播间？直接从第 2 步开始。").font(.subheadline).opacity(0.86)
            HStack {
                TextField("直播链接或分享文案", text: $linkText, axis: .vertical)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                    .lineLimit(2...3).foregroundStyle(ink)
                PasteButton(payloadType: String.self) { values in linkText = String((values.first ?? "").prefix(12000)) }
                    .tint(violet).labelStyle(.iconOnly)
            }.padding(12).background(.white, in: RoundedRectangle(cornerRadius: 15))
            Button(action: goToRoom) {
                Text("用本机 App 打开").font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(ink).background(mint, in: RoundedRectangle(cornerRadius: 15))
            }
        }.padding(18).foregroundStyle(.white)
            .background(LinearGradient(colors: [Color(red: 0.16,green: 0.15,blue: 0.33),violet],
                startPoint: .topLeading, endPoint: .bottomTrailing),in: RoundedRectangle(cornerRadius: 23))
    }
    private var watch: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("2   开启屏幕盯播", systemImage: "rectangle.inset.filled").font(.title3.bold())
            Button(action: requestNotices) {
                HStack {
                    Image(systemName: noticeOK ? "checkmark.circle.fill" : "bell.badge")
                    Text(noticeOK ? "已允许通知和声音" : (alerts == .notDetermined ? "请先允许通知和声音" : "前往设置开启通知、横幅和声音"))
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.bold())
                }.font(.subheadline.weight(.semibold)).padding(13)
                    .foregroundStyle(noticeOK ? Color.teal : violet).background(pale,in: RoundedRectangle(cornerRadius: 13))
            }
            if let id = Self.broadcastID {
                HStack(spacing: 14) {
                    BroadcastButton(id: id)
                        .frame(width: 62, height: 62).background(pale, in: Circle())
                    VStack(alignment: .leading,spacing: 5) {
                        Text(shared ? "屏幕共享中" : "点左侧圆形录屏按钮").font(.headline)
                        Text(shared ? "请确认选择了盯播，回到直播 App 继续观看。可点左侧按钮停止共享。" : "选「盯播识别」并开始直播，倒计时后切回直播 App。")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            } else {
                Label("未找到屏幕直播扩展。请检查签名时是否保留了 PlugIns 下的扩展。",systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline).foregroundStyle(Color.red)
            }
            Divider()
            Text("系统会把整个屏幕交给所选扩展。请勿打开敏感信息。盯播只在本机识别文字，不保存或上传画面，不处理音频。")
                .font(.footnote).foregroundStyle(.secondary)
        }.padding(18).background(.white,in: RoundedRectangle(cornerRadius: 21))
    }
    private var tips: some View {
        VStack(alignment: .leading,spacing: 12) {
            Text("下播后如何关闭").font(.headline)
            Text("请保持亮屏和同一直播间。收到提醒后，轻点通知进入盯播，在屏幕任意位置右滑关闭。最后点系统红色录屏指示器，停止屏幕直播。")
            Text("静音、专注模式和通知设置会影响声音。只在盯播内显示全屏滑动提醒。")
                .foregroundStyle(.secondary)
            PhotosPicker(selection: $selection, matching: .images) {
                Label(inspecting ? "正在识别…" : "选择下播截图自检", systemImage: "photo")
                    .font(.subheadline.bold()).frame(maxWidth: .infinity,minHeight: 44)
                    .background(pale,in: RoundedRectangle(cornerRadius: 13))
            }.disabled(inspecting)
        }.font(.subheadline).padding(18).background(.white,in: RoundedRectangle(cornerRadius: 21))
    }
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                room
                watch
                tips
                Text("盯播  1.3.0   ·   iPhone 测试版").font(.caption).foregroundStyle(.secondary)
            }.padding(18)
        }.scrollDismissesKeyboard(.interactively)
            .background(Color(red: 0.96, green: 0.965, blue: 0.98).ignoresSafeArea())
            .foregroundStyle(ink).tint(violet).preferredColorScheme(.light)
            .task { await refresh() }
            .onChange(of: phase) { _, next in if next == .active { Task { await refresh() } } }
            .onChange(of: selection) { _, item in if let item { inspect(item) } }
            .onReceive(NotificationCenter.default.publisher(for: UIScreen.capturedDidChangeNotification)) { _ in
                shared = UIScreen.main.isCaptured
            }
            .alert("盯播", isPresented: $showing) { Button("知道了", role: .cancel) {} } message: { Text(message) }
    }
}
