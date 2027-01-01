import SwiftUI
import UIKit

struct AlarmFace: View {
    let moment: AlarmMoment
    let end: () -> Void
    @State private var progress: CGFloat = 0
    private var mint: Color { Color(red: 0.65, green: 0.97, blue: 0.85) }
    private var navy: Color { Color(red: 0.09, green: 0.13, blue: 0.25) }
    private var clock: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        return fmt.string(from: moment.date)
    }
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let r = min(51, w * 0.137, h * 0.076)
            let width = min(382, w - 50)
            let threshold = min(146, w * 0.36)
            ZStack {
                LinearGradient(colors: [Color(red: 0.13, green: 0.11, blue: 0.29),Color(red: 0.19, green: 0.15, blue: 0.39),Color(red: 0.075, green: 0.075, blue: 0.18)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                RadialGradient(colors: [Color.indigo.opacity(0.48), .clear], center: UnitPoint(x: 0.5, y: 0.31), startRadius: 8, endRadius: w * 0.72).ignoresSafeArea()
                Text(moment.preview ? "盯播   ·   提醒测试" : "盯播   ·   下播提醒")
                    .font(.subheadline.weight(.semibold)).opacity(0.87).position(x: w / 2, y: h * 0.075)
                ZStack {
                    ForEach(1...3, id: \.self) { i in
                        let diameter = 2 * r * (1 + 0.39 * CGFloat(i))
                        Circle().fill(mint.opacity(0.052))
                            .overlay(Circle().stroke(mint.opacity(i == 1 ? 0.33 : 0.14)))
                            .frame(width: diameter, height: diameter)
                    }
                    Circle().fill(mint).frame(width: 2 * r, height: 2 * r)
                    Image(systemName: "bell.and.waves.left.and.right")
                        .font(.system(size: r * 0.82, weight: .medium)).foregroundStyle(navy)
                }.position(x: w / 2, y: h * 0.31)
                Text(moment.preview ? "模拟下播" : "直播已结束").font(.system(size: 36, weight: .bold))
                    .position(x: w / 2, y: h * 0.53)
                Text(clock + (moment.preview ? "   ·   全屏提醒测试" : "   ·   请在系统中结束屏幕直播"))
                    .font(.subheadline).opacity(0.83).lineLimit(1).minimumScaleFactor(0.7)
                    .position(x: w / 2, y: h * 0.61)
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.17))
                        .overlay(Capsule().stroke(.white.opacity(0.42)))
                    Text("向右滑动关闭").font(.headline).frame(width: width)
                        .offset(x: 21).opacity(max(0, 1 - Double(progress) * 1.7))
                    Circle().fill(mint).frame(width: 62, height: 62)
                        .overlay(Image(systemName: "arrow.right").font(.title2.bold()).foregroundStyle(navy))
                        .offset(x: 6 + progress * (width - 74))
                }
                .frame(width: width, height: 74)
                .position(x: w / 2, y: h * 0.82)
                Text("屏幕任意位置均可右滑").font(.footnote).opacity(0.74)
                    .position(x: w / 2, y: h * 0.92)
            }
            .foregroundStyle(.white)
            .frame(width: w, height: h)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 8).onChanged { action in
                let v = action.translation
                progress = v.width > abs(v.height) ? min(1, max(0, v.width / threshold)) : 0
            }.onEnded { action in
                let v = action.translation
                if v.width >= threshold && v.width > abs(v.height) {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    end()
                } else {
                    withAnimation(.easeOut(duration: 0.20)) { progress = 0 }
                }
            })
            .accessibilityElement(children: .combine)
            .accessibilityAction(named: Text("关闭提醒")) { end() }
        }.preferredColorScheme(.dark)
    }
}
