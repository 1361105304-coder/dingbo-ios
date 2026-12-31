import SwiftUI

extension Color {
    static let appBG      = Color(red: 0.953, green: 0.957, blue: 0.969)   // #F3F4F7
    static let ink        = Color(red: 0.055, green: 0.059, blue: 0.071)   // #0E0F12
    static let ink2       = Color(red: 0.431, green: 0.451, blue: 0.486)   // #6E737C
    static let ink3       = Color(red: 0.635, green: 0.655, blue: 0.690)   // #A2A7B0
    static let liveRed    = Color(red: 1.0,   green: 0.231, blue: 0.188)   // #FF3B30
    static let amber      = Color(red: 1.0,   green: 0.624, blue: 0.039)   // #FF9F0A
    static let okGreen    = Color(red: 0.188, green: 0.780, blue: 0.349)   // #30C759
    static let blueAccent = Color(red: 0.180, green: 0.420, blue: 1.0)     // #2E6BFF
    static let card       = Color.white
    static let hairline   = Color.black.opacity(0.06)
}

// MARK: - 通用小组件

/// 平台图标（圆角方块 + 单字）
struct PlatformAvatar: View {
    let platform: LivePlatform
    var size: CGFloat = 42

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            .fill(platform.softBackground)
            .frame(width: size, height: size)
            .overlay(
                Text(platform.short)
                    .font(.system(size: size * 0.38, weight: .heavy))
                    .foregroundStyle(platform.tint)
            )
    }
}

/// 状态胶囊
struct StatusPill: View {
    let status: RoomStatus
    @State private var pulsing = false

    private var color: Color {
        switch status {
        case .waiting: return Color(red: 0.78, green: 0.48, blue: 0.0)
        case .live: return .liveRed
        case .confirming: return .blueAccent
        case .ended: return Color(red: 0.478, green: 0.502, blue: 0.541)
        }
    }

    private var background: Color {
        switch status {
        case .waiting: return Color.amber.opacity(0.14)
        case .live: return Color.liveRed.opacity(0.10)
        case .confirming: return Color.blueAccent.opacity(0.10)
        case .ended: return Color(red: 0.47, green: 0.50, blue: 0.55).opacity(0.12)
        }
    }

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
                .opacity(pulsing ? 0.35 : 1)
                .scaleEffect(pulsing ? 0.8 : 1)
            Text(status.label)
                .font(.system(size: 11, weight: .bold))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(background))
        .onAppear { startPulseIfNeeded() }
        .onChange(of: status) { _, _ in
            pulsing = false
            startPulseIfNeeded()
        }
    }

    private func startPulseIfNeeded() {
        guard status == .live || status == .confirming else { return }
        withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
            pulsing = true
        }
    }
}

/// 黑色主按钮
struct PrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var disabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 15, weight: .bold))
                }
                Text(title)
                    .font(.system(size: 15.5, weight: .bold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .fill(disabled ? Color(red: 0.79, green: 0.80, blue: 0.83) : .ink)
            )
            .shadow(color: disabled ? .clear : .black.opacity(0.22), radius: 14, y: 10)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}

/// 大标题头部（首页 / 账号 / 设置共用）
struct LargeHeader<Trailing: View>: View {
    let eyebrow: String
    let title: String
    var showLiveDot: Bool = false
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if showLiveDot {
                        Circle().fill(Color.liveRed).frame(width: 6, height: 6)
                    }
                    Text(eyebrow)
                        .font(.system(size: 12, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(Color.ink3)
                }
                Text(title)
                    .font(.system(size: 31, weight: .heavy))
                    .foregroundStyle(Color.ink)
            }
            Spacer()
            trailing()
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 12)
    }
}

extension LargeHeader where Trailing == EmptyView {
    init(eyebrow: String, title: String, showLiveDot: Bool = false) {
        self.init(eyebrow: eyebrow, title: title, showLiveDot: showLiveDot) { EmptyView() }
    }
}

/// 秒表格式 00:00:00
func durationString(_ seconds: TimeInterval) -> String {
    let total = max(0, Int(seconds))
    let h = total / 3600
    let m = (total % 3600) / 60
    let s = total % 60
    return String(format: "%02d:%02d:%02d", h, m, s)
}

func clockString(_ date: Date) -> String {
    let f = DateFormatter()
    f.dateFormat = "HH:mm"
    return f.string(from: date)
}
