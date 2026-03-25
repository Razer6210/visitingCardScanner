import Foundation
import UIKit
import Vision

// MARK: - OCR Result

struct OCRLine {
    let text: String
    let confidence: Float
    let boundingBox: CGRect     // normalized VNBoundingBox
    let yMidpoint: CGFloat      // for vertical ordering
}

// MARK: - OCR Service

final class OCRService {

    /// Supported recognition languages (ordered by priority)
    private let recognitionLanguages = ["en-US", "hi-IN", "mr-IN", "ta-IN", "te-IN"]

    /// Minimum confidence threshold to accept a line
    private let minimumConfidence: Float = 0.35

    // MARK: - Public API

    /// Returns full concatenated text (newline-separated lines, top-to-bottom)
    func extractText(from image: UIImage) async throws -> String {
        let lines = try await recognizeLines(in: image)
        return lines.map(\.text).joined(separator: "\n")
    }

    /// Returns structured OCR lines with bounding boxes
    func recognizeLines(in image: UIImage) async throws -> [OCRLine] {
        guard let cgImage = image.cgImage else {
            throw PipelineError.ocrFailed("Cannot convert UIImage to CGImage")
        }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { req, error in
                if let error {
                    continuation.resume(throwing: PipelineError.ocrFailed(error.localizedDescription))
                    return
                }

                guard let observations = req.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: [])
                    return
                }

                let lines: [OCRLine] = observations
                    .compactMap { obs -> OCRLine? in
                        guard let candidate = obs.topCandidates(1).first,
                              candidate.confidence >= self.minimumConfidence else { return nil }
                        return OCRLine(
                            text: candidate.string,
                            confidence: candidate.confidence,
                            boundingBox: obs.boundingBox,
                            yMidpoint: obs.boundingBox.midY
                        )
                    }
                    // Sort top-to-bottom (Vision uses bottom-origin coords)
                    .sorted { $0.yMidpoint > $1.yMidpoint }

                continuation.resume(returning: lines)
            }

            // Configuration
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = self.recognitionLanguages
            request.minimumTextHeight = 0.015   // filter out noise

            let handler = VNImageRequestHandler(
                cgImage: cgImage,
                orientation: self.cgImageOrientation(from: image.imageOrientation),
                options: [:]
            )

            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: PipelineError.ocrFailed(error.localizedDescription))
            }
        }
    }

    // MARK: - Helpers

    private func cgImageOrientation(from uiOrientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch uiOrientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
