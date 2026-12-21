import Foundation
import SwiftUI

/// The organisation's revoke copy from the published settings, filled for one
/// purpose. A nil text uses the built-in one.
public struct PrivacyCenterWithdrawCopy: Equatable, Sendable {
    public var warning: String?
    public var isReasonEnabled: Bool
    public var isConfirmEnabled: Bool
    public var confirmTitle: String?
    public var confirmMessage: String?
    public var reasonLabel: String?
    public var reasonPlaceholder: String?

    public init(
        warning: String? = nil,
        isReasonEnabled: Bool = false,
        isConfirmEnabled: Bool = true,
        confirmTitle: String? = nil,
        confirmMessage: String? = nil,
        reasonLabel: String? = nil,
        reasonPlaceholder: String? = nil
    ) {
        self.warning = warning
        self.isReasonEnabled = isReasonEnabled
        self.isConfirmEnabled = isConfirmEnabled
        self.confirmTitle = confirmTitle
        self.confirmMessage = confirmMessage
        self.reasonLabel = reasonLabel
        self.reasonPlaceholder = reasonPlaceholder
    }
}

/// The Modify Consent modal (React ModifyConsentModal.tsx): one action per
/// status. Active revokes, withdrawn regrants, expired renews, and a declined
/// consent with a notice regrants on the ledger; otherwise a declined consent
/// (or one this SDK cannot name) has nothing to do.
@MainActor
public final class ModifyConsentViewModel: ObservableObject {
    public enum Step {
        case overview, confirmRevoke, regrantSelect
    }

    @Published public var step: Step = .overview
    @Published public var selectedDataElementUuids: Set<String> = []
    @Published public var isProcessing: Bool = false
    var isDismissed = false
    @Published public var errorMessage: String?
    @Published public var isAccordionOpen: Bool
    @Published public var isConfirmingRevoke = false
    @Published public var withdrawalReason = ""

    public let consent: UserConsent
    public let nominatorContact: String?
    public let withdrawCopy: PrivacyCenterWithdrawCopy
    let regrantsDeclined: Bool
    /// The organisation's withdraw warning from the published settings.
    public var organisationWarning: String? { withdrawCopy.warning }
    public var isWithdrawReasonEnabled: Bool { withdrawCopy.isReasonEnabled }

    public convenience init(
        consent: UserConsent,
        nominatorContact: String? = nil,
        organisationWarning: String? = nil,
        isWithdrawReasonEnabled: Bool = false
    ) {
        self.init(
            consent: consent,
            nominatorContact: nominatorContact,
            withdrawCopy: PrivacyCenterWithdrawCopy(warning: organisationWarning, isReasonEnabled: isWithdrawReasonEnabled)
        )
    }

    public convenience init(consent: UserConsent, nominatorContact: String? = nil, withdrawCopy: PrivacyCenterWithdrawCopy) {
        self.init(consent: consent, nominatorContact: nominatorContact, withdrawCopy: withdrawCopy, regrantsDeclined: false)
    }

    init(consent: UserConsent, nominatorContact: String?, withdrawCopy: PrivacyCenterWithdrawCopy, regrantsDeclined: Bool) {
        self.consent = consent
        self.nominatorContact = nominatorContact
        self.withdrawCopy = withdrawCopy
        self.regrantsDeclined = Self.regrantsDeclined(consent, onLedger: regrantsDeclined)
        let action = Self.action(for: consent.status, regrantsDeclined: self.regrantsDeclined)
        self.isAccordionOpen = action == .regrant
        if action == .regrant {
            self.selectedDataElementUuids = Set(Self.regrantEligible(consent).map(\.uuid))
        }
    }

    public static func action(for status: ConsentStatus) -> ConsentAction? {
        action(for: status, regrantsDeclined: false)
    }

    nonisolated static func regrantsDeclined(_ consent: UserConsent, onLedger: Bool) -> Bool {
        onLedger && !(consent.noticeUuid ?? "").isEmpty
    }

    static func action(for status: ConsentStatus, regrantsDeclined: Bool) -> ConsentAction? {
        switch status {
        case .active: return .revoke
        case .withdrawn: return .regrant
        case .expired: return .renew
        case .declined: return regrantsDeclined ? .regrant : nil
        case .unknown: return nil
        }
    }

    public var action: ConsentAction? { Self.action(for: consent.status, regrantsDeclined: regrantsDeclined) }

    public var canRevoke: Bool { action == .revoke }
    public var canRegrant: Bool { action == .regrant }
    public var canRenew: Bool { action == .renew }

    public var isRevokeBlockedByPurpose: Bool {
        action == .revoke && !consent.isRevocable
    }

    public var revokeBlockedReason: String? {
        isRevokeBlockedByPurpose ? warningText : nil
    }

    /// Elements a regrant can cover: enabled ones with a uuid.
    public static func regrantEligible(_ consent: UserConsent) -> [ConsentDataElement] {
        consent.dataElements.filter { !$0.uuid.isEmpty && $0.enabled }
    }

    public var regrantEligibleElements: [ConsentDataElement] { Self.regrantEligible(consent) }

    public func isRequired(_ uuid: String) -> Bool {
        regrantEligibleElements.contains { $0.uuid == uuid && $0.required }
    }

    public func isChecked(_ uuid: String) -> Bool {
        isRequired(uuid) || selectedDataElementUuids.contains(uuid)
    }

    /// A required element stays selected.
    public func toggleDataElement(_ uuid: String) {
        guard !isRequired(uuid) else { return }
        if selectedDataElementUuids.contains(uuid) {
            selectedDataElementUuids.remove(uuid)
        } else {
            selectedDataElementUuids.insert(uuid)
        }
    }

    public var nominatorLabel: String? {
        consent.nominatorInfo.map(\.displayLabel).flatMap { $0.isEmpty ? nil : $0 }
    }

    public var descriptionText: String {
        switch action {
        case .revoke: return nominatorLabel.map(PCStrings.aboutToModifyConsentOnBehalf) ?? PCStrings.aboutToModifyConsent
        case .regrant: return nominatorLabel.map(PCStrings.aboutToRegrantConsentOnBehalf) ?? PCStrings.aboutToRegrantConsent
        case .renew: return nominatorLabel.map(PCStrings.aboutToRenewConsentOnBehalf) ?? PCStrings.aboutToRenewConsent
        case nil: return ""
        }
    }

    /// A purpose's own revoke warning wins, then the organisation's, then the
    /// built-in one.
    public var warningText: String {
        switch action {
        case .revoke:
            if let custom = consent.revokeWarningMessage, !custom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return custom
            }
            if isRevokeBlockedByPurpose {
                return PCStrings.nonRevocableConsentWarning
            }
            if let organisation = organisationWarning, !organisation.isEmpty {
                return organisation
            }
            return PCStrings.revokeConsentWarning
        case .regrant: return PCStrings.regrantConsentWarning
        case .renew: return PCStrings.renewConsentWarning
        case nil: return ""
        }
    }

    public var buttonLabel: String {
        switch action {
        case .revoke: return PCStrings.revokeConsent
        case .regrant: return PCStrings.regrantConsent
        case .renew: return PCStrings.renewConsent
        case nil: return ""
        }
    }

    public var isConfirmDisabled: Bool {
        (consent.purposeUuid ?? "").isEmpty
            || (action == .regrant && selectedDataElementUuids.isEmpty)
            || isRevokeBlockedByPurpose
    }

    /// What goes to the server as `data_element_uuids`: only for a regrant.
    public var dataElementUuidsForAction: [String]? {
        guard action == .regrant else { return nil }
        let required = regrantEligibleElements.filter(\.required).map(\.uuid)
        return regrantEligibleElements.map(\.uuid).filter { selectedDataElementUuids.contains($0) || required.contains($0) }
    }

    public var showsReason: Bool {
        action == .revoke && !isRevokeBlockedByPurpose && isWithdrawReasonEnabled
    }

    public var withdrawalReasonForAction: String? {
        guard showsReason else { return nil }
        let reason = withdrawalReason.trimmingCharacters(in: .whitespacesAndNewlines)
        return reason.isEmpty ? nil : reason
    }

    public var reasonLabel: String {
        withdrawCopy.reasonLabel ?? PCStrings.t("revokeReasonLabel")
    }

    public var reasonPlaceholder: String {
        withdrawCopy.reasonPlaceholder ?? PCStrings.t("revokeReasonPlaceholder")
    }

    /// A revoke stops on "Are you sure?" unless the settings turn it off.
    public var asksToConfirmRevoke: Bool {
        canRevoke && withdrawCopy.isConfirmEnabled
    }

    public var confirmRevokeTitle: String {
        withdrawCopy.confirmTitle ?? PCStrings.t("confirmRevokeTitle")
    }

    /// An on-behalf revoke always names the nominator, over a custom message.
    public var confirmRevokeDetail: String {
        if let nominator = nominatorLabel {
            return PCStrings.t("confirmRevokeDetailOnBehalf", vars: ["purpose": consent.purpose, "nominator": nominator])
        }
        return withdrawCopy.confirmMessage ?? PCStrings.t("confirmRevokeDetail", vars: ["purpose": consent.purpose])
    }

    public func startRevoke() {
        guard !isRevokeBlockedByPurpose else { return }
        step = .confirmRevoke
    }
    public func startRegrant() { step = .regrantSelect }
}
