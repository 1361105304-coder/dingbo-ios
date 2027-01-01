import Foundation
import CoreGraphics
import CoreImage
import Vision

// Caller serializes requests. Only .video samples are passed in; no frames ever leave memory.
final class PictureReader {
    private let pixels = CIContext(options: [.useSoftwareRenderer: true, .cacheIntermediates: false])
    func inspect(_ input: CIImage) throws -> Reading {
        let original = input.extent
        guard original.width > 0, original.height > 0 else { return .noText }
        let ratio = min(1, 540 / original.width, 1200 / original.height)
        let resized = input.transformed(by: CGAffineTransform(scaleX: ratio, y: ratio))
        // Retain the top edge even when ReplayKit removes or changes the status bar.
        let extent = resized.extent.integral
        guard let bitmap = pixels.createCGImage(resized, from: extent) else { return .noText }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        request.usesLanguageCorrection = false
        request.minimumTextHeight = 0.012
        request.usesCPUOnly = true
        let handler = VNImageRequestHandler(cgImage: bitmap, options: [:])
        try handler.perform([request])
        let lines = (request.results ?? []).compactMap { item -> ReadLine? in
            guard let best = item.topCandidates(1).first else { return nil }
            let bounds = item.boundingBox
            return ReadLine(best.string, x: Double(bounds.midX), y: 1 - Double(bounds.midY),
                            width: Double(bounds.width), confidence: best.confidence)
        }
        return Signals.evaluate(lines)
    }
}

enum NoticeID {
    static let ready = "dingbo.ready"
    static let problem = "dingbo.problem"
    static let end = "dingbo.end"
}

