import XCTest
@testable import RedactoConsentSDK

final class PrivacyCenterPhoneParityTests: XCTestCase {
    private var savedLanguage = "en"

    override func setUp() {
        super.setUp()
        savedLanguage = PCStrings.currentLanguage
        PCStrings.currentLanguage = "en"
    }

    override func tearDown() {
        PCStrings.currentLanguage = savedLanguage
        super.tearDown()
    }

    private func ago(_ seconds: TimeInterval, now: Date) -> String {
        DayjsRelative.bucket(from: now.addingTimeInterval(-seconds), to: now).english
    }

    func testRelativeTimeReadsAsDayjsFromNow() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(ago(5, now: now), "a few seconds ago")
        XCTAssertEqual(ago(44, now: now), "a few seconds ago")
        XCTAssertEqual(ago(60, now: now), "a minute ago")
        XCTAssertEqual(ago(5 * 60, now: now), "5 minutes ago")
        XCTAssertEqual(ago(50 * 60, now: now), "an hour ago")
        XCTAssertEqual(ago(3 * 3600, now: now), "3 hours ago")
        XCTAssertEqual(ago(30 * 3600, now: now), "a day ago")
        XCTAssertEqual(ago(2 * 86400, now: now), "2 days ago")
        XCTAssertEqual(ago(40 * 86400, now: now), "a month ago")
        XCTAssertEqual(ago(400 * 86400, now: now), "a year ago")
        XCTAssertEqual(DayjsRelative.bucket(from: now.addingTimeInterval(3 * 86400), to: now).english, "in 3 days")
    }

    func testRelativeTimeFormatsAnISOTimestamp() {
        let now = Date()
        let iso = PrivacyCenterDateFormatters.iso8601NoFraction.string(from: now.addingTimeInterval(-10))
        XCTAssertEqual(PrivacyCenterDateFormatters.relativeTime(iso, now: now), "a few seconds ago")
    }

    func testValidTillHasATwoDigitDayInEveryLanguage() {
        XCTAssertEqual(PrivacyCenterDateFormatters.formatValidTill("2026-12-07T10:30:00"), "Dec 07, 2026")
        PCStrings.currentLanguage = "hi"
        XCTAssertEqual(PrivacyCenterDateFormatters.formatValidTill("2026-12-07T10:30:00"), "Dec 07, 2026")
        XCTAssertEqual(PrivacyCenterDateFormatters.formatValidTill(nil), "-")
    }

    func testHindiDatesUseDayjsMonthsAndEnglishMeridiem() {
        let previous = PCStrings.currentLanguage
        defer { PCStrings.currentLanguage = previous }
        PCStrings.currentLanguage = "hi"
        // React: dayjs('hi').format('MMM D, YYYY') and 'h:mm A'.
        XCTAssertEqual(PrivacyCenterDateFormatters.formatDateBulletTime("2026-12-07T15:12:00"), "दिस. 7, 2026 • 3:12 PM")
        PCStrings.currentLanguage = "en"
        XCTAssertEqual(PrivacyCenterDateFormatters.formatDateBulletTime("2026-12-07T15:12:00"), "Dec 7, 2026 • 3:12 PM")
    }

    func testActivityTimeAgoKeepsReactsCapitalisedJustNow() {
        let now = Date()
        let iso = PrivacyCenterDateFormatters.iso8601NoFraction.string(from: now)
        XCTAssertEqual(PrivacyCenterDateFormatters.timeAgo(iso, now: now), "Just now")
    }

    func testReceiptProductInitialsAreTheFirstTwoLettersOrDigits() {
        XCTAssertEqual(ReceiptListScreen.productInitials("Website"), "WE")
        XCTAssertEqual(ReceiptListScreen.productInitials("Mobile App"), "MO")
        XCTAssertEqual(ReceiptListScreen.productInitials("--"), "?")
    }

    func testTheAccountMenuHeadingIsPrivacyCenter() {
        XCTAssertEqual(PCStrings.privacyCenter, "Privacy Center")
    }

    func testTheLanguagePillShowsTheShortCode() {
        XCTAssertEqual(PCLanguagePill.shortCode("en"), "EN")
        XCTAssertEqual(PCLanguagePill.shortCode("mni-Mtei"), "MNI")
    }

    func testTheButtonVariantsAHostSwitchesOverAreUnchanged() {
        let names = [PCButtonVariant.primary, .outline, .ghost, .destructive].map { variant -> String in
            switch variant {
            case .primary: return "primary"
            case .outline: return "outline"
            case .ghost: return "ghost"
            case .destructive: return "destructive"
            }
        }
        XCTAssertEqual(names, ["primary", "outline", "ghost", "destructive"])
        XCTAssertEqual(PCButtonPaint(.outline), .outline)
    }

    func testTheAvatarShowsTheBrandsTwoInitialsAndThePersonsFirstLetter() {
        XCTAssertEqual(PCAvatar.brandInitials("Redacto India"), "RI")
        XCTAssertEqual(PCAvatar.accountInitial(contact: "ios.qa@example.com", orgUserId: nil, brand: "Redacto India"), "I")
        XCTAssertEqual(PCAvatar.accountInitial(contact: nil, orgUserId: nil, brand: "Redacto India"), "RI")
    }
}
