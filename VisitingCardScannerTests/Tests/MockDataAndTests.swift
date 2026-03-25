import Foundation
import UIKit

// MARK: - Mock Data for Testing & Demo

enum MockData {

    // MARK: - Sample OCR Texts

    static let sampleOCRTexts: [String: String] = [

        "standard_card": """
        Rajesh Kumar Sharma
        Managing Director
        SHARMA GLOBAL SOLUTIONS PVT. LTD.
        GSTIN: 27AAECS1234F1Z5
        PAN: AAECS1234F
        CIN: L74999MH2005PTC153834
        IEC: 0312012345
        Mobile: +91 98765 43210
        Alt: +91 22 2345 6789
        Email: rajesh@sharmaglobal.com
        Web: www.sharmaglobal.com
        123, Business Park, Andheri East,
        Mumbai - 400069, Maharashtra
        """,

        "minimal_card": """
        Priya Nair
        priya.nair@techstartup.io
        9876543210
        """,

        "multi_lang_card": """
        Amit Patel
        अमित पटेल
        CEO & Founder
        PATEL INDUSTRIES LTD.
        GSTIN 24AAACP1234C1ZR
        amit@patelindustries.com
        +91 79 2345 6789
        +91 97654 32109
        Plot 45, GIDC, Vatva, Ahmedabad - 382445
        """,

        "noisy_card": """
        SURESH VENKAT KRISHNAMURTHY
        Sr. Sales Manager - B2B
        INFOTECH SOLUTIONS INDIA PVT LTD
        +918884445556
        suresh.v@infotech.co.in
        www.infotechindia.com
        GSTIN:29AABCI1234D1Z5
        TAN: BLRJ12345D
        #402, 4th Floor, Prestige Tower,
        MG Road, Bengaluru - 560001
        Karnataka, India
        """,

        "foreign_format_card": """
        David Chen
        Regional Director - APAC
        GLOBEX CORPORATION
        +65 9123 4567
        d.chen@globex.com
        www.globex.com
        """,

        "llp_card": """
        CA MEERA KRISHNAN
        Partner
        KRISHNAN & ASSOCIATES LLP
        LLPIN: AAC-1234
        PAN: BKZPK9876J
        TAN: BLRK98765J
        Ph: 080-23456789
        M: 9845012345
        meera@krishnanassociates.com
        """
    ]

    // MARK: - Sample SellerCard (expected output)

    static let sampleCard: SellerCard = {
        var card = SellerCard()
        card.name = "Rajesh Kumar Sharma"
        card.company_name = "SHARMA GLOBAL SOLUTIONS PVT. LTD."
        card.phone_numbers = ["+912223456789", "+919876543210"]
        card.emails = ["rajesh@sharmaglobal.com"]
        card.address = "123, Business Park, Andheri East, Mumbai - 400069, Maharashtra"
        card.gstin = "27AAECS1234F1Z5"
        card.pan = "AAECS1234F"
        card.tan = nil
        card.cin_llpin = "L74999MH2005PTC153834"
        card.iec = "0312012345"
        card.website = "https://www.sharmaglobal.com"
        return card
    }()

    static let sampleResult = CardProcessingResult(
        originalImage: UIImage(systemName: "creditcard") ?? UIImage(),
        preprocessedImage: nil,
        rawOCRText: sampleOCRTexts["standard_card"] ?? "",
        sellerCard: sampleCard,
        processingTime: 1.24,
        usedLLMFallback: false
    )
}

// MARK: - Unit Tests

#if DEBUG
import XCTest
@testable import VisitingCardScanner

final class ValidatorTests: XCTestCase {
    private let validator = Validator()

    // MARK: - Phone Tests

    func testValidPhone_10digit() {
        XCTAssertEqual(validator.validatePhone("9876543210"), "+919876543210")
    }

    func testValidPhone_E164() {
        XCTAssertEqual(validator.validatePhone("+919876543210"), "+919876543210")
    }

    func testValidPhone_formatted() {
        XCTAssertNotNil(validator.validatePhone("+91 98765 43210"))
    }

    func testInvalidPhone_tooShort() {
        XCTAssertNil(validator.validatePhone("12345"))
    }

    // MARK: - Email Tests

    func testValidEmail() {
        XCTAssertEqual(validator.validateEmail("test@example.com"), "test@example.com")
    }

    func testValidEmail_subDomain() {
        XCTAssertEqual(validator.validateEmail("user@mail.company.co.in"), "user@mail.company.co.in")
    }

    func testInvalidEmail_noAt() {
        XCTAssertNil(validator.validateEmail("notanemail.com"))
    }

    func testInvalidEmail_noTLD() {
        XCTAssertNil(validator.validateEmail("user@company"))
    }

    // MARK: - GSTIN Tests

    func testValidGSTIN() {
        XCTAssertEqual(validator.validateGSTIN("27AAECS1234F1Z5"), "27AAECS1234F1Z5")
    }

    func testInvalidGSTIN_wrongLength() {
        XCTAssertNil(validator.validateGSTIN("27AAECS1234F1Z"))
    }

    func testInvalidGSTIN_invalidStateCode() {
        XCTAssertNil(validator.validateGSTIN("99AAECS1234F1Z5"))
    }

    // MARK: - PAN Tests

    func testValidPAN() {
        XCTAssertEqual(validator.validatePAN("AAECS1234F"), "AAECS1234F")
    }

    func testInvalidPAN_wrongFormat() {
        XCTAssertNil(validator.validatePAN("1AECS1234F"))
    }

    // MARK: - TAN Tests

    func testValidTAN() {
        XCTAssertEqual(validator.validateTAN("BLRJ12345D"), "BLRJ12345D")
    }

    func testInvalidTAN_wrongLength() {
        XCTAssertNil(validator.validateTAN("BLR12345D"))
    }

    // MARK: - CIN Tests

    func testValidCIN() {
        XCTAssertEqual(validator.validateCIN("L74999MH2005PTC153834"), "L74999MH2005PTC153834")
    }

    func testInvalidCIN_wrongLength() {
        XCTAssertNil(validator.validateCIN("L74999MH2005PTC15383"))
    }

    // MARK: - IEC Tests

    func testValidIEC() {
        XCTAssertEqual(validator.validateIEC("0312012345"), "0312012345")
    }

    func testInvalidIEC_letters() {
        XCTAssertNil(validator.validateIEC("031201234A"))
    }
}

final class EntityExtractorTests: XCTestCase {
    private let extractor = EntityExtractor()
    private let validator = Validator()

    func testExtractFromStandardCard() {
        let text = MockData.sampleOCRTexts["standard_card"]!
        let card = extractor.extract(from: text)
        let validated = validator.validate(card: card)

        XCTAssertEqual(validated.gstin, "27AAECS1234F1Z5")
        XCTAssertEqual(validated.pan, "AAECS1234F")
        XCTAssertEqual(validated.cin_llpin, "L74999MH2005PTC153834")
        XCTAssertEqual(validated.iec, "0312012345")
        XCTAssertFalse(validated.phone_numbers.isEmpty)
        XCTAssertFalse(validated.emails.isEmpty)
    }

    func testExtractFromMinimalCard() {
        let text = MockData.sampleOCRTexts["minimal_card"]!
        let card = extractor.extract(from: text)
        let validated = validator.validate(card: card)

        XCTAssertNotNil(validated.name)
        XCTAssertFalse(validated.phone_numbers.isEmpty)
        XCTAssertFalse(validated.emails.isEmpty)
    }

    func testMaxTwoPhones() {
        let text = """
        +91 98765 43210
        +91 87654 32109
        +91 76543 21098
        """
        let card = extractor.extract(from: text)
        XCTAssertLessThanOrEqual(card.phone_numbers.count, 2)
    }

    func testMaxTwoEmails() {
        let text = """
        a@example.com
        b@example.com
        c@example.com
        """
        let card = extractor.extract(from: text)
        XCTAssertLessThanOrEqual(card.emails.count, 2)
    }
}

final class PipelineTests: XCTestCase {

    @MainActor
    func testPipelineWithMockImage() async throws {
        // Create a test image with text rendered on it
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 300))
        let image = renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 600, height: 300))
            let text = MockData.sampleOCRTexts["minimal_card"]!
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 18),
                .foregroundColor: UIColor.black
            ]
            text.draw(at: CGPoint(x: 20, y: 20), withAttributes: attrs)
        }

        // Should complete without throwing
        let result = try await CardProcessingPipeline.shared.process(image: image)
        XCTAssertFalse(result.rawOCRText.isEmpty)
    }
}
#endif
