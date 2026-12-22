import XCTest
@testable import RedactoConsentSDK

final class PCBrandMarkTests: XCTestCase {
    private let logo = "https://cdn.example.test/logo.png"
    private let icon = "https://cdn.example.test/icon.png"

    func testTheWorkspaceLogoWinsOverItsIcon() {
        XCTAssertEqual(PCBrandMark.resolve(logoUrl: logo, iconUrl: icon), .logo(URL(string: logo)!))
    }

    func testTheIconDrawsWhenThereIsNoLogo() {
        XCTAssertEqual(PCBrandMark.resolve(logoUrl: nil, iconUrl: icon), .icon(URL(string: icon)!))
    }

    func testInitialsDrawWithNeitherImage() {
        XCTAssertEqual(PCBrandMark.resolve(logoUrl: nil, iconUrl: nil), .initials)
    }

    /// React's image avatar: fitted 3px inside the ring, then cut to the circle.
    func testTheImageSitsThreePointsInsideTheRing() {
        XCTAssertEqual(PCLogoAvatar.imageSide(for: 32), 26)
        XCTAssertEqual(PCLogoAvatar.imageSide(for: 48), 42)
        XCTAssertEqual(PCLogoAvatar.imageSide(for: 4), 0)
    }
}
