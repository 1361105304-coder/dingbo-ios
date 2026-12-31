import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: AppStore

    @State private var path: [LiveRoom] = []
    @State private var showAdd = false
    @State private var loginContext: LoginContext?
    @State private var actionRoom: LiveRoom?
    @State private var pendingStartRoom: LiveRoom?
    @State private var pendingAfterLoginRoom: LiveRoom?

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                Color.appBG.ignoresSafeArea()

                VStack(spacing: 0) {
                    LargeHeader(eyebrow: "下播提醒", title: "盯播", showLiveDot: true) {
                        Button {
                            store.selectedTab = .accounts
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: store.pendingLoginCount == 0 ? "checkmark" : "exclamationmark")
                                    .font(.system(size: 10, weight: .heavy))
                                Text(store.pendingLoginCount == 0 ? "登录态正常" : "\(store.pendingLoginCount) 个平台待登录")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(store.pendingLoginCount == 0 ? Color.okGreen : Color.ink2)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(.white))
                            .overlay(Capsule().stroke(Color.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }

                    if store.rooms.isEmpty {
                        emptyState
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 11) {
                                ForEach(store.rooms) { room in
                                    RoomCardView(
                                        room: room,
                                        onTap: { path.append(room) },
                                        onMore: { actionRoom = room }
                                    )
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.bottom, 12)
                        }
                    }

                    PrimaryButton(title: "粘贴链接添加直播间", systemImage: "plus") {
                        showAdd = true
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 10)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: LiveRoom.self) { room in
                RoomView(roomID: room.id)
            }
        }
        .sheet(isPresented: $showAdd, onDismiss: handleSheetDismissed) {
            AddRoomSheet { room in
                pendingStartRoom = room
                showAdd = false
            }
            .environmentObject(store)
        }
        .confirmationDialog(
            actionRoom?.hostName ?? "",
            isPresented: Binding(
                get: { actionRoom != nil },
                set: { if !$0 { actionRoom = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let room = actionRoom {
                Button("打开直播间") {
                    let target = room
                    actionRoom = nil
                    path.append(target)
                }
                Button("重新盯播") {
                    store.resetRoom(room.id)
                    actionRoom = nil
                }
                Button("删除直播间", role: .destructive) {
                    store.deleteRoom(room.id)
                    actionRoom = nil
                }
            }
            Button("取消", role: .cancel) { actionRoom = nil }
        }
        .fullScreenCover(item: $loginContext, onDismiss: handleLoginDismissed) { ctx in
            LoginView(platform: ctx.platform, hint: ctx.hint) { success in
                pendingAfterLoginRoom = success ? ctx.afterRoom : nil
                loginContext = nil
            }
            .environmentObject(store)
        }
    }

    // MARK: - 空态
    private var emptyState: some View {
        VStack(spacing: 0) {
            Spacer()
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.liveRed.opacity(0.16), Color.liveRed.opacity(0)],
                            center: .center,
                            startRadius: 10,
                            endRadius: 78
                        )
                    )
                    .frame(width: 150, height: 150)
                Circle()
                    .stroke(Color.liveRed.opacity(0.16), lineWidth: 1)
                    .frame(width: 96, height: 96)
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.ink)
                    .frame(width: 64, height: 64)
                    .shadow(color: .black.opacity(0.35), radius: 14, y: 10)
                Image(systemName: "bell.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .padding(.bottom, 20)

            Text("还没有在盯的直播间")
                .font(.system(size: 19, weight: .heavy))
                .foregroundStyle(Color.ink)
                .padding(.bottom, 8)

            Text("复制直播间分享链接，粘贴进来就能自动盯着，主播下播时响铃震动叫醒你。")
                .font(.system(size: 13))
                .foregroundStyle(Color.ink2)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .frame(maxWidth: 250)
                .padding(.bottom, 18)

            HStack(spacing: 6) {
                chip("抖音")
                chip("快手")
                chip("小红书")
                chip("天猫")
                chip("视频号暂不支持", struck: true)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func chip(_ text: String, struck: Bool = false) -> some View {
        Text(text)
            .font(.system(size: 11.5, weight: .semibold))
            .strikethrough(struck)
            .foregroundStyle(struck ? Color.ink3 : Color(red: 0.29, green: 0.31, blue: 0.345))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(struck ? .clear : .white))
            .overlay(Capsule().stroke(Color.hairline, lineWidth: struck ? 0 : 1))
    }

    // MARK: - 添加完成后的分流（sheet 完全收起后再触发）
    private func handleSheetDismissed() {
        guard let room = pendingStartRoom else { return }
        pendingStartRoom = nil
        if store.needsLogin(room.platform) {
            loginContext = LoginContext(
                platform: room.platform,
                hint: "登录后自动进入直播间",
                afterRoom: room
            )
        } else {
            path.append(room)
        }
    }

    private func handleLoginDismissed() {
        guard let room = pendingAfterLoginRoom else { return }
        pendingAfterLoginRoom = nil
        path.append(room)
    }
}

// MARK: - 直播间卡片

struct RoomCardView: View {
    let room: LiveRoom
    let onTap: () -> Void
    let onMore: () -> Void

    private let metaStrong = Color(red: 0.23, green: 0.25, blue: 0.28)

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 11) {
                    PlatformAvatar(platform: room.platform)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(room.hostName)
                            .font(.system(size: 15.5, weight: .bold))
                            .foregroundStyle(Color.ink)
                            .lineLimit(1)
                        Text("\(room.platform.name) · \(room.title)")
                            .font(.system(size: 12))
                            .foregroundStyle(Color.ink2)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    StatusPill(status: room.status)
                }

                Rectangle().fill(Color.hairline).frame(height: 1)

                HStack(spacing: 7) {
                    metaText
                    Spacer(minLength: 4)
                    Button(action: onMore) {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 14, weight: .heavy))
                            .foregroundStyle(Color.ink3)
                            .frame(width: 28, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(14)
        }
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.card)
                .shadow(color: .black.opacity(0.03), radius: 2, y: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.hairline, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onTapGesture(perform: onTap)
    }

    private var metaText: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            Group {
                switch room.status {
                case .ended:
                    Text("已结束 · 本场 \(durationString((room.liveEndedAt ?? now).timeIntervalSince(room.liveStartedAt ?? room.addedAt)))")
                case .live:
                    (Text("开播于 \(clockString(room.liveStartedAt ?? room.addedAt)) · 已盯 ")
                        + Text(durationString(now.timeIntervalSince(room.liveStartedAt ?? room.addedAt))).fontWeight(.semibold).foregroundColor(metaStrong))
                default:
                    (Text("房间号 \(room.roomNumber) · 已盯 ")
                        + Text(durationString(now.timeIntervalSince(room.addedAt))).fontWeight(.semibold).foregroundColor(metaStrong))
                }
            }
            .font(.system(size: 11.5))
            .foregroundStyle(Color.ink2)
            .lineLimit(1)
        }
    }
}

#Preview {
    HomeView()
        .environmentObject(AppStore())
}
