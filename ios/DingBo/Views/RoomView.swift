import SwiftUI

struct RoomView: View {
    @EnvironmentObject private var store: AppStore
    let roomID: UUID

    @State private var reloadToken = UUID()
    @State private var probeToken = 0
    @State private var showLogin = false

    private var room: LiveRoom? { store.room(roomID) }

    var body: some View {
        ZStack {
            Color.appBG.ignoresSafeArea()

            if let room {
                VStack(spacing: 0) {
                    browserBar(room)
                    webArea(room)
                    detectorPanel(room)
                    footerBar(room)
                }
                .fullScreenCover(isPresented: $showLogin) {
                    LoginView(platform: room.platform, hint: "登录后自动继续检测") { success in
                        if success { store.setLoggedIn(room.platform, true) }
                        showLogin = false
                        probeToken += 1
                    }
                    .environmentObject(store)
                }
            } else {
                Text("直播间已删除")
                    .foregroundStyle(Color.ink2)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 1) {
                    Text(room?.hostName ?? "直播间")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Color.ink)
                    if let room {
                        Text("\(room.platform.name) · 房间号 \(room.roomNumber)")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.ink2)
                    }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    store.resumeDetection(roomID)
                    reloadToken = UUID()
                    probeToken += 1
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.ink)
                }
            }
        }
    }

    // MARK: - 顶部“浏览器地址栏”
    private func browserBar(_ room: LiveRoom) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.fill")
                .font(.system(size: 10))
            Text(room.displayURL)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text("已拦截跳转 App")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Color.okGreen)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.okGreen.opacity(0.1)))
        }
        .font(.system(size: 11.5))
        .foregroundStyle(Color.ink2)
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.85)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.hairline, lineWidth: 1))
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    // MARK: - 内嵌网页
    private func webArea(_ room: LiveRoom) -> some View {
        LiveWebView(
            urlString: room.urlString,
            platform: room.platform,
            intervalMs: Int(store.settings.checkInterval * 1000),
            probeToken: probeToken,
            onSignal: { signal in
                store.applySignal(signal, to: room.id)
            },
            onTitle: { title in
                store.applyPageTitle(title, to: room.id)
            },
            onError: { text in
                store.notePageIssue(text, to: room.id)
            }
        )
        .id(reloadToken)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.black.opacity(0.05), lineWidth: 1)
        )
        .overlay(alignment: .topLeading) {
            if room.status == .live {
                HStack(spacing: 5) {
                    Circle().fill(.white).frame(width: 5, height: 5)
                    Text("LIVE · 直播中")
                        .font(.system(size: 10.5, weight: .heavy))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.liveRed))
                .padding(12)
            }
        }
        .overlay(alignment: .bottom) {
            if store.loginWall.contains(room.id) {
                HStack(spacing: 8) {
                    Image(systemName: "person.crop.circle.badge.exclamationmark")
                        .font(.system(size: 13, weight: .semibold))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("页面要求登录")
                            .font(.system(size: 12.5, weight: .bold))
                        Text("登录后直播间才能正常加载、开始检测")
                            .font(.system(size: 10.5))
                            .opacity(0.8)
                    }
                    Spacer(minLength: 4)
                    Button("去登录") { showLogin = true }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.ink)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(.white))
                        .buttonStyle(.plain)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black.opacity(0.82)))
                .padding(12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.loginWall.contains(room.id))
        .padding(.horizontal, 14)
    }

    // MARK: - 检测面板
    private func detectorPanel(_ room: LiveRoom) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Circle()
                    .fill(detectorColor(room.status))
                    .frame(width: 9, height: 9)
                VStack(alignment: .leading, spacing: 1) {
                    Text(detectorTitle(room.status))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.ink)
                    Text(detectorDescription(room.status))
                        .font(.system(size: 11))
                        .foregroundStyle(Color.ink2)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let base = (room.status == .live ? room.liveStartedAt : room.addedAt) ?? room.addedAt
                    Text(durationString(context.date.timeIntervalSince(base)))
                        .font(.system(size: 14, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(Color(red: 0.13, green: 0.14, blue: 0.17))
                }
            }

            Rectangle().fill(Color.hairline).frame(height: 1).padding(.vertical, 11)

            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(stepItems(room.status).enumerated()), id: \.offset) { _, item in
                    VStack(spacing: 5) {
                        Circle()
                            .fill(item.style.dotColor)
                            .frame(width: 9, height: 9)
                        Text(item.title)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(item.style.textColor)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.card))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.hairline, lineWidth: 1))
        .padding(.horizontal, 14)
        .padding(.top, 10)
    }

    private func detectorColor(_ status: RoomStatus) -> Color {
        switch status {
        case .waiting: return .amber
        case .live: return .liveRed
        case .confirming: return .blueAccent
        case .ended: return Color(red: 0.60, green: 0.63, blue: 0.67)
        }
    }

    private func detectorTitle(_ status: RoomStatus) -> String {
        switch status {
        case .waiting: return "等待开播"
        case .live: return "直播中 · 盯播中"
        case .confirming: return "检测到“直播已结束”"
        case .ended: return "本场已下播"
        }
    }

    private func detectorDescription(_ status: RoomStatus) -> String {
        let freq = Int(store.settings.checkInterval)
        let delay = Int(store.settings.confirmDelay)
        switch status {
        case .waiting: return "已打开直播间，每 \(freq) 秒检查一次；看到“直播中”自动开始盯"
        case .live: return "每 \(freq) 秒检查一次 · 下播确认 \(delay) 秒后提醒"
        case .confirming: return "确认中… 排除网络卡顿，\(delay) 秒后触发下播提醒"
        case .ended: return "已停止检测 · 可点“重新盯播”等待下一场"
        }
    }

    private enum StepStyle {
        case idle, done, amber, red, blue, gray

        var dotColor: Color {
            switch self {
            case .idle: return Color(red: 0.85, green: 0.87, blue: 0.90)
            case .done: return Color(red: 0.60, green: 0.63, blue: 0.67)
            case .amber: return .amber
            case .red: return .liveRed
            case .blue: return .blueAccent
            case .gray: return .ink
            }
        }

        var textColor: Color {
            switch self {
            case .idle: return .ink3
            case .done: return Color(red: 0.29, green: 0.31, blue: 0.345)
            case .amber: return .ink
            case .red: return .liveRed
            case .blue: return .blueAccent
            case .gray: return .ink
            }
        }
    }

    private func stepItems(_ status: RoomStatus) -> [(title: String, style: StepStyle)] {
        switch status {
        case .waiting:
            return [("等待开播", .amber), ("直播中", .idle), ("已下播", .idle)]
        case .live:
            return [("等待开播", .done), ("直播中", .red), ("已下播", .idle)]
        case .confirming:
            return [("等待开播", .done), ("直播中", .done), ("已下播", .blue)]
        case .ended:
            return [("等待开播", .done), ("直播中", .done), ("已下播", .gray)]
        }
    }

    // MARK: - 底部：检测日志 + 立即检测 + 演示控制
    private func footerBar(_ room: LiveRoom) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 7) {
                Circle()
                    .fill(detectorColor(room.status))
                    .frame(width: 6, height: 6)
                Text(latestLogText(room))
                    .font(.system(size: 10.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Color.ink2)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 4)
                Button {
                    probeToken += 1
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.clockwise.circle.fill")
                            .font(.system(size: 11))
                        Text("立即检测")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(Color.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.white))
                    .overlay(Capsule().stroke(Color.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            Rectangle().fill(Color.hairline).frame(height: 1)

            HStack(spacing: 7) {
                Text("模拟")
                    .font(.system(size: 10, weight: .heavy))
                    .tracking(1)
                    .foregroundStyle(Color.ink3)

                demoButton("主播开播", disabled: !(room.status == .waiting || room.status == .ended), style: .dark) {
                    store.simulateLive(room.id)
                }
                demoButton("主播下播", disabled: room.status != .live, style: .warn) {
                    store.simulateEnd(room.id)
                }
                demoButton("重置", disabled: room.status == .waiting, style: .plain) {
                    store.resetRoom(room.id)
                    probeToken += 1
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.55)))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.ink.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        )
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 12)
    }

    private static let logClockFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    /// 最近一条检测日志（真机上调参看的就是这一行）
    private func latestLogText(_ room: LiveRoom) -> String {
        guard let last = store.logs(for: room.id).last else {
            return "等待页面回传状态…"
        }
        return "\(Self.logClockFormatter.string(from: last.time))  \(last.text)"
    }

    private enum DemoButtonStyle { case dark, warn, plain }

    private func demoButton(_ title: String, disabled: Bool, style: DemoButtonStyle, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(style == .dark ? Color.white : (style == .warn ? Color(red: 0.83, green: 0.15, blue: 0.12) : Color(red: 0.20, green: 0.22, blue: 0.24)))
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(style == .dark ? Color.ink : (style == .warn ? Color.liveRed.opacity(0.08) : Color.white))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(style == .warn ? Color.liveRed.opacity(0.2) : (style == .dark ? Color.clear : Color.hairline), lineWidth: 1)
                )
                .opacity(disabled ? 0.35 : 1)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}

#Preview {
    RoomPreviewWrapper()
}

private struct RoomPreviewWrapper: View {
    @StateObject private var store = AppStore()

    var body: some View {
        NavigationStack {
            RoomView(roomID: store.rooms[0].id)
                .environmentObject(store)
        }
    }
}
