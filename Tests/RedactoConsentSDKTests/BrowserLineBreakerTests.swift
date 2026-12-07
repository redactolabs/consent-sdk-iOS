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
}
