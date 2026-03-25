import Foundation

// MARK: - Validator

final class Validator {

    // MARK: - Main Entry Point

    func validate(card: SellerCard) -> SellerCard {
        var v = card
        v.phone_numbers = v.phone_numbers.compactMap { validatePhone($0) }
        v.emails        = v.emails.compactMap { validateEmail($0) }
        v.website       = v.website.flatMap { validateWebsite($0) }
        v.gstin         = v.gstin.flatMap { validateGSTIN($0) }
        v.pan           = v.pan.flatMap { validatePAN($0) }
        v.tan           = v.tan.flatMap { validateTAN($0) }
        v.cin_llpin     = v.cin_llpin.flatMap { validateCIN($0) }
        v.iec           = v.iec.flatMap { validateIEC($0) }
        v.name          = v.name.flatMap { validateName($0) }
        v.company_name  = v.company_name.flatMap { validateCompanyName($0) }
        return v
    }

    // MARK: - Phone Validation (E.164)

    func validatePhone(_ raw: String) -> String? {
        // Strip all non-digit characters except leading +
        let clean = raw.hasPrefix("+")
            ? "+" + raw.dropFirst().components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
            : raw.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()

        // Must be 10-15 digits total (E.164)
        let digits = clean.filter { $0.isNumber }
        guard digits.count >= 7, digits.count <= 15 else { return nil }

        // Reconstruct E.164 format
        if clean.hasPrefix("+") {
            return clean
        } else if digits.count == 10 {
            return "+91\(digits)"   // assume Indian local number
        } else if digits.count == 12, digits.hasPrefix("91") {
            return "+\(digits)"
        }
        return clean
    }

    // MARK: - Email Validation (RFC 5322 simplified)

    func validateEmail(_ raw: String) -> String? {
        let pattern = #"^[A-Za-z0-9!#$%&'*+/=?^_`{|}~.-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}$"#
        let email = raw.trimmingCharacters(in: .whitespaces).lowercased()
        return email.matches(pattern: pattern) ? email : nil
    }

    // MARK: - Website Validation

    func validateWebsite(_ raw: String) -> String? {
        var urlString = raw.trimmingCharacters(in: .whitespaces).lowercased()
        if !urlString.hasPrefix("http://") && !urlString.hasPrefix("https://") {
            urlString = "https://\(urlString)"
        }
        guard let url = URL(string: urlString),
              url.scheme != nil,
              url.host != nil,
              url.host!.contains(".") else { return nil }
        return urlString
    }

    // MARK: - GSTIN Validation
    // Format: 2-digit state + 5 letters + 4 digits + 1 letter + 1 alphanumeric + Z + 1 alphanumeric

    func validateGSTIN(_ raw: String) -> String? {
        let g = raw.uppercased().trimmingCharacters(in: .whitespaces)
        guard g.count == 15 else { return nil }
        let pattern = #"^\d{2}[A-Z]{5}\d{4}[A-Z]{1}[A-Z\d]{1}Z[A-Z\d]{1}$"#
        guard g.matches(pattern: pattern) else { return nil }
        // Validate state code (01-37)
        let stateCode = Int(g.prefix(2)) ?? 0
        guard stateCode >= 1 && stateCode <= 37 else { return nil }
        return g
    }

    // MARK: - PAN Validation: [A-Z]{5}[0-9]{4}[A-Z]{1}

    func validatePAN(_ raw: String) -> String? {
        let p = raw.uppercased().trimmingCharacters(in: .whitespaces)
        let pattern = #"^[A-Z]{5}[0-9]{4}[A-Z]{1}$"#
        return p.matches(pattern: pattern) ? p : nil
    }

    // MARK: - TAN Validation: [A-Z]{4}[0-9]{5}[A-Z]{1}

    func validateTAN(_ raw: String) -> String? {
        let t = raw.uppercased().trimmingCharacters(in: .whitespaces)
        let pattern = #"^[A-Z]{4}[0-9]{5}[A-Z]{1}$"#
        return t.matches(pattern: pattern) ? t : nil
    }

    // MARK: - CIN Validation (21-char)
    // [L|U] + 5digits + 2 state letters + 4 year digits + PTC/PLC/LLP + 6digits

    func validateCIN(_ raw: String) -> String? {
        let c = raw.uppercased().trimmingCharacters(in: .whitespaces)
        guard c.count == 21 else { return nil }
        let pattern = #"^[LU]\d{5}[A-Z]{2}\d{4}[A-Z]{3}\d{6}$"#
        return c.matches(pattern: pattern) ? c : nil
    }

    // MARK: - IEC Validation: exactly 10 numeric digits

    func validateIEC(_ raw: String) -> String? {
        let i = raw.trimmingCharacters(in: .whitespaces)
        let pattern = #"^\d{10}$"#
        return i.matches(pattern: pattern) ? i : nil
    }

    // MARK: - Name Validation

    func validateName(_ raw: String) -> String? {
        let n = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        // At least 2 characters, no pure-digit strings
        guard n.count >= 2 else { return nil }
        guard n.rangeOfCharacter(from: .letters) != nil else { return nil }
        return n
    }

    // MARK: - Company Name Validation

    func validateCompanyName(_ raw: String) -> String? {
        let c = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard c.count >= 2 else { return nil }
        guard c.rangeOfCharacter(from: .letters) != nil else { return nil }
        return c
    }
}

// MARK: - String Regex Helper

extension String {
    func matches(pattern: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
        let range = NSRange(self.startIndex..., in: self)
        return regex.firstMatch(in: self, range: range) != nil
    }
}
