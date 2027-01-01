import Foundation
import Vision
import ImageIO
import CoreGraphics

/// 本机文字识别（系统 Vision，不联网、不落盘）
enum OcrEngine {
    /// 识别一张图里的文字，按从上到下、从左到右排序
    static func recognize(cgImage: CGImage, fast: Bool = false) -> [String] {
        let primary = perform(cgImage: cgImage, orientation: .up, fast: fast)
        if !primary.isEmpty { return primary }
        // 横屏帧可能是旋转过的，兜底换个方向再试一次
        if cgImage.width > cgImage.height {
            let rotated = perform(cgImage: cgImage, orientation: .right, fast: fast)
            if !rotated.isEmpty { return rotated }
            let left = perform(cgImage: cgImage, orientation: .left, fast: fast)
            if !left.isEmpty { return left }
        }
        return primary
    }

    private static func perform(cgImage: CGImage, orientation: CGImagePropertyOrientation, fast: Bool) -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = fast ? .fast : .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        request.minimumTextHeight = 0.008

        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }
        guard let results = request.results else { return [] }

        var items: [(box: CGRect, text: String)] = []
        items.reserveCapacity(results.count)
        for observation in results {
            guard let top = observation.topCandidates(1).first else { continue }
            let text = top.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            items.append((observation.boundingBox, text))
        }

        items.sort { a, b in
            if abs(a.box.midY - b.box.midY) > 0.012 {
                return a.box.midY > b.box.midY
            }
            return a.box.minX < b.box.minX
        }
        return items.map { $0.text }
    }
}
