import Foundation

// The notice's age decision (the host's `declaredAdult`, the age screen) and
// the ledger's under-18 flow: the guardian gets a link or takes over on this
// device. Port of React's RedactoNoticeConsent declaredAdult logic and
// `useChildConsentFlow`.
extension ConsentNoticeViewModel {
    // MARK: - Age decision

    /// The age decision a freshly read notice starts from.
    func applyAgeDecisionOnLoad() {
        noticeIsMinor = isMinor
        guard isMinor else {
            // A notice without an age check: a declaration from an earlier notice must not carry over.
            isMinorFlow = false
            selfDeclaredAdult = false
            return
        }
        // A child already in the guardian-invite flow stays there across a
        // refetch. (iOS opens DigiLocker in the browser while the notice stays
        // up, so there is no redirect return to resume, as React has.)
        let isResumingVerification = childFlowActive
        if declaredAdult && !isResumingVerification && !guardianFlowStarted {
            // The host already recorded an adult declaration: the same outcome
            // as pressing "Yes" on the age screen, without showing it.
            isMinorFlow = false
            selfDeclaredAdult = true
            showAgeVerification = false
        } else {
            isMinorFlow = true
            selfDeclaredAdult = false
            if !isResumingVerification {
                showAgeVerification = true
            }
        }
    }

    /// declaredAdult changes only the age decision; refetching would re-seed
    /// and drop the visitor's choices. While the notice is loading the load
    /// reads the new value instead, and an under-way guardian route is left alone.
    func updateDeclaredAdult(_ value: Bool) {
        if declaredAdult == value {
            return
        }
        declaredAdult = value
        // A loaded notice without an age check takes no age decision, so nothing held on it is stale.
        if noticeIsMinor == false {
            return
        }
        ageDecisionRevision += 1
        // An open confirmation, or an accept held by the OTP panel or queued
        // behind it, holds the old age decision, also while a refetch is under
        // way: the visitor must accept again.
        pendingConfirmAction = nil
        otpFlow.dropDeferredAccept()
        cancelOtpPendingAccept()
        if noticeIsMinor == nil || guardianFlowStarted || childFlowActive {
            return
        }
        isMinorFlow = !value
        selfDeclaredAdult = value
        showAgeVerification = !value
    }

    /// The accept held behind the code panel is dropped. A shortcut replaced
    /// the rows while it was held, so the visitor's own ticks go back.
    func cancelOtpPendingAccept() {
        otpPanel = OtpPanelState()
        let own = preGateSelection
        preGateSelection = nil
        if let own {
            selectedPurposes = own.selectedPurposes
            selectedDataElements = own.selectedDataElements
        }
    }

    // MARK: - Guardian invite availability

    /// The ledger the notice reads from: the one under the API host or the
    /// `ledgerBaseUrl` passed, never the consent server.
    var childConsentLedgerBaseUrl: String? {
        NoticeBaseUrl.configured(NoticeBaseUrl.resolve(baseUrl: baseUrl, ledgerBaseUrl: ledgerBaseUrl).ledgerBaseUrl)
    }

    /// The guardian-invite flow runs on the ledger with the visitor's own JWT.
    /// The magic-link and sandbox paths read the notice from the consent
    /// server, which has no such routes, so they keep the DigiLocker form.
    var childInviteFlowAvailable: Bool {
        content?.detail.childConsentEnabled == true
            && childConsentLedgerBaseUrl != nil
            && !accessToken.isEmpty
            && NoticeBaseUrl.configured(applicationId) == nil
            && sandbox == nil
    }

    // MARK: - Calls

    /// Runs one call of the flow. Its outcome reaches `onSuccess` or `fail`
    /// only while the attempt is current: after Start again, or another
    /// notice or person, a late answer changes nothing.
    @discardableResult
    private func runChildCall<Value>(
        _ call: @escaping () async throws -> Value,
        fail: @escaping (Error) -> Void,
        onSuccess: @escaping (Value) -> Void
    ) -> Task<Void, Never> {
        let revision = childFlowRevision
        isSubmittingChild = true
        childFlowError = nil
        childFormErrors.submit = nil
        let task = Task { [weak self] in
            do {
                let value = try await call()
                guard let self, self.childFlowRevision == revision else {
                    return
                }
                self.isSubmittingChild = false
                onSuccess(value)
            } catch {
                guard let self, self.childFlowRevision == revision else {
                    return
                }
                self.isSubmittingChild = false
                fail(error)
                self.onError?(error)
            }
        }
        childSubmitTask = task
        return task
    }

    private func goToChildStep(_ step: ChildFlowStep) {
        childFlowError = nil
        childFlowStep = step
    }

    private var childGuardianName: String {
        childFormData.guardianName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Details

    func handleChildFormChange(_ field: ChildConsentFormField, _ value: String) {
        childFormData[field] = value
        if childFormErrors[field] == nil && childFormErrors.submit == nil {
            return
        }
        childFormErrors.fields[field] = nil
        childFormErrors.submit = nil
    }

    /// Back to the age question: the child may have pressed "under 18" by mistake.
    func handleChildFormBack() {
        childFlowActive = false
        guardianFlowStarted = false
        showChildFlow = false
        childFormErrors = ChildConsentFormErrors()
        showAgeVerification = true
    }

    /// Opens the request through the age gate, or reuses the one already open
    /// for the same name and date of birth, then moves to how the guardian
    /// is reached.
    @discardableResult
    func handleChildFormSubmit() -> Task<Void, Never>? {
        guard !isSubmittingChild, !accessToken.isEmpty, let ledgerBaseUrl = childConsentLedgerBaseUrl else {
            return nil
        }
        let errors = ChildConsent.validate(childFormData)
        if !errors.isEmpty {
            childFormErrors = ChildConsentFormErrors(fields: errors)
            return nil
        }
        childFormErrors = ChildConsentFormErrors()
        let childName = childFormData.childName.trimmingCharacters(in: .whitespacesAndNewlines)
        let dateOfBirth = childFormData.dateOfBirth
        let key = "\(childName)|\(dateOfBirth)"
        if let open = childRequest,
           childDeclarationKey == key,
           open.status == ChildConsentRequestStatus.awaitingGuardianDetails.rawValue {
            goToChildStep(ChildConsent.stepAfterDetails(ChildConsent.guardianMethods(of: open)))
            return nil
        }
        let token = accessToken
        let noticeUuid = noticeId
        return runChildCall({
            try await ConsentAPI.submitChildAgeGate(
                accessToken: token,
                ledgerBaseUrl: ledgerBaseUrl,
                noticeUuid: noticeUuid,
                childName: childName,
                dateOfBirth: dateOfBirth
            )
        }, fail: { [weak self] error in
            self?.childFormErrors.submit = ChildConsent.ageGateError(for: error)
        }, onSuccess: { [weak self] declared in
            guard let self else {
                return
            }
            self.childDeclarationKey = key
            self.childRequest = declared
            self.goToChildStep(ChildConsent.stepAfterDetails(ChildConsent.guardianMethods(of: declared)))
        })
    }

    // MARK: - Method

    func chooseGuardianMethod(_ method: GuardianMethod) {
        goToChildStep(method == .link ? .link : .handover)
    }

    func childFlowBackToDetails() {
        goToChildStep(.details)
    }

    /// From the email or the handover, back to the choice when there was one.
    func childFlowBackFromMethodStep() {
        guardianCodeSentTo = nil
        guardianCode = ""
        guardianEmailError = nil
        let methods = childRequest.map { ChildConsent.guardianMethods(of: $0) } ?? []
        goToChildStep(ChildConsent.stepAfterDetails(methods) == .method ? .method : .details)
    }

    // MARK: - Link

    func handleGuardianEmailChange(_ value: String) {
        guardianEmail = value
        guardianEmailError = nil
        childFlowError = nil
    }

    /// Names the guardian and sends them the consent link.
    @discardableResult
    func handleGuardianLinkSubmit() -> Task<Void, Never>? {
        guard !isSubmittingChild, let request = childRequest, let ledgerBaseUrl = childConsentLedgerBaseUrl else {
            return nil
        }
        if let invalid = ChildConsent.guardianEmailError(guardianEmail) {
            guardianEmailError = invalid
            return nil
        }
        let token = accessToken
        let guardianName = childGuardianName
        let email = guardianEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        return runChildCall({
            try await ConsentAPI.inviteChildGuardian(
                accessToken: token,
                ledgerBaseUrl: ledgerBaseUrl,
                requestUuid: request.requestUuid,
                guardianName: guardianName,
                guardianEmail: email
            )
        }, fail: { [weak self] _ in
            self?.childFlowError = ChildConsentCopy.Errors.submit
        }, onSuccess: { [weak self] invited in
            self?.childRequest = invited
            self?.goToChildStep(.invited)
        })
    }

    // MARK: - Handover

    func handleGuardianContactChange(_ value: String) {
        guardianContactInput = value
        childFlowError = nil
    }

    @discardableResult
    private func sendGuardianCode(to target: GuardianContact) -> Task<Void, Never>? {
        guard !isSubmittingChild, let request = childRequest, let ledgerBaseUrl = childConsentLedgerBaseUrl else {
            return nil
        }
        let token = accessToken
        let guardianName = childGuardianName
        return runChildCall({
            try await ConsentAPI.sendGuardianCode(
                accessToken: token,
                ledgerBaseUrl: ledgerBaseUrl,
                requestUuid: request.requestUuid,
                guardianName: guardianName,
                contact: target
            )
        }, fail: { [weak self] error in
            self?.childFlowError = ChildConsent.codeSendError(for: error)
        }, onSuccess: { [weak self] _ in
            self?.guardianCodeSentTo = target
            self?.guardianCode = ""
        })
    }

    /// Sends a code to the email or mobile the guardian typed.
    @discardableResult
    func sendGuardianCode() -> Task<Void, Never>? {
        guard let target = ChildConsent.guardianContact(from: guardianContactInput) else {
            let typed = !guardianContactInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            childFlowError = typed ? ChildConsentCopy.Errors.contact : ChildConsentCopy.Errors.required
            return nil
        }
        return sendGuardianCode(to: target)
    }

    @discardableResult
    func resendGuardianCode() -> Task<Void, Never>? {
        guard let sentTo = guardianCodeSentTo else {
            return nil
        }
        return sendGuardianCode(to: sentTo)
    }

    func handleGuardianCodeChange(_ value: String) {
        guardianCode = ChildConsent.guardianCode(from: value)
        childFlowError = nil
    }

    /// Checks the code; a right one hands over the guardian page.
    @discardableResult
    func confirmGuardianCode() -> Task<Void, Never>? {
        guard !isSubmittingChild,
              let request = childRequest,
              let sentTo = guardianCodeSentTo,
              let ledgerBaseUrl = childConsentLedgerBaseUrl else {
            return nil
        }
        if guardianCode.count != ChildConsentConstants.guardianCodeLength {
            childFlowError = ChildConsentCopy.Errors.codeLength
            return nil
        }
        let token = accessToken
        let code = guardianCode
        return runChildCall({
            try await ConsentAPI.verifyGuardianCode(
                accessToken: token,
                ledgerBaseUrl: ledgerBaseUrl,
                requestUuid: request.requestUuid,
                code: code
            )
        }, fail: { [weak self] error in
            self?.childFlowError = ChildConsent.codeCheckError(for: error)
            self?.guardianCode = ""
        }, onSuccess: { [weak self] confirmed in
            guard let self else {
                return
            }
            self.childRequest = confirmed.request
            self.guardianHandover = ChildFlowHandover(guardianUrl: confirmed.guardianUrl, channel: sentTo.channel)
            self.goToChildStep(.handedOver)
        })
    }

    func retypeGuardianContact() {
        guardianCodeSentTo = nil
        guardianCode = ""
        childFlowError = nil
    }

    // MARK: - Handed over

    /// The guardian page, flagged as opened on its own, when the ledger named
    /// one with a web address.
    var guardianPageURL: URL? {
        guard let guardianUrl = guardianHandover?.guardianUrl else {
            return nil
        }
        return ChildConsent.guardianLinkURL(ChildConsent.guardianTabUrl(guardianUrl))
    }

    /// Opens the guardian page in the browser, the way DigiLocker is opened.
    func openGuardianPage() {
        guard let url = guardianPageURL else {
            return
        }
        let open = openURL
        Task {
            _ = await open(url)
        }
    }

    /// A link can still go to the email the guardian proved.
    var canSendGuardianLinkInstead: Bool {
        guard guardianInviteView == .waiting,
              let latest = childRequestLatest,
              let channel = guardianHandover?.channel else {
            return false
        }
        return ChildConsent.canSendLinkInstead(latest, provedChannel: channel)
    }

    /// Ends the on-device attempt by emailing the guardian a link instead.
    @discardableResult
    func sendGuardianLinkInstead() -> Task<Void, Never>? {
        guard !isSubmittingChild, let request = childRequest, let ledgerBaseUrl = childConsentLedgerBaseUrl else {
            return nil
        }
        let token = accessToken
        return runChildCall({
            try await ConsentAPI.sendGuardianLinkInstead(
                accessToken: token,
                ledgerBaseUrl: ledgerBaseUrl,
                requestUuid: request.requestUuid
            )
        }, fail: { [weak self] _ in
            self?.childFlowError = ChildConsentCopy.Errors.submit
        }, onSuccess: { [weak self] switched in
            self?.guardianHandover = nil
            self?.childRequest = switched
            self?.goToChildStep(.invited)
        })
    }

    /// The request lapsed: the child starts again from their details, kept as
    /// typed. A call still in flight for the old request changes nothing.
    func restartChildFlow() {
        childFlowRevision += 1
        childDeclarationKey = nil
        childRequest = nil
        guardianCodeSentTo = nil
        guardianCode = ""
        guardianHandover = nil
        isSubmittingChild = false
        childFormErrors = ChildConsentFormErrors()
        goToChildStep(.details)
    }

    // MARK: - Waiting for the guardian

    /// The guardian granted on the child's behalf: the consent is recorded,
    /// so the host carries on exactly as after an accept. Nothing is submitted,
    /// but the cached notice is dropped as an accept drops it: it was read
    /// before the grant, and a notice reopened with this token must not serve
    /// it, and the age question, again.
    @discardableResult
    func handleGuardianGrantedContinue() -> Task<Void, Never> {
        let onAccept = onAccept
        return Task {
            await ConsentAPI.clearCache()
            onAccept()
        }
    }

    /// The link expired unused: the child starts again from their details,
    /// and the guardian's email stays as typed.
    func handleGuardianInviteResend() {
        restartChildFlow()
    }

    /// Waits for the guardian. Each poll is scheduled only after the previous
    /// one answers, and polling stops once the request is decided, has run
    /// out, or can no longer be read from this session (401, 403, 404). A 404
    /// shows `notFoundView`: a request the ledger purged is one that ran out.
    /// Every poll carries the notice's current token, so the same person's
    /// refreshed token is used from the next poll on. The waiting screens run
    /// it as their task, so it stops when the screen goes away; another
    /// notice or person ends the flow, and the polling with it.
    func pollGuardianRequest(
        requestUuid: String,
        ledgerBaseUrl: String,
        notFoundView: GuardianInviteView = .unavailable
    ) async {
        guard guardianInviteView == .waiting else {
            return
        }
        let revision = childFlowRevision
        let isCurrent = { !Task.isCancelled && self.childFlowRevision == revision }
        while isCurrent() {
            try? await Task.sleep(nanoseconds: childRequestPollNanos)
            if !isCurrent() {
                return
            }
            let settled = await checkGuardianRequest(
                requestUuid: requestUuid,
                ledgerBaseUrl: ledgerBaseUrl,
                notFoundView: notFoundView,
                isCurrent: isCurrent
            )
            if settled {
                return
            }
        }
    }

    /// One read of the request, as soon as the app is back in the
    /// foreground: the guardian may have finished in the browser meanwhile.
    func checkGuardianRequestNow(
        requestUuid: String,
        ledgerBaseUrl: String,
        notFoundView: GuardianInviteView = .unavailable
    ) async {
        guard guardianInviteView == .waiting else {
            return
        }
        let revision = childFlowRevision
        await checkGuardianRequest(
            requestUuid: requestUuid,
            ledgerBaseUrl: ledgerBaseUrl,
            notFoundView: notFoundView,
            isCurrent: { self.childFlowRevision == revision }
        )
    }

    /// Reads the request once; true when the screen stops waiting.
    @discardableResult
    private func checkGuardianRequest(
        requestUuid: String,
        ledgerBaseUrl: String,
        notFoundView: GuardianInviteView,
        isCurrent: () -> Bool
    ) async -> Bool {
        let token = accessToken
        do {
            let next = try await ConsentAPI.fetchChildConsentRequest(
                accessToken: token,
                ledgerBaseUrl: ledgerBaseUrl,
                requestUuid: requestUuid
            )
            if !isCurrent() {
                return true
            }
            childRequestLatest = childRequestLatest.map { ChildConsent.withKnownMethods(next, known: $0) } ?? next
            let view = ChildConsent.inviteView(for: next)
            if view != .waiting {
                guardianInviteView = view
                return true
            }
        } catch {
            if !isCurrent() {
                return true
            }
            // A refusal of a token the host has since replaced says
            // nothing about the new one: the next poll carries it.
            if let status = (error as? RedactoAPIError)?.statusCode,
               ChildConsentConstants.pollStopStatuses.contains(status),
               token == accessToken {
                guardianInviteView = status == ChildConsentConstants.httpNotFound ? notFoundView : .unavailable
                return true
            }
        }
        return guardianInviteView != .waiting
    }

    /// The development-only guardian link the invited screen offers. The
    /// server sends it, so only a web address is shown or opened.
    var guardianDevLink: URL? {
        ChildConsent.guardianLinkURL(childRequest?.guardianLink)
    }

    /// The development-only guardian link, opened the way DigiLocker is.
    func openGuardianLink() {
        guard let url = guardianDevLink else {
            return
        }
        let open = openURL
        Task {
            _ = await open(url)
        }
    }

    // MARK: - Flow ownership

    /// The same person's refreshed token keeps the flow. If a waiting screen
    /// stopped checking because the old token was refused, it waits for the
    /// guardian again and polls with the new one; a decided request
    /// (granted, expired) stays as it is.
    func resumeChildFlow() {
        if guardianInviteView == .unavailable {
            guardianInviteView = .waiting
        }
    }

    /// The child flow belongs to one notice and one person. A token refresh
    /// for the same person keeps it, so the child is not asked their age
    /// again while the guardian is reached; another notice or another
    /// person's token starts over, and a call still in flight for the old
    /// one is dropped. The on-device attempt lives only as long as this.
    func resetChildFlow() {
        childFlowRevision += 1
        childFlowActive = false
        childDeclarationKey = nil
        showChildFlow = false
        childFlowStep = .details
        childRequest = nil
        childFormErrors = ChildConsentFormErrors()
        childFormData = ChildConsentFormData()
        childFlowError = nil
        guardianEmail = ""
        guardianEmailError = nil
        guardianContactInput = ""
        guardianCodeSentTo = nil
        guardianCode = ""
        guardianHandover = nil
        isSubmittingChild = false
    }
}
