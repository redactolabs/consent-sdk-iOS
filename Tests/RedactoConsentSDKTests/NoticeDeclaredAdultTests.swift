import XCTest
@testable import RedactoConsentSDK

/// The host's `declaredAdult`: port of React's "when the host already recorded
/// an adult declaration" tests.
@MainActor
final class NoticeDeclaredAdultTests: XCTestCase {
    private let code = "320005"

    override func setUp() async throws {
        try await super.setUp()
        await ConsentAPI.clearCache()
        SubmitRecorder.start()
    }

    override func tearDown() async throws {
        SubmitRecorder.stop()
        await ConsentAPI.clearCache()
        try await super.tearDown()
    }

    nonisolated static func noticeData(minor: Bool, childConsent: Bool = false, config: [String: Any] = [:]) -> Data {
        var root = try! JSONSerialization.jsonObject(with: NoticeFixtures.contentData(config: config)) as! [String: Any]
        var detail = root["detail"] as! [String: Any]
        detail["is_minor"] = minor
        if childConsent {
            detail["child_consent_enabled"] = true
        }
        root["detail"] = detail
        return try! JSONSerialization.data(withJSONObject: root)
    }

    private static let confirmFirst: [String: Any] = ["appearance": ["confirm_before_submit": true]]

    private func load(
        minor: Bool = true,
        declaredAdult: Bool = false,
        otpGate: OtpGate? = nil,
        config: [String: Any] = [:]
    ) async -> NoticeUnderTest {
        SubmitRecorder.serveNotice(Self.noticeData(minor: minor, config: config))
        let accepts = CallCounter()
        let declines = CallCounter()
        let errors = CallCounter()
        let vm = ConsentNoticeViewModel(
            noticeId: "notice-1",
            accessToken: NoticeFixtures.agentToken,
            refreshToken: "",
            baseUrl: NoticeFixtures.baseUrl,
            onAccept: { accepts.count += 1 },
            onDecline: { declines.count += 1 },
            onError: { _ in errors.count += 1 },
            otpGate: otpGate,
            declaredAdult: declaredAdult
        )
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

    private func reads() -> Int {
        SubmitRecorder.reads
    }

    private func acceptAll(_ notice: NoticeUnderTest) async {
        notice.vm.handleAccept(mode: .all)
        await waitUntil { !SubmitRecorder.submits.isEmpty }
    }

    private func enterCode(_ notice: NoticeUnderTest) async {
        notice.vm.updateOtpDigits(digitsOf(code))
        await notice.vm.confirmOtp()
    }

    // MARK: - On load

    func testSkipsTheAgeScreenAndSubmitsAsASelfDeclaredAdult() async throws {
        let notice = await load(declaredAdult: true)

        XCTAssertFalse(notice.vm.showAgeVerification)
        XCTAssertFalse(notice.vm.isMinorFlow)
        await acceptAll(notice)

        let submit = try XCTUnwrap(SubmitRecorder.submits.first)
        XCTAssertEqual(submit.body["self_declared_adult"] as? Bool, true)
        XCTAssertNil(notice.vm.errorMessage)
        await waitUntil { notice.accepts.count == 1 }
        XCTAssertEqual(notice.accepts.count, 1)
    }

    func testStillShowsTheAgeScreenWithoutTheDeclaration() async {
        let notice = await load()

        XCTAssertTrue(notice.vm.showAgeVerification)
        XCTAssertTrue(notice.vm.isMinorFlow)
        XCTAssertTrue(SubmitRecorder.submits.isEmpty)
    }

    func testLeavesANoticeThatDoesNotAskForTheAgeUnchanged() async throws {
        let notice = await load(minor: false, declaredAdult: true)

        XCTAssertFalse(notice.vm.showAgeVerification)
        await acceptAll(notice)

        let submit = try XCTUnwrap(SubmitRecorder.submits.first)
        XCTAssertNil(submit.body["self_declared_adult"])
    }

    // iOS opens DigiLocker in the browser while the notice stays up, so there
    // is no redirect to restore. A verification finished in place is kept the
    // same way: the declaration does not replace it.
    func testKeepsAGuardianVerificationAlreadyUnderWay() async throws {
        let notice = await load()
        notice.vm.handleAgeVerificationNo()
        XCTAssertTrue(notice.vm.showGuardianForm)
        notice.vm.verificationReference = "VER_DONE"
        notice.vm.showGuardianForm = false

        notice.vm.updateDeclaredAdult(true)
        XCTAssertTrue(notice.vm.isMinorFlow)
        XCTAssertFalse(notice.vm.selfDeclaredAdult)
        await acceptAll(notice)

        let submit = try XCTUnwrap(SubmitRecorder.submits.first)
        XCTAssertEqual(submit.body["guardian_verification_reference"] as? String, "VER_DONE")
        XCTAssertNil(submit.body["self_declared_adult"])
    }

    // MARK: - Changes on a mounted notice

    func testAppliesADeclarationThatArrivesAfterTheNoticeLoadedWithoutReloadingIt() async throws {
        let notice = await load()
        XCTAssertTrue(notice.vm.showAgeVerification)
        let readsBefore = reads()

        notice.vm.updateDeclaredAdult(true)

        XCTAssertFalse(notice.vm.showAgeVerification)
        await settle()
        XCTAssertEqual(reads(), readsBefore)
        await acceptAll(notice)
        let submit = try XCTUnwrap(SubmitRecorder.submits.first)
        XCTAssertEqual(submit.body["self_declared_adult"] as? Bool, true)
    }

    func testIgnoresADeclarationThatArrivesOnceTheGuardianRouteWasChosen() async {
        let notice = await load()
        notice.vm.handleAgeVerificationNo()
        XCTAssertTrue(notice.vm.showGuardianForm)
        let readsBefore = reads()

        notice.vm.updateDeclaredAdult(true)

        XCTAssertTrue(notice.vm.showGuardianForm)
        XCTAssertTrue(notice.vm.isMinorFlow)
        XCTAssertFalse(notice.vm.showAgeVerification)
        await settle()
        XCTAssertEqual(reads(), readsBefore)
    }

    func testKeepsTheVisitorsTicksWhenTheDeclarationChangesOnANoticeWithoutAnAgeCheck() async {
        let notice = await load(minor: false)
        let before = notice.vm.selectedPurposes[NoticeFixtures.marketing] ?? false
        notice.vm.handlePurposeToggle(NoticeFixtures.marketing)
        let readsBefore = reads()

        notice.vm.updateDeclaredAdult(true)

        XCTAssertEqual(notice.vm.selectedPurposes[NoticeFixtures.marketing] ?? false, !before)
        await settle()
        XCTAssertEqual(reads(), readsBefore)
    }

    func testClosesAnOpenConfirmationWhenTheDeclarationIsWithdrawn() async {
        let notice = await load(declaredAdult: true, config: Self.confirmFirst)
        notice.vm.requestAction(.acceptAll)
        XCTAssertEqual(notice.vm.pendingConfirmAction, .acceptAll)

        notice.vm.updateDeclaredAdult(false)

        XCTAssertTrue(notice.vm.showAgeVerification)
        XCTAssertNil(notice.vm.pendingConfirmAction)
        await settle()
        XCTAssertTrue(SubmitRecorder.submits.isEmpty)
    }

    func testClosesAnOpenConfirmationWhenTheDeclarationIsWithdrawnDuringARefetch() async {
        let notice = await load(declaredAdult: true, config: Self.confirmFirst)
        notice.vm.requestAction(.acceptAll)
        XCTAssertEqual(notice.vm.pendingConfirmAction, .acceptAll)

        // A language change re-reads the notice; the withdrawal lands while it loads.
        var changed = identity(of: notice.vm)
        changed.language = "hi"
        let refetch = notice.vm.updateIdentity(changed, declaredAdult: false)
        XCTAssertNil(notice.vm.pendingConfirmAction)
        await refetch?.value

        XCTAssertTrue(notice.vm.showAgeVerification)
        XCTAssertNil(notice.vm.pendingConfirmAction)
        XCTAssertTrue(SubmitRecorder.submits.isEmpty)
    }

    func testKeepsAnOpenConfirmationWhenTheDeclarationChangesOnANoticeWithoutAnAgeCheck() async {
        let notice = await load(minor: false, config: Self.confirmFirst)
        notice.vm.requestAction(.acceptAll)

        notice.vm.updateDeclaredAdult(true)

        XCTAssertEqual(notice.vm.pendingConfirmAction, .acceptAll)
    }

    func testDropsTheDeclarationWhenTheNextNoticeDoesNotAskForTheAge() async throws {
        let notice = await load(declaredAdult: true)
        XCTAssertFalse(notice.vm.showAgeVerification)

        SubmitRecorder.serveNotice(Self.noticeData(minor: false))
        await notice.vm.updateIdentity(identity(of: notice.vm, noticeId: "notice-456"), declaredAdult: true)?.value

        XCTAssertFalse(notice.vm.selfDeclaredAdult)
        await acceptAll(notice)
        let submit = try XCTUnwrap(SubmitRecorder.submits.first)
        XCTAssertNil(submit.body["self_declared_adult"])
    }

    func testDoesNotCarryAGuardianReferenceOverToTheNextNotice() async throws {
        let notice = await load()
        notice.vm.handleAgeVerificationNo()
        notice.vm.verificationReference = "VER_DONE"
        notice.vm.showGuardianForm = false

        await notice.vm.updateIdentity(identity(of: notice.vm, noticeId: "notice-456"), declaredAdult: true)?.value

        XCTAssertFalse(notice.vm.showAgeVerification)
        await acceptAll(notice)
        let submit = try XCTUnwrap(SubmitRecorder.submits.first)
        XCTAssertEqual(submit.body["self_declared_adult"] as? Bool, true)
        XCTAssertNil(submit.body["guardian_verification_reference"])
    }

    // MARK: - Behind the OTP gate

    func testSubmitsTheVerifiedAcceptOnceTheReplacementTokenArrives() async throws {
        let notice = await load(declaredAdult: true, otpGate: VerifierSpy().gate())
        notice.vm.handleAccept(mode: .all)
        await enterCode(notice)
        await settle()
        XCTAssertTrue(SubmitRecorder.submits.isEmpty)

        notice.vm.updateIdentity(identity(of: notice.vm, token: NoticeFixtures.customerToken), declaredAdult: true)
        await waitUntil { !SubmitRecorder.submits.isEmpty }

        let submit = try XCTUnwrap(SubmitRecorder.submits.first)
        XCTAssertEqual(submit.authorization, "Bearer \(NoticeFixtures.customerToken)")
        XCTAssertEqual(submit.body["self_declared_adult"] as? Bool, true)
    }

    func testDropsTheVerifiedAcceptWhenTheWithdrawalArrivesWithTheReplacementToken() async {
        let notice = await load(declaredAdult: true, otpGate: VerifierSpy().gate())
        notice.vm.handleAccept(mode: .all)
        await enterCode(notice)

        await notice.vm.updateIdentity(identity(of: notice.vm, token: NoticeFixtures.customerToken), declaredAdult: false)?.value
        await settle()

        XCTAssertTrue(notice.vm.showAgeVerification)
        XCTAssertTrue(SubmitRecorder.submits.isEmpty)
    }

    func testDropsAnAcceptVerifiedByOtpAfterTheDeclarationWasWithdrawn() async {
        let verifier = PendingVerifier()
        let gate = OtpGate(required: true, onVerify: { code in try await verifier.verify(code) })
        let notice = await load(declaredAdult: true, otpGate: gate)
        notice.vm.handleAccept(mode: .all)
        notice.vm.updateOtpDigits(digitsOf(code))
        let confirming = Task { await notice.vm.confirmOtp() }
        await waitUntil { verifier.started }

        notice.vm.updateDeclaredAdult(false)
        verifier.succeed()
        await confirming.value
        await notice.vm.updateIdentity(identity(of: notice.vm, token: NoticeFixtures.customerToken), declaredAdult: false)?.value
        await settle()

        XCTAssertTrue(notice.vm.showAgeVerification)
        XCTAssertTrue(SubmitRecorder.submits.isEmpty)
        notice.vm.handleAgeVerificationYes()
        XCTAssertNil(notice.vm.errorMessage)
        await settle()
        XCTAssertTrue(SubmitRecorder.submits.isEmpty)
    }

    func testCancelsTheAcceptTheCodePanelHoldsWhenTheDeclarationIsWithdrawn() async {
        let spy = VerifierSpy()
        let notice = await load(declaredAdult: true, otpGate: spy.gate())
        let ownTicks = notice.vm.selectedPurposes
        notice.vm.handleAccept(mode: .all)
        XCTAssertTrue(notice.vm.otpPanel.isOpen)
        XCTAssertNotEqual(notice.vm.selectedPurposes, ownTicks)

        notice.vm.updateDeclaredAdult(false)
        XCTAssertTrue(notice.vm.showAgeVerification)
        notice.vm.handleAgeVerificationYes()

        XCTAssertFalse(notice.vm.otpPanel.isOpen)
        XCTAssertEqual(notice.vm.selectedPurposes, ownTicks)
        XCTAssertTrue(spy.calls.isEmpty)
        await settle()
        XCTAssertTrue(SubmitRecorder.submits.isEmpty)
    }

    // React holds a fresh accept after the verify until the replacement token
    // arrives. iOS has always sent an accept made after a verify on the token
    // it holds (OtpGateNoticeTests.testNeverReopensOnceVerifiedAndAManualAcceptSubmitsOnce),
    // so here the panel stays closed and the fresh accept goes out once,
    // under the visitor's new answer.
    func testAFreshAcceptAfterAWithdrawalDoesNotReopenThePanel() async throws {
        let verifier = PendingVerifier()
        let gate = OtpGate(required: true, onVerify: { code in try await verifier.verify(code) })
        let notice = await load(declaredAdult: true, otpGate: gate)
        notice.vm.handleAccept(mode: .all)
        notice.vm.updateOtpDigits(digitsOf(code))
        let confirming = Task { await notice.vm.confirmOtp() }
        await waitUntil { verifier.started }

        notice.vm.updateDeclaredAdult(false)
        verifier.succeed()
        await confirming.value
        XCTAssertTrue(notice.vm.showAgeVerification)
        notice.vm.handleAgeVerificationYes()
        await settle()
        XCTAssertTrue(SubmitRecorder.submits.isEmpty)

        await acceptAll(notice)

        XCTAssertFalse(notice.vm.otpPanel.isOpen)
        XCTAssertEqual(SubmitRecorder.submits.count, 1)
        let submit = try XCTUnwrap(SubmitRecorder.submits.first)
        XCTAssertEqual(submit.body["self_declared_adult"] as? Bool, true)
    }
}
