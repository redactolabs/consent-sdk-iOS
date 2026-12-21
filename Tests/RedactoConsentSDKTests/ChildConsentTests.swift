import XCTest
@testable import RedactoConsentSDK

/// Port of React's `utils/childConsent.test.ts`, plus the ledger calls the
/// guardian-invite flow makes.
final class ChildConsentTests: XCTestCase {
    private let valid = ChildConsentFormData(
        childName: "Aarav",
        dateOfBirth: "2014-05-20",
        guardianName: "Priya"
    )

    private static func token(_ claims: [String: Any]) -> String {
        PCFixtures.jwt(claims)
    }

    private static func instant(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso)!
    }

    // MARK: - todayIST

    func testTodayIsTheAsiaKolkataDateWhichTurnsOverFiveAndAHalfHoursBeforeUTC() {
        XCTAssertEqual(ChildConsent.todayIST(now: Self.instant("2026-12-09T18:29:00Z")), "2026-12-09")
        XCTAssertEqual(ChildConsent.todayIST(now: Self.instant("2026-12-09T18:30:00Z")), "2026-12-10")
    }

    func testTheDatePickerReadsAndWritesTheSameISTCalendarDay() throws {
        let date = try XCTUnwrap(ChildConsent.istDate(from: "2014-05-20"))
        XCTAssertEqual(ChildConsent.istIsoDate(date), "2014-05-20")
        XCTAssertNil(ChildConsent.istDate(from: ""))
    }

    // MARK: - isAdultOn

    func testTheEighteenthBirthdayItselfCountsAsAdult() {
        XCTAssertTrue(ChildConsent.isAdultOn("2008-12-09", today: "2026-12-09"))
        XCTAssertFalse(ChildConsent.isAdultOn("2008-12-10", today: "2026-12-09"))
    }

    func testA29FebruaryBirthdayMovesTo1MarchInANonLeapYear() {
        XCTAssertEqual(ChildConsent.adulthoodDate("2008-02-29"), "2026-03-01")
        XCTAssertFalse(ChildConsent.isAdultOn("2008-02-29", today: "2026-02-28"))
        XCTAssertTrue(ChildConsent.isAdultOn("2008-02-29", today: "2026-03-01"))
    }

    // MARK: - validate

    func testACompleteFormIsAccepted() {
        XCTAssertEqual(ChildConsent.validate(valid, today: "2026-12-09"), [:])
    }

    func testWhitespaceCountsAsEmpty() {
        var form = valid
        form.childName = "  "
        form.guardianName = " "
        XCTAssertEqual(ChildConsent.validate(form, today: "2026-12-09"), [
            .childName: ChildConsentCopy.Errors.required,
            .guardianName: ChildConsentCopy.Errors.required,
        ])
    }

    func testAFutureDateOfBirthAndAnAdultOneAreRefused() {
        var future = valid
        future.dateOfBirth = "2026-12-10"
        XCTAssertEqual(ChildConsent.validate(future, today: "2026-12-09")[.dateOfBirth], ChildConsentCopy.Errors.dobFuture)
        var adult = valid
        adult.dateOfBirth = "2008-12-09"
        XCTAssertEqual(ChildConsent.validate(adult, today: "2026-12-09")[.dateOfBirth], ChildConsentCopy.Errors.dobAdult)
        var missing = valid
        missing.dateOfBirth = ""
        XCTAssertEqual(ChildConsent.validate(missing, today: "2026-12-09")[.dateOfBirth], ChildConsentCopy.Errors.required)
    }

    func testTheGuardianEmailMustBePlausible() {
        XCTAssertEqual(ChildConsent.guardianEmailError(" "), ChildConsentCopy.Errors.required)
        XCTAssertEqual(ChildConsent.guardianEmailError("priya"), ChildConsentCopy.Errors.email)
        XCTAssertNil(ChildConsent.guardianEmailError(" priya@example.com "))
    }

    // MARK: - inviteView

    private static func request(
        status: String = "guardian_invited",
        expiresAt: String = "2026-12-11T10:00:00Z",
        methods: [GuardianMethod]? = nil
    ) -> ChildConsentRequest {
        ChildConsentRequest(requestUuid: "request-1", noticeUuid: "notice-1", status: status, expiresAt: expiresAt, guardianMethods: methods)
    }

    private let before = instant("2026-12-11T09:59:59Z")
    private let at = instant("2026-12-11T10:00:00Z")

    func testEveryStatusBeforeTheGuardianDecidesWaits() {
        let viewOf = { (status: String) in ChildConsent.inviteView(for: Self.request(status: status), now: self.before) }
        XCTAssertEqual(viewOf("guardian_invited"), .waiting)
        XCTAssertEqual(viewOf("guardian_verified"), .waiting)
        XCTAssertEqual(viewOf("granted"), .granted)
        XCTAssertEqual(viewOf("expired"), .expired)
        XCTAssertEqual(viewOf("a_status_from_a_newer_ledger"), .waiting)
    }

    func testARequestWhoseTimeHasPassedReadsExpiredWhateverItsStatus() {
        XCTAssertEqual(ChildConsent.inviteView(for: Self.request(), now: at), .expired)
        XCTAssertEqual(ChildConsent.inviteView(for: Self.request(status: "guardian_verified"), now: at), .expired)
        XCTAssertEqual(ChildConsent.inviteView(for: Self.request(status: "granted"), now: at), .granted)
        XCTAssertEqual(ChildConsent.inviteView(for: Self.request(expiresAt: "not a date"), now: at), .waiting)
        XCTAssertFalse(ChildConsent.hasRunOut(Self.request(), now: before))
        XCTAssertTrue(ChildConsent.hasRunOut(Self.request(), now: at))
        XCTAssertFalse(ChildConsent.hasRunOut(Self.request(expiresAt: ""), now: at))
    }

    // MARK: - Guardian methods

    func testALedgerThatNamesNoMethodsReadsAsLinkOnly() {
        XCTAssertEqual(ChildConsent.guardianMethods(of: Self.request()), [.link])
        XCTAssertEqual(ChildConsent.guardianMethods(of: Self.request(methods: [])), [.link])
        XCTAssertEqual(ChildConsent.guardianMethods(of: Self.request(methods: [.onDevice])), [.onDevice])
    }

    func testAsksHowTheGuardianIsReachedOnlyWhenBothAreAllowed() {
        XCTAssertEqual(ChildConsent.stepAfterDetails([.link, .onDevice]), .method)
        XCTAssertEqual(ChildConsent.stepAfterDetails([.onDevice]), .handover)
        XCTAssertEqual(ChildConsent.stepAfterDetails([.link]), .link)
    }

    func testKeepsTheMethodsNamedEarlierWhenALaterReadLeavesThemOut() {
        let named = Self.request(methods: [.onDevice])
        let later = Self.request(status: "guardian_verifying")

        XCTAssertEqual(ChildConsent.withKnownMethods(later, known: named), later.withGuardianMethods([.onDevice]))
        XCTAssertEqual(ChildConsent.withKnownMethods(Self.request(methods: [.link]), known: named).guardianMethods, [.link])
        XCTAssertEqual(ChildConsent.withKnownMethods(later, known: Self.request()), later)
    }

    func testTheMethodsAndTheAttemptsMethodAreReadFromTheLedger() throws {
        let json = Data(#"{"request_uuid":"r","status":"awaiting_guardian_details","guardian_method":"on_device","guardian_methods":["link","on_device","carrier_pigeon"]}"#.utf8)
        let request = try JSONDecoder().decode(ChildConsentRequest.self, from: json)
        XCTAssertEqual(request.guardianMethods, [.link, .onDevice])
        XCTAssertEqual(request.guardianMethod, "on_device")
        let old = try JSONDecoder().decode(ChildConsentRequest.self, from: Data(#"{"request_uuid":"r"}"#.utf8))
        XCTAssertNil(old.guardianMethods)
    }

    // MARK: - guardianContact

    func testTellsAnEmailFromAMobileAndAddsIndiasCodeToABareNumber() {
        XCTAssertEqual(ChildConsent.guardianContact(from: " Priya@Example.com "), GuardianContact(channel: .email, contact: "priya@example.com"))
        XCTAssertEqual(ChildConsent.guardianContact(from: "98765 43210"), GuardianContact(channel: .sms, contact: "+919876543210"))
        XCTAssertEqual(ChildConsent.guardianContact(from: "+44 7700 900123"), GuardianContact(channel: .sms, contact: "+447700900123"))
    }

    func testRefusesAContactThatIsNeither() {
        XCTAssertNil(ChildConsent.guardianContact(from: ""))
        XCTAssertNil(ChildConsent.guardianContact(from: "12345"))
        XCTAssertNil(ChildConsent.guardianContact(from: "priya@"))
    }

    func testTheCodeKeepsSixDigitsAndNothingElse() {
        XCTAssertEqual(ChildConsent.guardianCode(from: "12 34 56"), "123456")
        XCTAssertEqual(ChildConsent.guardianCode(from: "65 43 21 9"), "654321")
        XCTAssertEqual(ChildConsent.guardianCode(from: "a1-2"), "12")
        XCTAssertEqual(ChildConsent.guardianCode(from: "١٢٣"), "")
    }

    // MARK: - Error copy

    private static func failure(_ status: Int) -> Error {
        RedactoAPIError.api(status: status, code: nil, message: "failed")
    }

    func testNamesAWrongAnExpiredAndARateLimitedCode() {
        let errors = ChildConsentCopy.Errors.self
        XCTAssertEqual(ChildConsent.codeCheckError(for: Self.failure(400)), errors.codeWrong)
        XCTAssertEqual(ChildConsent.codeCheckError(for: Self.failure(410)), errors.codeExpired)
        XCTAssertEqual(ChildConsent.codeCheckError(for: Self.failure(429)), errors.codeCheckLimit)
        XCTAssertEqual(ChildConsent.codeCheckError(for: URLError(.notConnectedToInternet)), errors.codeConfirm)
        XCTAssertEqual(ChildConsent.codeSendError(for: Self.failure(429)), errors.codeSendLimit)
        XCTAssertEqual(ChildConsent.codeSendError(for: Self.failure(503)), errors.codeSend)
    }

    func testTellsTooManyGuessesFromTooManySendsAndNeitherFromARestart() {
        let errors = ChildConsentCopy.Errors.self
        XCTAssertNotEqual(errors.codeCheckLimit, errors.codeSendLimit)
        for copy in [errors.codeCheckLimit, errors.codeSendLimit] {
            XCTAssertTrue(copy.contains("about an hour"))
            XCTAssertNil(copy.range(of: "start again", options: .caseInsensitive))
        }
    }

    func testSaysARequestIsAlreadyOpenWhenTheAgeGateAnswers409() {
        XCTAssertEqual(ChildConsent.ageGateError(for: Self.failure(409)), ChildConsentCopy.Errors.requestOpen)
        XCTAssertEqual(ChildConsent.ageGateError(for: Self.failure(500)), ChildConsentCopy.Errors.start)
        XCTAssertEqual(ChildConsent.ageGateError(for: URLError(.notConnectedToInternet)), ChildConsentCopy.Errors.start)
    }

    // MARK: - guardianTabUrl

    func testFlagsTheGuardianPageAsOpenedOnItsOwn() {
        XCTAssertEqual(
            ChildConsent.guardianTabUrl("https://app.example.test/consent/child-consent/tok"),
            "https://app.example.test/consent/child-consent/tok?handover=tab"
        )
        XCTAssertEqual(
            ChildConsent.guardianTabUrl("https://app.example.test/g?lang=hi"),
            "https://app.example.test/g?lang=hi&handover=tab"
        )
        XCTAssertEqual(
            ChildConsent.guardianTabUrl("https://app.example.test/g?handover=page&lang=hi"),
            "https://app.example.test/g?handover=tab&lang=hi"
        )
        XCTAssertEqual(ChildConsent.guardianTabUrl("not a url"), "not a url")
    }

    // MARK: - canSendLinkInstead

    func testSwitchesToALinkOnlyForAProvedEmailBeforeTheGuardianVerifies() {
        let onDevice = Self.request(methods: [.link, .onDevice])
        XCTAssertTrue(ChildConsent.canSendLinkInstead(onDevice, provedChannel: .email))
        XCTAssertFalse(ChildConsent.canSendLinkInstead(onDevice, provedChannel: .sms))
        XCTAssertFalse(ChildConsent.canSendLinkInstead(Self.request(status: "guardian_verified", methods: [.link, .onDevice]), provedChannel: .email))
        XCTAssertFalse(ChildConsent.canSendLinkInstead(Self.request(methods: [.onDevice]), provedChannel: .email))
    }

    // MARK: - Mobile copy

    func testThePhoneCopySendsTheGuardianToTheBrowserNotATab() {
        XCTAssertEqual(ChildConsentCopy.HandedOver.title, "Continue in the browser")
        for copy in [ChildConsentCopy.HandedOver.title, ChildConsentCopy.HandedOver.description, ChildConsentCopy.HandedOver.unavailable] {
            XCTAssertNil(copy.range(of: "tab", options: .caseInsensitive), copy)
        }
    }

    // MARK: - guardianLinkURL

    func testOnlyAWebAddressIsOfferedAsTheGuardianLink() {
        XCTAssertEqual(
            ChildConsent.guardianLinkURL("https://ledger.example.test/guardian/abc")?.absoluteString,
            "https://ledger.example.test/guardian/abc"
        )
        XCTAssertEqual(ChildConsent.guardianLinkURL("HTTP://ledger.example.test/g")?.absoluteString, "HTTP://ledger.example.test/g")
        let refused = [
            "javascript:alert(1)",
            "JavaScript:alert(1)",
            "data:text/html;base64,PHNjcmlwdD4=",
            "redacto://guardian/abc",
            "file:///etc/hosts",
            "ledger.example.test/guardian/abc",
            "//ledger.example.test/guardian/abc",
            "https",
            "",
        ]
        for link in refused {
            XCTAssertNil(ChildConsent.guardianLinkURL(link), link)
        }
        XCTAssertNil(ChildConsent.guardianLinkURL(nil))
    }

    // MARK: - formatExpiry

    func testTheExpiryReadsInIndianEnglishAndIST() {
        let formatted = ChildConsent.formatExpiry("2026-12-11T10:00:00Z")
        XCTAssertEqual(formatted.lowercased(), "11 dec 2026, 03:30 pm")
    }

    func testAnUnreadableExpiryIsShownAsSent() {
        XCTAssertEqual(ChildConsent.formatExpiry("soon"), "soon")
    }

    // MARK: - flowOwner

    func testTheOwnerNamesThePersonSoARefreshedTokenKeepsTheFlow() {
        let first = Self.token(["user_uuid": "user-1", "iat": 1])
        let refreshed = Self.token(["user_uuid": "user-1", "iat": 2])
        XCTAssertEqual(ChildConsent.flowOwner(of: first), "user-1")
        XCTAssertEqual(ChildConsent.flowOwner(of: refreshed), "user-1")
    }

    func testTheOrgUserIdWinsOverTheUserUuid() {
        let token = Self.token(["user_uuid": "user-1", "user_data": ["org_user_id": "ucid-1"]])
        XCTAssertEqual(ChildConsent.flowOwner(of: token), "ucid-1")
    }

    func testATokenThatNamesNoOneStandsForItself() {
        let first = Self.token(["organisation_uuid": "org-1", "iat": 1])
        let second = Self.token(["organisation_uuid": "org-1", "iat": 2])
        XCTAssertEqual(ChildConsent.flowOwner(of: first), first)
        XCTAssertEqual(ChildConsent.flowOwner(of: second), second)
    }

    func testAnUnreadableTokenStandsForItself() {
        XCTAssertEqual(ChildConsent.flowOwner(of: "not-a-jwt"), "not-a-jwt")
    }

    func testThereIsNoOwnerWithoutAToken() {
        XCTAssertEqual(ChildConsent.flowOwner(of: nil), "")
        XCTAssertEqual(ChildConsent.flowOwner(of: ""), "")
    }

    // MARK: - Ledger calls

    private func childToken() -> String {
        Self.token(["organisation_uuid": "org-1", "workspace_uuid": "ws-1", "user_uuid": "child-1"])
    }

    private static let invited: [String: Any] = [
        "request_uuid": "request-1",
        "notice_uuid": "notice-1",
        "status": "guardian_invited",
        "declared_band": "child",
        "expires_at": "2026-12-11T10:00:00Z",
    ]

    override func tearDown() {
        TransportStubProtocol.uninstall()
        super.tearDown()
    }

    func testTheAgeGatePostsTheChildsDeclarationToTheLedger() async throws {
        TransportStubProtocol.install { _ in .json(201, ["code": 201, "status": "success", "detail": Self.invited]) }
        let token = childToken()

        let request = try await ConsentAPI.submitChildAgeGate(
            accessToken: token,
            ledgerBaseUrl: TransportFixtures.ledger,
            noticeUuid: "notice-1",
            childName: "Aarav",
            dateOfBirth: "2014-05-20"
        )

        XCTAssertEqual(request.requestUuid, "request-1")
        let sent = try XCTUnwrap(TransportStubProtocol.requests.first)
        XCTAssertEqual(sent.method, "POST")
        XCTAssertEqual(sent.url.absoluteString, "\(TransportFixtures.ledger)/public/organisations/org-1/workspaces/ws-1/notices/notice-1/age-gate")
        XCTAssertEqual(sent.header("Authorization"), "Bearer \(token)")
        XCTAssertEqual(sent.jsonBody as? [String: String], [
            "declared_band": "child",
            "child_name": "Aarav",
            "date_of_birth": "2014-05-20",
        ])
    }

    func testTheInviteNamesTheGuardianAndAnUnwrappedAnswerStillReads() async throws {
        TransportStubProtocol.install { _ in .json(200, Self.invited) }

        let request = try await ConsentAPI.inviteChildGuardian(
            accessToken: childToken(),
            ledgerBaseUrl: TransportFixtures.ledger,
            requestUuid: "request-1",
            guardianName: "Priya",
            guardianEmail: "priya@example.com"
        )

        XCTAssertEqual(request.status, "guardian_invited")
        let sent = try XCTUnwrap(TransportStubProtocol.requests.first)
        XCTAssertEqual(sent.url.absoluteString, "\(TransportFixtures.ledger)/public/organisations/org-1/workspaces/ws-1/child-consent-requests/request-1/guardian")
        XCTAssertEqual(sent.jsonBody as? [String: String], ["guardian_name": "Priya", "guardian_email": "priya@example.com"])
    }

    func testReadingTheRequestCarriesTheStatusOfARefusal() async throws {
        TransportStubProtocol.install { _ in .json(404, ["code": 404, "status": "error", "detail": "not found"]) }

        do {
            _ = try await ConsentAPI.fetchChildConsentRequest(
                accessToken: childToken(),
                ledgerBaseUrl: TransportFixtures.ledger,
                requestUuid: "request-1"
            )
            XCTFail("expected an error")
        } catch {
            XCTAssertEqual((error as? RedactoAPIError)?.statusCode, 404)
        }
        let sent = try XCTUnwrap(TransportStubProtocol.requests.first)
        XCTAssertEqual(sent.method, "GET")
        XCTAssertTrue(sent.path.hasSuffix("/child-consent-requests/request-1"))
    }

    func testATokenWithoutAnOrganisationIsRefusedBeforeAnyRequest() async {
        TransportStubProtocol.install { _ in .json(200, Self.invited) }
        await XCTAssertThrowsAsync(try await ConsentAPI.fetchChildConsentRequest(
            accessToken: Self.token(["user_uuid": "child-1"]),
            ledgerBaseUrl: TransportFixtures.ledger,
            requestUuid: "request-1"
        ))
        XCTAssertTrue(TransportStubProtocol.requests.isEmpty)
    }

    func testTheCodeGoesToTheContactTheGuardianTyped() async throws {
        TransportStubProtocol.install { _ in .json(200, ["code": 200, "status": "success", "detail": ["sent": true]]) }

        try await ConsentAPI.sendGuardianCode(
            accessToken: childToken(),
            ledgerBaseUrl: TransportFixtures.ledger,
            requestUuid: "request-1",
            guardianName: "Priya",
            contact: GuardianContact(channel: .sms, contact: "+919876543210")
        )

        let sent = try XCTUnwrap(TransportStubProtocol.requests.first)
        XCTAssertEqual(sent.method, "POST")
        XCTAssertEqual(sent.url.absoluteString, "\(TransportFixtures.ledger)/public/organisations/org-1/workspaces/ws-1/child-consent-requests/request-1/guardian/otp")
        XCTAssertEqual(sent.jsonBody as? [String: String], ["guardian_name": "Priya", "channel": "sms", "contact": "+919876543210"])
    }

    func testAConfirmedCodeHandsOverTheGuardianPage() async throws {
        let detail: [String: Any] = ["request": Self.invited, "guardian_token": "tok_1", "guardian_url": "https://app.example.test/g/tok_1"]
        TransportStubProtocol.install { _ in .json(200, ["code": 200, "status": "success", "detail": detail]) }

        let handover = try await ConsentAPI.verifyGuardianCode(
            accessToken: childToken(),
            ledgerBaseUrl: TransportFixtures.ledger,
            requestUuid: "request-1",
            code: "123456"
        )

        XCTAssertEqual(handover.request.requestUuid, "request-1")
        XCTAssertEqual(handover.guardianToken, "tok_1")
        XCTAssertEqual(handover.guardianUrl, "https://app.example.test/g/tok_1")
        let sent = try XCTUnwrap(TransportStubProtocol.requests.first)
        XCTAssertTrue(sent.path.hasSuffix("/child-consent-requests/request-1/guardian/otp/verify"))
        XCTAssertEqual(sent.jsonBody as? [String: String], ["code": "123456"])
    }

    func testAnOlderLedgerNamesNoGuardianPage() async throws {
        TransportStubProtocol.install { _ in .json(200, ["request": Self.invited, "guardian_token": "tok_1"]) }

        let handover = try await ConsentAPI.verifyGuardianCode(
            accessToken: childToken(),
            ledgerBaseUrl: TransportFixtures.ledger,
            requestUuid: "request-1",
            code: "123456"
        )

        XCTAssertNil(handover.guardianUrl)
    }

    func testAWrongOrSpentCodeCarriesItsStatus() async {
        for status in [400, 410, 429] {
            TransportStubProtocol.install { _ in .json(status, ["code": status, "status": "error", "detail": "no"]) }
            do {
                _ = try await ConsentAPI.verifyGuardianCode(
                    accessToken: childToken(),
                    ledgerBaseUrl: TransportFixtures.ledger,
                    requestUuid: "request-1",
                    code: "000000"
                )
                XCTFail("expected an error for \(status)")
            } catch {
                XCTAssertEqual((error as? RedactoAPIError)?.statusCode, status)
            }
            TransportStubProtocol.uninstall()
        }
    }

    func testALinkInsteadIsAskedForWithoutABody() async throws {
        TransportStubProtocol.install { _ in .json(200, ["code": 200, "status": "success", "detail": Self.invited]) }

        let request = try await ConsentAPI.sendGuardianLinkInstead(
            accessToken: childToken(),
            ledgerBaseUrl: TransportFixtures.ledger,
            requestUuid: "request-1"
        )

        XCTAssertEqual(request.status, "guardian_invited")
        let sent = try XCTUnwrap(TransportStubProtocol.requests.first)
        XCTAssertEqual(sent.method, "POST")
        XCTAssertTrue(sent.path.hasSuffix("/child-consent-requests/request-1/guardian/link"))
        XCTAssertNil(sent.jsonBody)
    }
}
