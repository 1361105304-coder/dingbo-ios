import ReplayKit
import CoreMedia
import CoreVideo
import CoreImage
import UIKit
import Foundation

/// 屏幕广播上传扩展：拿到系统屏幕帧 → 降采样 → 本机 OCR → 状态机判定 → 通过 Darwin 通知回传宿主 App
final class BroadcastSampleHandler: RPBroadcastSampleHandler {

    private let engine = DetectionEngine()
    private let ciContext = CIContext(options: nil)
    private var observation: DarwinObservation?

    private var lastFrameAt: CFTimeInterval = 0
    private var processing = false
    private var scanCount = 0
    private var stopped = false

    // 采样节流：约 1 秒识别一帧，兼顾及时性和耗电
    private let minFrameInterval: CFTimeInterval = 0.85
    // 识别前把画面缩到最长边不超过该尺寸，控制扩展内存占用
    private let maxSide: CGFloat = 1280

    // MARK: - 广播生命周期

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        stopped = false
        observation = DarwinBus.observe(prefix: DarwinBus.controlPrefix) { [weak self] payload in
            guard let self, let evt = DarwinBus.decode(BusEvent.self, payload) else { return }
            self.handleControl(evt)
        }
        Bus.post(t: "start", s: "等待画面")
        // 向宿主取一次最新配置（确认次数 / 确认时间）
        Bus.control(t: "cfgReq")
    }

    override func broadcastPaused() {
        Bus.post(t: "paused", s: "已暂停")
    }

    override func broadcastResumed() {
        Bus.post(t: "resumed", s: engine.statusLabel)
    }

    override func broadcastFinished() {
        stopped = true
        observation?.invalidate()
        observation = nil
        Bus.post(t: "stopped", s: "已停止")
    }

    // MARK: - 控制指令

    private func handleControl(_ evt: BusEvent) {
        switch evt.t {
        case "cfg":
            let count = evt.n ?? 2
            let seconds = evt.f ?? 2
            engine.setConfig(EngineConfig(confirmCount: count, confirmSeconds: seconds))
        case "stop":
            finishWith(message: "已停止盯播")
        default:
            break
        }
    }

    private func finishWith(message: String) {
        guard !stopped else { return }
        stopped = true
        observation?.invalidate()
        observation = nil
        Bus.post(t: "stopped", s: "已停止")
        let error = NSError(
            domain: "com.example.dingbo.broadcast",
            code: 0,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
        finishBroadcastWithError(error)
    }

    // MARK: - 处理屏幕帧

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .video, !stopped, !processing else { return }
        let now = CACurrentMediaTime()
        guard now - lastFrameAt >= minFrameInterval else { return }
        lastFrameAt = now
        processing = true

        autoreleasepool {
            defer { processing = false }
            guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
            guard let cgImage = makeDownscaledImage(pixelBuffer) else { return }

            let lines = OcrEngine.recognize(cgImage: cgImage)
            let events = engine.process(lines: lines, at: Date())
            scanCount += 1

            let snippet = Self.snippet(from: lines)
            let status = engine.statusLabel

            for event in events {
                switch event {
                case .liveStarted:
                    Bus.post(t: "live", s: status, x: snippet)
                case .endCandidate(let count):
                    Bus.post(t: "cand", s: status, x: snippet, n: count)
                case .endConfirmed:
                    Bus.post(t: "end", s: status, x: snippet)
                }
            }

            Bus.post(t: "scan", s: status, x: snippet, n: scanCount, m: lines.isEmpty ? "empty" : nil)
        }
    }

    private func makeDownscaledImage(_ pixelBuffer: CVPixelBuffer) -> CGImage? {
        let source = CIImage(cvPixelBuffer: pixelBuffer)
        let extent = source.extent
        guard extent.width > 0, extent.height > 0 else { return nil }
        let longest = max(extent.width, extent.height)
        let image: CIImage
        if longest > maxSide {
            let scale = maxSide / longest
            image = source.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        } else {
            image = source
        }
        return ciContext.createCGImage(image, from: image.extent)
    }

    private static func snippet(from lines: [String]) -> String {
        let text = lines.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count > 48 else { return text }
        return String(text.prefix(48)) + "…"
    }
}
