import Foundation
import UIKit
import Vision
import CoreImage

// MARK: - Output Schema

struct SellerCard: Codable {
    var name: String?
    var company_name: String?
    var phone_numbers: [String]
    var emails: [String]
    var address: String?
    var gstin: String?
    var pan: String?
    var tan: String?
    var cin_llpin: String?
    var iec: String?
    var website: String?

    init() {
        phone_numbers = []
        emails = []
    }
}

// MARK: - Pipeline Result

struct CardProcessingResult {
    let originalImage: UIImage
    let preprocessedImage: UIImage?
    let rawOCRText: String
    let sellerCard: SellerCard
    let processingTime: TimeInterval
    let usedLLMFallback: Bool
}

// MARK: - Pipeline Errors

enum PipelineError: Error, LocalizedError {
    case imagePreprocessingFailed
    case ocrFailed(String)
    case parsingFailed
    case timeout

    var errorDescription: String? {
        switch self {
        case .imagePreprocessingFailed: return "Image preprocessing failed"
        case .ocrFailed(let msg): return "OCR failed: \(msg)"
        case .parsingFailed: return "Parsing failed"
        case .timeout: return "Processing timed out (>3s)"
        }
    }
}

// MARK: - Card Processing Pipeline

@MainActor
final class CardProcessingPipeline {

    private let preprocessor = ImagePreprocessor()
    private let ocrService = OCRService()
    private let extractor = EntityExtractor()
    private let validator = Validator()
    private let llmFallback = LLMFallbackService()

    static let shared = CardProcessingPipeline()
    private init() {}

    /// Process a single visiting card image through the full pipeline
    func process(image: UIImage) async throws -> CardProcessingResult {
        let start = Date()

        // Step 1: Preprocess
        let preprocessed = await preprocessor.preprocess(image: image)
        let sourceImage = preprocessed ?? image

        // Step 2: OCR
        let ocrText = try await ocrService.extractText(from: sourceImage)
        guard !ocrText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw PipelineError.ocrFailed("No text detected in image")
        }

        // Step 3A: Rule-based extraction
        var card = extractor.extract(from: ocrText)

        // Step 3B: NLP enhancement
        card = extractor.enhanceWithNLP(card: card, text: ocrText)

        // Validate after rule-based + NLP
        card = validator.validate(card: card)

        // Step 3C: LLM fallback only if fields are missing
        var usedLLM = false
        if needsLLMFallback(card: card) {
            let llmCard = await llmFallback.fill(missingFields: card, from: ocrText)
            card = mergePreferringValid(base: card, llmResult: llmCard)
            card = validator.validate(card: card) // re-validate LLM output
            usedLLM = true
        }

        // Final cleanup
        card = finalCleanup(card: card)

        let elapsed = Date().timeIntervalSince(start)
        return CardProcessingResult(
            originalImage: image,
            preprocessedImage: preprocessed,
            rawOCRText: ocrText,
            sellerCard: card,
            processingTime: elapsed,
            usedLLMFallback: usedLLM
        )
    }

    /// Process multiple images sequentially
    func process(images: [UIImage]) async throws -> [CardProcessingResult] {
        var results: [CardProcessingResult] = []
        for image in images {
            let result = try await process(image: image)
            results.append(result)
        }
        return results
    }

    // MARK: - Private Helpers

    private func needsLLMFallback(card: SellerCard) -> Bool {
        let missingCritical = card.name == nil || card.company_name == nil
        let missingContact = card.phone_numbers.isEmpty && card.emails.isEmpty
        return missingCritical || missingContact
    }

    /// Merge: never overwrite a valid rule-based field with LLM output
    private func mergePreferringValid(base: SellerCard, llmResult: SellerCard) -> SellerCard {
        var merged = base
        if merged.name == nil { merged.name = llmResult.name }
        if merged.company_name == nil { merged.company_name = llmResult.company_name }
        if merged.phone_numbers.isEmpty { merged.phone_numbers = llmResult.phone_numbers }
        if merged.emails.isEmpty { merged.emails = llmResult.emails }
        if merged.address == nil { merged.address = llmResult.address }
        if merged.gstin == nil { merged.gstin = llmResult.gstin }
        if merged.pan == nil { merged.pan = llmResult.pan }
        if merged.tan == nil { merged.tan = llmResult.tan }
        if merged.cin_llpin == nil { merged.cin_llpin = llmResult.cin_llpin }
        if merged.iec == nil { merged.iec = llmResult.iec }
        if merged.website == nil { merged.website = llmResult.website }
        return merged
    }

    private func finalCleanup(card: SellerCard) -> SellerCard {
        var c = card
        // Trim whitespace from all string fields
        c.name = c.name?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        c.company_name = c.company_name?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        c.address = c.address?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        c.gstin = c.gstin?.uppercased().nilIfEmpty
        c.pan = c.pan?.uppercased().nilIfEmpty
        c.tan = c.tan?.uppercased().nilIfEmpty
        c.cin_llpin = c.cin_llpin?.uppercased().nilIfEmpty
        c.iec = c.iec?.nilIfEmpty
        c.website = c.website?.lowercased().nilIfEmpty
        // Deduplicate arrays
        c.phone_numbers = Array(Set(c.phone_numbers)).prefix(2).sorted()
        c.emails = Array(Set(c.emails)).prefix(2).sorted()
        return c
    }
}

// MARK: - String Extension

extension String {
    var nilIfEmpty: String? {
        self.isEmpty ? nil : self
    }
}
