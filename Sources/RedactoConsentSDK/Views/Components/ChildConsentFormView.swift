import SwiftUI

/// The under-18 path starts here: the child names their parent or guardian.
/// Nothing about the guardian's relationship to the child is asked; the
/// guardian proves they are an adult. Port of React's `ChildConsentForm`.
struct ChildConsentFormView: View {
    @ObservedObject var viewModel: ConsentNoticeViewModel

    @Environment(\.noticeTheme) private var environmentTheme
    @State private var showsDatePicker = false

    private var theme: NoticeTheme { environmentTheme ?? .classic }
    private var borderColor: Color { theme.border ?? Color(hex: "#d0d5dd") }
    private let errorColor = Color(hex: "#DC2626")
    private let hintColor = Color(hex: "#667085")
    private let fieldTextColor = Color(hex: "#344054")

    var body: some View {
        VStack(spacing: 0) {
            topSection

            FittedScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(ChildConsentCopy.Form.description)
                        .noticeFont(size: 13)
                        .foregroundColor(theme.text)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 2)

                    textField(.childName, contentType: .name, capitalization: .words)
                    dateOfBirthField
                    textField(.guardianName, contentType: nil, capitalization: .words)

                    if let submitError = viewModel.childFormErrors.submit {
                        Text(submitError)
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
                            .modifier(AnnouncedOnAppear(message: submitError))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            bottomSection
        }
    }

    // MARK: - Top Section

    private var topSection: some View {
        HStack(spacing: 10) {
            if let logoUrl = viewModel.logoUrl {
                RemoteLogoView(
                    url: logoUrl,
                    size: theme.appearance.logoHeight(isPhone: theme.isPhone),
                    maxWidth: theme.appearance.logoMaxWidth(isPhone: theme.isPhone)
                )
            }
            Text(ChildConsentCopy.Form.title)
                .noticeFont(size: 16, weight: .semibold)
                .foregroundColor(theme.heading)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
        }
        .padding(.bottom, 15)
    }

    // MARK: - Bottom Section

    @ViewBuilder
    private var bottomSection: some View {
        let submitting = viewModel.isSubmittingChild
        let submit = NoticeActionButton(
            title: submitting ? ChildConsentCopy.Form.submitting : ChildConsentCopy.Form.submit,
            paint: theme.acceptAll,
            theme: theme,
            disabled: submitting,
            action: { viewModel.handleChildFormSubmit() }
        )
        let back = NoticeActionButton(
            title: ChildConsentCopy.Form.back,
            paint: theme.decline,
            theme: theme,
            disabled: submitting,
            action: viewModel.handleChildFormBack
        )
        Group {
            if theme.isPhone {
                VStack(spacing: 12) { submit; back }
            } else {
                HStack(spacing: 16) { submit; back }
            }
        }
        .padding(.top, 12)
    }

    // MARK: - Fields

    private func label(_ field: ChildConsentFormField) -> some View {
        HStack(spacing: 0) {
            Text("\(ChildConsentCopy.Form.label(field)) ")
                .noticeFont(size: 13, weight: .medium)
                .foregroundColor(theme.text)
            Text("*")
                .noticeFont(size: 13, weight: .medium)
                .foregroundColor(errorColor)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func hintAndError(_ field: ChildConsentFormField, hint: String?) -> some View {
        if let hint {
            Text(hint)
                .noticeFont(size: 11)
                .foregroundColor(hintColor)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        }
        if let error = viewModel.childFormErrors[field] {
            Text(error)
                .noticeFont(size: 11)
                .foregroundColor(errorColor)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        }
    }

    /// The field's hint and error, read after its label and value as React's
    /// `aria-describedby` reads them.
    private func accessibilityHint(_ field: ChildConsentFormField, hint: String?) -> String {
        [hint, viewModel.childFormErrors[field]].compactMap { $0 }.joined(separator: " ")
    }

    private func textField(
        _ field: ChildConsentFormField,
        contentType: UITextContentType?,
        capitalization: TextInputAutocapitalization,
        keyboardType: UIKeyboardType = .default,
        hint: String? = nil
    ) -> some View {
        let error = viewModel.childFormErrors[field]
        return VStack(alignment: .leading, spacing: 4) {
            label(field)
            TextField(
                "",
                text: Binding(
                    get: { viewModel.childFormData[field] },
                    set: { viewModel.handleChildFormChange(field, $0) }
                )
            )
            .noticeFont(size: 13)
            .foregroundColor(fieldTextColor)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.white)
            .cornerRadius(6)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(error != nil ? errorColor : borderColor, lineWidth: 1)
            )
            .keyboardType(keyboardType)
            .textContentType(contentType)
            .textInputAutocapitalization(capitalization)
            .autocorrectionDisabled(keyboardType == .emailAddress)
            .disabled(viewModel.isSubmittingChild)
            .accessibilityLabel(ChildConsentCopy.Form.label(field))
            .accessibilityHint(accessibilityHint(field, hint: hint))
            hintAndError(field, hint: hint)
        }
    }

    // MARK: - Date of birth

    /// Today in IST is the latest date of birth the picker offers, as the
    /// ledger judges ages on the IST calendar.
    private var latestDateOfBirth: Date {
        ChildConsent.istDate(from: ChildConsent.todayIST()) ?? Date()
    }

    private var dateOfBirthBinding: Binding<Date> {
        Binding(
            get: { ChildConsent.istDate(from: viewModel.childFormData.dateOfBirth) ?? latestDateOfBirth },
            set: { viewModel.handleChildFormChange(.dateOfBirth, ChildConsent.istIsoDate($0)) }
        )
    }

    private var dateOfBirthDisplay: String? {
        guard let date = ChildConsent.istDate(from: viewModel.childFormData.dateOfBirth) else {
            return nil
        }
        let formatter = DateFormatter()
        formatter.timeZone = ChildConsentConstants.istTimeZone
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    private var dateOfBirthField: some View {
        let error = viewModel.childFormErrors[.dateOfBirth]
        return VStack(alignment: .leading, spacing: 4) {
            label(.dateOfBirth)
            Button {
                showsDatePicker.toggle()
            } label: {
                HStack {
                    Text(dateOfBirthDisplay ?? " ")
                        .noticeFont(size: 13)
                        .foregroundColor(fieldTextColor)
                    Spacer(minLength: 0)
                    Image(systemName: "calendar")
                        .font(.system(size: 14))
                        .foregroundColor(hintColor)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color.white)
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(error != nil ? errorColor : borderColor, lineWidth: 1)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isSubmittingChild)
            .accessibilityLabel(ChildConsentCopy.Form.dateOfBirth)
            .accessibilityValue(dateOfBirthDisplay ?? "")
            .accessibilityHint(accessibilityHint(.dateOfBirth, hint: nil))

            if showsDatePicker {
                DatePicker(
                    ChildConsentCopy.Form.dateOfBirth,
                    selection: dateOfBirthBinding,
                    in: ...latestDateOfBirth,
                    displayedComponents: .date
                )
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .environment(\.timeZone, ChildConsentConstants.istTimeZone)
                .environment(\.calendar, Calendar(identifier: .gregorian))
                .disabled(viewModel.isSubmittingChild)
            }
            hintAndError(.dateOfBirth, hint: nil)
        }
    }
}

/// Reads a message out once when it appears, as a web `role="alert"` does.
struct AnnouncedOnAppear: ViewModifier {
    let message: String

    func body(content: Content) -> some View {
        content.onAppear {
            UIAccessibility.post(notification: .announcement, argument: message)
        }
    }
}
