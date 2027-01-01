import SwiftUI

struct AlarmView: View {
    @EnvironmentObject private var store: AppStore
    @State private var pulse = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.92, green: 0.16, blue: 0.13),
                    Color(red: 0.55, green: 0.04, blue: 0.03)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 16) {
                Spacer()

                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.16))
                        .frame(width: 196, height: 196)
                        .scaleEffect(pulse ? 1.08 : 0.92)
                    Image(systemName: "bell.fill")
                        .font(.system(size: 74, weight: .bold))
                        .foregroundStyle(.white)
                        .rotationEffect(.degrees(pulse ? 8 : -8))
                }
                .onAppear {
                    withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) {
                        pulse = true
                    }
                }

                Text("主播下播了")
                    .font(.system(size: 31, weight: .heavy))
                    .foregroundStyle(.white)

                Text("盯播已确认下播提示")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.86))

                if !store.lastSnippet.isEmpty {
                    Text(store.lastSnippet)
                        .font(.system(size: 13))
                        .foregroundStyle(Color.white.opacity(0.72))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 34)
                }

                HStack(spacing: 8) {
                    chip("循环响铃中", systemImage: "speaker.wave.2.fill", active: store.settings.ringEnabled)
                    chip("持续振动中", systemImage: "iphone.radiowaves.left.and.right", active: store.settings.vibrateEnabled)
                }
                .padding(.top, 4)

                Spacer()

                Button {
                    store.stopAlarm()
                } label: {
                    Text("我已知晓 · 停止提醒")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Color(red: 0.80, green: 0.10, blue: 0.08))
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Color.white)
                        )
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 24)
                .padding(.bottom, 42)
            }
        }
    }

    private func chip(_ text: String, systemImage: String, active: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .bold))
            Text(text)
                .font(.system(size: 11.5, weight: .bold))
        }
        .foregroundStyle(Color.white.opacity(active ? 0.95 : 0.4))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule().fill(Color.white.opacity(active ? 0.18 : 0.08))
        )
    }
}

#Preview {
    AlarmView()
        .environmentObject(AppStore())
}
