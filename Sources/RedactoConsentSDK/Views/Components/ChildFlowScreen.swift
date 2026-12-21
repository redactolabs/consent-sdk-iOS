import SwiftUI

/// The frame the guardian screens share: the logo and title, the body that
/// scrolls, and the actions below it. Port of React's `ChildFlowScreen`.
struct ChildFlowScreen<Content: View, Actions: View>: View {
    @ObservedObject var viewModel: ConsentNoticeViewModel
    let title: String
    @ViewBuilder let content: () -> Content
    @ViewBuilder let actions: () -> Actions

    @Environment(\.noticeTheme) private var environmentTheme

    private var theme: NoticeTheme { environmentTheme ?? .classic }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if let logoUrl = viewModel.logoUrl {
                    RemoteLogoView(
                        url: logoUrl,
                        size: theme.appearance.logoHeight(isPhone: theme.isPhone),
                        maxWidth: theme.appearance.logoMaxWidth(isPhone: theme.isPhone)
                    )
                }
                Text(title)
                    .noticeFont(size: 16, weight: .semibold)
                    .foregroundColor(theme.heading)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            .padding(.bottom, 15)

            FittedScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Group {
                if theme.isPhone {
                    VStack(spacing: 12) { actions() }
                } else {
                    HStack(spacing: 16) { actions() }
                }
            }
            .padding(.top, 12)
        }
    }
}

/// The pieces the guardian screens draw alike, in the child form's style.
enum ChildFlowStyle {
    static let errorColor = Color(hex: "#DC2626")
    static let hintColor = Color(hex: "#667085")
    static let fieldTextColor = Color(hex: "#344054")

    static func paragraph(_ text: String, theme: NoticeTheme) -> some View {
        Text(text)
            .noticeFont(size: 13)
            .foregroundColor(theme.text)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
    }

    static func hint(_ text: String) -> some View {
        Text(text)
            .noticeFont(size: 11)
            .foregroundColor(hintColor)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The failure of the last call, read out when it appears.
    static func errorBox(_ message: String) -> some View {
        Text(message)
            .noticeFont(size: 13)
            .foregroundColor(errorColor)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(Color(hex: "#FEF2F2"))
            .cornerRadius(6)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(hex: "#FCA5A5"), lineWidth: 1))
            .padding(.top, 2)
            .modifier(AnnouncedOnAppear(message: message))
            .id(message)
    }

    static func label(_ text: String, required: Bool, theme: NoticeTheme) -> some View {
        HStack(spacing: 0) {
            Text(required ? "\(text) " : text)
                .noticeFont(size: 13, weight: .medium)
                .foregroundColor(theme.text)
            if required {
                Text("*")
                    .noticeFont(size: 13, weight: .medium)
                    .foregroundColor(errorColor)
            }
        }
        .accessibilityHidden(true)
    }

    /// A text button inside the body, as React's `textButton`.
    static func textButton(_ title: String, theme: NoticeTheme, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .noticeFont(size: 13, weight: .medium)
                .underline()
                .foregroundColor(theme.heading)
                .opacity(disabled ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}

/// A single-line field of the guardian screens.
struct ChildFlowTextField: View {
    let label: String
    var required = false
    let text: Binding<String>
    var hasError = false
    var keyboardType: UIKeyboardType = .default
    var contentType: UITextContentType?
    var accessibilityHint = ""
    var letterSpacing: CGFloat = 0
    var disabled = false

    @Environment(\.noticeTheme) private var environmentTheme

    private var theme: NoticeTheme { environmentTheme ?? .classic }
    private var borderColor: Color { theme.border ?? Color(hex: "#d0d5dd") }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ChildFlowStyle.label(label, required: required, theme: theme)
            TextField("", text: text)
                .noticeFont(size: 13)
                .tracking(letterSpacing)
                .foregroundColor(ChildFlowStyle.fieldTextColor)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color.white)
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(hasError ? ChildFlowStyle.errorColor : borderColor, lineWidth: 1)
                )
                .keyboardType(keyboardType)
                .textContentType(contentType)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .disabled(disabled)
                .accessibilityLabel(label)
                .accessibilityHint(accessibilityHint)
        }
    }
}
