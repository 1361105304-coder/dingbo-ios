import Foundation
import AVFoundation
import AudioToolbox
import UIKit
import Combine

/// 声音三件事：
/// 1. 后台保活：循环播放静音 wav（mixWithOthers，不打断直播声音），让 App 切到直播 App 后仍存活，能响应检测事件；
/// 2. 下播闹钟：循环播放 alarm.wav（playback 分类，静音键下也响）+ 连续振动；
/// 3. 测试提醒：响 3.5 秒自动停。
@MainActor
final class AlarmPlayer: ObservableObject {
    static let shared = AlarmPlayer()

    @Published private(set) var isAlarming = false
    @Published private(set) var isKeepingAlive = false

    private var alarmPlayer: AVAudioPlayer?
    private var keepAlivePlayer: AVAudioPlayer?
    private var vibrateTimer: Timer?
    private var fallbackTimer: Timer?
    private var testStopTask: Task<Void, Never>?

    private init() {}

    // MARK: - 后台保活

    func startKeepAlive() {
        guard !isKeepingAlive, !isAlarming else { return }
        guard let url = Bundle.main.url(forResource: "silence", withExtension: "wav") else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            let player = try AVAudioPlayer(contentsOf: url)
            player.numberOfLoops = -1
            player.volume = 1.0
            player.play()
            keepAlivePlayer = player
            isKeepingAlive = true
        } catch {
            isKeepingAlive = false
        }
    }

    func stopKeepAlive() {
        keepAlivePlayer?.stop()
        keepAlivePlayer = nil
        isKeepingAlive = false
    }

    // MARK: - 闹钟

    func startAlarm(ring: Bool, vibrate: Bool) {
        stopKeepAlive()
        stopAlarm(reactivate: false)
        guard ring || vibrate else { return }
        isAlarming = true

        if ring {
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playback, mode: .default, options: [.duckOthers])
                try session.setActive(true)

                if let url = Bundle.main.url(forResource: "alarm", withExtension: "wav") {
                    let player = try AVAudioPlayer(contentsOf: url)
                    player.numberOfLoops = -1
                    player.volume = 1.0
                    player.play()
                    alarmPlayer = player
                } else {
                    AudioServicesPlaySystemSound(1005)
                    fallbackTimer = Timer.scheduledTimer(withTimeInterval: 1.4, repeats: true) { _ in
                        AudioServicesPlaySystemSound(1005)
                    }
                }
            } catch {
                AudioServicesPlaySystemSound(1005)
            }
        }

        if vibrate {
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
            vibrateTimer = Timer.scheduledTimer(withTimeInterval: 1.1, repeats: true) { _ in
                AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
            }
        }
    }

    func stopAlarm(reactivate: Bool = true) {
        alarmPlayer?.stop()
        alarmPlayer = nil
        fallbackTimer?.invalidate()
        fallbackTimer = nil
        vibrateTimer?.invalidate()
        vibrateTimer = nil
        testStopTask?.cancel()
        testStopTask = nil
        isAlarming = false
        if reactivate {
            try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        }
    }

    /// 只测试铃声和振动（约 3.5 秒后自动停）
    func testAlarm(ring: Bool, vibrate: Bool) {
        startAlarm(ring: ring, vibrate: vibrate)
        testStopTask?.cancel()
        testStopTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            self?.stopAlarm()
        }
    }
}
