import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showSystemPicker = false
    @State private var now = Date()

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                LargeHeader(eyebrow: "屏幕识别 · 本机文字识别", title: "盯播")
                statusCard
                actionCard
                stepsCard
                logsCard
            }
            .padding(.bottom, 28)
        }
        .background(Color.appBG)
        .onReceive(timer) { _ in
            now = Date()
        }
    }

    // MARK: - 状态卡

    private var statusColor: Color {
        guard store.monitoring else { return .ink2 }
        switch store.statusLabel {
        case "直播中": return .liveRed
        case "复核中": return .blueAccent
        case "已下播": return .ink2
        default: return .amber
        }
    }

    private var isPulsing: Bool {
        store.monitoring && (store.statusLabel == "直播中" || store.statusLabel == "复核中")
    }

    private var statusCard: some View {
        Card {
            HStack {
                Pill(text: store.monitoring ? store.statusLabel : "未开始", color: statusColor, pulsing: isPulsing)
                Spacer()
                Text("已检测 \(store.scanCount) 次")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.ink3)
            }

            Text(store.statusLabel)
                .font(.system(size: 28, weight: .heavy))
                .foregroundStyle(Color.ink)
                .padding(.top, 14)

            Text(store.lastSnippet.isEmpty ? "尚未读到画面文字" : store.lastSnippet)
                .font(.system(size: 13))
                .foregroundStyle(Color.ink2)
                .lineLimit(2)
                .padding(.top, 4)

            Divider().padding(.vertical, 12)

            infoRow("上次检测", value: store.lastScanAt.map { relativeSeconds($0) } ?? "—")
            infoRow("后台保活", value: AlarmPlayer.shared.isKeepingAlive ? "运行中" : "未运行")
            infoRow("检测方式", value: "屏幕帧 → 本机 OCR → 规则匹配")
        }
        .padding(.horizontal, 16)
    }

    private func infoRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 13))
                .foregroundStyle(Color.ink2)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
        }
        .padding(.vertical, 3)
    }

    // MARK: - 操作卡

    private var actionCard: some View {
        Card {
            if store.monitoring {
                PrimaryButton(title: "停止盯播", systemImage: "stop.fill", tint: .ink) {
                    store.stopMonitoring()
                }
                Text("也可以从控制中心/通知栏停止屏幕录制，停止后本页会显示「已停止」。")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.ink3)
                    .padding(.top, 10)
            } else {
                PrimaryButton(title: "开始屏幕识别", systemImage: "record.circle", tint: .ink) {
                    store.prepareForStart()
                    BroadcastStarter.start()
                }
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showSystemPicker.toggle()
                    }
                } label: {
                    Text(showSystemPicker ? "收起系统启动按钮" : "打不开？用系统按钮启动")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.ink2)
                }
                .buttonStyle(.plain)
                .padding(.top, 10)

                if showSystemPicker {
                    VStack(spacing: 8) {
                        BroadcastPickerView()
                        Text("点上面的圆点 → 在弹窗里选「盯播屏幕识别」→ 点「开始直播」")
                            .font(.system(size: 12))
                            .foregroundStyle(Color.ink2)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)
                }

                Text("首次启动会弹出系统确认，点「开始直播」后切回直播 App 即可。")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.ink3)
                    .padding(.top, 10)
            }
        }
        .padding(.horizontal, 16)
    }

    // MARK: - 使用步骤

    private var stepsCard: some View {
        Card {
            Text("怎么用")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.ink)
                .padding(.bottom, 10)

            step(number: "1", title: "打开直播间", detail: "用手机里已登录的 App 进入直播间并开始播放")
            step(number: "2", title: "开启屏幕盯播", detail: "回到本 App 点「开始屏幕识别」，在系统弹窗确认")
            step(number: "3", title: "切回直播间", detail: "保持亮屏、停留在同一间，下播时会响铃并振动")

            Text("首次使用建议先去「自检」用一张截图测试识别，再点开播/下播提醒试听。")
                .font(.system(size: 12))
                .foregroundStyle(Color.ink3)
                .padding(.top, 10)
        }
        .padding(.horizontal, 16)
    }

    private func step(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Color.ink))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.ink)
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.ink2)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
    }

    // MARK: - 最近信号

    private var logsCard: some View {
        Card {
            HStack {
                Text("最近信号")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.ink)
                Spacer()
                if !store.logs.isEmpty {
                    Button("清空") {
                        store.clearLogs()
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.ink2)
                    .buttonStyle(.plain)
                }
            }
            .padding(.bottom, 6)

            if store.logs.isEmpty {
                Text("还没有记录。开始屏幕识别后，这里会显示直播中 / 复核中 / 已下播等信号。")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.ink3)
                    .padding(.vertical, 6)
            } else {
                ForEach(store.logs.prefix(12)) { log in
                    HStack(alignment: .top, spacing: 9) {
                        Image(systemName: log.kind.symbol)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(color(for: log.kind))
                            .frame(width: 16, height: 18)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(log.title)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color.ink)
                            if let detail = log.detail, !detail.isEmpty {
                                Text(detail)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Color.ink2)
                                    .lineLimit(2)
                            }
                        }
                        Spacer(minLength: 4)
                        Text(clockString(log.date))
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(Color.ink3)
                    }
                    .padding(.vertical, 6)
                    Divider()
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private func color(for kind: LogEntry.Kind) -> Color {
        switch kind {
        case .info: return .ink3
        case .live: return .liveRed
        case .candidate: return .amber
        case .ended: return .liveRed
        case .warning: return .ink2
        }
    }
}

#Preview {
    HomeView()
        .environmentObject(AppStore())
}
