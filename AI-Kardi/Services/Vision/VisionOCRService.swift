import Foundation
import Vision
import UIKit

// MARK: - OCR Data Types

struct OCRTextBlock {
    let text: String
    let boundingBox: CGRect
    let confidence: Float
}

struct OCRResult {
    let blocks: [OCRTextBlock]
    let fullText: String
    let averageConfidence: Float

    var isEmpty: Bool { blocks.isEmpty }
    var isLowConfidence: Bool { averageConfidence < 0.3 }
}

// MARK: - Vision OCR Service

enum VisionOCRService {

    /// 使用 Apple Vision 辨識圖片中的文字。
    static func recognizeText(from imageData: Data) async throws -> OCRResult {
        guard let cgImage = UIImage(data: imageData)?.cgImage else {
            return OCRResult(blocks: [], fullText: "", averageConfidence: 0)
        }

        let observations: [VNRecognizedTextObservation] = try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let results = request.results as? [VNRecognizedTextObservation] ?? []
                continuation.resume(returning: results)
            }
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["zh-Hant", "zh-Hans", "en"]
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }

        // 從 observations 取出文字、位置、信心分數
        var blocks: [OCRTextBlock] = []
        for observation in observations {
            guard let candidate = observation.topCandidates(1).first else { continue }
            blocks.append(OCRTextBlock(
                text: candidate.string,
                boundingBox: observation.boundingBox,
                confidence: candidate.confidence
            ))
        }

        // 按 Y 座標排序（由上到下），同行按 X 排序（由左到右）
        // Vision 座標系 Y 從下往上，所以 Y 越大越靠上
        blocks.sort { a, b in
            let rowThreshold: CGFloat = 0.02
            if abs(a.boundingBox.minY - b.boundingBox.minY) < rowThreshold {
                return a.boundingBox.minX < b.boundingBox.minX
            }
            return a.boundingBox.minY > b.boundingBox.minY
        }

        let fullText = blocks.map(\.text).joined(separator: "\n")
        let avgConfidence: Float = blocks.isEmpty
            ? 0
            : blocks.reduce(0) { $0 + $1.confidence } / Float(blocks.count)

        return OCRResult(
            blocks: blocks,
            fullText: fullText,
            averageConfidence: avgConfidence
        )
    }
}
