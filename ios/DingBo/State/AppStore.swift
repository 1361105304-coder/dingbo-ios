import SwiftUI
import Combine

@MainActor
final class AppStore: ObservableObject {

    // MARK: - 状态
    @Published var rooms: [LiveRoom] = []
    @Published var loggedIn: [LivePlatform: Bool] = [
        .douyin: true,
        .kuaishou: true,
        .xiaohongshu: false,
        .tmall: false,
        .wechatChannel: false
    ]
    @Published var settings = AppSettings()
    @Published var selectedTab: AppTab = .home

    // 下播闹钟
    @Published var alarmRoom: LiveRoom?
    @Published var alarmVisible = false

    // 页面检测：日志（真机调参用）与“需要登录”提示
    @Published var detectorLogs: [UUID: [DetectorLogEntry]] = [:]
    @Published var loginWall: Set<UUID> = []

    private var confirmTasks: [UUID: Task<Void, Never>] = [:]
    /// 手动“模拟”过的房间：暂停被真实页面信号覆盖，直到点刷新手动恢复检测
    private var manualOverride: Set<UUID> = []
    /// 已下播后重新自动开盯的冷却时间，避免页面抖动反复切换
    private let restartCooldown: TimeInterval = 15
    private var bag = Set<AnyCancellable>()
    private static let storeKey = "dingbo.state.v1"

    init() {
        load()
        bindPersistence()
    }

    // MARK: - 登录态
    func isLoggedIn(_ p: LivePlatform) -> Bool { loggedIn[p] ?? false }

    func setLoggedIn(_ p: LivePlatform, _ value: Bool) {
        loggedIn[p] = value
    }

    func needsLogin(_ p: LivePlatform) -> Bool {
        p.requiresLogin && !isLoggedIn(p)
    }

    /// 待登录的平台数（不含视频号）
    var pendingLoginCount: Int {
        LivePlatform.allCases.filter { $0.requiresLogin && $0.isSupported && !isLoggedIn($0) }.count
    }

    // MARK: - 直播间增删改
    func room(_ id: UUID) -> LiveRoom? {
        rooms.first { $0.id == id }
    }

    private func replace(_ room: LiveRoom) {
        guard let i = rooms.firstIndex(where: { $0.id == room.id }) else { return }
        rooms[i] = room
    }

    @discardableResult
    func addRoom(platform: LivePlatform, urlString: String, roomNumber: String) -> LiveRoom {
        let room = LiveRoom(
            platform: platform,
            urlString: urlString,
            hostName: platform.placeholderHost,
            title: platform.placeholderTitle,
            roomNumber: roomNumber
        )
        rooms.insert(room, at: 0)
        return room
    }

    func deleteRoom(_ id: UUID) {
        confirmTasks[id]?.cancel()
        confirmTasks[id] = nil
        detectorLogs[id] = nil
        loginWall.remove(id)
        manualOverride.remove(id)
        rooms.removeAll { $0.id == id }
    }

    func resetRoom(_ id: UUID) {
        confirmTasks[id]?.cancel()
        confirmTasks[id] = nil
        detectorLogs[id] = []
        loginWall.remove(id)
        manualOverride.remove(id)
        guard var r = room(id) else { return }
        r.status = .waiting
        r.liveStartedAt = nil
        r.liveEndedAt = nil
        r.addedAt = Date()
        replace(r)
    }

    func clearEnded() {
        rooms.removeAll { $0.status == .ended }
    }

    // MARK: - 状态机（由页面检测信号驱动）

    /// 页面检测回传的真实状态。规则：
    /// - 只有先看到「直播中」才会进入盯播；开播前页面的“已结束/未开播”不会触发任何提醒
    /// - 直播中出现「已结束 / 未开播」→ 进入确认中；确认期内又变回「直播中」→ 取消，重新盯播
    /// - 确认期满 → 标记已下播并触发闹钟
    /// - 已下播后再次看到「直播中」（过了冷却时间）→ 自动开始盯下一场
    func applySignal(_ signal: LiveSignal, to id: UUID) {
        guard var r = room(id) else { return }

        appendLog(signal, to: id)

        if signal.login { loginWall.insert(id) } else { loginWall.remove(id) }

        // 闹钟正在响：页面抖动不再改状态，等用户确认
        if alarmVisible, alarmRoom?.id == id { return }

        // 手动模拟期间：只记日志，不让真实页面信号覆盖模拟的状态
        if manualOverride.contains(id) { return }

        switch r.status {
        case .waiting:
            if signal.state == .live {
                r.status = .live
                r.liveStartedAt = Date()
                r.liveEndedAt = nil
                replace(r)
                appendNote("识别到开播 · 开始盯播", state: .live, to: id)
            }

        case .live:
            if signal.isEndVote {
                beginEnding(id)
            }

        case .confirming:
            if signal.state == .live {
                confirmTasks[id]?.cancel()
                confirmTasks[id] = nil
                if var cur = room(id) {
                    cur.status = .live
                    cur.liveEndedAt = nil
                    replace(cur)
                }
                appendNote("画面恢复直播 · 已取消下播提醒", state: .live, to: id)
            }

        case .ended:
            if signal.state == .live, Date().timeIntervalSince(r.liveEndedAt ?? .distantPast) > restartCooldown {
                r.status = .live
                r.liveStartedAt = Date()
                r.liveEndedAt = nil
                replace(r)
                appendNote("识别到新一场开播 · 自动续盯", state: .live, to: id)
            }
        }
    }

    /// 页面标题变化：尽量把占位主播名换成真实主播名
    func applyPageTitle(_ title: String, to id: UUID) {
        guard let name = LiveMetaParser.hostName(fromTitle: title), var r = room(id) else { return }
        guard r.hostName != name else { return }
        r.hostName = name
        replace(r)
    }

    /// 页面加载失败 / 脚本未就绪等提示
    func notePageIssue(_ text: String, to id: UUID) {
        appendNote(text, state: .unknown, to: id, error: true)
    }

    private func beginEnding(_ id: UUID) {
        guard var r = room(id), r.status == .live else { return }
        r.status = .confirming
        replace(r)

        let delay = settings.confirmDelay
        confirmTasks[id]?.cancel()
        confirmTasks[id] = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            guard var current = self.room(id), current.status == .confirming else { return }
            current.liveEndedAt = Date()
            self.replace(current)
            self.fireAlarm(current)
        }
    }

    // MARK: - 演示控制（没有真实页面时手动模拟状态迁移）

    func simulateLive(_ id: UUID) {
        guard var r = room(id), r.status == .waiting || r.status == .ended else { return }
        manualOverride.insert(id)
        r.status = .live
        r.liveStartedAt = Date()
        r.liveEndedAt = nil
        replace(r)
        appendNote("手动模拟：主播开播", state: .live, to: id)
    }

    func simulateEnd(_ id: UUID) {
        manualOverride.insert(id)
        beginEnding(id)
    }

    /// 点刷新后恢复由真实页面信号驱动（退出模拟）
    func resumeDetection(_ id: UUID) {
        if manualOverride.remove(id) != nil {
            appendNote("已恢复页面检测", state: .unknown, to: id)
        }
    }

    // MARK: - 下播闹钟
    func fireAlarm(_ room: LiveRoom) {
        alarmRoom = room
        if settings.fullScreenAlarm {
            alarmVisible = true
        } else {
            // 未开全屏闹钟：只更新为已下播状态（正式版此处可发本地通知）
            var r = room
            r.status = .ended
            r.liveEndedAt = r.liveEndedAt ?? Date()
            replace(r)
            alarmRoom = nil
        }
    }

    func stopAlarm() {
        alarmVisible = false
        if var r = alarmRoom {
            r.status = .ended
            r.liveEndedAt = r.liveEndedAt ?? Date()
            replace(r)
        }
        alarmRoom = nil
    }

    /// 5 分钟后再提醒（原型简化：先停止本轮；正式版可用 UNNotificationRequest 定时）
    func snoozeAlarm() {
        stopAlarm()
    }

    // MARK: - 检测日志
    private func appendLog(_ signal: LiveSignal, to id: UUID) {
        var parts: [String] = [signal.state.label]
        if signal.playing { parts.append("主视频播放中") }
        if signal.login { parts.append("要求登录") }
        if !signal.rule.isEmpty { parts.append(signal.rule) }
        let text = parts.joined(separator: " · ")
        var list = detectorLogs[id] ?? []
        if let last = list.last, last.text == text {
            // 状态没变化的心跳只刷新时间，不刷屏
            list[list.count - 1] = DetectorLogEntry(time: signal.timestamp, state: signal.state, text: text)
        } else {
            list.append(DetectorLogEntry(time: signal.timestamp, state: signal.state, text: text))
            if list.count > 12 { list.removeFirst(list.count - 12) }
        }
        detectorLogs[id] = list
    }

    private func appendNote(_ text: String, state: LiveSignalState, to id: UUID, error: Bool = false) {
        var list = detectorLogs[id] ?? []
        list.append(DetectorLogEntry(time: Date(), state: state, text: (error ? "⚠️ " : "") + text))
        if list.count > 12 { list.removeFirst(list.count - 12) }
        detectorLogs[id] = list
    }

    func logs(for id: UUID) -> [DetectorLogEntry] {
        detectorLogs[id] ?? []
    }

    // MARK: - 本地持久化（UserDefaults 存一份 JSON）

    private struct PersistedState: Codable {
        var rooms: [LiveRoom]
        var settings: AppSettings
        var loggedIn: [LivePlatform: Bool]
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: Self.storeKey),
              let saved = try? JSONDecoder().decode(PersistedState.self, from: data) else {
            // 首次启动：放两个示例直播间
            seedDemoRooms()
            return
        }
        rooms = saved.rooms.map(Self.normalizedOnLaunch)
        settings = saved.settings
        for (platform, value) in saved.loggedIn { loggedIn[platform] = value }
    }

    /// 重开 App 时：上次停在“直播中 / 确认中”的房间回到“等待开播”，避免拿旧计时当成正在直播
    private static func normalizedOnLaunch(_ room: LiveRoom) -> LiveRoom {
        var r = room
        if r.status == .live || r.status == .confirming {
            r.status = .waiting
            r.liveStartedAt = nil
            r.liveEndedAt = nil
        }
        return r
    }

    private func bindPersistence() {
        $rooms.dropFirst().sink { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.save() }
        }
        .store(in: &bag)
        $settings.dropFirst().sink { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.save() }
        }
        .store(in: &bag)
        $loggedIn.dropFirst().sink { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.save() }
        }
        .store(in: &bag)
    }

    func save() {
        let state = PersistedState(rooms: rooms, settings: settings, loggedIn: loggedIn)
        guard let data = try? JSONEncoder().encode(state) else { return }
        UserDefaults.standard.set(data, forKey: Self.storeKey)
    }

    /// 清空本地数据并回到示例状态（设置页的“恢复示例数据”）
    func resetAllData() {
        UserDefaults.standard.removeObject(forKey: Self.storeKey)
        confirmTasks.values.forEach { $0.cancel() }
        confirmTasks.removeAll()
        detectorLogs = [:]
        loginWall = []
        manualOverride = []
        alarmVisible = false
        alarmRoom = nil
        loggedIn = [.douyin: true, .kuaishou: true, .xiaohongshu: false, .tmall: false, .wechatChannel: false]
        settings = AppSettings()
        seedDemoRooms()
        save()
    }

    // MARK: - 演示数据
    private func seedDemoRooms() {
        let now = Date()
        let live = LiveRoom(
            platform: .douyin,
            urlString: "https://live.douyin.com/76123456789",
            hostName: LivePlatform.douyin.placeholderHost,
            title: LivePlatform.douyin.placeholderTitle,
            roomNumber: "7612 3456 789",
            status: .live,
            addedAt: now.addingTimeInterval(-38 * 60),
            liveStartedAt: now.addingTimeInterval(-38 * 60 + 12)
        )
        let waiting = LiveRoom(
            platform: .kuaishou,
            urlString: "https://live.kuaishou.com/u/kz23088871",
            hostName: LivePlatform.kuaishou.placeholderHost,
            title: LivePlatform.kuaishou.placeholderTitle,
            roomNumber: "kz_2308 8871",
            status: .waiting,
            addedAt: now.addingTimeInterval(-6 * 60)
        )
        rooms = [live, waiting]
    }
}
