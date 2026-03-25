# VisitingCardScanner — Production Swift Pipeline

A fully on-device visiting card OCR + structured data extraction pipeline for iOS.

## Architecture Overview

```
Input Image
    │
    ▼
┌─────────────────────┐
│  ImagePreprocessor  │  CoreImage: perspective correction, denoise, contrast
└─────────┬───────────┘
          │
    ▼
┌─────────────────────┐
│    OCRService       │  Vision: VNRecognizeTextRequest (.accurate, multi-lang)
└─────────┬───────────┘
          │ raw text lines
    ▼
┌─────────────────────┐
│  EntityExtractor    │  3A: Rule-based (NSDataDetector + Regex + Heuristics)
│  (Rule-Based)       │  3B: NLP (NLTagger — person/org named entities)
└─────────┬───────────┘
          │
    ▼ (if fields missing)
┌─────────────────────┐
│  LLMFallbackService │  Apple Intelligence (iOS 18.1+) or CoreML model
└─────────┬───────────┘
          │
    ▼
┌─────────────────────┐
│     Validator       │  Strict field validation → null on failure
└─────────┬───────────┘
          │
    ▼
┌─────────────────────┐
│   SellerCard JSON   │  Final structured output
└─────────────────────┘
```

## File Structure

```
VisitingCardScanner/
├── Sources/
│   ├── App/
│   │   └── VisitingCardScannerApp.swift      # @main entry point
│   ├── Pipeline/
│   │   ├── CardProcessingPipeline.swift      # Orchestration + SellerCard schema
│   │   ├── ImagePreprocessor.swift           # CoreImage preprocessing
│   │   ├── OCRService.swift                  # Vision OCR
│   │   ├── EntityExtractor.swift             # Rule-based + NLP extraction
│   │   ├── Validator.swift                   # Strict validation
│   │   └── LLMFallbackService.swift          # On-device LLM fallback
│   ├── UI/
│   │   ├── CardScannerView.swift             # Entry screen + camera/gallery
│   │   └── CardResultsView.swift             # Results display (read-only)
│   └── Tests/
│       └── MockDataAndTests.swift            # Mock data + XCTest suite
```

## Output Schema

```json
{
  "name":          "Rajesh Kumar Sharma",
  "company_name":  "SHARMA GLOBAL SOLUTIONS PVT. LTD.",
  "phone_numbers": ["+912223456789", "+919876543210"],
  "emails":        ["rajesh@sharmaglobal.com"],
  "address":       "123, Business Park, Andheri East, Mumbai - 400069",
  "gstin":         "27AAECS1234F1Z5",
  "pan":           "AAECS1234F",
  "tan":           null,
  "cin_llpin":     "L74999MH2005PTC153834",
  "iec":           "0312012345",
  "website":       "https://www.sharmaglobal.com"
}
```

## Validation Rules

| Field         | Validation Rule                                              |
|---------------|--------------------------------------------------------------|
| phone_numbers | E.164 format; 7–15 digits; auto-prefix +91 for 10-digit IN  |
| emails        | RFC 5322 simplified regex                                    |
| gstin         | 15-char: `\d{2}[A-Z]{5}\d{4}[A-Z][A-Z\d]Z[A-Z\d]`         |
| pan           | `[A-Z]{5}\d{4}[A-Z]`                                        |
| tan           | `[A-Z]{4}\d{5}[A-Z]`                                        |
| cin_llpin     | 21-char: `[LU]\d{5}[A-Z]{2}\d{4}[A-Z]{3}\d{6}`             |
| iec           | exactly 10 numeric digits                                    |
| website       | must parse as valid URL with host+TLD                        |

## Performance

- Target: ≤ 3 seconds per image on iPhone 13+
- No network calls — fully on-device
- Sequential processing for multi-image batches
- LLM only loaded if fallback is triggered (lazy)

## Requirements

- **iOS 17.0+** (minimum)
- **iOS 18.1+** for Apple Intelligence fallback
- Xcode 16+
- No third-party dependencies

## Info.plist Keys Required

```xml
<key>NSCameraUsageDescription</key>
<string>Used to capture visiting card images for data extraction.</string>

<key>NSPhotoLibraryUsageDescription</key>
<string>Used to select visiting card images from your photo library.</string>
```

## Running Tests

```swift
// In Xcode: Product → Test (⌘U)
// Tests are in MockDataAndTests.swift under #if DEBUG guard
```

## Demo Tips

1. Use `MockData.sampleOCRTexts` for testing without a real card
2. All fields show "Not Found" gracefully in UI when null
3. Processing time badge shows in card header
4. "AI Enhanced" badge shows when LLM fallback was used
5. Share button exports clean JSON via system share sheet
