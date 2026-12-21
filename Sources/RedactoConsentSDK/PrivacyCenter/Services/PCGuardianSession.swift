import Foundation

/// Why the server refused a request for a guardian reason.
enum PCGuardianRefusal: Equatable, Sendable {
    /// The guardian's authority over the child ended mid-session.
    case authorityEnded
    /// A child's own session: their guardian manages their consents until
    /// they turn 18 (`adulthoodAt`, `YYYY-MM-DD`, when the server sends it).
    case childUnderGuardianship(adulthoodAt: String?)
}

/// Guardian sessions in the Privacy Center. Port of React's
/// `lib/guardianSession.ts`.
enum PCGuardianSession {
    static let authorityEndedCode = "GUARDIAN_AUTHORITY_ENDED"
    // A child's own session: their guardian manages their consents until they turn 18.
    static let childUnderGuardianshipCode = "CHILD_UNDER_GUARDIANSHIP"

    /// The guardian refusal a response carries: only a 403, with the code at
    /// the top level (the consent server) or under `detail` (the ledger).
    static func refusal(status: Int, data: Data) -> PCGuardianRefusal? {
        if status != 403 {
            return nil
        }
        let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let top = body ?? [:]
        let detail = body?["detail"] as? [String: Any] ?? [:]
        func refusal(with code: String) -> [String: Any]? {
            if top["error_code"] as? String == code {
                return top
            }
            return detail["error_code"] as? String == code ? detail : nil
        }
        if refusal(with: authorityEndedCode) != nil {
            return .authorityEnded
        }
        if let childRefusal = refusal(with: childUnderGuardianshipCode) {
            return .childUnderGuardianship(adulthoodAt: childRefusal["adulthood_at"] as? String)
        }
        return nil
    }

    static func actingGuardian(_ claims: [String: Any]?) -> ActingGuardian? {
        guard let claim = claims?["acting_guardian"] as? [String: Any] else {
            return nil
        }
        return ActingGuardian(
            guardianPrincipalUuid: claim["guardian_principal_uuid"] as? String ?? "",
            childPrincipalUuid: claim["child_principal_uuid"] as? String ?? "",
            contact: claim["contact"] as? String ?? "",
            channel: claim["channel"] as? String ?? ""
        )
    }

    // A grant-flow guardian may have no org_user_id, so the pin falls back to the token's user_uuid.
    static func sessionPinKey(_ claims: [String: Any]?) -> String {
        let userData = claims?["user_data"] as? [String: Any] ?? [:]
        let orgUserId = userData["org_user_id"] as? String ?? ""
        let userUuid = claims?["user_uuid"] as? String ?? ""
        return orgUserId.isEmpty ? userUuid : orgUserId
    }

    static func sessionPinKey(token: String) -> String {
        sessionPinKey(PCJwt.claims(token))
    }

    // Unknown claims count as the same principal, so a refusal that cannot be placed still ends the session.
    static func isSamePrincipal(_ a: [String: Any]?, _ b: [String: Any]?) -> Bool {
        let keyA = sessionPinKey(a)
        let keyB = sessionPinKey(b)
        return keyA.isEmpty || keyB.isEmpty || keyA == keyB
    }
}

/// Where the HTTP client reports a guardian refusal, and where the store
/// listens for one. The store is built after the client, so the listeners are
/// set later; until then a refusal goes unheard, as React's does before its
/// listener registers.
final class PCGuardianRefusals: @unchecked Sendable {
    typealias AuthorityEndedListener = @MainActor @Sendable (_ requestToken: String?) async -> Void
    typealias ChildUnderGuardianshipListener = @MainActor @Sendable (_ adulthoodAt: String?, _ requestToken: String?) async -> Void

    private let lock = NSLock()
    private var authorityEnded: AuthorityEndedListener?
    private var childUnderGuardianship: ChildUnderGuardianshipListener?

    func setAuthorityEndedListener(_ listener: AuthorityEndedListener?) {
        lock.lock()
        defer { lock.unlock() }
        authorityEnded = listener
    }

    func setChildUnderGuardianshipListener(_ listener: ChildUnderGuardianshipListener?) {
        lock.lock()
        defer { lock.unlock() }
        childUnderGuardianship = listener
    }

    /// `requestToken` is the token the refused request carried (nil in
    /// sandbox), so a listener can ignore a session already left. The
    /// listener has run when this returns, before the caller sees the error.
    func report(status: Int, data: Data, requestToken: String?) async {
        guard let refusal = PCGuardianSession.refusal(status: status, data: data) else {
            return
        }
        let listeners = currentListeners()
        switch refusal {
        case .authorityEnded:
            await listeners.authorityEnded?(requestToken)
        case let .childUnderGuardianship(adulthoodAt):
            await listeners.childUnderGuardianship?(adulthoodAt, requestToken)
        }
    }

    private func currentListeners() -> (authorityEnded: AuthorityEndedListener?, childUnderGuardianship: ChildUnderGuardianshipListener?) {
        lock.lock()
        defer { lock.unlock() }
        return (authorityEnded, childUnderGuardianship)
    }
}
