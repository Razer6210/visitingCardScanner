import Foundation
import UIKit
import CoreImage
import Vision

// MARK: - Image Preprocessor

final class ImagePreprocessor {

    private let context = CIContext(options: [.useSoftwareRenderer: false])

    /// Full preprocessing pipeline: perspective correction → denoise → contrast enhance
    func preprocess(image: UIImage) async -> UIImage? {
        return await Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return nil }
            guard let cgImage = image.cgImage else { return nil }

            var ciImage = CIImage(cgImage: cgImage)

            // Step 1: Perspective correction
            if let corrected = self.perspectiveCorrected(ciImage: ciImage) {
                ciImage = corrected
            }

            // Step 2: Denoise
            ciImage = self.denoise(ciImage: ciImage)

            // Step 3: Contrast & sharpness enhancement
            ciImage = self.enhanceContrast(ciImage: ciImage)

            // Render to CGImage
            guard let output = self.context.createCGImage(ciImage, from: ciImage.extent) else {
                return nil
            }
            return UIImage(cgImage: output)
        }.value
    }

    // MARK: - Perspective Correction

    private func perspectiveCorrected(ciImage: CIImage) -> CIImage? {
        let detector = CIDetector(
            ofType: CIDetectorTypeRectangle,
            context: context,
            options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]
        )

        guard let features = detector?.features(in: ciImage),
              let rect = features.first as? CIRectangleFeature else {
            return nil
        }

        let filter = CIFilter(name: "CIPerspectiveCorrection")
        filter?.setValue(ciImage, forKey: kCIInputImageKey)
        filter?.setValue(CIVector(cgPoint: rect.topLeft), forKey: "inputTopLeft")
        filter?.setValue(CIVector(cgPoint: rect.topRight), forKey: "inputTopRight")
        filter?.setValue(CIVector(cgPoint: rect.bottomLeft), forKey: "inputBottomLeft")
        filter?.setValue(CIVector(cgPoint: rect.bottomRight), forKey: "inputBottomRight")

        return filter?.outputImage
    }

    // MARK: - Denoise

    private func denoise(ciImage: CIImage) -> CIImage {
        guard let filter = CIFilter(name: "CINoiseReduction") else { return ciImage }
        filter.setValue(ciImage, forKey: kCIInputImageKey)
        filter.setValue(0.02, forKey: "inputNoiseLevel")   // subtle
        filter.setValue(0.40, forKey: "inputSharpness")
        return filter.outputImage ?? ciImage
    }

    // MARK: - Contrast Enhancement

    private func enhanceContrast(ciImage: CIImage) -> CIImage {
        var image = ciImage

        // 1. Tone curve — lift shadows, brighten midtones for OCR clarity
        if let toneCurve = CIFilter(name: "CIToneCurve") {
            toneCurve.setValue(image, forKey: kCIInputImageKey)
            toneCurve.setValue(CIVector(x: 0.0, y: 0.0),  forKey: "inputPoint0")
            toneCurve.setValue(CIVector(x: 0.25, y: 0.20), forKey: "inputPoint1")
            toneCurve.setValue(CIVector(x: 0.5, y: 0.55),  forKey: "inputPoint2")
            toneCurve.setValue(CIVector(x: 0.75, y: 0.80), forKey: "inputPoint3")
            toneCurve.setValue(CIVector(x: 1.0, y: 1.0),  forKey: "inputPoint4")
            if let out = toneCurve.outputImage { image = out }
        }

        // 2. Color controls — boost contrast and reduce saturation for cleaner text
        if let colorControls = CIFilter(name: "CIColorControls") {
            colorControls.setValue(image, forKey: kCIInputImageKey)
            colorControls.setValue(1.15, forKey: kCIInputContrastKey)   // slight contrast boost
            colorControls.setValue(0.0,  forKey: kCIInputBrightnessKey)
            colorControls.setValue(0.8,  forKey: kCIInputSaturationKey) // desaturate slightly
            if let out = colorControls.outputImage { image = out }
        }

        // 3. Unsharp Mask — critical for stylized / small fonts
        if let unsharp = CIFilter(name: "CIUnsharpMask") {
            unsharp.setValue(image, forKey: kCIInputImageKey)
            unsharp.setValue(2.5, forKey: kCIInputRadiusKey)
            unsharp.setValue(0.5, forKey: kCIInputIntensityKey)
            if let out = unsharp.outputImage { image = out }
        }

        return image
    }
}

// MARK: - Vision Rectangle Detection (async alternative)

extension ImagePreprocessor {

    /// Use Vision framework for rectangle detection (more accurate than CIDetector on iOS 17+)
    func detectCardBounds(in image: UIImage) async -> VNRectangleObservation? {
        guard let cgImage = image.cgImage else { return nil }

        return await withCheckedContinuation { continuation in
            let request = VNDetectRectanglesRequest { req, _ in
                let best = (req.results as? [VNRectangleObservation])?
                    .sorted { $0.confidence > $1.confidence }
                    .first
                continuation.resume(returning: best)
            }
            request.minimumAspectRatio = 1.2
            request.maximumAspectRatio = 3.0
            request.minimumConfidence = 0.6
            request.maximumObservations = 1

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }
}
