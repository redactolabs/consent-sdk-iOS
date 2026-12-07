import XCTest
@testable import RedactoConsentSDK

final class BrowserLineBreakerTests: XCTestCase {
    private let font = UIFont(name: "ArialMT", size: 13)!

    func testBreaksGreedilyLikeABrowserLeavingTheLastWordAlone() {
        let text = AttributedString("To connect with the DPO for any other queries Click here")
        let wrapped = BrowserLineBreaker.wrap(text, font: font, width: 311.5)
        XCTAssertEqual(String(wrapped.characters), "To connect with the DPO for any other queries Click\nhere")
    }

    func testTheBrokenLinkKeepsItsTarget() {
        var text = AttributedString("To connect with the DPO for any other queries ")
        var link = AttributedString("Click here")
        link.link = URL(string: "mailto:dpo@example.com")
        text.append(link)
        let wrapped = BrowserLineBreaker.wrap(text, font: font, width: 311.5)
        let here = wrapped.range(of: "here")!
        XCTAssertEqual(wrapped[here].link, URL(string: "mailto:dpo@example.com"))
        XCTAssertEqual(String(wrapped.characters), "To connect with the DPO for any other queries Click\nhere")
    }

    func testTextThatFitsIsUnchanged() {
        let text = AttributedString("Short line")
        XCTAssertEqual(String(BrowserLineBreaker.wrap(text, font: font, width: 300).characters), "Short line")
    }

    func testABoldTitleKeepsAsManyWordsOnItsFirstLineAsTheBrowser() {
        let bold = UIFont.systemFont(ofSize: 18, weight: .bold)
        let firstLine = ("Activating your mobile" as NSString).size(withAttributes: [.font: bold, .kern: 0.2]).width
        let wrapped = BrowserLineBreaker.wrap(
            AttributedString("Activating your mobile connection"), font: bold, width: firstLine + 2, tracking: 0.2
        )
        XCTAssertEqual(String(wrapped.characters), "Activating your mobile\nconnection")
    }

    func testLetterSpacingCountsTowardsTheLine() {
        let regular = UIFont.systemFont(ofSize: 18)
        let plain = ("Activating your mobile" as NSString).size(withAttributes: [.font: regular]).width
        let wrapped = BrowserLineBreaker.wrap(
            AttributedString("Activating your mobile connection"), font: regular, width: plain + 2, tracking: 1
        )
        XCTAssertEqual(String(wrapped.characters), "Activating your\nmobile connection")
    }
}
