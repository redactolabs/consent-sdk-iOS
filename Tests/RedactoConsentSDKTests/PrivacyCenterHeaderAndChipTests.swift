import XCTest
@testable import RedactoConsentSDK

final class PrivacyCenterHeaderAndChipTests: XCTestCase {
    private let orgUserId = "04a1c2d3-0000-4000-8000-000000000001"

    func testTheAccountLetterPrefersTheFirstName() {
        XCTAssertEqual(PCAvatar.accountInitial(firstName: "Yoga", contact: "anu@example.test", orgUserId: orgUserId, brand: "Acme"), "Y")
    }

    func testTheAccountLetterSkipsPunctuationInTheName() {
        XCTAssertEqual(PCAvatar.accountInitial(firstName: "(Ravi)", contact: nil, orgUserId: nil, brand: "Acme"), "R")
    }

    func testWithoutANameTheAccountLetterComesFromTheContact() {
        XCTAssertEqual(PCAvatar.accountInitial(firstName: nil, contact: "yoga@example.test", orgUserId: orgUserId, brand: "Acme"), "Y")
        XCTAssertEqual(PCAvatar.accountInitial(firstName: "  ", contact: "+919876543210", orgUserId: orgUserId, brand: "Acme"), "9")
    }

    func testAContactThatIsOnlyTheOrgUserIdFallsBackToTheBrand() {
        XCTAssertEqual(PCAvatar.accountInitial(firstName: nil, contact: orgUserId, orgUserId: orgUserId, brand: "Acme"), "A")
    }

    func testAPaddedCopyOfTheOrgUserIdIsStillNotUsed() {
        XCTAssertEqual(PCAvatar.accountInitial(firstName: nil, contact: " \(orgUserId) ", orgUserId: orgUserId, brand: "Acme"), "A")
    }

    func testWithNothingKnownTheAccountLetterIsAQuestionMark() {
        XCTAssertEqual(PCAvatar.accountInitial(firstName: nil, contact: nil, orgUserId: nil, brand: ""), "?")
    }

    func testCaseListChipsFollowAndroidsBadgeStatus() {
        XCTAssertEqual(caseListStatusVariant("INITIATED"), .secondary)
        XCTAssertEqual(caseListStatusVariant("APPROVED"), .success)
        for status in ["SUSPENDED", "WITHDRAWN", "FAILED"] {
            XCTAssertEqual(caseListStatusVariant(status), .error, status)
        }
        for status in ["PENDING", "IN_PROGRESS", "INPROGRESS"] {
            XCTAssertEqual(caseListStatusVariant(status), .warning, status)
        }
        XCTAssertEqual(caseListStatusVariant("SOMETHING_NEW"), .secondary)
    }
}
