import ReplayKit
import Foundation
import CoreImage
import CoreMedia
import UserNotifications

// ReplayKit invokes the handler serially. Keep one reduced image at a time.
// No app group, accounts, network upload or microphone processing are required.
final class SampleHandler: RPBroadcastSampleHandler {
    private var lastCheck = -Double.infinity
    private var confirmation = Confirmation()
    private var reader: PictureReader?
    private var finished = false
    private var announced = false
    private var noWords = 0
    private var warned = false
    private var failures = 0

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        finished = false
        announced = false
        warned = false
        noWords = 0
        failures = 0
        lastCheck = -Double.infinity
        confirmation = Confirmation()
        reader = PictureReader()
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: [NoticeID.end, NoticeID.problem, NoticeID.ready])
    }

    override func broadcastPaused() {
        confirmation = Confirmation()
        reader = nil
    }
    override func broadcastResumed() {
        if !finished { reader = PictureReader(); lastCheck = -Double.infinity }
    }
    override func broadcastFinished() {
        reader = nil
        finished = true
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [NoticeID.ready])
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .video, !finished, let reader else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastCheck >= 1.10, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastCheck = now
        autoreleasepool {
            do {
                let orientation = (CMGetAttachment(sampleBuffer, key: RPVideoSampleOrientationKey as CFString,
                    attachmentModeOut: nil) as? NSNumber)?.int32Value ?? 1
                let frame = CIImage(cvPixelBuffer: buffer).oriented(forExifOrientation: orientation)
                let result = try reader.inspect(frame)
                failures = 0
                if confirmation.ingest(result, at: now) {
                    finished = true
                    self.reader = nil
                    let center = UNUserNotificationCenter.current()
                    center.removeDeliveredNotifications(withIdentifiers: [NoticeID.ready, NoticeID.problem])
                    send(NoticeID.end, "盯播 · 下播提醒", "已检测到下播。轻点打开全屏提醒，向右滑动关闭。", audible: true)
                    return
                }
                // Show a single silent status, never the actual OCR text.
                if !announced && !result.ended {
                    announced = true
                    send(NoticeID.ready, "盯播已启动", "已收到屏幕画面，请停留在目标直播间并保持亮屏。")
                }
                noWords = result == .noText ? noWords + 1 : 0
                if noWords >= 12 && !warned {
                    warned = true
                    send(NoticeID.problem, "请检查直播画面", "多次没有读到文字，请检查直播间是否可见。部分画面可能限制录屏。")
                }
            } catch {
                confirmation = Confirmation()
                failures += 1
                if failures == 3 {
                    send(NoticeID.problem, "识别暂时不可用", "请结束本次屏幕直播，重新进入盯播，再用截图自检确认。")
                }
            }
        }
    }
    private func send(_ key: String, _ title: String, _ body: String, audible: Bool = false) {
        let message = UNMutableNotificationContent()
        message.title = title
        message.body = body
        if audible { message.sound = UNNotificationSound(named: UNNotificationSoundName(rawValue: "DingBo.wav")) }
        message.threadIdentifier = "DingBo"
        let request = UNNotificationRequest(identifier: key, content: message, trigger: nil)
        UNUserNotificationCenter.current().add(request) { [weak self] error in
            guard error != nil, audible else { return }
            let problem = NSError(domain: "DingBo", code: 2,
                userInfo: [NSLocalizedDescriptionKey: "已检测到下播，通知未发送。请检查盯播通知权限。"])
            self?.finishBroadcastWithError(problem)
        }
    }
}
