import XCTest
@testable import RedactoConsentSDK

/// The top bar holds the logo's place until the workspace branding answers,
/// so it never draws "?" or the person's initial and then flicks to the logo.
@MainActor
final class PCBrandMarkPendingTests: XCTestCase {
    private let brandingPath = "/public/org-branding/\(PCFixtures.org)"

    override func setUp() async throws {
        try await super.setUp()
        PCMockURLProtocol.reset()
    }

    func testTheMarkWaitsUntilTheBrandingAnswers() async {
        PCMockURLProtocol.route(pathSuffix: brandingPath, .json(200, [
            "brand_name": "POP",
            "logo_url": "https://cdn.example.test/logo.png",
            "icon_url": "https://cdn.example.test/icon.png",
        ]))
        let store = RouteHarness.store()
        XCTAssertTrue(store.isBrandMarkPending)

        await store.loadBranding()

        XCTAssertFalse(store.isBrandMarkPending)
        XCTAssertEqual(store.logoUrl, "https://cdn.example.test/logo.png")
        XCTAssertEqual(store.iconUrl, "https://cdn.example.test/icon.png")
    }

    func testAFailedBrandingStopsTheWaitSoTheInitialsShow() async {
        PCMockURLProtocol.route(pathSuffix: brandingPath, .json(500, ["detail": "down"]))
        let store = RouteHarness.store()

        await store.loadBranding()

        XCTAssertNil(store.branding)
        XCTAssertFalse(store.isBrandMarkPending)
    }

    func testWithNoOrganisationTheMarkWaitsOnlyForTheHostsToken() {
        // No token yet: the host is still fetching the one that names the organisation.
        XCTAssertTrue(RouteHarness.store(accessToken: "").isBrandMarkPending)
        // A session whose token names no organisation has no branding to wait for.
        let noOrganisation = PCFixtures.jwt(["workspace_uuid": PCFixtures.ws, "email": PCFixtures.contact])
        XCTAssertFalse(RouteHarness.store(accessToken: noOrganisation).isBrandMarkPending)
    }

    func testAMarkFromTheHostSettingsNeverWaits() {
        let store = PrivacyCenterStore(
            baseUrl: RouteHarness.host,
            slug: "acme",
            accessToken: PCFixtures.liveToken,
            refreshToken: "refresh-1",
            themeMode: .light,
            initialPage: .consentManager,
            onBack: nil,
            onError: { _ in false },
            urlSession: PCFixtures.session(),
            settings: PrivacyCenterSettings(branding: .init(inheritIdentity: false, logoUrl: "https://cdn.example.test/own.png"))
        )

        XCTAssertFalse(store.isBrandMarkPending)
        XCTAssertEqual(store.logoUrl, "https://cdn.example.test/own.png")
    }

    func testStartAsksForTheBrandingBeforeTheDataCheckAnswers() async {
        PCMockURLProtocol.route(pathSuffix: brandingPath, .json(200, ["brand_name": "POP"]))
        PCMockURLProtocol.hold(pathSuffix: "/user-consents")
        let store = RouteHarness.store()
        let started = Task { await store.start() }

        await waitUntil { !PCMockURLProtocol.requests(pathSuffix: brandingPath).isEmpty }
        XCTAssertFalse(PCMockURLProtocol.requests(pathSuffix: brandingPath).isEmpty)

        PCMockURLProtocol.releaseHeld()
        await started.value
        XCTAssertFalse(store.isBrandMarkPending)
    }
}
