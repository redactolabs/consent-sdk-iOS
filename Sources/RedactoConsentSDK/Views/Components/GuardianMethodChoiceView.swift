import SwiftUI

/// Both methods are allowed: the child says whether the guardian is with
/// them. Port of React's `GuardianMethodChoice`.
struct GuardianMethodChoiceView: View {
    @ObservedObject var viewModel: ConsentNoticeViewModel
    let guardianName: String

    @Environment(\.noticeTheme) private var environmentTheme

    private var theme: NoticeTheme { environmentTheme ?? .classic }

    private struct Option {
        let method: GuardianMethod
        let title: String
        let description: String
    }

    private static let options = [
        Option(method: .onDevice, title: ChildConsentCopy.Method.deviceTitle, description: ChildConsentCopy.Method.deviceDescription),
        Option(method: .link, title: ChildConsentCopy.Method.linkTitle, description: ChildConsentCopy.Method.linkDescription),
    ]

    var body: some View {
        ChildFlowScreen(viewModel: viewModel, title: ChildConsentCopy.Templates.methodTitle(guardianName)) {
            VStack(spacing: 12) {
                ForEach(Self.options, id: \.method.rawValue) { option in
                    optionButton(option)
                }
            }
        } actions: {
            NoticeActionButton(
                title: ChildConsentCopy.Method.back,
                paint: theme.decline,
                theme: theme,
                action: viewModel.childFlowBackToDetails
            )
        }
    }

    private func optionButton(_ option: Option) -> some View {
        Button {
            viewModel.chooseGuardianMethod(option.method)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(option.title)
                    .noticeFont(size: 14, weight: .semibold)
                    .foregroundColor(theme.heading)
                Text(option.description)
                    .noticeFont(size: 12)
                    .foregroundColor(ChildFlowStyle.hintColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white)
            .cornerRadius(theme.buttonRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.buttonRadius)
                    .stroke(theme.border ?? Color(hex: "#d0d5dd"), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
