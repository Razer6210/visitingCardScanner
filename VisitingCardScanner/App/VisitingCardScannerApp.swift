//
//  VisitingCardScannerApp.swift
//  VisitingCardScanner
//
//  Created by Razer on 17/03/26.
//

import SwiftUI

@main
struct VisitingCardScannerApp: App {
    var body: some Scene {
        WindowGroup {
            CardScannerView()
        }
    }
}

/*
 =====================================================================
 REQUIRED Info.plist keys — add these to your project's Info.plist:
 =====================================================================

 <!-- Camera access -->
 <key>NSCameraUsageDescription</key>
 <string>Used to capture visiting card images for data extraction.</string>

 <!-- Photo library access -->
 <key>NSPhotoLibraryUsageDescription</key>
 <string>Used to select visiting card images from your photo library.</string>

 =====================================================================
 REQUIRED Xcode Capabilities:
 =====================================================================
 - Enable "Vision" framework (automatic — no separate entitlement needed)
 - Enable "NaturalLanguage" framework (automatic)
 - Enable "CoreImage" framework (automatic)
 - For Apple Intelligence (iOS 18.1+): No separate entitlement needed;
   FoundationModels.framework is available automatically on eligible devices.

 =====================================================================
 MINIMUM DEPLOYMENT TARGET: iOS 17.0
 (iOS 18.1+ for Apple Intelligence LLM fallback)
 =====================================================================

 =====================================================================
 SWIFT PACKAGE DEPENDENCIES: None — fully uses Apple frameworks
 =====================================================================
 */
