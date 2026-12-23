import XCTest
@testable import RedactoConsentSDK

final class PrivacyCenterHeaderAndChipTests: XCTestCase {
    private let orgUserId = "04a1c2d3-0000-4000-8000-000000000001"

    func testTheAccountLetterComesFromTheContactHandle() {
        XCTAssertEqual(PCAvatar.accountInitial(contact: "e2e-user@example.test", brand: "Acme"), "E")
        XCTAssertEqual(PCAvatar.accountInitial(contact: "yoga@example.test", brand: "Acme"), "Y")
        XCTAssertEqual(PCAvatar.accountInitial(contact: "+919876543210", brand: "Acme"), "9")
    }

    func testAnIdOnlyLoginTakesTheLetterFromItsId() {
        // React's UserMenu: an ID-only login's contact is its org_user_id, and
        // the letter is that ID's first character, not the brand's.
        XCTAssertEqual(PCAvatar.accountInitial(contact: orgUserId, brand: "Acme"), "0")
        XCTAssertEqual(PCAvatar.accountInitial(contact: "ACC-12345", brand: "Acme"), "A")
        XCTAssertEqual(PCAvatar.accountInitial(contact: "member_7781", brand: "Acme"), "M")
        XCTAssertEqual(PCAvatar.accountInitial(contact: "cust42", brand: "Acme"), "C")
    }

    func testAnOrgUserIdThatIsAnEmailIsThePersonsContact() {
        XCTAssertEqual(PCAvatar.accountInitial(contact: "e2e-user@example.test", brand: "Acme"), "E")
    }

    func testTheMenuShowsTheContactEvenWhenItIsTheOrgUserId() {
        // React's UserMenu: the contact (here the org_user_id fallback), then "User ID: …".
        XCTAssertEqual(PCAvatar.menuContact(orgUserId), orgUserId)
        XCTAssertEqual(PCAvatar.menuContact(" user@example.test "), "user@example.test")
        XCTAssertNil(PCAvatar.menuContact("  "))
        XCTAssertNil(PCAvatar.menuContact(nil))
    }

    func testAPaddedContactIsTrimmedBeforeTakingTheLetter() {
        XCTAssertEqual(PCAvatar.accountInitial(contact: " acc-12345 ", brand: "Acme Corp"), "A")
    }

    func testWithNoContactTheAccountLetterIsTheBrandsInitials() {
        XCTAssertEqual(PCAvatar.accountInitial(contact: nil, brand: "Acme Corp"), "AC")
        XCTAssertEqual(PCAvatar.accountInitial(contact: "   ", brand: "Acme Corp"), "AC")
    }

    func testWithNothingKnownTheAccountLetterIsAQuestionMark() {
        XCTAssertEqual(PCAvatar.accountInitial(contact: nil, brand: ""), "?")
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
