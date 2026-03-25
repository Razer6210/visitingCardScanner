//
//  MockData.swift
//  VisitingCardScanner
//
//  Created by Razer on 17/03/26.
//

import UIKit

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
