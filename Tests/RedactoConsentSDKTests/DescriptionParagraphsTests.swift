import UIKit
import XCTest
@testable import RedactoConsentSDK

/// What the blank lines of a purpose's description and additional information
/// draw as, ported from the React Native SDK's descriptionSpacing.test.ts.
@MainActor
final class DescriptionParagraphsTests: XCTestCase {
    private static let text = "\n  \nFirst line\nSecond line\n\n \n\t\nThird line\n\nFourth line\n \n"

    func testFullKeepsTheTextWholeBlankLinesAndAll() {
        XCTAssertEqual(DescriptionParagraphs.blocks(Self.text, blankLines: .full), [Self.text])
    }

    func testHalfSplitsAtEachRunOfBlankLinesDroppingThoseAtEitherEnd() {
        XCTAssertEqual(
            DescriptionParagraphs.blocks(Self.text, blankLines: .half),
            ["First line\nSecond line", "Third line", "Fourth line"]
        )
    }

    func testHideJoinsTheLinesLeftWithOrdinaryLineBreaks() {
        XCTAssertEqual(
            DescriptionParagraphs.blocks(Self.text, blankLines: .hide),
            ["First line\nSecond line\nThird line\nFourth line"]
        )
    }

    func testSingleLineBreaksAndBulletLinesStayAsTheyAre() {
        let bulleted = "We use it to:\n• deliver\n• bill"
        XCTAssertEqual(DescriptionParagraphs.blocks(bulleted, blankLines: .half), [bulleted])
        XCTAssertEqual(DescriptionParagraphs.blocks(bulleted, blankLines: .hide), [bulleted])
    }

    func testWindowsAndOldMacLineEndingsAreLineBreaks() {
        XCTAssertEqual(DescriptionParagraphs.blocks("One\r\n\r\nTwo\r\rThree", blankLines: .half), ["One", "Two", "Three"])
        XCTAssertEqual(DescriptionParagraphs.blocks("One\r\n\r\nTwo", blankLines: .hide), ["One\nTwo"])
    }

    func testTheSpacesInsideALineWithTextStay() {
        XCTAssertEqual(DescriptionParagraphs.blocks("  indented \n\nnext", blankLines: .half), ["  indented ", "next"])
    }

    func testNothingIsLeftOfATextThatIsOnlyBlankLines() {
        XCTAssertEqual(DescriptionParagraphs.blocks(" \n\n", blankLines: .half), [])
        XCTAssertEqual(DescriptionParagraphs.blocks(" \n\n", blankLines: .hide), [""])
        XCTAssertEqual(DescriptionParagraphs.blocks("", blankLines: .half), [])
    }

    /// Baseline to baseline, two paragraphs sit a line and a half apart: half
    /// a line on top of the gap an ordinary line break leaves.
    func testHalfSetsTheParagraphsHalfALineFurtherApartThanTwoLines() {
        let size: CGFloat = 12
        let face = UIFont.systemFont(ofSize: size)
        for spacing in [DescriptionLineSpacing.compact, .normal, .relaxed] {
            let lineHeight = spacing.lineHeight
            let between = NoticeParagraphs.spacing(size, family: nil, lineHeight: lineHeight)
            XCTAssertEqual(face.ascender - face.descender + between, size * lineHeight * 1.5, accuracy: 0.001, "\(spacing)")
        }
    }
}
