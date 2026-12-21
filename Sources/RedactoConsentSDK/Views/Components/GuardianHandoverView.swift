import SwiftUI

/// The guardian holds the child's device: they type their own email or
/// mobile, then confirm the code sent to it. Port of React's `GuardianHandover`.
struct GuardianHandoverView: View {
    @ObservedObject var viewModel: ConsentNoticeViewModel
    let guardianName: String

    @Environment(\.noticeTheme) private var environmentTheme

    private var theme: NoticeTheme { environmentTheme ?? .classic }

    var body: some View {
        let busy = viewModel.isSubmittingChild
        let sentTo = viewModel.guardianCodeSentTo
        let error = viewModel.childFlowError
        ChildFlowScreen(viewModel: viewModel, title: ChildConsentCopy.Templates.handoverTitle(guardianName)) {
            ChildFlowStyle.paragraph(
                sentTo.map { ChildConsentCopy.Templates.codeSent($0.contact) } ?? ChildConsentCopy.Handover.description,
                theme: theme
            )

            if sentTo == nil {
                ChildFlowTextField(
                    label: ChildConsentCopy.Handover.contact,
                    text: Binding(get: { viewModel.guardianContactInput }, set: viewModel.handleGuardianContactChange),
                    hasError: error != nil,
                    keyboardType: .emailAddress,
                    contentType: .username,
                    disabled: busy
                )
            } else {
                ChildFlowTextField(
                    label: ChildConsentCopy.Handover.code,
                    text: Binding(get: { viewModel.guardianCode }, set: viewModel.handleGuardianCodeChange),
                    hasError: error != nil,
                    keyboardType: .numberPad,
                    contentType: .oneTimeCode,
                    letterSpacing: 4,
                    disabled: busy
                )
            }

            if let error {
                ChildFlowStyle.errorBox(error)
            }

            if sentTo != nil {
                HStack(spacing: 16) {
                    ChildFlowStyle.textButton(ChildConsentCopy.Handover.resend, theme: theme, disabled: busy) {
                        viewModel.resendGuardianCode()
                    }
                    ChildFlowStyle.textButton(ChildConsentCopy.Handover.changeContact, theme: theme, disabled: busy) {
                        viewModel.retypeGuardianContact()
                    }
                }
                .padding(.top, 2)
            }
        } actions: {
            NoticeActionButton(
                title: primaryLabel(sentTo: sentTo, busy: busy),
                paint: theme.acceptAll,
                theme: theme,
                disabled: busy,
                action: {
                    if sentTo == nil {
                        viewModel.sendGuardianCode()
                    } else {
                        viewModel.confirmGuardianCode()
                    }
                }
            )
            NoticeActionButton(
                title: ChildConsentCopy.Handover.back,
                paint: theme.decline,
                theme: theme,
                disabled: busy,
                action: viewModel.childFlowBackFromMethodStep
            )
        }
    }

    private func primaryLabel(sentTo: GuardianContact?, busy: Bool) -> String {
        if sentTo != nil {
            return busy ? ChildConsentCopy.Handover.verifying : ChildConsentCopy.Handover.verify
        }
        return busy ? ChildConsentCopy.Handover.sending : ChildConsentCopy.Handover.send
    }
}
