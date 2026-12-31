import SwiftUI

/// 下播全屏闹钟：循环铃声（静音键下也响）+ 持续震动，必须手动确认才停止
struct AlarmView: View {
    @EnvironmentObject private var store: AppStore
    let room: LiveRoom

    @State private var animate = false

    private var duration: TimeInterval {
        (room.liveEndedAt ?? Date()).timeIntervalSince(room.liveStartedAt ?? room.addedAt)
    }

    private let stopRed = Color(red: 0.78, green: 0.06, blue: 0.10)

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 1.0, green: 0.271, blue: 0.239),
                    Color(red: 0.827, green: 0.078, blue: 0.118),
                    Color(red: 0.486, green: 0.039, blue: 0.067)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                HStack(spacing: 7) {
                    Circle().fill(.white).frame(width: 7, height: 7)
                    Text("确认已下播 · 响铃提醒中")
                        .font(.system(size: 11.5, weight: .heavy))
                        .tracking(2.5)
                }
                .foregroundStyle(.white.opacity(0.85))
                .padding(.bottom, 26)

                bell
                    .padding(.bottom, 20)

                Text("主播下播了")
                    .font(.system(size: 30, weight: .black))
                    .foregroundStyle(.white)
                    .padding(.bottom, 8)

                Text(room.hostName)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white.opacity(0.95))
                    .padding(.bottom, 4)

                Text("\(room.platform.name) · 房间号 \(room.roomNumber)")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.72))
                    .padding(.bottom, 22)

                HStack(spacing: 8) {
                    metaBox(title: "直播时长", value: durationString(duration))
                    metaBox(title: "开播时间", value: room.liveStartedAt.map(clockString) ?? "—")
                }
                .padding(.bottom, 26)

                HStack(spacing: 14) {
                    Label("铃声循环中", systemImage: "speaker.wave.2.fill")
                    Label("持续震动", systemImage: "iphone.radiowaves.left.and.right")
                }
                .font(.system(size: 12.5, weight: .bold))
                .foregroundStyle(.white.opacity(0.95))
                .padding(.bottom, 30)

                Button {
                    store.stopAlarm()
                } label: {
                    Text("我已知晓 · 停止提醒")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(stopRed)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white))
                        .shadow(color: Color.black.opacity(0.35), radius: 18, y: 12)
                }
                .buttonStyle(.plain)
                .padding(.bottom, 14)

                Button {
                    store.snoozeAlarm()
                } label: {
                    Text("5 分钟后再提醒我")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(.white.opacity(0.12)))
                }
                .buttonStyle(.plain)

                Spacer()
            }
            .padding(.horizontal, 28)
        }
        .onAppear {
            AlarmPlayer.shared.start(
                ringEnabled: store.settings.ringEnabled,
                vibrateEnabled: store.settings.vibrateEnabled
            )
            withAnimation(.easeInOut(duration: 0.75).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
        .onDisappear {
            AlarmPlayer.shared.stop()
        }
    }

    // MARK: - 铃铛动画
    private var bell: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.14))
                .frame(width: 150, height: 150)
                .scaleEffect(animate ? 1.08 : 0.84)
                .opacity(animate ? 0.25 : 0.75)

            Circle()
                .fill(Color.white.opacity(0.14))
                .frame(width: 124, height: 124)
                .scaleEffect(animate ? 0.95 : 1.05)

            Circle()
                .fill(Color.white.opacity(0.16))
                .frame(width: 96, height: 96)
                .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1))

            Image(systemName: "bell.fill")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(.white)
                .rotationEffect(.degrees(animate ? 10 : -10))
        }
    }

    private func metaBox(title: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .tracking(1)
                .opacity(0.7)
            Text(value)
                .font(.system(size: 14, weight: .heavy))
                .monospacedDigit()
        }
        .foregroundStyle(.white)
        .frame(minWidth: 128)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.13))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.22), lineWidth: 1)
        )
    }
}

#Preview {
    AlarmPreviewWrapper()
}

private struct AlarmPreviewWrapper: View {
    @StateObject private var store = AppStore()

    var body: some View {
        AlarmView(room: store.rooms[0])
            .environmentObject(store)
    }
}
