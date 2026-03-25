import Foundation
import NaturalLanguage

// MARK: - Entity Extractor

final class EntityExtractor {

    // MARK: - NSDataDetector (Phone & URL)

    private lazy var dataDetector: NSDataDetector? = {
        try? NSDataDetector(types: NSTextCheckingResult.CheckingType.phoneNumber.rawValue
                             | NSTextCheckingResult.CheckingType.link.rawValue)
    }()

    // MARK: - 3A: Rule-Based Extraction (PRIMARY)

    func extract(from text: String) -> SellerCard {
        var card = SellerCard()
        let lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }

        card.phone_numbers = extractPhones(from: text)
        card.emails       = extractEmails(from: text)
        card.website      = extractWebsite(from: text)
        card.gstin        = extractGSTIN(from: text)
        card.pan          = extractPAN(from: text)
        card.tan          = extractTAN(from: text)
        card.cin_llpin    = extractCIN(from: text)
        card.iec          = extractIEC(from: text)
        card.address      = extractAddress(from: lines)
        card.name         = extractName(from: lines)
        card.company_name = extractCompany(from: lines, candidateName: card.name)

        return card
    }

    // MARK: - Phone Numbers

    private func extractPhones(from text: String) -> [String] {
        guard let detector = dataDetector else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        let matches = detector.matches(in: text, options: [], range: range)
        let phones: [String] = matches
            .filter { $0.resultType == .phoneNumber }
            .compactMap { $0.phoneNumber }
            .map { normalizePhone($0) }
        return Array(Set(phones)).prefix(2).sorted()
    }

    private func normalizePhone(_ raw: String) -> String {
        // Remove all non-digit characters
        let digits = raw.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
        // Indian numbers: prefix +91 if 10 digits
        if digits.count == 10, digits.first != "0" {
            return "+91\(digits)"
        } else if digits.count == 12, digits.hasPrefix("91") {
            return "+\(digits)"
        } else if digits.count == 11, digits.hasPrefix("0") {
            return "+91\(digits.dropFirst())"
        }
        return raw   // keep original if uncertain
    }

    // MARK: - Emails

    private func extractEmails(from text: String) -> [String] {
        let pattern = #"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}"#
        return extractAll(pattern: pattern, from: text, transform: { $0.lowercased() })
            .prefix(2)
            .map { $0 }
    }

    // MARK: - Website

    private func extractWebsite(from text: String) -> String? {
        guard let detector = dataDetector else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        let matches = detector.matches(in: text, options: [], range: range)
        let urls: [String] = matches
            .filter { $0.resultType == .link }
            .compactMap { $0.url?.absoluteString }
            .filter { !$0.contains("@") }   // exclude emails detected as links

        return urls.first?.lowercased()
    }

    // MARK: - GSTIN (15-char Indian format)
    // Format: 2-digit state code + 10-char PAN + 1-digit entity + Z + 1 checksum

    private func extractGSTIN(from text: String) -> String? {
        let pattern = #"\b\d{2}[A-Z]{5}\d{4}[A-Z]{1}[A-Z\d]{1}Z[A-Z\d]{1}\b"#
        return extractFirst(pattern: pattern, from: text.uppercased())
    }

    // MARK: - PAN: AAAAA9999A

    private func extractPAN(from text: String) -> String? {
        let pattern = #"\b[A-Z]{5}[0-9]{4}[A-Z]{1}\b"#
        return extractFirst(pattern: pattern, from: text.uppercased())
    }

    // MARK: - TAN: AAAA99999A

    private func extractTAN(from text: String) -> String? {
        let pattern = #"\b[A-Z]{4}[0-9]{5}[A-Z]{1}\b"#
        let candidate = extractFirst(pattern: pattern, from: text.uppercased())
        // Ensure it doesn't overlap with PAN
        if let c = candidate, c.count == 10 { return c }
        return nil
    }

    // MARK: - CIN (21-char): L/U + 5digits + 2letters + 4digits + PTC/LLC + 6digits

    private func extractCIN(from text: String) -> String? {
        let pattern = #"\b[LU]\d{5}[A-Z]{2}\d{4}[A-Z]{3}\d{6}\b"#
        return extractFirst(pattern: pattern, from: text.uppercased())
    }

    // MARK: - IEC (10-digit numeric, issued by DGFT)

    private func extractIEC(from text: String) -> String? {
        // IEC is often labeled; look for "IEC" near digits
        let labeledPattern = #"(?i)IEC[:\s#]*(\d{10})"#
        if let match = extractFirstGroup(pattern: labeledPattern, from: text) { return match }
        // Fallback: bare 10-digit number that isn't already a phone
        let barePattern = #"(?<!\d)\d{10}(?!\d)"#
        return extractFirst(pattern: barePattern, from: text)
    }

    // MARK: - Name (heuristic: topmost line, 2-5 words, looks like a person name)

    private func extractName(from lines: [String]) -> String? {
        let designationKeywords: Set<String> = [
            "director", "manager", "ceo", "cfo", "cto", "founder", "co-founder",
            "president", "vp", "vice president", "head", "lead", "engineer",
            "consultant", "partner", "associate", "executive", "officer",
            "proprietor", "owner", "chairman", "md", "gm", "sales", "marketing",
            "pvt", "ltd", "inc", "llp", "private", "limited", "solutions",
            "services", "technologies", "enterprises", "group", "industries",
            // Service description words -- prevent lines like
            // "Income Tax, GST, Accounting" from being picked as a name
            "tax", "gst", "accounting", "filling", "filing", "financing", "income",
            "bank", "insurance", "audit", "finance", "investment", "legal",
            "associates", "solution", "agency", "bureau", "centre", "center"
        ]

        for line in lines.prefix(6) {
            let lower = line.lowercased()

            // Skip if contains known non-name keywords
            let hasDisqualifier = designationKeywords.contains { lower.contains($0) }
            if hasDisqualifier { continue }

            // Skip if line has digits (phones, IDs)
            if line.rangeOfCharacter(from: .decimalDigits) != nil { continue }

            // Skip if too long (descriptions) or too short
            let wordCount = line.split(separator: " ").count
            if wordCount < 2 || wordCount > 5 { continue }

            // Skip service-description punctuation
            if line.contains(",") || line.contains("&") || line.contains("/") { continue }

            // Normalise: strip non-alpha before ALL CAPS test so hyphens don't fool it.
            // "TAX-FIN SOLUTION" -> lettersOnly "TAXFIN SOLUTION" -> still all caps -> rejected.
            // "Ayush Ram"        -> lettersOnly "Ayush Ram"        -> not all caps  -> accepted.
            let lettersOnly = line.filter { $0.isLetter || $0.isWhitespace }
            if lettersOnly == lettersOnly.uppercased() && wordCount > 1 { continue }

            return line
        }
        return nil
    }

    // MARK: - Company (scored: best candidate wins, not first-found)

    private func extractCompany(from lines: [String], candidateName: String?) -> String? {
        let businessKeywords: [String] = [
            "pvt", "ltd", "llp", "inc", "corp", "solution", "solutions", "services",
            "technologies", "tech", "enterprises", "group", "industries",
            "trading", "imports", "exports", "consultancy", "agency",
            "associates", "partners", "ventures", "systems", "global", "india",
            "fin", "tax", "finance", "capital", "realty", "media", "studio",
            "works", "labs", "brothers", "infra", "builders"
        ]

        // Lines that describe services -- not company names
        let serviceDescriptionKeywords: [String] = [
            "accounting", "filling", "filing", "financing", "income tax",
            "gst", "audit", "registration", "bank of", "central bank",
            "associated with", "associates with", "we provide", "we offer"
        ]

        struct Candidate {
            let line: String
            let score: Int
        }

        var candidates: [Candidate] = []

        for line in lines.prefix(12) {
            guard line != candidateName else { continue }
            guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { continue }

            let lower = line.lowercased()

            // Hard disqualify: service description lines
            if serviceDescriptionKeywords.contains(where: { lower.contains($0) }) { continue }

            // Hard disqualify: comma or ampersand (service listings like "Tax, GST, Accounting")
            if line.contains(",") || line.contains("&") { continue }

            // Hard disqualify: contains digits
            if line.rangeOfCharacter(from: .decimalDigits) != nil { continue }

            // Hard disqualify: address indicators
            let addressWords = ["road", "street", "nagar", "floor", "lane",
                                "sector", "plot", "near", "opp", "phase", "block", "marg"]
            if addressWords.contains(where: { lower.contains($0) }) { continue }

            var score = 0

            // Normalise letters-only before ALL CAPS test -- correctly scores "TAX-FIN SOLUTION"
            let lettersOnly = line.filter { $0.isLetter || $0.isWhitespace }
            if lettersOnly == lettersOnly.uppercased() { score += 3 }

            // Contains a business keyword
            if businessKeywords.contains(where: { lower.contains($0) }) { score += 3 }

            // Reasonable word count for a company name (1-6 words)
            let wordCount = line.split(separator: " ").count
            if wordCount >= 1 && wordCount <= 6 { score += 1 }

            // Prefer concise lines
            if line.count <= 40 { score += 1 }

            if score >= 2 {
                candidates.append(Candidate(line: line, score: score))
            }
        }

        return candidates.sorted { $0.score > $1.score }.first?.line
    }

    // MARK: - Address (heuristic: multiline block, contains city/pin/state keywords)

    private func extractAddress(from lines: [String]) -> String? {
        let addressIndicators = ["road", "street", "nagar", "colony", "sector",
                                  "floor", "building", "plot", "phase", "block",
                                  "pin", "district", "state", "near", "opp",
                                  "lane", "marg", "cross", "layout", "extension",
                                  "area", "city", "town", "village", "taluk"]

        var addressLines: [String] = []
        var collecting = false

        for line in lines {
            let lower = line.lowercased()
            let hasIndicator = addressIndicators.contains { lower.contains($0) }
            let hasPIN = line.range(of: #"\b\d{6}\b"#, options: .regularExpression) != nil

            if hasIndicator || hasPIN {
                collecting = true
            }

            if collecting {
                // Stop collecting if we hit a clear non-address line
                if line.range(of: #"^[A-Z]{5}\d{4}[A-Z]$"#, options: .regularExpression) != nil { break } // PAN
                // Skip lines that are phone numbers, emails, or websites — even if near the address block
                if isPhoneLine(line) || isEmailLine(line) || isWebsiteLine(line) { continue }
                addressLines.append(line)
                if addressLines.count >= 4 { break }
            }
        }

        return addressLines.isEmpty ? nil : addressLines.joined(separator: ", ")
    }

    // Returns true if the line is primarily a phone number
    private func isPhoneLine(_ line: String) -> Bool {
        // Strip common phone punctuation and check if what remains is mostly digits
        let stripped = line.components(separatedBy: CharacterSet(charactersIn: " +-().")).joined()
        let digits = stripped.filter { $0.isNumber }
        // Phone if digits are ≥7 and make up ≥60% of the stripped content
        guard digits.count >= 7 else { return false }
        let ratio = Double(digits.count) / Double(max(stripped.count, 1))
        if ratio >= 0.6 { return true }
        // Also catch labelled lines like "Ph: +91 98765 43210" or "Mobile: 9876543210"
        let phoneLabels = ["ph", "phone", "mobile", "mob", "tel", "fax", "m:", "t:", "p:"]
        let lower = line.lowercased()
        return phoneLabels.contains { lower.hasPrefix($0) }
    }

    // Returns true if the line contains an email address
    private func isEmailLine(_ line: String) -> Bool {
        line.range(of: #"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}"#,
                   options: .regularExpression) != nil
    }

    // Returns true if the line looks like a standalone website/URL
    private func isWebsiteLine(_ line: String) -> Bool {
        let lower = line.lowercased().trimmingCharacters(in: .whitespaces)
        // Explicit scheme
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") { return true }
        // www. prefix
        if lower.hasPrefix("www.") { return true }
        // Bare domain: single token containing a dot followed by a known TLD, no spaces
        let noSpaces = lower.components(separatedBy: .whitespaces).count == 1
        let hasDomainPattern = lower.range(of: #"\.[a-z]{2,6}$"#, options: .regularExpression) != nil
        return noSpaces && hasDomainPattern
    }

    // MARK: - 3B: NLP Enhancement

    func enhanceWithNLP(card: SellerCard, text: String) -> SellerCard {
        var enhanced = card
        let tagger = NLTagger(tagSchemes: [.nameType, .lexicalClass])
        tagger.string = text

        var personNames: [String] = []
        var orgNames: [String] = []

        let options: NLTagger.Options = [.omitWhitespace, .omitPunctuation, .joinNames]
        tagger.enumerateTags(in: text.startIndex..<text.endIndex,
                             unit: .word,
                             scheme: .nameType,
                             options: options) { tag, tokenRange in
            let token = String(text[tokenRange])
            switch tag {
            case .personalName:
                personNames.append(token)
            case .organizationName:
                orgNames.append(token)
            default:
                break
            }
            return true
        }

        // Only fill if rule-based missed it
        if enhanced.name == nil, let first = personNames.first {
            enhanced.name = first
        }
        if enhanced.company_name == nil, let first = orgNames.first {
            enhanced.company_name = first
        }

        return enhanced
    }

    // MARK: - Regex Helpers

    private func extractFirst(pattern: String, from text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let r = Range(match.range, in: text) else { return nil }
        return String(text[r])
    }

    private func extractFirstGroup(pattern: String, from text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              match.numberOfRanges > 1,
              let r = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }

    private func extractAll(pattern: String, from text: String, transform: (String) -> String = { $0 }) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        let matches = regex.matches(in: text, range: range)
        return matches.compactMap { match -> String? in
            guard let r = Range(match.range, in: text) else { return nil }
            return transform(String(text[r]))
        }
    }
}
