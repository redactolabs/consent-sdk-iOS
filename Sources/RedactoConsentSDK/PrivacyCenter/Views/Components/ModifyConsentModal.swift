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
            VStack(alignment: .leading, spacing: 16) {
                if vm.action == nil {
                    Text(PCStrings.noActionsAvailable)
                        .font(theme.font(size: 14, weight: .medium))
                        .foregroundColor(theme.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(16)
                } else if vm.isConfirmingRevoke {
                    confirmRevoke
                } else {
                    Text(vm.descriptionText)
                        .font(theme.font(size: 13, weight: .medium))
                        .foregroundColor(theme.textSecondary)
                    purposePanel
                    warning
                    if vm.showsReason {
                        PCTextarea(
                            text: Binding(
                                get: { vm.withdrawalReason },
                                set: { vm.withdrawalReason = String($0.prefix(Self.reasonMaxLength)) }
                            ),
                            placeholder: PCStrings.t("revokeReasonPlaceholder"),
                            label: PCStrings.t("revokeReasonLabel")
                        )
                    }
                }
            }
        } footer: {
            actions
        }
        .onDisappear { vm.isDismissed = true }
    }

    private static let reasonMaxLength = 500

    private var confirmRevoke: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(PCStrings.t("confirmRevokeTitle"))
                .font(theme.font(size: 15, weight: .semibold))
                .foregroundColor(theme.text)
                .accessibilityAddTraits(.isHeader)
            Text(vm.confirmRevokeDetail)
                .font(theme.font(size: 13))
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

    private var purposePanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: { withAnimation { vm.isAccordionOpen.toggle() } }) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(vm.consent.purpose)
                            .font(theme.font(size: 15, weight: .semibold))
                            .foregroundColor(theme.text)
                        if !vm.consent.purposeDescription.isEmpty {
                            Text(vm.consent.purposeDescription)
                                .font(theme.font(size: 13, weight: .medium))
                                .foregroundColor(theme.textSecondary)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundColor(theme.textSecondary)
                        .rotationEffect(.degrees(vm.isAccordionOpen ? 0 : -90))
                        .padding(.leading, 8)
                }
                .padding(14)
                .background(theme.background)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 7))
            if vm.isAccordionOpen {
                if vm.canRegrant && !vm.regrantEligibleElements.isEmpty {
                    Text(PCStrings.selectDataElementsForRegrant)
                        .font(theme.font(size: 13))
                        .foregroundColor(theme.textSecondary)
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
                } else {
                    let selected = vm.consent.dataElements.filter(\.selected)
                    if selected.isEmpty {
                        Text(PCStrings.noDataElementsAvailable)
                            .font(theme.font(size: 13))
                            .foregroundColor(theme.textTertiary)
                    } else {
                        ForEach(selected) { element in
                            HStack(spacing: 8) {
                                Circle().fill(theme.border).frame(width: 6, height: 6)
                                Text(element.name)
                                    .font(theme.font(size: 13, weight: .medium))
                                    .foregroundColor(theme.text)
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }

    private var warning: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.circle")
                .font(theme.font(size: 16, weight: .semibold))
            Text(vm.warningText)
                .font(theme.font(size: 14, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundColor(Color(hex: "#92400e"))
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: "#fef9c3"))
        .overlay(RoundedRectangle(cornerRadius: theme.controlRadius).stroke(Color(hex: "#fcd34d"), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: theme.controlRadius))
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
