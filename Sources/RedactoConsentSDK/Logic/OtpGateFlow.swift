import Foundation

struct OtpGateFlow {
    private(set) var verified = false
    private(set) var deferredMode: AcceptMode?
    private var tokenAtVerify: String?
    private var personAtVerify: String?
    /// The age decision the deferred accept was verified under: a change to
    /// the host's `declaredAdult` since then drops it.
    private var deferredRevision = 0

    static func shouldHold(required: Bool?, verified: Bool) -> Bool {
        (required ?? false) && !verified
    }

    func holds(required: Bool?) -> Bool {
        Self.shouldHold(required: required, verified: verified)
    }

    func isPassed(required: Bool?, currentToken: String, currentPerson: String) -> Bool {
        guard required ?? false else { return true }
        return verified && currentToken != tokenAtVerify && personAtVerify == currentPerson
    }

    mutating func passGate() {
        deferredMode = nil
    }

    mutating func markVerified(mode: AcceptMode, token: String, revision: Int = 0, person: String? = nil) {
        verified = true
        tokenAtVerify = token
        personAtVerify = person
        deferredMode = mode
        deferredRevision = revision
    }

    /// The code was right but the accept it held is no longer wanted: the
    /// verification stands, and nothing is queued behind it.
    mutating func markVerifiedWithoutAccept(token: String, person: String? = nil) {
        verified = true
        tokenAtVerify = token
        personAtVerify = person
        deferredMode = nil
    }

    /// Drops an accept queued for the replacement token.
    mutating func dropDeferredAccept() {
        deferredMode = nil
    }

    /// What the rows show while an accept waits on the gate, and the
    /// visitor's own ticks held aside meanwhile. A shortcut shows its own
    /// selection and holds the ticks it replaced (the first time only, so a
    /// repeat keeps the visitor's); Accept Selected puts them back.
    static func pendingSelection(
        mode: AcceptMode,
        rows: [NoticePurposeRow],
        current: SelectionState,
        held: SelectionState?
    ) -> (shown: SelectionState, held: SelectionState?) {
        if mode == .selected {
            return (held ?? current, nil)
        }
        let shown = ProductConsent.selectionForMode(rows: rows, mode: mode, current: current)
        return (shown, held ?? current)
    }

    /// The accept queued for the replacement token, once it has arrived. One
    /// verified under an older age decision is dropped instead.
    mutating func takeDeferredAccept(currentToken: String, revision: Int = 0) -> AcceptMode? {
        guard let mode = deferredMode, currentToken != tokenAtVerify else {
            return nil
        }
        deferredMode = nil
        if deferredRevision != revision {
            return nil
        }
        return mode
    }
}
