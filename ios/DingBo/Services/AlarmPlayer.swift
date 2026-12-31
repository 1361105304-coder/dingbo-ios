import SwiftUI
import Combine
import AVFoundation
import AudioToolbox

@MainActor
final class AlarmPlayer: ObservableObject {
    static let shared = AlarmPlayer()

    @Published private(set) var isPlaying = false

    private var player: AVAudioPlayer?
    private var vibrateTimer: Timer?
    private var fallbackTimer: Timer?

    private init() {}

    /// 开始响铃 + 震动
    /// - 铃声：AVAudioSession 使用 .playback 分类，静音键打开时依然会响
    /// - 震动：每 1.1 秒触发一次系统震动
    /// - 声音文件：把 alarm.mp3 放进 App Bundle（原型阶段没有文件时用系统音兜底）
    func start(ringEnabled: Bool, vibrateEnabled: Bool) {
        stop()
        guard ringEnabled || vibrateEnabled else { return }

        if ringEnabled {
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playback, mode: .default, options: [.duckOthers])
                try session.setActive(true)

                if let url = Bundle.main.url(forResource: "alarm", withExtension: "mp3")
                    ?? Bundle.main.url(forResource: "alarm", withExtension: "m4a")
                    ?? Bundle.main.url(forResource: "alarm", withExtension: "caf") {
                    let p = try AVAudioPlayer(contentsOf: url)
                    p.numberOfLoops = -1
                    p.volume = 1.0
                    p.play()
                    player = p
                } else {
                    // 没有铃声文件：用系统提示音循环兜底（音量由系统控制）
                    AudioServicesPlaySystemSound(1005)
                    fallbackTimer = Timer.scheduledTimer(withTimeInterval: 1.6, repeats: true) { _ in
                        AudioServicesPlaySystemSound(1005)
                    }
                }
            } catch {
                // 音频会话配置失败时至少保证有声音
                AudioServicesPlaySystemSound(1005)
            }
        }

        if vibrateEnabled {
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
            vibrateTimer = Timer.scheduledTimer(withTimeInterval: 1.1, repeats: true) { _ in
                AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
            }
        }

        isPlaying = true
    }

    func stop() {
        player?.stop()
        player = nil
        fallbackTimer?.invalidate()
        fallbackTimer = nil
        vibrateTimer?.invalidate()
        vibrateTimer = nil
        isPlaying = false
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }
}
