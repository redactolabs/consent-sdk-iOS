import XCTest
@testable import RedactoConsentSDK

final class DeclineConsentTests: XCTestCase {
    private func selection(selected: Bool, status: String) -> PurposeSelection {
        PurposeSelection(selected: selected, status: status, needsReconsent: false, dataElements: [:])
    }

    func testAnEmptyRecordIsRecordable() {
        XCTAssertTrue(DeclineConsent.canRecord(purposeSelections: [:], productPurposeSelections: nil, validateAgainst: "all"))
        XCTAssertTrue(DeclineConsent.canRecord(purposeSelections: [:], productPurposeSelections: [:], validateAgainst: "all"))
    }

    func testAMissingRecordIsNotRecordable() {
        XCTAssertFalse(DeclineConsent.canRecord(purposeSelections: nil, productPurposeSelections: nil, validateAgainst: "all"))
        XCTAssertFalse(DeclineConsent.canRecord(purposeSelections: nil, productPurposeSelections: [:], validateAgainst: "all"))
    }

    func testValidateAgainstOtherThanAllNeverRecords() {
        XCTAssertFalse(DeclineConsent.canRecord(purposeSelections: [:], productPurposeSelections: nil, validateAgainst: "required"))
        XCTAssertFalse(DeclineConsent.canRecord(purposeSelections: [:], productPurposeSelections: nil, validateAgainst: ""))
    }

    func testASelectedFlatEntryBlocks() {
        let record = ["purpose-a": selection(selected: true, status: "")]
        XCTAssertFalse(DeclineConsent.canRecord(purposeSelections: record, productPurposeSelections: nil, validateAgainst: "all"))
    }

    func testAnActiveFlatEntryBlocksEvenUnselected() {
        let record = ["purpose-a": selection(selected: false, status: "ACTIVE")]
        XCTAssertFalse(DeclineConsent.canRecord(purposeSelections: record, productPurposeSelections: nil, validateAgainst: "all"))
    }

    func testAGrantUnderAnyProductBlocks() {
        let selected = ["prod-b": ["purpose-a": selection(selected: true, status: "")]]
        let active = ["prod-b": ["purpose-a": selection(selected: false, status: "ACTIVE")]]
        XCTAssertFalse(DeclineConsent.canRecord(purposeSelections: [:], productPurposeSelections: selected, validateAgainst: "all"))
        XCTAssertFalse(DeclineConsent.canRecord(purposeSelections: [:], productPurposeSelections: active, validateAgainst: "all"))
    }

    func testAMultiProductNoticeWithoutPerProductStateCountsOnlyRecordedState() {
        let inactive = [
            "purpose-a": selection(selected: false, status: "INACTIVE"),
            "purpose-b": selection(selected: false, status: "INACTIVE"),
        ]
        XCTAssertTrue(DeclineConsent.canRecord(purposeSelections: inactive, productPurposeSelections: nil, validateAgainst: "all", isMultiProduct: true))
        XCTAssertTrue(DeclineConsent.canRecord(purposeSelections: [:], productPurposeSelections: nil, validateAgainst: "all", isMultiProduct: true))

        var declined = inactive
        declined["purpose-b"] = selection(selected: false, status: "DECLINED")
        XCTAssertFalse(DeclineConsent.canRecord(purposeSelections: declined, productPurposeSelections: nil, validateAgainst: "all", isMultiProduct: true))
        XCTAssertTrue(DeclineConsent.canRecord(purposeSelections: declined, productPurposeSelections: [:], validateAgainst: "all", isMultiProduct: true))
        XCTAssertTrue(DeclineConsent.canRecord(purposeSelections: declined, productPurposeSelections: nil, validateAgainst: "all", isMultiProduct: false))

        var withElements = inactive
        withElements["purpose-b"] = PurposeSelection(
            selected: false,
            status: "INACTIVE",
            needsReconsent: false,
            dataElements: ["element-a": DataElementSelection(selected: false, enabled: true, required: false)]
        )
        XCTAssertFalse(DeclineConsent.canRecord(purposeSelections: withElements, productPurposeSelections: nil, validateAgainst: "all", isMultiProduct: true))
    }

    func testRefusedOrEndedEntriesStillRecord() {
        let record = [
            "purpose-a": selection(selected: false, status: "WITHDRAWN"),
            "purpose-b": selection(selected: false, status: "DECLINED"),
            "purpose-c": selection(selected: false, status: "EXPIRED"),
        ]
        let perProduct = ["prod-a": ["purpose-a": selection(selected: false, status: "INACTIVE")]]
        XCTAssertTrue(DeclineConsent.canRecord(purposeSelections: record, productPurposeSelections: perProduct, validateAgainst: "all"))
    }

    func testTheDeclinedPurposesUnselectEveryRowAndKeepTheProduct() throws {
        let content = try NoticeProductFixtures.notice(
            products: NoticeProductFixtures.twoProducts(),
            purposes: [NoticeProductFixtures.shared, NoticeProductFixtures.onlyA, NoticeProductFixtures.onlyB]
        )
        let ac = content.detail.activeConfig
        let rows = ProductMatrix.noticePurposeRows(ac.products, ac.purposes, order: ac.productPurposeOrder)

        let purposes = DeclineConsent.purposes(rows: rows)

        XCTAssertEqual(purposes.map { "\($0.productUuid ?? "")/\($0.uuid)" }, rows.map { "\($0.productUuid ?? "")/\($0.purpose.uuid)" })
        XCTAssertEqual(Set(purposes.compactMap(\.productUuid)), ["prod-a", "prod-b"])
        XCTAssertTrue(purposes.allSatisfy { !$0.selected })
        let optional = purposes.flatMap(\.dataElements).filter { !$0.required }
        XCTAssertFalse(optional.isEmpty)
        XCTAssertTrue(optional.allSatisfy { !$0.selected })
    }

    func testOnlyALedgerReadThatTheWriteAlsoReachesIsRecordable() {
        let legacy = NoticeBaseUrl.resolve(baseUrl: TransportFixtures.python, ledgerBaseUrl: TransportFixtures.ledger)
        XCTAssertEqual(legacy.ledgerReadAndWrite(specificUuid: nil, isSandbox: false), TransportFixtures.ledger)
        XCTAssertNil(legacy.ledgerReadAndWrite(specificUuid: "app-1", isSandbox: false))
        XCTAssertNil(legacy.ledgerReadAndWrite(specificUuid: nil, isSandbox: true))

        let noLedger = NoticeBaseUrl.resolve(baseUrl: TransportFixtures.python, ledgerBaseUrl: nil)
        XCTAssertNil(noLedger.ledgerReadAndWrite(specificUuid: nil, isSandbox: false))

        let host = NoticeBaseUrl.resolve(baseUrl: "https://api.example.test", ledgerBaseUrl: nil)
        XCTAssertEqual(host.ledgerReadAndWrite(specificUuid: nil, isSandbox: false), "https://api.example.test/consent-ledger")
        XCTAssertNil(host.ledgerReadAndWrite(specificUuid: nil, isSandbox: true))
    }
}

@MainActor
final class NoticeDeclineTests: XCTestCase {
    typealias N = NoticeProductFixtures

    private final class SubmitOutcomes: @unchecked Sendable {
        private let lock = NSLock()
        private var queued: [TransportStubResponse] = []

        func queue(_ responses: TransportStubResponse...) {
            lock.lock()
            queued.append(contentsOf: responses)
            lock.unlock()
        }

        func next() -> TransportStubResponse {
            lock.lock()
            defer { lock.unlock() }
            return queued.isEmpty ? .json(200, ["code": 200, "status": "success"]) : queued.removeFirst()
        }
    }

    private final class ServedNotice: @unchecked Sendable {
        private let lock = NSLock()
        private var data = NoticeFixtures.contentData(purposeSelections: [:])

        func serve(_ next: Data) {
            lock.lock()
            data = next
            lock.unlock()
        }

        func current() -> Data {
            lock.lock()
            defer { lock.unlock() }
            return data
        }
    }

    private let outcomes = SubmitOutcomes()
    private let served = ServedNotice()

    override func setUp() async throws {
        try await super.setUp()
        await ConsentAPI.clearCache()
        let outcomes = self.outcomes
        let served = self.served
        TransportStubProtocol.install { request in
            if request.path.hasSuffix("/submit-consent") {
                return outcomes.next()
            }
            if request.path.contains("/notices/"), !request.path.contains("/audio/") {
                return TransportStubResponse(status: 200, body: served.current(), failure: nil)
            }
            return .json(404, ["message": "not stubbed"])
        }
    }

    override func tearDown() async throws {
        TransportStubProtocol.uninstall()
        await ConsentAPI.clearCache()
        try await super.tearDown()
    }

    private final class Calls {
        var accepts = 0
        var declines = 0
        var errors = 0
        var submitsWhenDeclined: Int?
    }

    private struct DeclineNotice {
        let vm: ConsentNoticeViewModel
        let calls: Calls
    }

    private enum Load {
        case fetch
        case onAppear
    }

    private let personA = PCFixtures.jwt(["organisation_uuid": "org-1", "workspace_uuid": "ws-1", "user_uuid": "person-a", "iat": 1])
    private let personARefreshed = PCFixtures.jwt(["organisation_uuid": "org-1", "workspace_uuid": "ws-1", "user_uuid": "person-a", "iat": 2])
    private let personB = PCFixtures.jwt(["organisation_uuid": "org-1", "workspace_uuid": "ws-1", "user_uuid": "person-b", "iat": 1])

    private func identity(
        of vm: ConsentNoticeViewModel,
        token: String,
        noticeId: String? = nil,
        language: String? = nil,
        ledgerBaseUrl: String? = nil
    ) -> NoticeIdentity {
        NoticeIdentity(
            noticeId: noticeId ?? vm.noticeId,
            accessToken: token,
            refreshToken: vm.refreshToken,
            language: language ?? vm.initialLanguage,
            applicationId: vm.applicationId,
            ledgerBaseUrl: ledgerBaseUrl ?? vm.ledgerBaseUrl,
            validateAgainst: vm.validateAgainst,
            includeFullyConsentedData: vm.includeFullyConsentedData,
            sandbox: NoticeSandboxInputs()
        )
    }

    private var submits: [TransportStubRequest] {
        TransportStubProtocol.requests(pathSuffix: "/submit-consent")
    }

    private var noticeReads: Int {
        TransportStubProtocol.requests(pathSuffix: "/notices/notice-1").count
    }

    private static let declineFailedText = "We couldn't record that you declined. Press Decline again to close."

    private func makeViewModel(
        accessToken: String,
        baseUrl: String,
        ledgerBaseUrl: String?,
        applicationId: String?,
        sandbox: SandboxConfig?,
        otpGate: OtpGate?,
        settings: ConsentSettings?,
        calls: Calls
    ) -> ConsentNoticeViewModel {
        ConsentNoticeViewModel(
            noticeId: "notice-1",
            accessToken: accessToken,
            refreshToken: "",
            baseUrl: baseUrl,
            ledgerBaseUrl: ledgerBaseUrl,
            sandbox: sandbox,
            settings: settings,
            onAccept: { calls.accepts += 1 },
            onDecline: {
                calls.declines += 1
                calls.submitsWhenDeclined = TransportStubProtocol.requests(pathSuffix: "/submit-consent").count
            },
            onError: { _ in calls.errors += 1 },
            applicationId: applicationId,
            otpGate: otpGate
        )
    }

    private func makeDeclineNotice(
        notice: Data = NoticeFixtures.contentData(purposeSelections: [:]),
        accessToken: String = NoticeFixtures.agentToken,
        baseUrl: String = NoticeFixtures.baseUrl,
        ledgerBaseUrl: String? = TransportFixtures.ledger,
        applicationId: String? = nil,
        sandbox: SandboxConfig? = nil,
        otpGate: OtpGate? = nil,
        settings: ConsentSettings? = nil,
        load: Load = .fetch
    ) async -> DeclineNotice {
        served.serve(notice)
        let calls = Calls()
        let vm = makeViewModel(
            accessToken: accessToken,
            baseUrl: baseUrl,
            ledgerBaseUrl: ledgerBaseUrl,
            applicationId: applicationId,
            sandbox: sandbox,
            otpGate: otpGate,
            settings: settings,
            calls: calls
        )
        switch load {
        case .fetch:
            await vm.fetchContent().value
        case .onAppear:
            await vm.startLoading().value
        }
        XCTAssertNotNil(vm.content)
        return DeclineNotice(vm: vm, calls: calls)
    }

    private func assertLeftWithoutRecording(_ notice: DeclineNotice, file: StaticString = #filePath, line: UInt = #line) async {
        await settle()
        XCTAssertEqual(notice.calls.declines, 1, file: file, line: line)
        XCTAssertTrue(submits.isEmpty, file: file, line: line)
    }

    // MARK: - Recording

    func testDeclineRecordsARefusalOfEveryPurposeThenCallsOnDecline() async {
        let notice = await makeDeclineNotice()
        notice.vm.handlePurposeToggle(NoticeFixtures.orders)
        notice.vm.handlePurposeToggle(NoticeFixtures.marketing)
        notice.vm.handleDataElementToggle(NoticeFixtures.phone, purposeUuid: NoticeFixtures.orders)

        notice.vm.requestAction(.decline)
        await waitUntil { notice.calls.declines == 1 }

        XCTAssertEqual(submits.count, 1)
        XCTAssertEqual(notice.calls.submitsWhenDeclined, 1)
        XCTAssertTrue(submits[0].url.absoluteString.hasPrefix(TransportFixtures.ledger))
        let body = submits[0].jsonBody ?? [:]
        XCTAssertEqual(body["declined"] as? Bool, true)
        XCTAssertEqual(submits[0].header("Authorization"), "Bearer \(NoticeFixtures.agentToken)")
        let captured = CapturedSubmit(authorization: nil, body: body)
        XCTAssertEqual(captured.selectedByPurpose, [NoticeFixtures.orders: false, NoticeFixtures.marketing: false])
        XCTAssertEqual(captured.dataElements(of: NoticeFixtures.orders)[NoticeFixtures.phone], false)
        XCTAssertEqual(captured.dataElements(of: NoticeFixtures.marketing), [NoticeFixtures.email: false])
        XCTAssertEqual(notice.calls.accepts, 0)
        XCTAssertEqual(notice.calls.errors, 0)
        XCTAssertFalse(notice.vm.isSubmitting)
    }

    func testTheApiHostReadsAndWritesTheLedgerSoTheDeclineRecords() async {
        let notice = await makeDeclineNotice(baseUrl: "https://api.example.test", ledgerBaseUrl: nil)

        notice.vm.handleDecline()
        await waitUntil { notice.calls.declines == 1 }

        XCTAssertEqual(submits.count, 1)
        XCTAssertTrue(submits[0].url.absoluteString.hasPrefix("https://api.example.test/consent-ledger/"))
        XCTAssertEqual(submits[0].jsonBody?["declined"] as? Bool, true)
    }

    func testAMultiProductDeclineSendsOneUnselectedRowPerProductAndPurpose() async throws {
        let data = try N.noticeData(
            products: N.twoProducts(),
            purposes: [N.shared, N.onlyA, N.onlyB],
            detail: ["purpose_selections": [String: Any](), "product_purpose_selections": [String: Any]()]
        )
        let notice = await makeDeclineNotice(notice: data)
        notice.vm.handleProductCheckboxChange("prod-a", to: true)

        notice.vm.handleDecline()
        await waitUntil { notice.calls.declines == 1 }

        XCTAssertEqual(submits.count, 1)
        let purposes = submits[0].jsonBody?["purposes"] as? [[String: Any]] ?? []
        let pairs = purposes.map { "\($0["product_uuid"] as? String ?? "")/\($0["purpose_uuid"] as? String ?? "")" }
        XCTAssertEqual(Set(pairs), [
            "prod-a/purpose-shared", "prod-a/purpose-only-a",
            "prod-b/purpose-shared", "prod-b/purpose-only-b",
        ])
        XCTAssertEqual(pairs.count, 4)
        XCTAssertTrue(purposes.allSatisfy { $0["selected"] as? Bool == false })
        let extras = purposes.flatMap { $0["data_elements"] as? [[String: Any]] ?? [] }
            .filter { ($0["uuid"] as? String)?.hasSuffix("-extra") == true }
        XCTAssertEqual(extras.count, 4)
        XCTAssertTrue(extras.allSatisfy { $0["selected"] as? Bool == false })
    }

    func testAConfirmedDeclineRecords() async {
        let notice = await makeDeclineNotice(settings: ConsentSettings(confirmBeforeSubmit: true))

        notice.vm.requestAction(.decline)
        await settle()
        XCTAssertEqual(notice.vm.pendingConfirmAction, .decline)
        XCTAssertTrue(submits.isEmpty)

        notice.vm.confirmPendingAction(.decline)
        await waitUntil { notice.calls.declines == 1 }

        XCTAssertEqual(submits.count, 1)
        XCTAssertEqual(submits[0].jsonBody?["declined"] as? Bool, true)
    }

    func testAFailedDeclineShowsTheDeclineMessageThenTheNextDeclineClosesWithoutRecording() async {
        outcomes.queue(.json(400, ["message": "This notice is no longer accepting responses."]))
        let notice = await makeDeclineNotice()

        notice.vm.handleDecline()
        await waitUntil { notice.calls.errors == 1 }
        await settle()

        XCTAssertEqual(submits.count, 1)
        XCTAssertEqual(notice.calls.declines, 0)
        XCTAssertEqual(notice.vm.errorMessage, Self.declineFailedText)
        XCTAssertEqual(NoticeCopy.declineFailed, Self.declineFailedText)
        XCTAssertFalse(notice.vm.isSubmitting)

        notice.vm.handleDecline()
        await settle()

        XCTAssertEqual(notice.calls.declines, 1)
        XCTAssertEqual(submits.count, 1)
        XCTAssertEqual(notice.calls.errors, 1)
    }

    func testADeclineThatSettlesAfterThePersonChangedLeavesTheNewNoticeAlone() async {
        outcomes.queue(.json(400, ["message": "Late failure"]))
        let notice = await makeDeclineNotice(accessToken: personA)

        notice.vm.handleDecline()
        let reload = notice.vm.updateIdentity(identity(of: notice.vm, token: personB))
        await waitUntil { submits.count == 1 }
        await reload?.value
        await settle()

        XCTAssertEqual(notice.calls.errors, 0)
        XCTAssertEqual(notice.calls.declines, 0)
        XCTAssertNil(notice.vm.errorMessage)
        XCTAssertFalse(notice.vm.isSubmitting)

        notice.vm.handleDecline()
        await waitUntil { notice.calls.declines == 1 }

        XCTAssertEqual(submits.count, 2)
        XCTAssertEqual(submits[1].header("Authorization"), "Bearer \(personB)")
    }

    func testADeclineThatSettlesAfterTheNoticeWentToAnotherPersonAndBackLeavesItAlone() async {
        let notice = await makeDeclineNotice(accessToken: personA)

        notice.vm.handleDecline()
        _ = notice.vm.updateIdentity(identity(of: notice.vm, token: personB))
        let back = notice.vm.updateIdentity(identity(of: notice.vm, token: personA))
        await waitUntil { submits.count == 1 }
        await back?.value
        await settle()

        XCTAssertEqual(notice.calls.declines, 0)
        XCTAssertEqual(notice.calls.errors, 0)
        XCTAssertFalse(notice.vm.isSubmitting)
        XCTAssertFalse(notice.vm.writeInFlight)
    }

    func testADeclineThatSettlesAfterTheLedgerChangedLeavesTheNoticeAlone() async {
        let notice = await makeDeclineNotice()
        let scope = notice.vm.declineScope

        notice.vm.handleDecline()
        let reload = notice.vm.updateIdentity(identity(of: notice.vm, token: notice.vm.accessToken, ledgerBaseUrl: "https://ledger-two.test"))
        XCTAssertNotEqual(notice.vm.declineScope, scope)
        await waitUntil { submits.count == 1 }
        await reload?.value
        await settle()

        XCTAssertEqual(notice.calls.declines, 0)
        XCTAssertTrue(submits[0].url.absoluteString.hasPrefix(TransportFixtures.ledger))
        XCTAssertFalse(notice.vm.isSubmitting)
    }

    func testASucceededDeclineForAnEarlierNoticeDoesNotCloseTheNewOne() async {
        let notice = await makeDeclineNotice()

        notice.vm.handleDecline()
        notice.vm.noticeId = "notice-2"
        await waitUntil { submits.count == 1 }
        await settle()

        XCTAssertEqual(notice.calls.declines, 0)
        XCTAssertFalse(notice.vm.isSubmitting)
    }

    // MARK: - Where the notice was read

    func testANoticeReadWithAnApplicationIdRecordsNothing() async {
        let notice = await makeDeclineNotice(applicationId: "app-1")
        XCTAssertFalse(TransportStubProtocol.requests(pathSuffix: "/notices/notice-1")[0].url.absoluteString.hasPrefix(TransportFixtures.ledger))

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testASandboxNoticeRecordsNothing() async {
        let notice = await makeDeclineNotice(accessToken: "", sandbox: TransportFixtures.sandbox)

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testANoticeWithoutALedgerRecordsNothing() async {
        let notice = await makeDeclineNotice(ledgerBaseUrl: nil)

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testANoticeThatWasNeverReadRecordsNothing() async {
        let calls = Calls()
        let vm = makeViewModel(
            accessToken: NoticeFixtures.agentToken,
            baseUrl: NoticeFixtures.baseUrl,
            ledgerBaseUrl: TransportFixtures.ledger,
            applicationId: nil,
            sandbox: nil,
            otpGate: nil,
            settings: nil,
            calls: calls
        )
        vm.content = NoticeFixtures.content(purposeSelections: [:])
        vm.isLoading = false

        vm.handleDecline()
        await settle()

        XCTAssertEqual(calls.declines, 1)
        XCTAssertTrue(submits.isEmpty)
    }

    // MARK: - Cached reads

    func testANoticeOpenedAfterAFailedAcceptReadsTheGrantFromTheNetworkAndDeclineSendsNothing() async {
        outcomes.queue(.json(400, ["message": "Accept failed"]))
        let first = await makeDeclineNotice()
        first.vm.handleAccept(mode: .all)
        await waitUntil { first.calls.errors == 1 }
        await settle()
        XCTAssertEqual(submits.count, 1)

        let reads = noticeReads
        let second = await makeDeclineNotice(
            notice: NoticeFixtures.contentData(purposeSelections: [NoticeFixtures.orders: N.recorded()]),
            load: .onAppear
        )

        XCTAssertEqual(noticeReads, reads + 1)
        XCTAssertEqual(second.vm.content?.detail.purposeSelections?[NoticeFixtures.orders]?.selected, true)
        second.vm.handleDecline()
        await settle()

        XCTAssertEqual(second.calls.declines, 1)
        XCTAssertEqual(submits.count, 1)
        XCTAssertEqual(submits[0].jsonBody?["declined"] as? Bool, false)
    }

    func testAnAcceptDropsTheCachedNoticeBeforeItIsSent() async {
        outcomes.queue(.json(400, ["message": "Accept failed"]))
        let first = await makeDeclineNotice()
        first.vm.handleAccept(mode: .all)
        await waitUntil { first.calls.errors == 1 }
        await settle()

        let reads = noticeReads
        let second = await makeDeclineNotice(
            notice: NoticeFixtures.contentData(purposeSelections: [NoticeFixtures.orders: N.recorded()])
        )

        XCTAssertEqual(noticeReads, reads + 1)
        second.vm.handleDecline()
        await settle()

        XCTAssertEqual(second.calls.declines, 1)
        XCTAssertEqual(submits.count, 1)
    }

    func testOpeningTheNoticeReadsItFromTheNetworkNotTheCache() async {
        _ = await makeDeclineNotice()

        let reads = noticeReads
        let second = await makeDeclineNotice(
            notice: NoticeFixtures.contentData(purposeSelections: [NoticeFixtures.orders: N.recorded()]),
            load: .onAppear
        )

        XCTAssertEqual(noticeReads, reads + 1)
        second.vm.handleDecline()

        await assertLeftWithoutRecording(second)
    }

    func testANoticeServedFromTheCacheAfterSwitchingBackRecordsNothing() async {
        let notice = await makeDeclineNotice()
        XCTAssertEqual(noticeReads, 1)

        await notice.vm.updateIdentity(identity(of: notice.vm, token: notice.vm.accessToken, noticeId: "notice-2"))?.value
        await notice.vm.updateIdentity(identity(of: notice.vm, token: notice.vm.accessToken, noticeId: "notice-1"))?.value

        XCTAssertEqual(noticeReads, 1)
        XCTAssertNotNil(notice.vm.content)
        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testAFreshNetworkReadWhenTheNoticeOpensRecords() async {
        let notice = await makeDeclineNotice(load: .onAppear)
        XCTAssertEqual(noticeReads, 1)

        notice.vm.handleDecline()
        await waitUntil { notice.calls.declines == 1 }

        XCTAssertEqual(submits.count, 1)
        XCTAssertEqual(submits[0].jsonBody?["declined"] as? Bool, true)
    }

    // MARK: - Nothing recorded

    func testAnAlreadyGrantedPurposeIsNeverWithdrawnByADecline() async {
        let notice = await makeDeclineNotice(notice: NoticeFixtures.contentData(purposeSelections: [NoticeFixtures.orders: N.recorded()]))

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testAnActiveRecordUnderAProductIsNeverWithdrawnByADecline() async throws {
        let data = try N.noticeData(
            products: N.twoProducts(),
            purposes: [N.shared, N.onlyA, N.onlyB],
            detail: [
                "purpose_selections": [String: Any](),
                "product_purpose_selections": ["prod-b": ["purpose-shared": N.recorded(selected: false, status: "ACTIVE")]],
            ]
        )
        let notice = await makeDeclineNotice(notice: data)

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testAMultiProductNoticeWithAFlatRecordButNoPerProductStateRecordsNothing() async throws {
        let data = try N.noticeData(
            products: N.twoProducts(),
            purposes: [N.shared, N.onlyA, N.onlyB],
            detail: ["purpose_selections": ["purpose-shared": N.recorded(selected: false, status: "DECLINED")]]
        )
        let notice = await makeDeclineNotice(notice: data)

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testAMultiProductNoticeWhoseFlatEntriesAreAllInactiveRecordsWithoutPerProductState() async throws {
        let data = try N.noticeData(
            products: N.twoProducts(),
            purposes: [N.shared, N.onlyA, N.onlyB],
            detail: ["purpose_selections": [
                "purpose-shared": N.recorded(selected: false, status: "INACTIVE"),
                "purpose-only-a": N.recorded(selected: false, status: "INACTIVE"),
                "purpose-only-b": N.recorded(selected: false, status: "INACTIVE"),
            ]]
        )
        let notice = await makeDeclineNotice(notice: data)

        notice.vm.handleDecline()
        await waitUntil { notice.calls.declines == 1 }

        XCTAssertEqual(submits.count, 1)
        XCTAssertEqual(submits[0].jsonBody?["declined"] as? Bool, true)
    }

    func testAFirstVisitToAMultiProductNoticeRecordsWithoutPerProductState() async throws {
        let data = try N.noticeData(
            products: N.twoProducts(),
            purposes: [N.shared, N.onlyA, N.onlyB],
            detail: ["purpose_selections": [String: Any]()]
        )
        let notice = await makeDeclineNotice(notice: data)

        notice.vm.handleDecline()
        await waitUntil { notice.calls.declines == 1 }

        XCTAssertEqual(submits.count, 1)
    }

    func testAPreviouslyWithdrawnRecordStillRecords() async {
        let notice = await makeDeclineNotice(notice: NoticeFixtures.contentData(purposeSelections: [
            NoticeFixtures.orders: N.recorded(selected: false, status: "WITHDRAWN"),
        ]))

        notice.vm.handleDecline()
        await waitUntil { notice.calls.declines == 1 }

        XCTAssertEqual(submits.count, 1)
    }

    func testAReadWithoutPurposeSelectionsRecordsNothing() async {
        let notice = await makeDeclineNotice(notice: NoticeFixtures.contentData())

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testValidateAgainstRequiredRecordsNothing() async {
        let notice = await makeDeclineNotice()
        notice.vm.validateAgainst = ValidateAgainst.required.rawValue

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testAFailedNoticeReadRecordsNothing() async {
        let notice = await makeDeclineNotice()
        notice.vm.fetchErrorMessage = "Could not load"

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testDeclineBeforeTheOtpStepRecordsNothing() async {
        let notice = await makeDeclineNotice(otpGate: VerifierSpy().gate())

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testDeclineAfterTheCodeButBeforeTheNewTokenRecordsNothing() async {
        let notice = await makeDeclineNotice(accessToken: personA, otpGate: VerifierSpy().gate())
        notice.vm.otpFlow.markVerifiedWithoutAccept(token: personA, person: notice.vm.declinePerson)

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    private func verifyOtpWithoutAccept(_ notice: DeclineNotice) async {
        notice.vm.handleAccept(mode: .all)
        XCTAssertTrue(notice.vm.otpLocked)
        notice.vm.updateOtpDigits(digitsOf("320005"))
        await notice.vm.confirmOtp()
        notice.vm.otpFlow.dropDeferredAccept()
        XCTAssertFalse(notice.vm.otpLocked)
    }

    func testDeclineOnceTheVerifiedPersonsRefreshedTokenArrivesRecordsForThatPerson() async {
        let notice = await makeDeclineNotice(accessToken: personA, otpGate: VerifierSpy().gate())
        await verifyOtpWithoutAccept(notice)
        await notice.vm.updateIdentity(identity(of: notice.vm, token: personARefreshed))?.value

        notice.vm.handleDecline()
        await waitUntil { notice.calls.declines == 1 }

        XCTAssertEqual(submits.count, 1)
        XCTAssertEqual(submits[0].header("Authorization"), "Bearer \(personARefreshed)")
        XCTAssertEqual(submits[0].jsonBody?["declined"] as? Bool, true)
    }

    func testAnOtpPassedByOnePersonDoesNotLetAnotherPersonsDeclineRecord() async {
        let notice = await makeDeclineNotice(accessToken: personA, otpGate: VerifierSpy().gate())
        await verifyOtpWithoutAccept(notice)
        await notice.vm.updateIdentity(identity(of: notice.vm, token: personB))?.value
        XCTAssertNotNil(notice.vm.content)

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testDeclineOnTheAgeScreenRecordsNothing() async {
        let notice = await makeDeclineNotice()
        notice.vm.isMinorFlow = true
        notice.vm.showAgeVerification = true

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testAnAdultWhoAnswersYesOnAnAgeCheckNoticeRecords() async throws {
        var root = try XCTUnwrap(JSONSerialization.jsonObject(with: NoticeFixtures.contentData(purposeSelections: [:])) as? [String: Any])
        var detail = try XCTUnwrap(root["detail"] as? [String: Any])
        detail["is_minor"] = true
        root["detail"] = detail
        let data = try JSONSerialization.data(withJSONObject: root)
        let notice = await makeDeclineNotice(notice: data)
        XCTAssertTrue(notice.vm.showAgeVerification)

        notice.vm.handleAgeVerificationYes()
        notice.vm.handleDecline()
        await waitUntil { notice.calls.declines == 1 }

        XCTAssertEqual(submits.count, 1)
        XCTAssertEqual(submits[0].jsonBody?["declined"] as? Bool, true)
        XCTAssertEqual(submits[0].jsonBody?["self_declared_adult"] as? Bool, true)
    }

    func testAGuardianVerifiedMinorsDeclineRecordsNothing() async {
        let notice = await makeDeclineNotice()
        notice.vm.isMinor = true
        notice.vm.isMinorFlow = true
        notice.vm.verificationReference = "guardian-ref-1"

        notice.vm.handleDecline()

        await assertLeftWithoutRecording(notice)
    }

    func testAnAcceptByOnePersonDoesNotBlockTheNextPersonsDecline() async {
        let notice = await makeDeclineNotice(accessToken: personA)
        notice.vm.handleAccept(mode: .all)
        await waitUntil { notice.calls.accepts == 1 }
        await settle()

        await notice.vm.updateIdentity(identity(of: notice.vm, token: personB))?.value
        notice.vm.handleDecline()
        await waitUntil { notice.calls.declines == 1 }

        XCTAssertEqual(submits.count, 2)
        XCTAssertEqual(submits[1].jsonBody?["declined"] as? Bool, true)
        XCTAssertEqual(submits[1].header("Authorization"), "Bearer \(personB)")
    }

    func testAnAcceptStillBlocksTheDeclineAfterTheSamePersonsTokenRefresh() async {
        let notice = await makeDeclineNotice(accessToken: personA)
        notice.vm.handleAccept(mode: .all)
        await waitUntil { notice.calls.accepts == 1 }
        await settle()

        await notice.vm.updateIdentity(identity(of: notice.vm, token: personARefreshed))?.value
        XCTAssertNotNil(notice.vm.content)
        notice.vm.handleDecline()
        await settle()

        XCTAssertEqual(notice.calls.declines, 1)
        XCTAssertEqual(submits.count, 1)
    }

    func testAPendingDeclineConfirmationIsDroppedWhenThePersonChanges() async {
        let notice = await makeDeclineNotice(accessToken: personA, settings: ConsentSettings(confirmBeforeSubmit: true))
        notice.vm.requestAction(.decline)
        XCTAssertEqual(notice.vm.pendingConfirmAction, .decline)

        notice.vm.handleAccessTokenChange(personB)

        XCTAssertNil(notice.vm.pendingConfirmAction)
        await settle()
        XCTAssertTrue(submits.isEmpty)
    }

    func testDeclineAfterAFailedAcceptRecordsNothing() async {
        outcomes.queue(.json(400, ["message": "Accept failed"]))
        let notice = await makeDeclineNotice()

        notice.vm.handleAccept(mode: .all)
        await waitUntil { notice.calls.errors == 1 }
        await settle()
        XCTAssertEqual(submits.count, 1)

        notice.vm.handleDecline()
        await settle()

        XCTAssertEqual(notice.calls.declines, 1)
        XCTAssertEqual(submits.count, 1)
        XCTAssertEqual(submits[0].jsonBody?["declined"] as? Bool, false)
    }

    func testDismissingRecordsNothing() async {
        let notice = await makeDeclineNotice()

        notice.vm.dismissNotice()

        await assertLeftWithoutRecording(notice)
    }

    // MARK: - Reloads

    func testAPendingDeclineConfirmationIsDroppedWhenTheNoticeIsReadAgain() async {
        let notice = await makeDeclineNotice(settings: ConsentSettings(confirmBeforeSubmit: true))
        notice.vm.requestAction(.decline)
        XCTAssertEqual(notice.vm.pendingConfirmAction, .decline)

        await notice.vm.updateIdentity(identity(of: notice.vm, token: notice.vm.accessToken, language: "hi"))?.value
        XCTAssertNil(notice.vm.pendingConfirmAction)

        notice.vm.confirmPendingAction(.decline)
        await settle()

        XCTAssertTrue(submits.isEmpty)
        XCTAssertEqual(notice.calls.declines, 0)
    }

    func testADeclineWhileANewNoticeLoadsRecordsNothing() async {
        let notice = await makeDeclineNotice()

        let reload = notice.vm.updateIdentity(identity(of: notice.vm, token: notice.vm.accessToken, noticeId: "notice-2"))
        notice.vm.handleDecline()
        await reload?.value

        await assertLeftWithoutRecording(notice)
    }

    func testADeclineWhileTheNoticeReloadsRecordsNothing() async {
        let notice = await makeDeclineNotice()

        let reload = notice.vm.fetchContent()
        notice.vm.handleDecline()
        await reload.value

        await assertLeftWithoutRecording(notice)
    }

    func testADeclineOnceTheNewNoticeHasLoadedRecords() async {
        let notice = await makeDeclineNotice()

        await notice.vm.updateIdentity(identity(of: notice.vm, token: notice.vm.accessToken, noticeId: "notice-2"))?.value
        notice.vm.handleDecline()
        await waitUntil { notice.calls.declines == 1 }

        XCTAssertEqual(submits.count, 1)
        XCTAssertEqual(submits[0].jsonBody?["declined"] as? Bool, true)
    }

    func testAPendingDeclineConfirmationIsDroppedWhenTheNoticeChanges() async {
        let notice = await makeDeclineNotice(settings: ConsentSettings(confirmBeforeSubmit: true))
        notice.vm.requestAction(.decline)
        XCTAssertEqual(notice.vm.pendingConfirmAction, .decline)

        await notice.vm.updateIdentity(identity(of: notice.vm, token: notice.vm.accessToken, noticeId: "notice-2"))?.value

        XCTAssertNil(notice.vm.pendingConfirmAction)
        await settle()
        XCTAssertTrue(submits.isEmpty)
        XCTAssertEqual(notice.calls.declines, 0)
    }

    // MARK: - Scope

    func testTheDeclineScopeFollowsTheResolvedIdentityTheApplicationAndTheWorkspace() {
        let calls = Calls()
        let vm = makeViewModel(
            accessToken: personA,
            baseUrl: NoticeFixtures.baseUrl,
            ledgerBaseUrl: TransportFixtures.ledger,
            applicationId: nil,
            sandbox: nil,
            otpGate: nil,
            settings: nil,
            calls: calls
        )
        let scope = vm.declineScope

        vm.accessToken = personARefreshed
        XCTAssertEqual(vm.declineScope, scope)

        vm.accessToken = PCFixtures.jwt(["organisation_uuid": "org-1", "workspace_uuid": "ws-2", "user_uuid": "person-a"])
        XCTAssertNotEqual(vm.declineScope, scope)

        vm.accessToken = PCFixtures.jwt(["organisation_uuid": "org-1", "workspace_uuid": "ws-1", "user_data": ["org_user_id": "person-a"]])
        XCTAssertNotEqual(vm.declineScope, scope)

        vm.accessToken = personA
        vm.applicationId = "app-1"
        XCTAssertNotEqual(vm.declineScope, scope)
    }

    func testASandboxScopeKeysOnTheUcicFirst() {
        let calls = Calls()
        let ucic = SandboxConfig(token: "t-1", ucic: "ucic-1", email: "a@example.test", mobile: "+911", organisationUuid: "org-1", workspaceUuid: "ws-1")
        let vm = makeViewModel(
            accessToken: "",
            baseUrl: NoticeFixtures.baseUrl,
            ledgerBaseUrl: TransportFixtures.ledger,
            applicationId: nil,
            sandbox: ucic,
            otpGate: nil,
            settings: nil,
            calls: calls
        )
        let scope = vm.declineScope

        vm.sandbox = SandboxConfig(token: "t-2", ucic: "ucic-1", email: "b@example.test", mobile: "+912", organisationUuid: "org-1", workspaceUuid: "ws-1")
        XCTAssertEqual(vm.declineScope, scope)

        vm.sandbox = SandboxConfig(token: "t-1", ucic: "ucic-2", email: "a@example.test", mobile: "+911", organisationUuid: "org-1", workspaceUuid: "ws-1")
        XCTAssertNotEqual(vm.declineScope, scope)

        vm.sandbox = SandboxConfig(token: "t-1", ucic: "ucic-1", email: "a@example.test", mobile: "+911", organisationUuid: "org-1", workspaceUuid: "ws-2")
        XCTAssertNotEqual(vm.declineScope, scope)

        vm.sandbox = SandboxConfig(token: "t-1", ucic: nil, email: "a@example.test", mobile: "+911", organisationUuid: "org-1", workspaceUuid: "ws-1")
        let byEmail = vm.declineScope
        XCTAssertNotEqual(byEmail, scope)
        vm.sandbox = SandboxConfig(token: "t-1", ucic: nil, email: "a@example.test", mobile: "+912", organisationUuid: "org-1", workspaceUuid: "ws-1")
        XCTAssertEqual(vm.declineScope, byEmail)
    }

    // MARK: - In flight

    func testWhileADeclineIsInFlightNothingElseRunsAndOnDeclineWaits() async {
        let notice = await makeDeclineNotice()

        notice.vm.handleDecline()
        XCTAssertTrue(notice.vm.isSubmitting)
        notice.vm.dismissNotice()
        notice.vm.handleAccept(mode: .all)
        notice.vm.handleDecline()
        XCTAssertEqual(notice.calls.declines, 0)

        await waitUntil { notice.calls.declines == 1 }
        await settle()

        XCTAssertEqual(notice.calls.declines, 1)
        XCTAssertEqual(notice.calls.accepts, 0)
        XCTAssertEqual(submits.count, 1)
        XCTAssertEqual(submits[0].jsonBody?["declined"] as? Bool, true)
    }

    func testWhileAnAcceptIsInFlightDeclineAndDismissAreIgnored() async {
        let notice = await makeDeclineNotice()

        notice.vm.handleAccept(mode: .all)
        notice.vm.handleDecline()
        notice.vm.dismissNotice()
        await waitUntil { notice.calls.accepts == 1 }
        await settle()

        XCTAssertEqual(notice.calls.declines, 0)
        XCTAssertEqual(submits.count, 1)
        XCTAssertEqual(submits[0].jsonBody?["declined"] as? Bool, false)
    }
}
