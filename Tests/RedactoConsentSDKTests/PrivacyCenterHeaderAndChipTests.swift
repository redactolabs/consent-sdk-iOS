import XCTest
@testable import RedactoConsentSDK

final class PrivacyCenterHeaderAndChipTests: XCTestCase {
    private let orgUserId = "04a1c2d3-0000-4000-8000-000000000001"

    func testTheAccountLetterComesFromTheContactHandle() {
        XCTAssertEqual(PCAvatar.accountInitial(contact: "e2e-user@example.test", orgUserId: orgUserId, brand: "Acme"), "E")
        XCTAssertEqual(PCAvatar.accountInitial(contact: "yoga@example.test", orgUserId: orgUserId, brand: "Acme"), "Y")
        XCTAssertEqual(PCAvatar.accountInitial(contact: "+919876543210", orgUserId: orgUserId, brand: "Acme"), "9")
    }

    func testAContactThatIsOnlyTheOrgUserIdFallsBackToTheBrand() {
        XCTAssertEqual(PCAvatar.accountInitial(contact: orgUserId, orgUserId: orgUserId, brand: "Acme"), "A")
    }

    func testAnOrgUserIdThatIsAnEmailIsThePersonsContact() {
        let email = "e2e-user@example.test"
        XCTAssertEqual(PCAvatar.accountInitial(contact: email, orgUserId: email, brand: "Acme"), "E")
        XCTAssertEqual(PCAvatar.displayContact(email, orgUserId: email), email)
        XCTAssertNil(PCAvatar.displayContact(orgUserId, orgUserId: orgUserId))
    }

    func testTheMenuShowsTheContactEvenWhenItIsTheOrgUserId() {
        // React's UserMenu: the contact (here the org_user_id fallback), then "User ID: …".
        XCTAssertEqual(PCAvatar.menuContact(orgUserId), orgUserId)
        XCTAssertEqual(PCAvatar.menuContact(" user@example.test "), "user@example.test")
        XCTAssertNil(PCAvatar.menuContact("  "))
        XCTAssertNil(PCAvatar.menuContact(nil))
    }

    func testAPaddedCopyOfTheOrgUserIdIsStillNotUsed() {
        XCTAssertEqual(PCAvatar.accountInitial(contact: " \(orgUserId) ", orgUserId: orgUserId, brand: "Acme Corp"), "AC")
    }

    func testWithNothingKnownTheAccountLetterIsAQuestionMark() {
        XCTAssertEqual(PCAvatar.accountInitial(contact: nil, orgUserId: nil, brand: ""), "?")
    }

    func testCaseListChipsFollowReactsCaseStatusVariant() {
        XCTAssertEqual(caseStatusVariant("INITIATED"), .info)
        XCTAssertEqual(caseStatusVariant("COMPLETED"), .success)
        for status in ["REJECTED", "DECLINED"] {
            XCTAssertEqual(caseStatusVariant(status), .error, status)
        }
        for status in ["PROCESSING", "IN_PROGRESS", "EXPIRED"] {
            XCTAssertEqual(caseStatusVariant(status), .warning, status)
        }
        XCTAssertEqual(caseStatusVariant("SOMETHING_NEW"), .secondary)
    }
}
