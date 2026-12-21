import XCTest
@testable import RedactoConsentSDK

/// Guardians and children in the Privacy Center: port of React's
/// `guardianSession.test.ts`, `guardianProfiles.test.ts`,
/// `SelectUserGate.guardian.test.tsx`, `SelectUser.guardian.test.tsx` and the
/// guardian half of `AuthContext.signOut.test.tsx`. The React picker tests
/// assert on rendered rows; here they assert on the tree and the copy the
/// picker renders from.
final class PrivacyCenterGuardianTests: XCTestCase {
    private typealias F = PCFixtures

    override func setUp() {
        super.setUp()
        PCMockURLProtocol.reset()
        IdempotencyKeys.shared.reset()
        PCStrings.currentLanguage = "en"
    }

    override func tearDown() {
        PCMockURLProtocol.releaseHeld()
        PCMockURLProtocol.reset()
        PCStrings.currentLanguage = "en"
        super.tearDown()
    }

    // MARK: - Fixtures

    private static func token(_ claims: [String: Any]) -> String {
        var all = claims
        all["organisation_uuid"] = F.org
        all["workspace_uuid"] = F.ws
        return F.jwt(all)
    }

    private static let actingClaim: [String: Any] = [
        "guardian_principal_uuid": "g-1",
        "child_principal_uuid": "c-1",
        "contact": "parent@example.com",
        "channel": "email",
    ]
    private static let guardianToken = token(["user_uuid": "g-1", "user_data": ["org_user_id": "parent-id"]])
    private static let childToken = token([
        "user_uuid": "c-1",
        "user_data": ["org_user_id": "child-ucid"],
        "acting_guardian": actingClaim,
    ])
    private static let childTokenRefreshed = token([
        "user_uuid": "c-1",
        "user_data": ["org_user_id": "child-ucid"],
        "acting_guardian": actingClaim,
        "iat": 2,
    ])
    private static let childOwnToken = token(["user_data": ["org_user_id": "child-ucid"]])

    private static let selfRow: [String: Any] = [
        "uuid": "g-1", "org_user_id": "parent-id", "primary_email": "parent@example.com", "relationship": "self",
    ]
    private static let childRow: [String: Any] = [
        "uuid": "c-1", "org_user_id": "child-ucid", "primary_email": "child@example.com", "relationship": "child",
    ]
    private static let ownChildProfile: [String: Any] = [
        "uuid": "c-1", "org_user_id": "child-ucid", "primary_email": "child@example.com",
        "relationship": "self", "under_guardianship": true, "adulthood_at": "2031-03-01",
    ]
    private static var adulthoodChild: [String: Any] {
        merge(childRow, ["adulthood_at": "2031-03-01", "guardian_principal_uuid": "g-1"])
    }
    private static var siblingChild: [String: Any] {
        merge(childRow, ["uuid": "c-2", "org_user_id": "sibling-ucid", "guardian_principal_uuid": "g-1"])
    }

    private static func merge(_ base: [String: Any], _ changes: [String: Any]) -> [String: Any] {
        base.merging(changes) { _, new in new }
    }

    private static func identities(_ rows: [[String: Any]]) -> PCStubResponse {
        .json(200, ["identities": rows])
    }

    private static func tokens(_ token: String, _ refresh: String) -> PCStubResponse {
        .json(200, ["token": token, "refresh_token": refresh])
    }

    private static func refusalBody(_ body: Any) -> Data {
        (try? JSONSerialization.data(withJSONObject: body, options: [.fragmentsAllowed])) ?? Data()
    }

    private static let childRefused: [String: Any] = [
        "detail": ["error_code": PCGuardianSession.childUnderGuardianshipCode, "adulthood_at": "2031-03-01"],
    ]
    private static let authorityEnded: [String: Any] = [
        "detail": ["error_code": PCGuardianSession.authorityEndedCode],
    ]

    @MainActor
    private func makeStore(
        accessToken: String,
        sandbox: SandboxConfig? = nil,
        onError: @escaping @Sendable (Error) -> Bool = { _ in false }
    ) -> PrivacyCenterStore {
        PrivacyCenterStore(
            baseUrl: F.base,
            slug: "acme",
            accessToken: accessToken,
            refreshToken: "refresh-1",
            themeMode: .light,
            initialPage: .consentManager,
            onBack: nil,
            onError: onError,
            language: "en",
            sandbox: sandbox,
            urlSession: F.session(),
            ledgerBaseUrl: F.ledger
        )
    }

    @MainActor
    private func report(_ store: PrivacyCenterStore, _ body: Any, token: String?, status: Int = 403) async {
        await store.api.http.guardianRefusals.report(status: status, data: Self.refusalBody(body), requestToken: token)
    }

    private func selects() -> [PCCapturedRequest] {
        PCMockURLProtocol.requests(pathSuffix: "/identities/select")
    }

    private func lookups() -> [PCCapturedRequest] {
        PCMockURLProtocol.requests(pathSuffix: "/identities")
    }

    // MARK: - guardianSession: refusals

    private final class Heard: @unchecked Sendable {
        private let lock = NSLock()
        private var ended: [String?] = []
        private var managed: [(String?, String?)] = []

        var endedCalls: [String?] {
            lock.lock()
            defer { lock.unlock() }
            return ended
        }

        var managedCalls: [(String?, String?)] {
            lock.lock()
            defer { lock.unlock() }
            return managed
        }

        func listen(on refusals: PCGuardianRefusals) {
            refusals.setAuthorityEndedListener { [self] token in
                lock.lock()
                ended.append(token)
                lock.unlock()
            }
            refusals.setChildUnderGuardianshipListener { [self] adulthoodAt, token in
                lock.lock()
                managed.append((adulthoodAt, token))
                lock.unlock()
            }
        }
    }

    func testReportsTheAuthorityEndingOnlyForA403CarryingItsCode() async {
        let cases: [(String, Int, Any?, Int)] = [
            ("code under detail", 403, ["detail": ["error_code": PCGuardianSession.authorityEndedCode]], 1),
            ("code at the top level", 403, ["error_code": PCGuardianSession.authorityEndedCode], 1),
            ("another 403", 403, ["detail": ["error_code": "PURPOSE_NOT_REVOCABLE"]], 0),
            ("same code on another status", 401, ["error_code": PCGuardianSession.authorityEndedCode], 0),
            ("string detail", 403, ["detail": "forbidden"], 0),
            ("string body", 403, "forbidden", 0),
            ("no body", 403, nil, 0),
        ]
        for (name, status, body, calls) in cases {
            let refusals = PCGuardianRefusals()
            let heard = Heard()
            heard.listen(on: refusals)

            await refusals.report(status: status, data: body.map(Self.refusalBody) ?? Data(), requestToken: "token-1")

            XCTAssertEqual(heard.endedCalls.count, calls, name)
        }
    }

    func testTellsTheListenerWhichTokenTheRefusedRequestCarried() async {
        let refusals = PCGuardianRefusals()
        let heard = Heard()
        heard.listen(on: refusals)

        await refusals.report(status: 403, data: Self.refusalBody(["error_code": PCGuardianSession.authorityEndedCode]), requestToken: "child-token")

        XCTAssertEqual(heard.endedCalls, ["child-token"])
    }

    func testIsANoOpWithNoListenerRegistered() async {
        let refusals = PCGuardianRefusals()

        await refusals.report(status: 403, data: Self.refusalBody(["error_code": PCGuardianSession.authorityEndedCode]), requestToken: nil)
    }

    func testReportsAChildUnderAGuardianWithTheDateItLifts() async {
        let cases: [(String, [String: Any], String?)] = [
            ("the ledger's shape", ["detail": ["error_code": PCGuardianSession.childUnderGuardianshipCode, "adulthood_at": "2031-03-01"]], "2031-03-01"),
            ("the consent server's shape", ["error_code": PCGuardianSession.childUnderGuardianshipCode, "adulthood_at": "2031-03-01"], "2031-03-01"),
            ("no known birthday", ["error_code": PCGuardianSession.childUnderGuardianshipCode, "adulthood_at": NSNull()], nil),
        ]
        for (name, body, adulthoodAt) in cases {
            let refusals = PCGuardianRefusals()
            let heard = Heard()
            heard.listen(on: refusals)

            await refusals.report(status: 403, data: Self.refusalBody(body), requestToken: "child-token")

            XCTAssertEqual(heard.managedCalls.count, 1, name)
            XCTAssertEqual(heard.managedCalls.first?.0, adulthoodAt, name)
            XCTAssertEqual(heard.managedCalls.first?.1, "child-token", name)
        }
    }

    func testAChildUnderAGuardianDoesNotEndAGuardiansSession() async {
        let refusals = PCGuardianRefusals()
        let heard = Heard()
        heard.listen(on: refusals)

        await refusals.report(status: 403, data: Self.refusalBody(["error_code": PCGuardianSession.childUnderGuardianshipCode]), requestToken: nil)

        XCTAssertTrue(heard.endedCalls.isEmpty)
        XCTAssertEqual(heard.managedCalls.count, 1)
    }

    func testIgnoresTheChildCodeOnAnotherStatus() async {
        let refusals = PCGuardianRefusals()
        let heard = Heard()
        heard.listen(on: refusals)

        await refusals.report(status: 401, data: Self.refusalBody(["error_code": PCGuardianSession.childUnderGuardianshipCode]), requestToken: nil)

        XCTAssertTrue(heard.managedCalls.isEmpty)
    }

    // MARK: - guardianSession: principals

    func testSessionPinKey() {
        let cases: [(String, [String: Any]?, String)] = [
            ("org_user_id wins", ["user_uuid": "p-1", "user_data": ["org_user_id": "ucid-1"]], "ucid-1"),
            ("guardian with no org_user_id pins on user_uuid", ["user_uuid": "parent@example.com", "user_data": ["org_user_id": NSNull()]], "parent@example.com"),
            ("nothing to pin on", ["user_data": [String: Any]()], ""),
            ("no claims", nil, ""),
        ]
        for (name, claims, want) in cases {
            XCTAssertEqual(PCGuardianSession.sessionPinKey(claims), want, name)
        }
    }

    func testIsSamePrincipal() {
        let child: [String: Any] = ["user_uuid": "c-1", "user_data": ["org_user_id": "child-ucid"]]
        let guardian: [String: Any] = ["user_uuid": "g-1", "user_data": ["org_user_id": "parent-id"]]
        var refreshed = child
        refreshed["iat"] = 2

        XCTAssertTrue(PCGuardianSession.isSamePrincipal(child, refreshed), "a refreshed token of the same session")
        XCTAssertFalse(PCGuardianSession.isSamePrincipal(child, guardian), "a switch to another account")
        XCTAssertTrue(PCGuardianSession.isSamePrincipal(nil, guardian), "claims that cannot be read")
    }

    func testReadsTheActingGuardianClaimFromAChildSession() {
        XCTAssertEqual(
            PCGuardianSession.actingGuardian(["acting_guardian": Self.actingClaim]),
            ActingGuardian(guardianPrincipalUuid: "g-1", childPrincipalUuid: "c-1", contact: "parent@example.com", channel: "email")
        )
    }

    func testHasNoActingGuardianForASessionActingForItself() {
        XCTAssertNil(PCGuardianSession.actingGuardian(["user_data": ["org_user_id": "u-1"]]))
        XCTAssertNil(PCGuardianSession.actingGuardian(nil))
    }

    func testTheClientReadsTheTokenTheRefusedRequestCarried() {
        var request = URLRequest(url: URL(string: F.base)!)
        XCTAssertNil(PrivacyCenterHTTPClient.bearerToken(of: request))
        request.setValue("Bearer child-token", forHTTPHeaderField: "Authorization")
        XCTAssertEqual(PrivacyCenterHTTPClient.bearerToken(of: request), "child-token")
    }

    // MARK: - guardianProfiles

    private let ownRow = IdentityCandidate(uuid: "g-1", relationship: .ownProfile)
    private let sharedRow = IdentityCandidate(uuid: "p-2")

    private func child(_ uuid: String, _ guardian: String?) -> IdentityCandidate {
        IdentityCandidate(uuid: uuid, relationship: .child, guardianPrincipalUuid: guardian)
    }

    func testPutsEachChildUnderItsGuardianProfileInTheServersOrder() {
        let tree = PCProfileGate.groupProfiles([ownRow, sharedRow, child("c-1", "g-1"), child("c-2", "p-2"), child("c-3", "g-1")])

        XCTAssertEqual(tree.groups.map(\.profile.uuid), ["g-1", "p-2"])
        XCTAssertEqual(tree.groups[0].children.map(\.uuid), ["c-1", "c-3"])
        XCTAssertEqual(tree.groups[1].children.map(\.uuid), ["c-2"])
        XCTAssertEqual(tree.orphans, [])
    }

    func testKeepsChildrenWithNoListedGuardianApart() {
        let tree = PCProfileGate.groupProfiles([sharedRow, child("c-1", nil), child("c-2", "gone")])

        XCTAssertEqual(tree.groups[0].children, [])
        XCTAssertEqual(tree.orphans.map(\.uuid), ["c-1", "c-2"])
    }

    func testSelectableProfilesLeaveOutAManagedProfileAndARowWithNoUuid() {
        let rows = [ownRow, IdentityCandidate(uuid: "c-1", underGuardianship: true), IdentityCandidate(uuid: "")]

        XCTAssertEqual(PCProfileGate.selectableProfiles(rows).map(\.uuid), ["g-1"])
    }

    func testShowsTheCalendarDayWhateverTheDevicesTimeZone() {
        XCTAssertEqual(PCProfileGate.formatCalendarDate("2031-03-01", language: "en-GB"), "1 Mar 2031")
    }

    func testGivesNoDateForAnythingButACalendarDay() {
        for value in [nil, "", "01/03/2031", "2031-02-30T00:00:00Z", "2031-02-30"] as [String?] {
            XCTAssertNil(PCProfileGate.formatCalendarDate(value, language: "en"), String(describing: value))
        }
    }

    func testTheProfileLabelLeadsWithTheUserIdThenAContactThenTheUuid() {
        XCTAssertEqual(PCProfileGate.profileLabel(IdentityCandidate(uuid: "u", orgUserId: "id", primaryEmail: "e")), "id")
        XCTAssertEqual(PCProfileGate.profileLabel(IdentityCandidate(uuid: "u", primaryMobile: "+91")), "+91")
        XCTAssertEqual(PCProfileGate.profileLabel(IdentityCandidate(uuid: "u")), "u")
    }

    func testReadsTheGuardianFieldsOfAnIdentityAndToleratesUnknownOnes() throws {
        let data = try JSONSerialization.data(withJSONObject: ["identities": [
            Self.ownChildProfile,
            Self.adulthoodChild,
            ["uuid": "x-1", "relationship": "cousin", "under_guardianship": "yes"],
            ["uuid": "x-2"],
        ]])
        let list = try JSONDecoder().decode(IdentityListResponse.self, from: data).identities

        XCTAssertEqual(list[0].relationship, .ownProfile)
        XCTAssertTrue(list[0].underGuardianship)
        XCTAssertEqual(list[0].adulthoodAt, "2031-03-01")
        XCTAssertEqual(list[1].relationship, .child)
        XCTAssertEqual(list[1].guardianPrincipalUuid, "g-1")
        XCTAssertNil(list[2].relationship)
        XCTAssertFalse(list[2].underGuardianship)
        XCTAssertNil(list[3].relationship)
        XCTAssertNil(list[3].guardianPrincipalUuid)
    }

    // MARK: - SelectUser: the copy the picker renders

    func testThePickerCopyForAGuardian() {
        XCTAssertEqual(PCStrings.you, "You")
        XCTAssertEqual(PCStrings.yourChild, "Your child")
        XCTAssertEqual(PCStrings.guardianPickerDescription, "Choose your own account, or a child whose consents you manage as their guardian.")
        XCTAssertEqual(PCStrings.childrenManagedBy("parent-id"), "Children managed by parent-id")
        XCTAssertEqual(PCStrings.childrenYouManage, "Children you manage")
        XCTAssertTrue(PCStrings.youManageUntil("1 Mar 2031").hasPrefix("You manage their consents until "))
        XCTAssertTrue(PCStrings.managedByGuardianUntil("1 Mar 2031").hasPrefix("Managed by your parent or guardian until "))
    }

    // MARK: - SelectUserGate for a guardian

    @MainActor
    func testCanSwitchBackOnceASwitchIntoTheChildsAccountSucceeded() async throws {
        PCMockURLProtocol.route(pathSuffix: "/identities", Self.identities([Self.selfRow, Self.childRow]))
        PCMockURLProtocol.route(pathSuffix: "/identities/select", Self.tokens(Self.childToken, "child-refresh"))
        let store = makeStore(accessToken: Self.guardianToken)
        await store.resolveProfiles()
        XCTAssertEqual(store.profilePhase, .picking)

        let child = try XCTUnwrap(store.profileCandidates.first { $0.relationship == .child })
        await store.selectProfile(child)

        XCTAssertEqual(store.profilePhase, .resolved)
        XCTAssertEqual(store.pickedOrgUserId, "child-ucid")
        let banner = try XCTUnwrap(store.guardianBanner)
        XCTAssertFalse(banner.busy)

        PCMockURLProtocol.reset()
        PCMockURLProtocol.route(pathSuffix: "/identities", Self.identities([Self.selfRow, Self.childRow]))
        PCMockURLProtocol.route(pathSuffix: "/identities/select", Self.tokens(Self.guardianToken, "guardian-refresh"))
        await store.switchBackToSelf()

        XCTAssertEqual(selects().last?.json["uuid"] as? String, "g-1")
        XCTAssertEqual(store.pickedOrgUserId, "parent-id")
        XCTAssertNil(store.actingGuardian)
        XCTAssertNil(store.guardianBanner)
    }

    @MainActor
    func testLooksTheGuardiansAccountUpAgainWhenTheFirstLookupFailed() async {
        PCMockURLProtocol.route(pathSuffix: "/identities", .json(500, ["detail": "ledger down"]))
        let store = makeStore(accessToken: Self.childToken)
        store.pickedOrgUserId = "child-ucid"
        await store.resolveProfiles()
        XCTAssertEqual(store.profilePhase, .resolved)
        XCTAssertEqual(store.guardianBanner?.childLabel, "child-ucid")

        PCMockURLProtocol.reset()
        PCMockURLProtocol.route(pathSuffix: "/identities", Self.identities([Self.selfRow, Self.childRow]))
        PCMockURLProtocol.route(pathSuffix: "/identities/select", Self.tokens(Self.guardianToken, "guardian-refresh"))
        await store.switchBackToSelf()

        XCTAssertEqual(selects().first?.json["uuid"] as? String, "g-1")
        XCTAssertFalse(store.isSessionExpired)
        XCTAssertEqual(store.sessionEndCount, 0)
    }

    @MainActor
    func testSignsOutInsteadOfOpeningAnEmptyPickerWhenTheAccountStillCannotBeFound() async {
        PCMockURLProtocol.route(pathSuffix: "/identities", .json(500, ["detail": "ledger down"]))
        let store = makeStore(accessToken: Self.childToken)
        store.pickedOrgUserId = "child-ucid"
        await store.resolveProfiles()

        await store.switchBackToSelf()

        XCTAssertTrue(store.isSessionExpired)
        XCTAssertEqual(store.sessionEndCount, 1)
        XCTAssertNil(store.pickedOrgUserId)
        XCTAssertNotEqual(store.profilePhase, .picking)
        XCTAssertTrue(selects().isEmpty)
    }

    @MainActor
    func testKeepsThePickerClosedWhileASwitchIsStillPending() async {
        PCMockURLProtocol.route(pathSuffix: "/identities", Self.identities([Self.selfRow, Self.childRow]))
        PCMockURLProtocol.route(pathSuffix: "/identities/select", Self.tokens(Self.guardianToken, "guardian-refresh"))
        let store = makeStore(accessToken: Self.childToken)
        store.pickedOrgUserId = "child-ucid"
        await store.resolveProfiles()
        PCMockURLProtocol.hold(pathSuffix: "/identities/select")

        let switching = Task { await store.switchBackToSelf() }
        await waitUntil { !self.selects().isEmpty }
        XCTAssertEqual(store.guardianBanner?.busy, true)
        store.switchProfile()

        XCTAssertNotEqual(store.profilePhase, .picking)
        PCMockURLProtocol.releaseHeld()
        await switching.value
        XCTAssertEqual(store.pickedOrgUserId, "parent-id")
        XCTAssertEqual(selects().count, 1)
    }

    @MainActor
    func testDiscardsASwitchThatLandsAfterTheSessionEnded() async {
        PCMockURLProtocol.route(pathSuffix: "/identities", Self.identities([Self.selfRow, Self.childRow]))
        PCMockURLProtocol.route(pathSuffix: "/identities/select", Self.tokens(Self.guardianToken, "guardian-refresh"))
        let store = makeStore(accessToken: Self.childToken)
        store.pickedOrgUserId = "child-ucid"
        await store.resolveProfiles()
        PCMockURLProtocol.hold(pathSuffix: "/identities/select")

        let switching = Task { await store.switchBackToSelf() }
        await waitUntil { !self.selects().isEmpty }
        // The guardian's authority ends while the switch is in flight.
        store.pickedOrgUserId = nil
        store.sessionEndCount += 1
        PCMockURLProtocol.releaseHeld()
        await switching.value

        XCTAssertEqual(store.guardianBanner?.busy, false)
        XCTAssertNil(store.pickedOrgUserId)
        let token = await store.tokenStore.currentRawToken()
        XCTAssertEqual(token, Self.childToken)
    }

    @MainActor
    private func startLookupThatOutlivesTheSession(answer: PCStubResponse) async -> (PrivacyCenterStore, Task<Void, Never>) {
        PCMockURLProtocol.route(pathSuffix: "/identities", .json(500, ["detail": "ledger down"]))
        let store = makeStore(accessToken: Self.childToken)
        store.pickedOrgUserId = "child-ucid"
        await store.resolveProfiles()
        PCMockURLProtocol.reset()
        PCMockURLProtocol.route(pathSuffix: "/identities", answer)
        PCMockURLProtocol.hold(pathSuffix: "/identities")

        let switching = Task { await store.switchBackToSelf() }
        await waitUntil { !self.lookups().isEmpty }
        XCTAssertTrue(store.isFindingSelf)
        // Signed out, then signed in afresh, while the lookup was in flight.
        store.sessionEndCount += 1
        store.pickedOrgUserId = "parent-id"
        return (store, switching)
    }

    @MainActor
    func testALookupThatOutlivesTheSessionDoesNotSignTheFreshSessionOutWhenItFails() async {
        let (store, switching) = await startLookupThatOutlivesTheSession(answer: .json(500, ["detail": "ledger down"]))

        PCMockURLProtocol.releaseHeld()
        await switching.value

        XCTAssertFalse(store.isFindingSelf)
        XCTAssertFalse(store.isSessionExpired)
        XCTAssertEqual(store.pickedOrgUserId, "parent-id")
    }

    @MainActor
    func testALookupThatOutlivesTheSessionDoesNotSwitchTheFreshSessionWhenItFindsTheAccount() async {
        let (store, switching) = await startLookupThatOutlivesTheSession(answer: Self.identities([Self.selfRow, Self.childRow]))

        PCMockURLProtocol.releaseHeld()
        await switching.value

        XCTAssertFalse(store.isFindingSelf)
        XCTAssertTrue(selects().isEmpty)
        XCTAssertFalse(store.isSessionExpired)
    }

    // MARK: - SelectUserGate for a child under a guardian

    @MainActor
    func testExplainsWhoManagesTheConsentsWhenEveryProfileIsManaged() async {
        PCMockURLProtocol.route(pathSuffix: "/identities", Self.identities([Self.ownChildProfile]))
        let store = makeStore(accessToken: Self.childOwnToken)

        await store.resolveProfiles()

        XCTAssertEqual(store.profilePhase, .guardianManaged)
        XCTAssertEqual(store.guardianManagedUntil, "2031-03-01")
        XCTAssertEqual(PCStrings.guardianManagedTitle, "Your parent or guardian manages your consents")
        XCTAssertTrue(PCStrings.guardianManagedDescription("1 Mar 2031").hasPrefix("Until you turn 18 on"))
    }

    @MainActor
    func testLetsAContactWithAnotherProfilePickItShowingTheManagedOneLocked() async {
        PCMockURLProtocol.route(
            pathSuffix: "/identities",
            Self.identities([Self.ownChildProfile, Self.merge(Self.selfRow, ["uuid": "p-2", "org_user_id": "sibling-id"])])
        )
        let store = makeStore(accessToken: Self.childOwnToken)

        await store.resolveProfiles()

        XCTAssertEqual(store.profilePhase, .picking)
        XCTAssertEqual(PCProfileGate.selectableProfiles(store.profileCandidates).map(\.uuid), ["p-2"])
        XCTAssertEqual(store.profileCandidates.first { $0.uuid == "c-1" }?.underGuardianship, true)
        XCTAssertFalse(store.canSwitchProfile)
    }

    @MainActor
    func testSwitchesToTheNoticeWhenARequestIsRefusedForTheSession() async {
        PCMockURLProtocol.route(pathSuffix: "/identities", Self.identities([]))
        let store = makeStore(accessToken: Self.childOwnToken)
        store.pickedOrgUserId = "child-ucid"
        await store.resolveProfiles()
        XCTAssertEqual(store.profilePhase, .resolved)

        await report(store, Self.childRefused, token: Self.childOwnToken)

        XCTAssertEqual(store.profilePhase, .guardianManaged)
        XCTAssertEqual(store.guardianManagedUntil, "2031-03-01")
    }

    @MainActor
    func testARefusedRequestFromTheClientSwitchesToTheNotice() async {
        // The refusal arrives on the identity lookup itself, through the HTTP client.
        PCMockURLProtocol.route(pathSuffix: "/identities", .json(403, Self.childRefused))
        let reported = CallCounter()
        let store = makeStore(accessToken: Self.childOwnToken, onError: { _ in reported.count += 1; return false })
        store.pickedOrgUserId = "child-ucid"

        await store.resolveProfiles()

        XCTAssertEqual(store.profilePhase, .guardianManaged)
        XCTAssertEqual(store.guardianManagedUntil, "2031-03-01")
        XCTAssertEqual(reported.count, 0)
    }

    @MainActor
    func testKeepsTheNoticeWhenTheIdentityLookupLandsAfterTheRefusal() async {
        PCMockURLProtocol.route(pathSuffix: "/identities", Self.identities([]))
        PCMockURLProtocol.hold(pathSuffix: "/identities")
        let store = makeStore(accessToken: Self.childOwnToken)
        store.pickedOrgUserId = "child-ucid"

        let resolving = Task { await store.resolveProfiles() }
        await waitUntil { !self.lookups().isEmpty }
        await report(store, ["error_code": PCGuardianSession.childUnderGuardianshipCode], token: Self.childOwnToken)
        XCTAssertEqual(store.profilePhase, .checking)
        PCMockURLProtocol.releaseHeld()
        await resolving.value

        XCTAssertEqual(store.profilePhase, .guardianManaged)
        XCTAssertNil(store.guardianManagedUntil)
        XCTAssertTrue(PCStrings.guardianManagedDescriptionNoDate.hasPrefix("Until you turn 18, only"))
    }

    @MainActor
    func testOpensThePickerWhenAGuardianWasSignedIntoTheChildsOwnProfile() async {
        PCMockURLProtocol.route(
            pathSuffix: "/identities",
            Self.identities([Self.selfRow, Self.merge(Self.childRow, ["guardian_principal_uuid": "g-1"])])
        )
        let store = makeStore(accessToken: Self.childOwnToken)
        store.pickedOrgUserId = "child-ucid"
        await store.resolveProfiles()
        XCTAssertEqual(store.profilePhase, .resolved)

        await report(store, ["detail": ["error_code": PCGuardianSession.childUnderGuardianshipCode]], token: Self.childOwnToken)

        XCTAssertEqual(store.profilePhase, .picking)
        XCTAssertEqual(store.profileSelectError, "A parent or guardian manages that profile's consents. Choose another profile.")
        XCTAssertNil(store.pickedOrgUserId)
    }

    @MainActor
    func testShowsTheNoticeForARefusalInSandboxModeWhereNoLookupRuns() async {
        let store = makeStore(accessToken: "", sandbox: F.sandbox)
        await store.resolveProfiles()
        XCTAssertEqual(store.profilePhase, .resolved)

        await report(store, ["error_code": PCGuardianSession.childUnderGuardianshipCode], token: nil)

        XCTAssertEqual(store.profilePhase, .guardianManaged)
        XCTAssertTrue(lookups().isEmpty)
    }

    @MainActor
    func testIgnoresARefusalForAPrincipalTheVisitorAlreadyLeft() async {
        PCMockURLProtocol.route(pathSuffix: "/identities", Self.identities([Self.selfRow, Self.childRow]))
        let store = makeStore(accessToken: Self.guardianToken)
        store.pickedOrgUserId = "parent-id"
        await store.resolveProfiles()
        XCTAssertEqual(store.profilePhase, .resolved)

        await report(store, ["error_code": PCGuardianSession.childUnderGuardianshipCode], token: Self.childOwnToken)

        XCTAssertEqual(store.profilePhase, .resolved)
    }

    // MARK: - SelectUserGate while a guardian acts for a child

    @MainActor
    private func actingStore(_ rows: [[String: Any]]) async -> PrivacyCenterStore {
        PCMockURLProtocol.route(pathSuffix: "/identities", Self.identities(rows))
        let store = makeStore(accessToken: Self.childToken)
        store.pickedOrgUserId = "child-ucid"
        await store.resolveProfiles()
        return store
    }

    @MainActor
    func testTheBannerNamesTheChildAndWhenTheGuardiansAccessEnds() async throws {
        let store = await actingStore([Self.selfRow, Self.adulthoodChild])

        let banner = try XCTUnwrap(store.guardianBanner)
        XCTAssertEqual(banner.childLabel, "child-ucid")
        XCTAssertEqual(banner.adulthoodAt, "2031-03-01")
        XCTAssertFalse(banner.offersSwitchProfile)
        XCTAssertEqual(PCStrings.managingChildAsGuardian("child-ucid"), "You are managing child-ucid's consents as their guardian.")
        XCTAssertTrue(PCStrings.guardianBannerUntil(name: "child-ucid", date: "1 Mar 2031").contains("when child-ucid turns 18"))
    }

    @MainActor
    func testTheBannerOffersThePickerWhenTheOnlyOtherProfileIsAnotherChild() async {
        let store = await actingStore([Self.adulthoodChild, Self.siblingChild])

        XCTAssertEqual(store.guardianBanner?.offersSwitchProfile, true)
    }

    @MainActor
    func testTheBannerOffersThePickerWhenThereAreOtherProfilesToMoveTo() async {
        let store = await actingStore([Self.selfRow, Self.adulthoodChild, Self.siblingChild])
        XCTAssertEqual(store.guardianBanner?.offersSwitchProfile, true)

        store.switchProfile()

        XCTAssertEqual(store.profilePhase, .picking)
        XCTAssertNil(store.guardianBanner)
        XCTAssertTrue(PCProfileGate.selectableProfiles(store.profileCandidates).contains { $0.orgUserId == "sibling-ucid" })
    }

    // MARK: - Ending a session

    @MainActor
    func testCountsEachEndingAndALaterTokenUpdateDoesNotUndoTheCount() async {
        let store = makeStore(accessToken: Self.guardianToken)
        XCTAssertEqual(store.sessionEndCount, 0)

        store.expireSession(.sessionExpired)
        await settle()
        await store.syncHostTokens(accessToken: Self.childTokenRefreshed, refreshToken: "refresh-2")

        XCTAssertFalse(store.isSessionExpired)
        XCTAssertEqual(store.sessionEndCount, 1)
    }

    @MainActor
    func testTheGuardiansAuthorityEndingEndsTheChildSessionAlsoAfterARefresh() async {
        let store = makeStore(accessToken: Self.childToken)
        await store.syncHostTokens(accessToken: Self.childTokenRefreshed, refreshToken: "refresh-1")

        await report(store, Self.authorityEnded, token: Self.childToken)

        XCTAssertTrue(store.isSessionExpired)
        XCTAssertEqual(store.sessionEndCount, 1)
        XCTAssertNil(store.pickedOrgUserId)
    }

    @MainActor
    func testIgnoresAnAuthorityRefusalThatLandsAfterTheGuardianSwitchedBack() async {
        let store = makeStore(accessToken: Self.childToken)
        await store.syncHostTokens(accessToken: Self.guardianToken, refreshToken: "guardian-refresh")

        await report(store, Self.authorityEnded, token: Self.childToken)

        XCTAssertFalse(store.isSessionExpired)
        let token = await store.tokenStore.currentRawToken()
        XCTAssertEqual(token, Self.guardianToken)
    }
}
