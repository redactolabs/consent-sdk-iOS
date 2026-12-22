import Foundation

/// A request of the session's principal was refused as a child's own session.
struct PCChildRefusal: Equatable, Sendable {
    let adulthoodAt: String?
}

/// What the acting-guardian banner shows.
struct PCGuardianBannerState: Equatable {
    let childLabel: String
    let adulthoodAt: String?
    /// The picker is offered when the guardian can go somewhere other than
    /// back to their own account (a sibling, another shared-contact profile).
    let offersSwitchProfile: Bool
    let busy: Bool
    let error: String?
}

// The shared-contact profile gate (React `SelectUserGate`). It asks which
// principals share the signed-in contact; with more than one (and the session
// not already pinned to a chosen one) the picker shows instead of the
// consents. A child whose guardian manages their consents sees the
// guardian-managed screen instead: when every profile the contact holds is
// under guardianship, or when a request is refused with
// CHILD_UNDER_GUARDIANSHIP and the contact has no other profile to choose.
// With one, the picker opens on it.
extension PrivacyCenterStore {
    /// A profile a guardian manages is shown in the picker but cannot be
    /// chosen, so it does not count towards having somewhere to switch to.
    public var canSwitchProfile: Bool {
        PCProfileGate.selectableProfiles(profileCandidates).count > 1
    }

    public func start() async {
        if showsSignIn {
            // The built-in sign-in is the first screen; the centre loads once
            // it issues tokens.
            events.ready(signedIn: false)
            loadSettings()
            await loadBranding()
            await awaitSettings()
            return
        }
        // The logo is fetched alongside the profiles and the data check, not
        // after them: waiting left the header on "?" for the whole check.
        let branding = Task { [weak self] in await self?.loadBranding() }
        await resolveProfiles()
        // With no token yet the host is still fetching one: the centre reports
        // ready once `syncHostTokens` hands it over.
        if hasSession {
            events.ready(signedIn: true)
        }
        restartInactivityTimerIfNeeded()
        // The published settings never hold the centre up: they arrive
        // alongside its data and swap in when they land. They go through the
        // one settings task, so a later fetch always replaces this one.
        loadSettings()
        if profilePhase == .resolved {
            await checkDataAvailability()
        }
        await branding.value
        await awaitSettings()
    }

    /// Reads what the session's token says about whose account is on screen.
    func noteSessionToken(_ token: String) {
        let claims = token.isEmpty ? nil : PCJwt.claims(token)
        actingGuardian = PCGuardianSession.actingGuardian(claims)
        let userData = claims?["user_data"] as? [String: Any] ?? [:]
        tokenPrincipalLabel = (userData["org_user_id"] as? String).pcNonEmpty
            ?? (userData["primary_email"] as? String).pcNonEmpty
            ?? ""
    }

    public func resolveProfiles() async {
        profileLookupGeneration += 1
        let generation = profileLookupGeneration
        let token = await tokenStore.currentRawToken()
        guard generation == profileLookupGeneration else {
            return
        }
        if !isSandboxSession {
            noteSessionToken(token)
        }
        // Sandbox: there is no JWT and no shared-contact concept. With no
        // lookup to run, a refusal resolves against an empty list.
        if isSandboxSession || token.isEmpty {
            childRefusal = nil
            identitiesSettled = true
            profilePhase = .resolved
            return
        }
        // The token's principal: a routine refresh for the same principal
        // keeps it, so the pin holds across refreshes.
        let tokenPinKey = PCGuardianSession.sessionPinKey(token: token)
        currentOrgUserId = PCProfileGate.orgUserId(fromToken: token)
        let pinned = PCProfileGate.isPinned(pickedOrgUserId: pickedOrgUserId, tokenOrgUserId: tokenPinKey)
        // Only block on the spinner when the picker might actually open.
        childRefusal = nil
        identitiesSettled = false
        profilePhase = pinned ? .resolved : .checking
        do {
            let list = try await api.listIdentities().identities
            guard generation == profileLookupGeneration else {
                return
            }
            profileCandidates = list
            identitiesSettled = true
            if childRefusal != nil {
                resolveRefusal(list)
                return
            }
            let managed = list.filter { $0.underGuardianship }
            if let first = managed.first, PCProfileGate.selectableProfiles(list).isEmpty {
                guardianManagedUntil = first.adulthoodAt
                profilePhase = .guardianManaged
            } else {
                profilePhase = PCProfileGate.resolve(
                    candidates: list,
                    pickedOrgUserId: pickedOrgUserId,
                    tokenOrgUserId: tokenPinKey,
                    isSandbox: false
                )
            }
        } catch {
            // Ledger/endpoint unavailable: never block the Privacy Center,
            // unless the server already refused this session as a child's own.
            guard generation == profileLookupGeneration else {
                return
            }
            profileCandidates = []
            identitiesSettled = true
            if childRefusal != nil {
                resolveRefusal([])
            } else {
                profilePhase = .resolved
                reportError(error)
            }
        }
    }

    /// A refused session is a child's own profile. Offer the visitor's other
    /// profiles when there are any: a guardian whose contact the child's
    /// profile shares is signed into it, and their own profile and the
    /// child's (as guardian) are both in the list. With none, the child is
    /// told who manages their consents.
    func resolveRefusal(_ list: [IdentityCandidate]) {
        guard let refusal = childRefusal else {
            return
        }
        if !PCProfileGate.selectableProfiles(list).isEmpty {
            pickedOrgUserId = nil
            profileSelectError = PCStrings.profileManagedChooseAnother
            profilePhase = .picking
            return
        }
        let managed = list.first { $0.underGuardianship }
        guardianManagedUntil = refusal.adulthoodAt ?? managed?.adulthoodAt
        profilePhase = .guardianManaged
    }

    /// Whether a refused request was sent for the principal on screen. A
    /// refusal for a token of another principal (one the visitor already
    /// switched away from) is stale.
    private func isCurrentPrincipal(requestToken: String?) async -> Bool {
        let currentToken = await tokenStore.currentRawToken()
        guard let requestToken, !requestToken.isEmpty, !currentToken.isEmpty else {
            return true
        }
        return PCGuardianSession.isSamePrincipal(PCJwt.claims(requestToken), PCJwt.claims(currentToken))
    }

    /// Until the identity lookup settles the consents stay hidden behind the
    /// spinner, and the lookup decides.
    func handleChildUnderGuardianship(adulthoodAt: String?, requestToken: String?) async {
        guard await isCurrentPrincipal(requestToken: requestToken) else {
            return
        }
        childRefusal = PCChildRefusal(adulthoodAt: adulthoodAt)
        if identitiesSettled {
            resolveRefusal(profileCandidates)
        } else {
            profilePhase = .checking
        }
    }

    /// A guardian's authority over the child ended mid-session. The child
    /// token can no longer reach any endpoint, so sign out to the
    /// session-expired screen; the next sign-in no longer offers the child. A
    /// refusal that lands after the guardian switched to another account is
    /// for a session already left, so it is ignored.
    func handleGuardianAuthorityEnded(requestToken: String?) async {
        guard await isCurrentPrincipal(requestToken: requestToken) else {
            return
        }
        pickedOrgUserId = nil
        expireSession(.sessionExpired)
    }

    /// Runs one account switch at a time; any other started meanwhile is dropped.
    private func runSwitch(_ task: () async -> Void) async {
        if switchInFlight {
            return
        }
        switchInFlight = true
        await task()
        switchInFlight = false
    }

    public func selectProfile(_ candidate: IdentityCandidate) async {
        if candidate.uuid.isEmpty {
            return
        }
        await runSwitch { await selectPrincipal(candidate) }
    }

    private func selectPrincipal(_ candidate: IdentityCandidate) async {
        profileBusyUuid = candidate.uuid
        profileSelectError = nil
        let endCountAtStart = sessionEndCount
        do {
            let tokens = try await api.selectPrincipal(uuid: candidate.uuid)
            // The session ended while this was in flight (e.g. the guardian's
            // authority ended): only a fresh sign-in may start a new one.
            if sessionEndCount != endCountAtStart {
                profileBusyUuid = nil
                return
            }
            // The picker selects by opaque uuid, but the "already pinned"
            // check compares against the token's own principal. The pin comes
            // from the NEW token so it matches on later lookups.
            let pin = PCGuardianSession.sessionPinKey(token: tokens.token)
            guard !tokens.token.isEmpty, !tokens.refreshToken.isEmpty, !pin.isEmpty else {
                throw PrivacyCenterAPIError.invalidToken("select-principal")
            }
            let orgUserId = PCProfileGate.orgUserId(fromToken: tokens.token)
            let payload = JWTDecoder.decode(tokens.token)
            let scopedContact = PCProfileGate.contact(
                for: candidate,
                tokenContact: PCJwt.contact(fromToken: tokens.token, orElseOrgUserId: false),
                orgUserId: orgUserId ?? pin
            )
            await tokenStore.adopt(accessToken: tokens.token, refreshToken: tokens.refreshToken, contact: scopedContact)
            pickedOrgUserId = pin
            currentOrgUserId = orgUserId
            noteSessionToken(tokens.token)
            if let payload {
                organisationUuid = payload.organisationUuid
                workspaceUuid = payload.workspaceUuid
            }
            contact = scopedContact
            // Resolve before the new session loads so the picker doesn't flash back.
            profilePhase = .resolved
            dataStatus = .checking
            profileBusyUuid = nil
            await checkDataAvailability()
            // A new principal: the gate looks its profiles up again, as
            // React's does when the token's principal changes.
            await resolveProfiles()
        } catch {
            profileBusyUuid = nil
            if !isCancellationError(error) {
                profileSelectError = PCStrings.couldNotSwitchProfile
            }
        }
    }

    /// Back to the guardian's own account, the "self" row. With none loaded
    /// (the identity lookup failed) ask again; if it still cannot be found,
    /// sign out: the picker would have no rows to offer, and a fresh sign-in
    /// lands the guardian on their own account.
    public func switchBackToSelf() async {
        await runSwitch { await findAndSelectSelf() }
    }

    private func findAndSelectSelf() async {
        if let known = profileCandidates.first(where: { $0.relationship == .ownProfile }) {
            await selectPrincipal(known)
            return
        }
        isFindingSelf = true
        profileSelectError = nil
        let endCountAtStart = sessionEndCount
        var list: [IdentityCandidate]?
        do {
            list = try await api.listIdentities().identities
        } catch {
            list = nil
        }
        isFindingSelf = false
        // As in selectPrincipal: the answer belongs to a session that has since ended.
        if sessionEndCount != endCountAtStart {
            return
        }
        if let list {
            profileCandidates = list
        }
        if let own = list?.first(where: { $0.relationship == .ownProfile }) {
            await selectPrincipal(own)
            return
        }
        pickedOrgUserId = nil
        expireSession(.sessionExpired)
    }

    /// Re-open the picker so a shared contact can move to another of its
    /// profiles. Ignored while a switch is pending, so that switch's result
    /// is what lands.
    public func switchProfile() {
        if switchInFlight {
            return
        }
        pickedOrgUserId = nil
        profileSelectError = nil
        profileBusyUuid = nil
        profilePhase = .picking
    }

    /// The banner shown while a guardian acts in a child's account, so it is
    /// always clear whose consents are on screen; nil otherwise.
    var guardianBanner: PCGuardianBannerState? {
        guard profilePhase == .resolved, let acting = actingGuardian else {
            return nil
        }
        let child = profileCandidates.first { $0.uuid == acting.childPrincipalUuid }
        let childLabel = child?.orgUserId.pcNonEmpty
            ?? child?.primaryEmail.pcNonEmpty
            ?? child?.primaryMobile.pcNonEmpty
            ?? tokenPrincipalLabel
        // "Back to my account" leads to the first own profile. Anywhere else
        // the guardian can go needs the picker, so it is offered whenever
        // such a profile exists.
        let selectable = PCProfileGate.selectableProfiles(profileCandidates)
        let switchBackTarget = selectable.first { $0.relationship == .ownProfile }
        let hasOtherDestinations = selectable.contains {
            $0.uuid != acting.childPrincipalUuid && $0.uuid != switchBackTarget?.uuid
        }
        return PCGuardianBannerState(
            childLabel: childLabel,
            adulthoodAt: child?.adulthoodAt,
            offersSwitchProfile: hasOtherDestinations,
            busy: profileBusyUuid != nil || isFindingSelf,
            error: profileSelectError
        )
    }
}
