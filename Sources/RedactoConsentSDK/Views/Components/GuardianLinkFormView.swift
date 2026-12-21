import SwiftUI

/// The guardian is emailed a link to verify themselves and give consent.
/// Port of React's `GuardianLinkForm`.
struct GuardianLinkFormView: View {
    @ObservedObject var viewModel: ConsentNoticeViewModel
    let guardianName: String

    @Environment(\.noticeTheme) private var environmentTheme

    private var theme: NoticeTheme { environmentTheme ?? .classic }

    var body: some View {
        let submitting = viewModel.isSubmittingChild
        ChildFlowScreen(viewModel: viewModel, title: ChildConsentCopy.Templates.linkTitle(guardianName)) {
            ChildFlowStyle.paragraph(ChildConsentCopy.Link.description, theme: theme)
                .padding(.bottom, 2)

            VStack(alignment: .leading, spacing: 4) {
                ChildFlowTextField(
                    label: ChildConsentCopy.Link.email,
                    required: true,
                    text: Binding(get: { viewModel.guardianEmail }, set: viewModel.handleGuardianEmailChange),
                    hasError: viewModel.guardianEmailError != nil,
                    keyboardType: .emailAddress,
                    contentType: nil,
                    accessibilityHint: [ChildConsentCopy.Link.emailHint, viewModel.guardianEmailError]
                        .compactMap { $0 }
                        .joined(separator: " "),
                    disabled: submitting
                )
                ChildFlowStyle.hint(ChildConsentCopy.Link.emailHint)
                    .accessibilityHidden(true)
                if let emailError = viewModel.guardianEmailError {
                    Text(emailError)
                        .noticeFont(size: 11)
                        .foregroundColor(ChildFlowStyle.errorColor)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityHidden(true)
                }
            }

            if let error = viewModel.childFlowError {
                ChildFlowStyle.errorBox(error)
            }
        } actions: {
            NoticeActionButton(
                title: submitting ? ChildConsentCopy.Link.submitting : ChildConsentCopy.Link.submit,
                paint: theme.acceptAll,
                theme: theme,
                disabled: submitting,
                action: { viewModel.handleGuardianLinkSubmit() }
            )
            NoticeActionButton(
                title: ChildConsentCopy.Link.back,
                paint: theme.decline,
                theme: theme,
                disabled: submitting,
                action: viewModel.childFlowBackFromMethodStep
            )
        }
    }
}
