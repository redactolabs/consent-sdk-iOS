import SwiftUI

/// React ModifyConsentModal.tsx: the one action the consent's status allows,
/// behind a description, the purpose's elements and a warning.
public struct ModifyConsentModal: View {
    @Environment(\.privacyCenterTheme) private var theme
    @Environment(\.dismiss) private var dismiss

    @StateObject private var vm: ModifyConsentViewModel
    let consentManagerVm: ConsentManagerViewModel
    let onClose: (() -> Void)?

    public init(consent: UserConsent, nominatorContact: String?, consentManagerVm: ConsentManagerViewModel, onClose: (() -> Void)? = nil) {
        self._vm = StateObject(wrappedValue: ModifyConsentViewModel(
            consent: consent,
            nominatorContact: nominatorContact,
            organisationWarning: consentManagerVm.organisationWithdrawWarning,
            isWithdrawReasonEnabled: consentManagerVm.isWithdrawReasonEnabled
        ))
        self.consentManagerVm = consentManagerVm
        self.onClose = onClose
    }

    public var body: some View {
        PCModal(title: PCStrings.modifyConsent, onClose: close) {
            // React's `.pc-modal-content`: 14 px inside the body's 20 px.
            VStack(alignment: .leading, spacing: 0) {
                if vm.action == nil {
                    Text(PCStrings.noActionsAvailable)
                        .pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
                        .foregroundColor(theme.textTertiary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(14)
                } else {
                    if vm.isConfirmingRevoke {
                        confirmRevoke
                    } else {
                        Text(vm.descriptionText)
                            .pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
                            .foregroundColor(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.bottom, 14)
                        purposePanel
                        warning.padding(.top, 20)
                        if vm.showsReason {
                            PCTextarea(
                                text: Binding(
                                    get: { vm.withdrawalReason },
                                    set: { vm.withdrawalReason = String($0.prefix(Self.reasonMaxLength)) }
                                ),
                                placeholder: PCStrings.t("revokeReasonPlaceholder"),
                                label: PCStrings.t("revokeReasonLabel")
                            )
                            .padding(.top, 20)
                        }
                    }
                    // React keeps these buttons in the body, 20 px under it, with no footer bar.
                    actions
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.top, 20)
                }
            }
            .padding(14)
        }
        .onDisappear { vm.isDismissed = true }
    }

    private static let reasonMaxLength = 500

    private var confirmRevoke: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(PCStrings.t("confirmRevokeTitle"))
                .pcText(theme, size: 15, weight: .semibold, lineHeight: 1.5)
                .foregroundColor(theme.text)
                .accessibilityAddTraits(.isHeader)
            Text(vm.confirmRevokeDetail)
                .pcText(theme, size: 13, lineHeight: 1.5)
                .foregroundColor(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func close() {
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }

    /// React's inset: a grey box (1 px border, 14 px padding) holding the
    /// accordion, whose white header has no border and whose body, under a
    /// rule, lists the purpose's elements.
    private var purposePanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: { withAnimation { vm.isAccordionOpen.toggle() } }) {
                HStack(alignment: .center, spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(vm.consent.purpose)
                            .pcText(theme, size: 15, weight: .semibold, lineHeight: 1.5)
                            .foregroundColor(theme.text)
                            .padding(.bottom, 4)
                        if !vm.consent.purposeDescription.isEmpty {
                            Text(vm.consent.purposeDescription)
                                .pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
                                .foregroundColor(theme.textSecondary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    PCIcon(.chevronDown, size: 20)
                        .foregroundColor(theme.textSecondary)
                        .rotationEffect(.degrees(vm.isAccordionOpen ? 0 : -90))
                        .padding(.leading, 8)
                }
                .padding(14)
                .background(theme.background)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if vm.isAccordionOpen {
                accordionBody
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .top)
            }
        }
        .padding(14)
        .background(theme.surface)
        .padding(1)
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }

    /// The accordion body: 8 px down, then (outside a regrant) a rule and 8 px more.
    @ViewBuilder
    private var accordionBody: some View {
        let regrants = vm.canRegrant && !vm.regrantEligibleElements.isEmpty
        VStack(alignment: .leading, spacing: 0) {
            if regrants {
                Text(PCStrings.selectDataElementsForRegrant)
                    .pcText(theme, size: 13, lineHeight: 1.5)
                    .foregroundColor(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 8)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(vm.regrantEligibleElements) { element in
                        PCCheckbox(
                            isOn: Binding(
                                get: { vm.isChecked(element.uuid) },
                                set: { _ in vm.toggleDataElement(element.uuid) }
                            ),
                            label: element.required ? "\(element.name) (\(PCStrings.mandatory))" : element.name,
                            isDisabled: element.required
                        )
                    }
                }
            } else {
                let selected = vm.consent.dataElements.filter(\.selected)
                if selected.isEmpty {
                    Text(PCStrings.noDataElementsAvailable)
                        .pcText(theme, size: 13, lineHeight: 1.5)
                        .foregroundColor(theme.textTertiary)
                } else {
                    // React's rows: 4 px padding and 4 px margin between them.
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(selected) { element in
                            HStack(spacing: 8) {
                                Circle().fill(theme.border).frame(width: 6, height: 6)
                                Text(element.name)
                                    .pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
                                    .foregroundColor(theme.text)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
        .overlay(alignment: .top) {
            if !regrants { Rectangle().fill(theme.border).frame(height: 1) }
        }
        .padding(.top, 8)
    }

    /// React's `.pc-modal-warning`: a 20 px warning circle 2 px down, then 13 px text on 1.5 lines.
    private var warning: some View {
        HStack(alignment: .top, spacing: 8) {
            PCIcon(.piWarningCircleBold, size: 20)
                .padding(.top, 2)
            Text(vm.warningText)
                .pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundColor(Color(hex: "#92400e"))
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: "#fef9c3"))
        .padding(1)
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color(hex: "#fcd34d"), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }

    @ViewBuilder
    private var actions: some View {
        if vm.isConfirmingRevoke {
            HStack(spacing: 8) {
                PCButton(PCStrings.t("confirmRevokeNo"), paint: .secondary, fullWidth: false, isDisabled: vm.isProcessing) {
                    vm.isConfirmingRevoke = false
                }
                PCButton(
                    PCStrings.t("confirmRevokeYes"),
                    variant: .destructive,
                    fullWidth: false,
                    isLoading: vm.isProcessing
                ) { submit() }
            }
        } else {
            overviewActions
        }
    }

    private var overviewActions: some View {
        HStack(spacing: 8) {
            PCButton(PCStrings.cancel, paint: .secondary, fullWidth: false) { close() }
            if vm.action == nil {
                EmptyView()
            } else if let reason = vm.revokeBlockedReason {
                confirmButton
                    .accessibilityLabel(vm.buttonLabel)
                    .accessibilityHint(reason)
            } else {
                confirmButton
            }
        }
    }

    private var confirmButton: some View {
        PCButton(
            vm.buttonLabel,
            variant: vm.canRevoke ? .destructive : .primary,
            fullWidth: false,
            isLoading: vm.isProcessing,
            isDisabled: vm.isConfirmDisabled
        ) {
            if vm.canRevoke {
                vm.isConfirmingRevoke = true
            } else {
                submit()
            }
        }
    }

    private func submit() {
        guard let action = vm.action else { return }
        let vm = vm
        Task {
            vm.isProcessing = true
            let succeeded = await consentManagerVm.performAction(
                on: vm.consent,
                action: action,
                nominatorContact: vm.nominatorContact,
                dataElementUuids: vm.dataElementUuidsForAction,
                withdrawalReason: vm.withdrawalReasonForAction
            )
            vm.isProcessing = false
            if succeeded, !vm.isDismissed { close() }
        }
    }
}
