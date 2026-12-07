import SwiftUI
import UIKit
import XCTest
@testable import RedactoConsentSDK

final class PrivacyCenterThemeFontTests: XCTestCase {
    private func theme(family: String?, textScale: CGFloat = 1) -> PrivacyCenterTheme {
        var theme = PrivacyCenterTheme.light
        theme.fontFamily = family
        theme.textScale = textScale
        return theme
    }

    func testAHostFontIsMeasuredAtTheWeightItIsDrawnAt() {
        let host = theme(family: "Helvetica Neue")
        let regular = host.uiFont(size: 13)
        let bold = host.uiFont(size: 13, weight: .bold)
        XCTAssertEqual(regular.familyName, "Helvetica Neue")
        XCTAssertEqual(bold.familyName, "Helvetica Neue")
        XCTAssertFalse(regular.fontDescriptor.symbolicTraits.contains(.traitBold))
        XCTAssertTrue(bold.fontDescriptor.symbolicTraits.contains(.traitBold))
    }

    func testTheWidestWordGrowsWithTheWeightInAHostFont() {
        let host = theme(family: "Helvetica Neue")
        // Letters, not digits: a font's digits often keep one width at every weight.
        let words = ["Consent", "Processing"]
        XCTAssertGreaterThan(
            host.widestWord(words, size: 20, weight: .bold),
            host.widestWord(words, size: 20)
        )
    }

    func testMeasuredFontsFollowTheTextScale() {
        XCTAssertEqual(theme(family: "Helvetica Neue", textScale: 2).uiFont(size: 13).pointSize, 26, accuracy: 0.01)
        XCTAssertEqual(theme(family: nil, textScale: 2).uiFont(size: 13).pointSize, 26, accuracy: 0.01)
    }

    func testSwiftUIWeightsMapToUIKitWeights() {
        XCTAssertEqual(PrivacyCenterTheme.uiFontWeight(.regular), .regular)
        XCTAssertEqual(PrivacyCenterTheme.uiFontWeight(.medium), .medium)
        XCTAssertEqual(PrivacyCenterTheme.uiFontWeight(.semibold), .semibold)
        XCTAssertEqual(PrivacyCenterTheme.uiFontWeight(.bold), .bold)
    }
}
