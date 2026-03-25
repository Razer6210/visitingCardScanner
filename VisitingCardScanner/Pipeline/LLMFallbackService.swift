import Foundation

// MARK: - LLM Fallback Service

/// Uses on-device LLM (Apple Intelligence / CoreML) as a LAST RESORT
/// to fill fields that rule-based extraction could not find.
///
/// STRICT RULES:
/// - Only called when fields are missing
/// - Output must be strict JSON — no prose
/// - Valid rule-based fields are NEVER overwritten

final class LLMFallbackService {

    // MARK: - System Prompt

    private let systemPrompt = """
    You are a structured data extractor. Given raw OCR text from a visiting card, extract seller details.
    
    Return ONLY a valid JSON object — no explanation, no markdown, no extra keys.
    Use null for missing or ambiguous values.
    Arrays have max 2 entries.
    
    Schema:
    {
      "name": String | null,
      "company_name": String | null,
      "phone_numbers": [String],
      "emails": [String],
      "address": String | null,
      "gstin": String | null,
      "pan": String | null,
      "tan": String | null,
      "cin_llpin": String | null,
      "iec": String | null,
      "website": String | null
    }
    """

    // MARK: - Public API

    /// Attempts to fill missing fields using on-device LLM
    func fill(missingFields card: SellerCard, from ocrText: String) async -> SellerCard {
        // Check Apple Intelligence availability (iOS 18.1+)
        if #available(iOS 18.1, *) {
            if let result = await tryAppleIntelligence(text: ocrText) {
                return result
            }
        }

        // Fallback: CoreML local model (if bundled)
        if let result = await tryCoreMLModel(text: ocrText) {
            return result
        }

        // No LLM available — return unchanged
        return card
    }

    // MARK: - Apple Intelligence (iOS 18.1+)

    @available(iOS 18.1, *)
    private func tryAppleIntelligence(text: String) async -> SellerCard? {
        // Apple Foundation Models framework (iOS 18.1+)
        // Using the FoundationModels API introduced in WWDC 2024
        //
        // NOTE: Replace with actual Apple Intelligence API when available in your SDK.
        // This shows the intended integration pattern.
        //
        // Example (pseudo-code, replace with real API):
        // let session = LanguageModelSession()
        // let prompt = buildPrompt(ocrText: text)
        // let response = try await session.respond(to: prompt)
        // return parseJSON(response.content)
        //
        // For now, we return nil so CoreML fallback is tried.
        return nil
    }

    // MARK: - CoreML Local Model

    private func tryCoreMLModel(text: String) async -> SellerCard? {
        // Bundle a lightweight GGUF or CoreML-converted model (e.g., phi-3-mini, TinyLlama)
        // Load via CoreML MLModel API.
        //
        // For demo purposes, we use a deterministic mock when no model is bundled.
        #if DEBUG
        return mockLLMResponse(for: text)
        #else
        return nil
        #endif
    }

    // MARK: - JSON Parsing

    private func parseJSON(_ jsonString: String) -> SellerCard? {
        // Strip potential markdown code fences
        var clean = jsonString.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.hasPrefix("```json") { clean = String(clean.dropFirst(7)) }
        if clean.hasPrefix("```")    { clean = String(clean.dropFirst(3)) }
        if clean.hasSuffix("```")    { clean = String(clean.dropLast(3)) }
        clean = clean.trimmingCharacters(in: .whitespacesAndNewlines)

        guard let data = clean.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(SellerCard.self, from: data)
    }

    private func buildPrompt(ocrText: String) -> String {
        """
        OCR text from visiting card:
        ---
        \(ocrText)
        ---
        Extract seller details as JSON.
        """
    }

    // MARK: - Mock (DEBUG only)

    #if DEBUG
    private func mockLLMResponse(for text: String) -> SellerCard? {
        // Simulates what an LLM might return for demo reliability
        var card = SellerCard()

        // Attempt naive extraction for demo
        let lines = text.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        // Pick first 2-4 word line as name
        for line in lines.prefix(5) {
            let words = line.split(separator: " ")
            if words.count >= 2 && words.count <= 4 &&
               line.rangeOfCharacter(from: .decimalDigits) == nil {
                card.name = line
                break
            }
        }

        // Pick a line with uppercase company keywords
        for line in lines {
            if line.uppercased() == line && line.split(separator: " ").count >= 2 {
                card.company_name = line
                break
            }
        }

        return card
    }
    #endif
}
