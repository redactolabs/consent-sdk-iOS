import SwiftUI
import XCTest
@testable import RedactoConsentSDK

/// The required asterisk follows an Urdu label on a left-to-right screen, as React's page shows it.
final class PCRequiredLabelTests: XCTestCase {
    private let mark = PCRequiredLabel.leftToRightMark

    func testUrduLabelOnLeftToRightScreenGetsTheMark() {
        XCTAssertEqual(PCRequiredLabel.prefix(for: "رابطہ", isRequired: true, layoutDirection: .leftToRight), mark)
    }

    func testRightToLeftScreenKeepsTheLabelAsIs() {
        XCTAssertEqual(PCRequiredLabel.prefix(for: "رابطہ", isRequired: true, layoutDirection: .rightToLeft), "")
    }

    func testLeftToRightLabelsAreUnchanged() {
        XCTAssertEqual(PCRequiredLabel.prefix(for: "Contact", isRequired: true, layoutDirection: .leftToRight), "")
        XCTAssertEqual(PCRequiredLabel.prefix(for: "संपर्क", isRequired: true, layoutDirection: .leftToRight), "")
    }

    func testOptionalLabelsAreUnchanged() {
        XCTAssertEqual(PCRequiredLabel.prefix(for: "رابطہ", isRequired: false, layoutDirection: .leftToRight), "")
    }

    func testDirectionComesFromTheFirstLetter() {
        XCTAssertTrue(PCRequiredLabel.startsRightToLeft("1. درخواست"))
        XCTAssertTrue(PCRequiredLabel.startsRightToLeft("עברית"))
        XCTAssertFalse(PCRequiredLabel.startsRightToLeft("CASE درخواست"))
        XCTAssertFalse(PCRequiredLabel.startsRightToLeft("123"))
        XCTAssertFalse(PCRequiredLabel.startsRightToLeft(""))
    }
}
