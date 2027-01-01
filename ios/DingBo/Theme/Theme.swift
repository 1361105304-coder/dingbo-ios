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

/// 白色圆角卡片容器
struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.hairline, lineWidth: 1)
            )
    }
}

/// 状态胶囊
struct Pill: View {
    let text: String
    var color: Color = .ink2
    var pulsing: Bool = false
    @State private var blink = false

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
                .opacity(blink ? 0.3 : 1)
                .scaleEffect(blink ? 0.75 : 1)
            Text(text)
                .font(.system(size: 12, weight: .bold))
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(color.opacity(0.12)))
        .onAppear { syncPulse() }
        .onChange(of: pulsing) { _, _ in syncPulse() }
    }

    private func syncPulse() {
        if pulsing {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                blink = true
            }
        } else {
            withAnimation(.linear(duration: 0.15)) { blink = false }
        }
    }
}

/// 黑色主按钮
struct PrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var disabled: Bool = false
    var tint: Color = .ink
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
                    .fill(disabled ? Color(red: 0.79, green: 0.80, blue: 0.83) : tint)
            )
            .shadow(color: disabled ? .clear : .black.opacity(0.18), radius: 14, y: 8)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}

/// 轻量次按钮
struct SecondaryButton: View {
    let title: String
    var systemImage: String? = nil
    var tint: Color = .ink
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 13, weight: .bold))
                }
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.85))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.ink.opacity(0.10), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// 大标题头部
struct LargeHeader<Trailing: View>: View {
    let eyebrow: String
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(eyebrow)
                    .font(.system(size: 12, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(Color.ink3)
                Text(title)
                    .font(.system(size: 31, weight: .heavy))
                    .foregroundStyle(Color.ink)
            }
            Spacer()
            trailing()
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 12)
    }
}

extension LargeHeader where Trailing == EmptyView {
    init(eyebrow: String, title: String) {
        self.init(eyebrow: eyebrow, title: title) { EmptyView() }
    }
}

func clockString(_ date: Date) -> String {
    let f = DateFormatter()
    f.dateFormat = "HH:mm:ss"
    return f.string(from: date)
}

func relativeSeconds(_ date: Date) -> String {
    let s = max(0, Int(Date().timeIntervalSince(date)))
    if s < 60 { return "\(s) 秒前" }
    let m = s / 60
    if m < 60 { return "\(m) 分钟前" }
    return "\(m / 60) 小时前"
}
