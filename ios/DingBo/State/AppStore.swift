import Foundation
import SwiftUI
import UIKit
import Combine

@MainActor
final class AppStore: ObservableObject {

    // MARK: - 界面状态

    @Published var selectedTab: AppTab = .home
    @Published var settings: DetectionSettings {
        didSet {
            guard settings != oldValue else { return }
            saveSettings()
            pushConfig()
            applyKeepScreenOn()
        }
    }

    /// 是否正在屏幕识别（收到扩展的 start/scan 事件后为 true）
    @Published private(set) var monitoring = false
    @Published private(set) var statusLabel = "未开始"
    @Published private(set) var scanCount = 0
    @Published private(set) var lastSnippet = ""
    @Published private(set) var lastScanAt: Date?
    @Published private(set) var logs: [LogEntry] = []

    /// 全屏下播闹钟
    @Published var alarmVisible = false
    /// 顶部轻提示
    @Published var banner: String?

    private var observation: DarwinObservation?
    private var bannerTask: Task<Void, Never>?

    // MARK: - 生命周期

    init() {
        if let data = UserDefaults.standard.data(forKey: AppConfig.settingsKey),
           let saved = try? JSONDecoder().decode(DetectionSettings.self, from: data) {
            settings = saved
        } else {
            settings = DetectionSettings()
        }
        startBus()
        NotificationService.shared.requestAuthorization()
    }

    // MARK: - 与广播扩展通信

    private func startBus() {
        observation = DarwinBus.observe(prefix: DarwinBus.eventPrefix) { [weak self] payload in
            guard let evt = DarwinBus.decode(BusEvent.self, payload) else { return }
            Task { @MainActor [weak self] in
                self?.handle(evt)
            }
        }
    }

    /// 把当前的确认次数 / 确认时间下发给扩展
    func pushConfig() {
        Bus.control(t: "cfg", n: settings.confirmCount, f: settings.confirmSeconds)
    }

    /// 向扩展发停止指令（扩展收到后会结束屏幕广播）
    func stopMonitoring() {
        Bus.control(t: "stop")
        addLog(.info, "已发送停止指令", "屏幕识别会在 1 秒内结束")
    }

    // MARK: - 事件处理

    private func handle(_ evt: BusEvent) {
        switch evt.t {
        case "start", "resumed":
            monitoring = true
            if let s = evt.s { statusLabel = s }
            AlarmPlayer.shared.startKeepAlive()
            applyKeepScreenOn()
            pushConfig()
            addLog(.info, "屏幕识别已启动", "切回直播 App，保持画面可见")

        case "scan":
            if !monitoring { monitoring = true }
            if let n = evt.n { scanCount = n }
            lastScanAt = Date()
            if let s = evt.s { statusLabel = s }
            if let x = evt.x { lastSnippet = x }

        case "live":
            if let s = evt.s { statusLabel = s }
            if let x = evt.x, !x.isEmpty { lastSnippet = x }
            addLog(.live, "检测到直播中", evt.x)
            if settings.notifyLive && !alarmVisible {
                showBanner("检测到主播开播，开始盯下播信号")
                NotificationService.shared.post(
                    id: "dingbo.live",
                    title: "主播开播了",
                    body: "盯播已检测到直播画面，开始监测下播提示",
                    sound: true,
                    timeSensitive: true
                )
            }

        case "cand":
            if let s = evt.s { statusLabel = s }
            if let x = evt.x, !x.isEmpty { lastSnippet = x }
            let count = evt.n ?? 0
            addLog(.candidate, "发现下播信号 · 复核中（\(count)/\(settings.confirmCount)）", evt.x)

        case "end":
            if let s = evt.s { statusLabel = s }
            if let x = evt.x, !x.isEmpty { lastSnippet = x }
            addLog(.ended, "确认下播", evt.x)
            triggerAlarm()

        case "paused":
            statusLabel = evt.s ?? "已暂停"

        case "stopped":
            monitoring = false
            statusLabel = evt.s ?? "已停止"
            AlarmPlayer.shared.stopKeepAlive()
            UIApplication.shared.isIdleTimerDisabled = false
            addLog(.warning, "屏幕识别已停止", "从控制中心或 App 内重新开始")

        default:
            break
        }
    }

    // MARK: - 提醒

    func triggerAlarm() {
        guard !alarmVisible else { return }
        alarmVisible = true
        AlarmPlayer.shared.startAlarm(ring: settings.ringEnabled, vibrate: settings.vibrateEnabled)
        NotificationService.shared.post(
            id: "dingbo.end",
            title: "主播下播了",
            body: lastSnippet.isEmpty ? "检测到下播提示，点按停止提醒" : lastSnippet,
            sound: true,
            timeSensitive: true
        )
        if !settings.fullScreenAlarm {
            showBanner("主播下播了，点按停止提醒")
        }
    }

    func stopAlarm() {
        alarmVisible = false
        AlarmPlayer.shared.stopAlarm()
        NotificationService.shared.cancel(id: "dingbo.end")
        if monitoring {
            AlarmPlayer.shared.startKeepAlive()
            applyKeepScreenOn()
        }
    }

    /// 模拟一次下播提醒（不需要真的在直播）
    func simulateEndAlarm() {
        let hadLive = monitoring
        if !hadLive {
            addLog(.candidate, "模拟下播提醒", nil)
        }
        triggerAlarm()
    }

    func testRingtone() {
        AlarmPlayer.shared.testAlarm(ring: settings.ringEnabled, vibrate: settings.vibrateEnabled)
    }

    // MARK: - 启动前准备

    /// 用户点「开始屏幕识别」时调用：清空上一轮记录
    func prepareForStart() {
        guard !monitoring else { return }
        scanCount = 0
        lastSnippet = ""
        lastScanAt = nil
        statusLabel = "等待共享"
        addLog(.info, "准备开始屏幕识别", "在系统弹窗里选择「盯播屏幕识别」")
    }

    // MARK: - 工具

    private func applyKeepScreenOn() {
        UIApplication.shared.isIdleTimerDisabled = monitoring && settings.keepScreenOn
    }

    func showBanner(_ text: String) {
        banner = text
        bannerTask?.cancel()
        bannerTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            guard !Task.isCancelled else { return }
            if self?.banner == text {
                self?.banner = nil
            }
        }
    }

    private func addLog(_ kind: LogEntry.Kind, _ title: String, _ detail: String?) {
        let entry = LogEntry(date: Date(), kind: kind, title: title, detail: detail)
        logs.insert(entry, at: 0)
        if logs.count > 40 {
            logs.removeLast(logs.count - 40)
        }
    }

    func clearLogs() {
        logs.removeAll()
    }

    // MARK: - 持久化

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: AppConfig.settingsKey)
        }
    }

    func resetSettings() {
        settings = DetectionSettings()
        showBanner("已恢复默认设置")
    }
}
