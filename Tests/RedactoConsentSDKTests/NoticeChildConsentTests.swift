import XCTest
@testable import RedactoConsentSDK

/// The under-18 flow on the ledger, by link and on the child's device: port
/// of React's `RedactoNoticeConsent.childConsent.test.tsx`.
@MainActor
final class NoticeChildConsentTests: XCTestCase {
    private typealias T = TransportFixtures

    /// Queued answers per ledger route; each falls back to a success once used up.
    private final class Ledger: @unchecked Sendable {
        private let lock = NSLock()
        private var queues: [String: [TransportStubResponse]] = [:]
        private var delays: [String: TimeInterval] = [:]

        func queue(_ route: String, _ responses: [TransportStubResponse]) {
            lock.lock()
            defer { lock.unlock() }
            queues[route] = responses
        }

        /// Answers this route late, so a test can act while it is in flight.
        func delay(_ route: String, _ seconds: TimeInterval) {
            lock.lock()
            defer { lock.unlock() }
            delays[route] = seconds
        }

        func next(_ route: String, _ fallback: TransportStubResponse) -> TransportStubResponse {
            lock.lock()
            let delay = delays[route]
            var queue = queues[route] ?? []
            let response = queue.isEmpty ? fallback : queue.removeFirst()
            queues[route] = queue
            lock.unlock()
            if let delay {
                Thread.sleep(forTimeInterval: delay)
            }
            return response
        }
    }

    /// Half an hour from now: a request whose time has passed reads as expired.
    nonisolated private static let expiresAt = ISO8601DateFormatter().string(from: Date().addingTimeInterval(30 * 60))

    nonisolated(unsafe) private static let invited: [String: Any] = [
        "request_uuid": "request-1",
        "notice_uuid": "notice-1",
        "status": "guardian_invited",
        "declared_band": "child",
        "expires_at": expiresAt,
    ]

    private static let guardianUrl = "https://app.example.test/consent/child-consent/tok_1"

    nonisolated private static func envelope(_ detail: [String: Any]) -> [String: Any] {
        ["code": 200, "status": "success", "detail": detail]
    }

    nonisolated private static func request(status: String, link: String? = nil, methods: [String]? = nil) -> [String: Any] {
        var body = invited
        body["status"] = status
        if let link {
            body["guardian_link"] = link
        }
        if let methods {
            body["guardian_methods"] = methods
        }
        return body
    }

    /// The age gate's answer for a workspace that allows `methods`; nil names none, as an older ledger.
    nonisolated private static func awaitingGuardian(_ methods: [String]?) -> TransportStubResponse {
        .json(201, envelope(request(status: "awaiting_guardian_details", methods: methods)))
    }

    nonisolated private static func handedOver(guardianUrl: String? = guardianUrl) -> TransportStubResponse {
        var detail: [String: Any] = [
            "request": request(status: "guardian_verifying", methods: ["link", "on_device"]),
            "guardian_token": "tok_1",
        ]
        if let guardianUrl {
            detail["guardian_url"] = guardianUrl
        }
        return .json(200, envelope(detail))
    }

    private let ledger = Ledger()

    override func setUp() async throws {
        try await super.setUp()
        await ConsentAPI.clearCache()
        let ledger = self.ledger
        TransportStubProtocol.install { request in
            let path = request.path
            if path.hasSuffix("/age-gate") {
                return ledger.next("age-gate", .json(201, Self.envelope(Self.request(status: "awaiting_guardian_details"))))
            }
            if path.hasSuffix("/guardian/otp/verify") {
                return ledger.next("verify", Self.handedOver())
            }
            if path.hasSuffix("/guardian/otp") {
                return ledger.next("otp", .json(200, Self.envelope(["sent": true])))
            }
            if path.hasSuffix("/guardian/link") {
                return ledger.next("link", .json(200, Self.envelope(Self.invited)))
            }
            if path.hasSuffix("/guardian") {
                return ledger.next("invite", .json(200, Self.envelope(Self.invited)))
            }
            if path.contains("/child-consent-requests/") {
                return ledger.next("poll", .json(200, Self.envelope(Self.invited)))
            }
            if path.contains("/audio/") {
                return .json(404, ["message": "no audio"])
            }
            if path.contains("/notices/") {
                return .json(200, try! JSONSerialization.jsonObject(with: NoticeDeclaredAdultTests.noticeData(minor: true, childConsent: true)))
            }
            return .json(404, [:])
        }
    }

    override func tearDown() async throws {
        TransportStubProtocol.uninstall()
        await ConsentAPI.clearCache()
        try await super.tearDown()
    }

    nonisolated private static func token(user: String?, iat: Int = 1) -> String {
        var claims: [String: Any] = ["organisation_uuid": T.org, "workspace_uuid": T.workspace, "iat": iat]
        if let user {
            claims["user_uuid"] = user
        }
        return PCFixtures.jwt(claims)
    }

    private func load(ledgerBaseUrl: String? = T.ledger, applicationId: String? = nil, token: String = token(user: "user-123")) async -> NoticeUnderTest {
        let accepts = CallCounter()
        let declines = CallCounter()
        let errors = CallCounter()
        let vm = ConsentNoticeViewModel(
            noticeId: "notice-1",
            accessToken: token,
            refreshToken: "",
            baseUrl: T.python,
            ledgerBaseUrl: ledgerBaseUrl,
            onAccept: { accepts.count += 1 },
            onDecline: { declines.count += 1 },
            onError: { _ in errors.count += 1 },
            applicationId: applicationId
        )
        vm.childRequestPollNanos = 1_000_000
        await vm.fetchContent().value
        return NoticeUnderTest(vm: vm, accepts: accepts, declines: declines, errors: errors)
    }

    private func identity(of vm: ConsentNoticeViewModel, noticeId: String? = nil, token: String? = nil) -> NoticeIdentity {
        NoticeIdentity(
            noticeId: noticeId ?? vm.noticeId,
            accessToken: token ?? vm.accessToken,
            refreshToken: vm.refreshToken,
            language: vm.initialLanguage,
            applicationId: vm.applicationId,
            ledgerBaseUrl: vm.ledgerBaseUrl,
            validateAgainst: vm.validateAgainst,
            includeFullyConsentedData: vm.includeFullyConsentedData,
            sandbox: NoticeSandboxInputs()
        )
    }

    private func openChildForm(_ notice: NoticeUnderTest) {
        XCTAssertTrue(notice.vm.showAgeVerification)
        notice.vm.handleAgeVerificationNo()
        XCTAssertTrue(notice.vm.showChildFlow)
        XCTAssertEqual(notice.vm.childFlowStep, .details)
    }

    private func fill(_ vm: ConsentNoticeViewModel, childName: String = "Aarav Sharma") {
        vm.handleChildFormChange(.childName, childName)
        vm.handleChildFormChange(.dateOfBirth, "2014-05-20")
        vm.handleChildFormChange(.guardianName, "Priya Sharma")
    }

    private func requests(_ suffix: String) -> [TransportStubRequest] {
        TransportStubProtocol.requests(pathSuffix: suffix)
    }

    private var noticeReads: Int {
        TransportStubProtocol.requests.filter { $0.path.hasSuffix("/notices/notice-1") || $0.path.hasSuffix("/notices/notice-456") }.count
    }

    // MARK: - The form

    func testAsksForTheGuardiansEmailInsteadOfStartingDigiLocker() async {
        let notice = await load()

        openChildForm(notice)

        XCTAssertFalse(notice.vm.showGuardianForm)
        XCTAssertFalse(notice.vm.showAgeVerification)
    }

    func testKeepsTheDigiLockerFormWhenTheLedgerDoesNotRunChildConsent() async throws {
        let notice = await load()
        notice.vm.content = try JSONDecoder().decode(
            ConsentContent.self,
            from: NoticeDeclaredAdultTests.noticeData(minor: true)
        )

        notice.vm.handleAgeVerificationNo()

        XCTAssertTrue(notice.vm.showGuardianForm)
        XCTAssertFalse(notice.vm.showChildFlow)
    }

    func testKeepsTheDigiLockerFormWhenTheNoticeIsNotReadFromTheLedger() async {
        let notice = await load(ledgerBaseUrl: nil)

        notice.vm.handleAgeVerificationNo()

        XCTAssertTrue(notice.vm.showGuardianForm)
        XCTAssertFalse(notice.vm.showChildFlow)
    }

    func testKeepsTheDigiLockerFormOnTheMagicLinkPath() async {
        let notice = await load(applicationId: "app-1")

        notice.vm.handleAgeVerificationNo()

        XCTAssertTrue(notice.vm.showGuardianForm)
        XCTAssertFalse(notice.vm.showChildFlow)
    }

    func testChecksEveryFieldBeforeSendingAnything() async {
        let notice = await load()
        openChildForm(notice)

        XCTAssertNil(notice.vm.handleChildFormSubmit())

        XCTAssertEqual(Set(notice.vm.childFormErrors.fields.keys), Set(ChildConsentFormField.allCases))
        XCTAssertTrue(requests("/age-gate").isEmpty)
    }

    func testRefusesADateOfBirthThatIsAlready18() async {
        let notice = await load()
        openChildForm(notice)
        fill(notice.vm)
        notice.vm.handleChildFormChange(.dateOfBirth, "2000-01-01")

        notice.vm.handleChildFormSubmit()

        XCTAssertEqual(notice.vm.childFormErrors[.dateOfBirth], ChildConsentCopy.Errors.dobAdult)
        XCTAssertTrue(requests("/age-gate").isEmpty)
    }

    func testEditingAFieldClearsItsErrorAndTheSendError() async {
        let notice = await load()
        openChildForm(notice)
        notice.vm.handleChildFormSubmit()
        notice.vm.childFormErrors.submit = ChildConsentCopy.Errors.submit

        notice.vm.handleChildFormChange(.childName, "A")

        XCTAssertNil(notice.vm.childFormErrors[.childName])
        XCTAssertNil(notice.vm.childFormErrors.submit)
        XCTAssertNotNil(notice.vm.childFormErrors[.guardianName])
    }

    func testOpensTheRequestInvitesTheGuardianAndWaitsForThem() async throws {
        let token = Self.token(user: "user-123")
        let notice = await load(token: token)
        openChildForm(notice)
        fill(notice.vm, childName: "  Aarav Sharma ")

        await notice.vm.handleChildFormSubmit()?.value
        // A ledger that names no methods only sends links.
        XCTAssertEqual(notice.vm.childFlowStep, .link)
        XCTAssertTrue(requests("/guardian").isEmpty)
        notice.vm.handleGuardianEmailChange(" priya@example.com ")
        await notice.vm.handleGuardianLinkSubmit()?.value

        XCTAssertEqual(notice.vm.childRequest?.requestUuid, "request-1")
        XCTAssertEqual(notice.vm.childFlowStep, .invited)
        XCTAssertEqual(notice.vm.guardianInviteView, .waiting)
        let ageGate = try XCTUnwrap(requests("/age-gate").first)
        XCTAssertEqual(ageGate.url.absoluteString, "\(T.scope(T.ledger))/notices/notice-1/age-gate")
        XCTAssertEqual(ageGate.header("Authorization"), "Bearer \(token)")
        XCTAssertEqual(ageGate.jsonBody?["child_name"] as? String, "Aarav Sharma")
        XCTAssertEqual(ageGate.jsonBody?["date_of_birth"] as? String, "2014-05-20")
        let invite = try XCTUnwrap(requests("/guardian").first)
        XCTAssertTrue(invite.path.hasSuffix("/child-consent-requests/request-1/guardian"))
        XCTAssertEqual(invite.jsonBody?["guardian_name"] as? String, "Priya Sharma")
        XCTAssertEqual(invite.jsonBody?["guardian_email"] as? String, "priya@example.com")
        XCTAssertTrue(requests("/submit-consent").isEmpty)
        XCTAssertEqual(notice.accepts.count, 0)
    }

    func testRetriesOnlyTheInviteWhenTheAgeGateAlreadyOpenedTheRequest() async {
        ledger.queue("invite", [.json(502, ["message": "mail down"])])
        let notice = await load()
        openChildForm(notice)
        fill(notice.vm)
        await notice.vm.handleChildFormSubmit()?.value
        notice.vm.handleGuardianEmailChange("priya@example.com")

        await notice.vm.handleGuardianLinkSubmit()?.value
        XCTAssertEqual(notice.vm.childFlowError, ChildConsentCopy.Errors.submit)
        XCTAssertEqual(notice.vm.childFlowStep, .link)
        XCTAssertEqual(notice.errors.count, 1)
        XCTAssertFalse(notice.vm.isSubmittingChild)

        await notice.vm.handleGuardianLinkSubmit()?.value

        XCTAssertEqual(notice.vm.childFlowStep, .invited)
        XCTAssertEqual(requests("/age-gate").count, 1)
        XCTAssertEqual(requests("/guardian").count, 2)
    }

    func testReusesTheOpenRequestWhenTheChildComesBackWithTheSameDetails() async {
        let notice = await load()
        openChildForm(notice)
        fill(notice.vm)
        await notice.vm.handleChildFormSubmit()?.value
        XCTAssertEqual(notice.vm.childFlowStep, .link)

        notice.vm.childFlowBackFromMethodStep()
        XCTAssertEqual(notice.vm.childFlowStep, .details)
        XCTAssertNil(notice.vm.handleChildFormSubmit())
        XCTAssertEqual(notice.vm.childFlowStep, .link)
        XCTAssertEqual(requests("/age-gate").count, 1)

        // Another date of birth opens a new request.
        notice.vm.childFlowBackFromMethodStep()
        notice.vm.handleChildFormChange(.dateOfBirth, "2014-05-21")
        await notice.vm.handleChildFormSubmit()?.value
        XCTAssertEqual(requests("/age-gate").count, 2)
    }

    func testRefusesAnImplausibleGuardianEmailBeforeSending() async {
        let notice = await load()
        openChildForm(notice)
        fill(notice.vm)
        await notice.vm.handleChildFormSubmit()?.value

        notice.vm.handleGuardianEmailChange("priya")
        XCTAssertNil(notice.vm.handleGuardianLinkSubmit())

        XCTAssertEqual(notice.vm.guardianEmailError, ChildConsentCopy.Errors.email)
        XCTAssertTrue(requests("/guardian").isEmpty)
        notice.vm.handleGuardianEmailChange("priya@example.com")
        XCTAssertNil(notice.vm.guardianEmailError)
    }

    func testGoesBackToTheAgeQuestion() async {
        let notice = await load()
        openChildForm(notice)

        notice.vm.handleChildFormBack()

        XCTAssertTrue(notice.vm.showAgeVerification)
        XCTAssertFalse(notice.vm.showChildFlow)
        // The adult answer is still open to them.
        notice.vm.handleAgeVerificationYes()
        XCTAssertFalse(notice.vm.isMinorFlow)
    }

    // MARK: - Token and notice changes

    func testStaysOnTheWaitingScreenWhenTheHostRefreshesTheToken() async {
        let notice = await load(token: Self.token(user: "user-123", iat: 1))
        openChildForm(notice)
        fill(notice.vm)
        await notice.vm.handleChildFormSubmit()?.value
        XCTAssertNotNil(notice.vm.childRequest)
        let readsBefore = noticeReads

        await notice.vm.updateIdentity(identity(of: notice.vm, token: Self.token(user: "user-123", iat: 2)))?.value

        XCTAssertEqual(noticeReads, readsBefore + 1)
        XCTAssertEqual(notice.vm.childRequest?.requestUuid, "request-1")
        XCTAssertFalse(notice.vm.showAgeVerification)
    }

    func testStartsOverWhenAnotherPersonsTokenReplacesThisOne() async {
        let notice = await load(token: Self.token(user: "user-123"))
        openChildForm(notice)
        fill(notice.vm)

        await notice.vm.updateIdentity(identity(of: notice.vm, token: Self.token(user: "user-456")))?.value

        XCTAssertTrue(notice.vm.showAgeVerification)
        XCTAssertFalse(notice.vm.showChildFlow)
        openChildForm(notice)
        XCTAssertEqual(notice.vm.childFormData, ChildConsentFormData())
    }

    func testStartsOverOnANewTokenThatNamesNoOneReadable() async {
        let notice = await load(token: Self.token(user: nil, iat: 1))
        openChildForm(notice)
        fill(notice.vm)

        await notice.vm.updateIdentity(identity(of: notice.vm, token: Self.token(user: nil, iat: 2)))?.value

        XCTAssertTrue(notice.vm.showAgeVerification)
        openChildForm(notice)
        XCTAssertEqual(notice.vm.childFormData.childName, "")
    }

    func testDropsAnInvitationThatLandsAfterTheNoticeChanged() async {
        ledger.delay("age-gate", 0.3)
        let notice = await load()
        openChildForm(notice)
        fill(notice.vm)
        let submitting = notice.vm.handleChildFormSubmit()
        await waitUntil { !self.requests("/age-gate").isEmpty }

        // The notice changes while the age gate is still answering.
        await notice.vm.updateIdentity(identity(of: notice.vm, noticeId: "notice-456"))?.value
        XCTAssertTrue(notice.vm.showAgeVerification)
        await submitting?.value

        XCTAssertTrue(TransportStubProtocol.requests(pathSuffix: "/guardian").isEmpty)
        XCTAssertNil(notice.vm.childRequest)
        XCTAssertTrue(notice.vm.showAgeVerification)
        XCTAssertFalse(notice.vm.isSubmittingChild)
    }

    // MARK: - Waiting for the guardian

    private func invite(_ notice: NoticeUnderTest) async {
        openChildForm(notice)
        fill(notice.vm)
        await notice.vm.handleChildFormSubmit()?.value
        XCTAssertEqual(notice.vm.childFlowStep, .link)
        notice.vm.handleGuardianEmailChange("priya@example.com")
        await notice.vm.handleGuardianLinkSubmit()?.value
    }

    private func poll(_ notice: NoticeUnderTest) async {
        await notice.vm.pollGuardianRequest(
            requestUuid: "request-1",
            ledgerBaseUrl: T.ledger
        )
    }

    private var polls: [TransportStubRequest] {
        requests("/child-consent-requests/request-1")
    }

    func testShowsTheGuardiansAnswerOnceAPollSeesTheGrant() async {
        ledger.queue("poll", [.json(200, Self.envelope(Self.request(status: "guardian_verified"))), .json(200, Self.envelope(Self.request(status: "granted")))])
        let notice = await load()
        await invite(notice)

        await poll(notice)

        XCTAssertEqual(notice.vm.guardianInviteView, .granted)
        XCTAssertEqual(requests("/child-consent-requests/request-1").count, 2)
        await notice.vm.handleGuardianGrantedContinue().value
        XCTAssertEqual(notice.accepts.count, 1)
        XCTAssertTrue(requests("/submit-consent").isEmpty)
    }

    func testKeepsPollingWhileTheGuardianHasNotAnswered() async {
        ledger.queue("poll", [.json(500, ["message": "busy"]), .json(200, Self.envelope(Self.invited)), .json(200, Self.envelope(Self.request(status: "expired")))])
        let notice = await load()
        await invite(notice)

        await poll(notice)

        XCTAssertEqual(requests("/child-consent-requests/request-1").count, 3)
        XCTAssertEqual(notice.vm.guardianInviteView, .expired)
    }

    func testStopsWhenTheRequestCanNoLongerBeRead() async {
        for status in [401, 403, 404] {
            ledger.queue("poll", [.json(status, ["message": "gone"])])
            let notice = await load()
            await invite(notice)
            let before = requests("/child-consent-requests/request-1").count

            await poll(notice)

            XCTAssertEqual(notice.vm.guardianInviteView, .unavailable, "\(status)")
            XCTAssertEqual(requests("/child-consent-requests/request-1").count, before + 1, "\(status)")
        }
    }

    func testPollingStopsWhenTheScreenGoesAway() async {
        let notice = await load()
        await invite(notice)
        notice.vm.childRequestPollNanos = 50_000_000

        let polling = Task { await poll(notice) }
        await waitUntil { self.requests("/child-consent-requests/request-1").count >= 1 }
        polling.cancel()
        await polling.value
        let seen = requests("/child-consent-requests/request-1").count
        try? await Task.sleep(nanoseconds: 150_000_000)

        XCTAssertEqual(requests("/child-consent-requests/request-1").count, seen)
        XCTAssertEqual(notice.vm.guardianInviteView, .waiting)
    }

    // MARK: - Waiting across a token refresh

    func testWaitsForTheGuardianAgainWhenTheSamePersonsTokenReplacesARefusedOne() async {
        ledger.queue("poll", [.json(401, ["message": "token expired"]), .json(200, Self.envelope(Self.request(status: "granted")))])
        let notice = await load(token: Self.token(user: "user-123", iat: 1))
        await invite(notice)
        await poll(notice)
        XCTAssertEqual(notice.vm.guardianInviteView, .unavailable)

        let refreshed = Self.token(user: "user-123", iat: 2)
        await notice.vm.updateIdentity(identity(of: notice.vm, token: refreshed))?.value

        XCTAssertEqual(notice.vm.guardianInviteView, .waiting)
        XCTAssertEqual(notice.vm.childRequest?.requestUuid, "request-1")
        XCTAssertFalse(notice.vm.showAgeVerification)
        // The screen's polling task starts again when its state changes.
        await poll(notice)
        XCTAssertEqual(notice.vm.guardianInviteView, .granted)
        XCTAssertEqual(polls.count, 2)
        XCTAssertEqual(polls.last?.header("Authorization"), "Bearer \(refreshed)")
        await notice.vm.handleGuardianGrantedContinue().value
        XCTAssertEqual(notice.accepts.count, 1)
    }

    func testKeepsPollingWithTheSamePersonsRefreshedToken() async {
        ledger.queue("poll", [.json(200, Self.envelope(Self.invited)), .json(200, Self.envelope(Self.request(status: "granted")))])
        let first = Self.token(user: "user-123", iat: 1)
        let notice = await load(token: first)
        await invite(notice)
        notice.vm.childRequestPollNanos = 200_000_000

        let polling = Task { await poll(notice) }
        await waitUntil { self.polls.count >= 1 }
        let refreshed = Self.token(user: "user-123", iat: 2)
        await notice.vm.updateIdentity(identity(of: notice.vm, token: refreshed))?.value
        await polling.value

        XCTAssertEqual(polls.map { $0.header("Authorization") }, ["Bearer \(first)", "Bearer \(refreshed)"])
        XCTAssertEqual(notice.vm.guardianInviteView, .granted)
    }

    func testARefusalOfAReplacedTokenKeepsWaitingWithTheNewOne() async {
        ledger.queue("poll", [.json(401, ["message": "token expired"]), .json(200, Self.envelope(Self.request(status: "granted")))])
        ledger.delay("poll", 0.3)
        let first = Self.token(user: "user-123", iat: 1)
        let notice = await load(token: first)
        await invite(notice)

        let polling = Task { await poll(notice) }
        await waitUntil { self.polls.count >= 1 }
        // The host refreshes the token while the poll carrying the old one is out.
        let refreshed = Self.token(user: "user-123", iat: 2)
        await notice.vm.updateIdentity(identity(of: notice.vm, token: refreshed))?.value
        XCTAssertEqual(notice.vm.guardianInviteView, .waiting)
        await polling.value

        XCTAssertEqual(notice.vm.guardianInviteView, .granted)
        XCTAssertEqual(polls.map { $0.header("Authorization") }, ["Bearer \(first)", "Bearer \(refreshed)"])
    }

    func testAChangeThatKeepsTheTokenLeavesTheUnavailableScreenAsItIs() async {
        ledger.queue("poll", [.json(401, ["message": "token expired"])])
        let notice = await load()
        await invite(notice)
        await poll(notice)
        XCTAssertEqual(notice.vm.guardianInviteView, .unavailable)

        var sameToken = identity(of: notice.vm)
        sameToken.language = "hi"
        await notice.vm.updateIdentity(sameToken)?.value

        XCTAssertEqual(notice.vm.guardianInviteView, .unavailable)
        // The screen's task, were it to start again, would not poll.
        await poll(notice)
        XCTAssertEqual(polls.count, 1)
    }

    func testTheGuardiansAnswerSurvivesTheSamePersonsTokenRefresh() async {
        for status in ["granted", "expired"] {
            ledger.queue("poll", [.json(200, Self.envelope(Self.request(status: status)))])
            let notice = await load(token: Self.token(user: "user-123", iat: 1))
            await invite(notice)
            await poll(notice)
            let decided = notice.vm.guardianInviteView
            XCTAssertNotEqual(decided, .waiting, status)
            // The request still holds the status the invite sent; the answer came from the poll.
            XCTAssertEqual(notice.vm.childRequest?.status, "guardian_invited", status)
            let reads = noticeReads
            let polled = polls.count

            await notice.vm.updateIdentity(identity(of: notice.vm, token: Self.token(user: "user-123", iat: 2)))?.value

            // The notice is read again, and the screen drawn after it shows the answer, not the waiting text.
            XCTAssertEqual(noticeReads, reads + 1, status)
            XCTAssertEqual(notice.vm.guardianInviteView, decided, status)
            XCTAssertEqual(notice.vm.childRequest?.requestUuid, "request-1", status)
            // Nor does the rebuilt screen's task ask again.
            await poll(notice)
            XCTAssertEqual(polls.count, polled, status)
        }
    }

    func testAnotherPersonsTokenStopsThePollingForTheOldRequest() async {
        let notice = await load(token: Self.token(user: "user-123"))
        await invite(notice)
        notice.vm.childRequestPollNanos = 100_000_000
        let finished = CallCounter()

        let polling = Task {
            await poll(notice)
            finished.count += 1
        }
        await waitUntil { self.polls.count >= 1 }
        await notice.vm.updateIdentity(identity(of: notice.vm, token: Self.token(user: "user-456")))?.value
        await waitUntil { finished.count == 1 }
        polling.cancel()
        await polling.value

        XCTAssertEqual(finished.count, 1)
        XCTAssertEqual(polls.count, 1)
        XCTAssertNil(notice.vm.childRequest)
        XCTAssertTrue(notice.vm.showAgeVerification)
    }

    // MARK: - After the grant

    func testContinueDropsTheCachedNoticeSoAReopenedNoticeReadsItAgain() async {
        ledger.queue("poll", [.json(200, Self.envelope(Self.request(status: "granted")))])
        let token = Self.token(user: "user-123")
        let notice = await load(token: token)
        await invite(notice)
        await poll(notice)
        XCTAssertEqual(notice.vm.guardianInviteView, .granted)
        // Until then a notice reopened with this token is served from the cache.
        let reads = noticeReads
        _ = await load(token: token)
        XCTAssertEqual(noticeReads, reads)

        await notice.vm.handleGuardianGrantedContinue().value

        XCTAssertEqual(notice.accepts.count, 1)
        _ = await load(token: token)
        XCTAssertEqual(noticeReads, reads + 1)
        XCTAssertTrue(requests("/submit-consent").isEmpty)
    }

    func testOffersANewLinkOnceTheOldOneExpired() async {
        ledger.queue("invite", [.json(200, Self.envelope(Self.request(status: "expired")))])
        let notice = await load()
        await invite(notice)
        XCTAssertEqual(notice.vm.guardianInviteView, .expired)

        notice.vm.handleGuardianInviteResend()

        XCTAssertNil(notice.vm.childRequest)
        XCTAssertTrue(notice.vm.showChildFlow)
        XCTAssertEqual(notice.vm.childFlowStep, .details)
        XCTAssertEqual(notice.vm.childFormData.childName, "Aarav Sharma")
        await notice.vm.handleChildFormSubmit()?.value
        XCTAssertEqual(requests("/age-gate").count, 2)
        XCTAssertEqual(notice.vm.childFlowStep, .link)
        XCTAssertEqual(notice.vm.guardianEmail, "priya@example.com")
    }

    func testOpensTheStubModeGuardianLinkTheWayDigiLockerOpens() async {
        ledger.queue("invite", [.json(200, Self.envelope(Self.request(status: "guardian_invited", link: "https://ledger.example.test/guardian/abc")))])
        let notice = await load()
        let opened = URLBox()
        notice.vm.openURL = { url in
            opened.set(url)
            return true
        }
        await invite(notice)
        XCTAssertEqual(notice.vm.guardianDevLink?.absoluteString, "https://ledger.example.test/guardian/abc")

        notice.vm.openGuardianLink()
        await waitUntil { opened.value != nil }

        XCTAssertEqual(opened.value?.absoluteString, "https://ledger.example.test/guardian/abc")
    }

    func testShowsNoDevLinkThatIsNotAWebAddress() async {
        let link = "javascript:alert(document.cookie)"
        ledger.queue("invite", [.json(200, Self.envelope(Self.request(status: "guardian_invited", link: link)))])
        let notice = await load()
        let opened = URLBox()
        notice.vm.openURL = { url in
            opened.set(url)
            return true
        }
        await invite(notice)
        XCTAssertEqual(notice.vm.childRequest?.guardianLink, link)

        XCTAssertNil(notice.vm.guardianDevLink)
        notice.vm.openGuardianLink()
        try? await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertNil(opened.value)
    }

    func testCloseLeavesWithoutRecordingADecline() async {
        let notice = await load()
        await invite(notice)

        notice.vm.dismissNotice()

        XCTAssertEqual(notice.declines.count, 1)
        XCTAssertTrue(requests("/submit-consent").isEmpty)
    }

    // MARK: - The guardian on the child's device

    /// The details sent, on a workspace that allows `methods`.
    private func continuePastDetails(_ notice: NoticeUnderTest, methods: [String]? = ["link", "on_device"]) async {
        ledger.queue("age-gate", [Self.awaitingGuardian(methods)])
        openChildForm(notice)
        fill(notice.vm)
        await notice.vm.handleChildFormSubmit()?.value
    }

    /// The guardian types their contact and gets a code.
    private func handTheDeviceOver(_ notice: NoticeUnderTest, contact: String = "priya@example.com") async {
        XCTAssertEqual(notice.vm.childFlowStep, .handover)
        notice.vm.handleGuardianContactChange(contact)
        await notice.vm.sendGuardianCode()?.value
    }

    private func reachHandedOver(_ notice: NoticeUnderTest) async {
        await continuePastDetails(notice)
        notice.vm.chooseGuardianMethod(.onDevice)
        await handTheDeviceOver(notice)
        notice.vm.handleGuardianCodeChange("123456")
        await notice.vm.confirmGuardianCode()?.value
        XCTAssertEqual(notice.vm.childFlowStep, .handedOver)
    }

    private func pollHandedOver(_ notice: NoticeUnderTest) async {
        await notice.vm.pollGuardianRequest(requestUuid: "request-1", ledgerBaseUrl: T.ledger, notFoundView: .expired)
    }

    func testAsksHowTheGuardianGivesConsentWhenBothMethodsAreAllowed() async {
        let notice = await load()
        await continuePastDetails(notice)

        XCTAssertEqual(notice.vm.childFlowStep, .method)
        notice.vm.chooseGuardianMethod(.link)
        XCTAssertEqual(notice.vm.childFlowStep, .link)
        notice.vm.handleGuardianEmailChange("priya@example.com")
        await notice.vm.handleGuardianLinkSubmit()?.value

        XCTAssertEqual(notice.vm.childFlowStep, .invited)
        XCTAssertEqual(requests("/guardian").count, 1)
    }

    func testGoesStraightToTheHandoverWhenTheWorkspaceTurnedLinksOff() async {
        let notice = await load()
        await continuePastDetails(notice, methods: ["on_device"])

        XCTAssertEqual(notice.vm.childFlowStep, .handover)
        await handTheDeviceOver(notice)
        XCTAssertEqual(notice.vm.guardianCodeSentTo, GuardianContact(channel: .email, contact: "priya@example.com"))
        XCTAssertTrue(requests("/guardian").isEmpty)
    }

    func testBackGoesToTheChoiceWhenThereWasOneElseToTheDetails() async {
        let notice = await load()
        await continuePastDetails(notice)
        notice.vm.chooseGuardianMethod(.onDevice)
        await handTheDeviceOver(notice)

        notice.vm.childFlowBackFromMethodStep()
        XCTAssertEqual(notice.vm.childFlowStep, .method)
        XCTAssertNil(notice.vm.guardianCodeSentTo)
        notice.vm.childFlowBackToDetails()
        XCTAssertEqual(notice.vm.childFlowStep, .details)
        XCTAssertEqual(notice.vm.childFormData.guardianName, "Priya Sharma")

        let onDeviceOnly = await load()
        await continuePastDetails(onDeviceOnly, methods: ["on_device"])
        onDeviceOnly.vm.childFlowBackFromMethodStep()
        XCTAssertEqual(onDeviceOnly.vm.childFlowStep, .details)
    }

    func testConfirmsTheGuardiansCodeAndOpensTheGuardianPageInTheBrowser() async throws {
        let notice = await load()
        let opened = URLBox()
        notice.vm.openURL = { url in
            opened.set(url)
            return true
        }
        await continuePastDetails(notice)
        notice.vm.chooseGuardianMethod(.onDevice)
        await handTheDeviceOver(notice, contact: " Priya@Example.com ")

        let otp = try XCTUnwrap(requests("/guardian/otp").first)
        XCTAssertTrue(otp.path.hasSuffix("/child-consent-requests/request-1/guardian/otp"))
        XCTAssertEqual(otp.jsonBody as? [String: String], ["guardian_name": "Priya Sharma", "channel": "email", "contact": "priya@example.com"])
        XCTAssertEqual(notice.vm.guardianCodeSentTo?.contact, "priya@example.com")

        notice.vm.handleGuardianCodeChange("12 34 56")
        XCTAssertEqual(notice.vm.guardianCode, "123456")
        await notice.vm.confirmGuardianCode()?.value

        XCTAssertEqual(notice.vm.childFlowStep, .handedOver)
        XCTAssertEqual(notice.vm.guardianInviteView, .waiting)
        let verify = try XCTUnwrap(requests("/guardian/otp/verify").first)
        XCTAssertEqual(verify.jsonBody as? [String: String], ["code": "123456"])
        XCTAssertEqual(notice.vm.guardianPageURL?.absoluteString, "\(Self.guardianUrl)?handover=tab")

        notice.vm.openGuardianPage()
        await waitUntil { opened.value != nil }
        XCTAssertEqual(opened.value?.absoluteString, "\(Self.guardianUrl)?handover=tab")
        XCTAssertTrue(requests("/submit-consent").isEmpty)
    }

    func testSendsAMobileNumberBySMSWithIndiasCode() async throws {
        let notice = await load()
        await continuePastDetails(notice, methods: ["on_device"])

        await handTheDeviceOver(notice, contact: "98765 43210")

        let otp = try XCTUnwrap(requests("/guardian/otp").first)
        XCTAssertEqual(otp.jsonBody?["channel"] as? String, "sms")
        XCTAssertEqual(otp.jsonBody?["contact"] as? String, "+919876543210")
    }

    func testRefusesAContactThatIsNeitherAnEmailNorAMobile() async {
        let notice = await load()
        await continuePastDetails(notice, methods: ["on_device"])

        XCTAssertNil(notice.vm.sendGuardianCode())
        XCTAssertEqual(notice.vm.childFlowError, ChildConsentCopy.Errors.required)
        notice.vm.handleGuardianContactChange("12345")
        XCTAssertNil(notice.vm.childFlowError)
        XCTAssertNil(notice.vm.sendGuardianCode())

        XCTAssertEqual(notice.vm.childFlowError, ChildConsentCopy.Errors.contact)
        XCTAssertTrue(requests("/guardian/otp").isEmpty)
    }

    func testAsksForAllSixDigitsBeforeCheckingTheCode() async {
        let notice = await load()
        await continuePastDetails(notice, methods: ["on_device"])
        await handTheDeviceOver(notice)

        notice.vm.handleGuardianCodeChange("12345")
        XCTAssertNil(notice.vm.confirmGuardianCode())

        XCTAssertEqual(notice.vm.childFlowError, ChildConsentCopy.Errors.codeLength)
        XCTAssertTrue(requests("/guardian/otp/verify").isEmpty)
        notice.vm.handleGuardianCodeChange("1234567")
        XCTAssertEqual(notice.vm.guardianCode, "123456")
    }

    func testSaysWhenTheCodeIsWrongAndLetsTheGuardianTryAgain() async {
        ledger.queue("verify", [.json(400, ["code": 400, "status": "error", "detail": "wrong code"])])
        let notice = await load()
        await continuePastDetails(notice, methods: ["on_device"])
        await handTheDeviceOver(notice)
        notice.vm.handleGuardianCodeChange("000000")

        await notice.vm.confirmGuardianCode()?.value

        XCTAssertEqual(notice.vm.childFlowError, ChildConsentCopy.Errors.codeWrong)
        XCTAssertEqual(notice.vm.guardianCode, "")
        XCTAssertEqual(notice.vm.childFlowStep, .handover)
        XCTAssertEqual(notice.errors.count, 1)
        XCTAssertFalse(notice.vm.isSubmittingChild)

        notice.vm.handleGuardianCodeChange("123456")
        XCTAssertNil(notice.vm.childFlowError)
        await notice.vm.confirmGuardianCode()?.value
        XCTAssertEqual(notice.vm.childFlowStep, .handedOver)
    }

    func testSaysWhenTooManyCodesWereSentOrEntered() async {
        ledger.queue("otp", [.json(200, Self.envelope(["sent": true])), .json(429, ["code": 429, "status": "error", "detail": "slow down"])])
        ledger.queue("verify", [.json(429, ["code": 429, "status": "error", "detail": "slow down"]), .json(410, ["code": 410, "status": "error", "detail": "gone"])])
        let notice = await load()
        await continuePastDetails(notice, methods: ["on_device"])
        await handTheDeviceOver(notice)

        notice.vm.handleGuardianCodeChange("111111")
        await notice.vm.confirmGuardianCode()?.value
        XCTAssertEqual(notice.vm.childFlowError, ChildConsentCopy.Errors.codeCheckLimit)

        notice.vm.handleGuardianCodeChange("111111")
        await notice.vm.confirmGuardianCode()?.value
        XCTAssertEqual(notice.vm.childFlowError, ChildConsentCopy.Errors.codeExpired)

        await notice.vm.resendGuardianCode()?.value
        XCTAssertEqual(notice.vm.childFlowError, ChildConsentCopy.Errors.codeSendLimit)
        XCTAssertEqual(requests("/guardian/otp").count, 2)
    }

    func testSendsANewCodeOrTakesADifferentContact() async throws {
        let notice = await load()
        await continuePastDetails(notice, methods: ["on_device"])
        await handTheDeviceOver(notice)
        notice.vm.handleGuardianCodeChange("12")

        await notice.vm.resendGuardianCode()?.value
        XCTAssertEqual(requests("/guardian/otp").count, 2)
        XCTAssertEqual(requests("/guardian/otp").last?.jsonBody?["contact"] as? String, "priya@example.com")
        XCTAssertEqual(notice.vm.guardianCode, "")

        notice.vm.retypeGuardianContact()
        XCTAssertNil(notice.vm.guardianCodeSentTo)
        XCTAssertEqual(notice.vm.guardianContactInput, "priya@example.com")
    }

    func testSaysAGuardianRequestIsAlreadyOpenWhenTheAgeGateAnswers409() async {
        let notice = await load()
        ledger.queue("age-gate", [.json(409, ["code": 409, "status": "error", "detail": "open"])])
        openChildForm(notice)
        fill(notice.vm)

        await notice.vm.handleChildFormSubmit()?.value

        XCTAssertEqual(notice.vm.childFormErrors.submit, ChildConsentCopy.Errors.requestOpen)
        XCTAssertEqual(notice.vm.childFlowStep, .details)
        XCTAssertFalse(notice.vm.isSubmittingChild)
    }

    func testCarriesOnOnceTheGuardianGrantedInTheBrowser() async {
        let notice = await load()
        await reachHandedOver(notice)
        ledger.queue("poll", [
            .json(200, Self.envelope(Self.request(status: "guardian_verified"))),
            .json(200, Self.envelope(Self.request(status: "granted"))),
        ])

        await pollHandedOver(notice)

        XCTAssertEqual(notice.vm.guardianInviteView, .granted)
        await notice.vm.handleGuardianGrantedContinue().value
        XCTAssertEqual(notice.accepts.count, 1)
        XCTAssertTrue(requests("/submit-consent").isEmpty)
    }

    func testComingBackToTheAppChecksAtOnce() async {
        let notice = await load()
        await reachHandedOver(notice)
        notice.vm.childRequestPollNanos = 60_000_000_000
        ledger.queue("poll", [.json(200, Self.envelope(Self.request(status: "granted")))])

        await notice.vm.checkGuardianRequestNow(requestUuid: "request-1", ledgerBaseUrl: T.ledger, notFoundView: .expired)

        XCTAssertEqual(notice.vm.guardianInviteView, .granted)
        XCTAssertEqual(polls.count, 1)
        // Once decided, nothing more is asked.
        await notice.vm.checkGuardianRequestNow(requestUuid: "request-1", ledgerBaseUrl: T.ledger, notFoundView: .expired)
        XCTAssertEqual(polls.count, 1)
    }

    func testSendsTheProvedEmailALinkInstead() async throws {
        let notice = await load()
        await reachHandedOver(notice)
        XCTAssertTrue(notice.vm.canSendGuardianLinkInstead)

        await notice.vm.sendGuardianLinkInstead()?.value

        XCTAssertEqual(notice.vm.childFlowStep, .invited)
        XCTAssertEqual(notice.vm.childRequest?.status, "guardian_invited")
        let link = try XCTUnwrap(requests("/guardian/link").first)
        XCTAssertTrue(link.path.hasSuffix("/child-consent-requests/request-1/guardian/link"))
    }

    func testStopsOfferingALinkOnceTheGuardianHasVerified() async {
        let notice = await load()
        await reachHandedOver(notice)
        XCTAssertTrue(notice.vm.canSendGuardianLinkInstead)
        ledger.queue("poll", [.json(200, Self.envelope(Self.request(status: "guardian_verified")))])

        await notice.vm.checkGuardianRequestNow(requestUuid: "request-1", ledgerBaseUrl: T.ledger, notFoundView: .expired)

        XCTAssertEqual(notice.vm.guardianInviteView, .waiting)
        XCTAssertFalse(notice.vm.canSendGuardianLinkInstead)
        XCTAssertNotNil(notice.vm.guardianPageURL)
    }

    func testOffersNoLinkToAGuardianWhoProvedAMobile() async {
        let notice = await load()
        await continuePastDetails(notice)
        notice.vm.chooseGuardianMethod(.onDevice)
        await handTheDeviceOver(notice, contact: "9876543210")
        notice.vm.handleGuardianCodeChange("123456")
        await notice.vm.confirmGuardianCode()?.value

        XCTAssertEqual(notice.vm.childFlowStep, .handedOver)
        XCTAssertFalse(notice.vm.canSendGuardianLinkInstead)
    }

    func testKeepsTheWorkspacesMethodsWhenALaterPollLeavesThemOut() async {
        ledger.queue("verify", [.json(200, Self.envelope([
            "request": Self.request(status: "guardian_verifying", methods: ["on_device"]),
            "guardian_token": "tok_1",
            "guardian_url": Self.guardianUrl,
        ]))])
        let notice = await load()
        await continuePastDetails(notice, methods: ["on_device"])
        await handTheDeviceOver(notice)
        notice.vm.handleGuardianCodeChange("123456")
        await notice.vm.confirmGuardianCode()?.value
        ledger.queue("poll", [
            .json(200, Self.envelope(Self.request(status: "guardian_verifying"))),
            .json(200, Self.envelope(Self.request(status: "granted"))),
        ])

        await pollHandedOver(notice)

        XCTAssertEqual(polls.count, 2)
        XCTAssertEqual(notice.vm.childRequestLatest?.guardianMethods, [.onDevice])
    }

    func testStartsAgainOnceTheTimeRunsOutThoughTheStatusNeverChanges() async {
        let notice = await load()
        await reachHandedOver(notice)
        var lapsed = Self.request(status: "guardian_verifying")
        lapsed["expires_at"] = "2020-01-01T00:00:00Z"
        ledger.queue("poll", [.json(200, Self.envelope(lapsed))])

        await pollHandedOver(notice)

        XCTAssertEqual(notice.vm.guardianInviteView, .expired)
        XCTAssertEqual(polls.count, 1)
    }

    func testStartsAgainFromTheDetailsWhenAPurgedAttemptReads404() async {
        let notice = await load()
        await reachHandedOver(notice)
        // A link asked for before Start again lands on nothing.
        ledger.delay("link", 0.3)
        let linking = notice.vm.sendGuardianLinkInstead()
        XCTAssertTrue(notice.vm.isSubmittingChild)
        ledger.queue("poll", [.json(404, ["code": 404, "status": "error", "detail": "not found"])])

        await pollHandedOver(notice)
        XCTAssertEqual(notice.vm.guardianInviteView, .expired)
        XCTAssertEqual(polls.count, 1)
        notice.vm.restartChildFlow()

        XCTAssertEqual(notice.vm.childFlowStep, .details)
        XCTAssertTrue(notice.vm.showChildFlow)
        XCTAssertFalse(notice.vm.isSubmittingChild)
        XCTAssertEqual(notice.vm.childFormData.childName, "Aarav Sharma")
        XCTAssertNil(notice.vm.childRequest)
        await linking?.value
        XCTAssertEqual(notice.vm.childFlowStep, .details)
        XCTAssertNil(notice.vm.childRequest)
        XCTAssertNil(notice.vm.childFlowError)

        // The same details open a new request.
        ledger.queue("age-gate", [Self.awaitingGuardian(["link", "on_device"])])
        await notice.vm.handleChildFormSubmit()?.value
        XCTAssertEqual(requests("/age-gate").count, 2)
        XCTAssertEqual(notice.vm.childFlowStep, .method)
    }

    func testDropsAFailedLinkAskedForBeforeStartAgain() async {
        let notice = await load()
        await reachHandedOver(notice)
        ledger.queue("link", [.json(502, ["message": "mail down"])])
        ledger.delay("link", 0.3)
        let linking = notice.vm.sendGuardianLinkInstead()

        notice.vm.restartChildFlow()
        await linking?.value

        XCTAssertNil(notice.vm.childFlowError)
        XCTAssertEqual(notice.vm.childFlowStep, .details)
        XCTAssertEqual(notice.errors.count, 0)
    }

    func testLeavesAnotherPersonsCodeAloneWhenAnEarlierCheckFailsLate() async {
        ledger.queue("verify", [.json(400, ["code": 400, "status": "error", "detail": "wrong code"])])
        ledger.delay("verify", 0.3)
        let notice = await load(token: Self.token(user: "user-123"))
        await continuePastDetails(notice, methods: ["on_device"])
        await handTheDeviceOver(notice)
        notice.vm.handleGuardianCodeChange("111111")
        let checking = notice.vm.confirmGuardianCode()

        await notice.vm.updateIdentity(identity(of: notice.vm, token: Self.token(user: "user-456")))?.value
        await continuePastDetails(notice, methods: ["on_device"])
        await handTheDeviceOver(notice)
        notice.vm.handleGuardianCodeChange("222222")
        await checking?.value

        XCTAssertEqual(notice.vm.guardianCode, "222222")
        XCTAssertNil(notice.vm.childFlowError)
        XCTAssertFalse(notice.vm.isSubmittingChild)
    }

    func testAnotherPersonsTokenForgetsTheOnDeviceAttempt() async {
        let notice = await load(token: Self.token(user: "user-123"))
        await reachHandedOver(notice)

        await notice.vm.updateIdentity(identity(of: notice.vm, token: Self.token(user: "user-456")))?.value

        XCTAssertTrue(notice.vm.showAgeVerification)
        XCTAssertFalse(notice.vm.showChildFlow)
        XCTAssertNil(notice.vm.guardianHandover)
        XCTAssertNil(notice.vm.guardianPageURL)
        XCTAssertEqual(notice.vm.childFlowStep, .details)
    }

    func testOffersALinkWhenTheLedgerNamedNoGuardianPage() async {
        ledger.queue("verify", [Self.handedOver(guardianUrl: nil)])
        let notice = await load()
        await reachHandedOver(notice)

        XCTAssertNil(notice.vm.guardianPageURL)
        XCTAssertTrue(notice.vm.canSendGuardianLinkInstead)
        await notice.vm.sendGuardianLinkInstead()?.value
        XCTAssertEqual(notice.vm.childFlowStep, .invited)
    }

    func testOpensNoGuardianPageThatIsNotAWebAddress() async {
        ledger.queue("verify", [Self.handedOver(guardianUrl: "javascript:alert(1)")])
        let notice = await load()
        let opened = URLBox()
        notice.vm.openURL = { url in
            opened.set(url)
            return true
        }
        await reachHandedOver(notice)

        XCTAssertNil(notice.vm.guardianPageURL)
        notice.vm.openGuardianPage()
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertNil(opened.value)
    }

    func testCloseOnTheHandedOverScreenLeavesWithoutRecordingADecline() async {
        let notice = await load()
        await reachHandedOver(notice)

        notice.vm.dismissNotice()

        XCTAssertEqual(notice.declines.count, 1)
        XCTAssertTrue(requests("/submit-consent").isEmpty)
    }
}

final class URLBox: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: URL?

    var value: URL? {
        lock.lock()
        defer { lock.unlock() }
        return stored
    }

    func set(_ url: URL) {
        lock.lock()
        stored = url
        lock.unlock()
    }
}
