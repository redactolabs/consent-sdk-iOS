import SwiftUI

public struct PCCheckbox: View {
    @Environment(\.privacyCenterTheme) private var theme
    @Environment(\.layoutDirection) private var layoutDirection

    @Binding var isOn: Bool
    let label: String
    let isDisabled: Bool
    private var isRequired = false
    private var isCompact = false
    private var labelWeight: Font.Weight = .regular

    public init(isOn: Binding<Bool>, label: String, isDisabled: Bool = false) {
        self._isOn = isOn
        self.label = label
        self.isDisabled = isDisabled
    }

    /// Ends the label with React's red required asterisk.
    func required(_ isRequired: Bool = true) -> PCCheckbox {
        var copy = self
        copy.isRequired = isRequired
        return copy
    }

    /// React's small checkbox list (grievance types): a 16 px box and a 15 px label on 21 px lines.
    func compact(_ isCompact: Bool = true) -> PCCheckbox {
        var copy = self
        copy.isCompact = isCompact
        return copy
    }

    /// The label's weight, as React's `font-medium` "Select all".
    func labelWeight(_ weight: Font.Weight) -> PCCheckbox {
        var copy = self
        copy.labelWeight = weight
        return copy
    }

    @ViewBuilder
    private func styledLabel(_ text: Text) -> some View {
        if isCompact {
            text.pcText(theme, size: 15, weight: labelWeight, lineHeight: 1.4)
        } else {
            // React's `checkboxLabel`: 15 px on the inherited 1.5 line.
            text.pcText(theme, size: 15, weight: labelWeight, lineHeight: 1.5)
        }
    }

    public var body: some View {
        Button(action: { if !isDisabled { isOn.toggle() } }) {
            HStack(alignment: .center, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isOn ? theme.primary : theme.surfaceElevated)
                        .frame(width: isCompact ? 16 : 20, height: isCompact ? 16 : 20)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(isOn ? theme.primary : theme.border, lineWidth: 1)
                        )
                    if isOn {
                        Image(systemName: "checkmark")
                            .font(theme.font(size: isCompact ? 10 : 12, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                .opacity(isDisabled ? 0.6 : 1)
                styledLabel(PCRequiredLabel.text(
                    label,
                    isRequired: isRequired,
                    spaced: true,
                    textColor: theme.text,
                    markerColor: theme.error,
                    layoutDirection: layoutDirection
                ))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Compact rows keep React's 21 pt layout but a 28 pt tap area.
            .padding(.vertical, isCompact ? 3.5 : 0)
            .contentShape(Rectangle())
            .padding(.vertical, isCompact ? -3.5 : 0)
        }
        .buttonStyle(PCUndimmedCheckboxStyle())
        .disabled(isDisabled)
    }
}

private struct PCUndimmedCheckboxStyle: SwiftUI.ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.85 : 1)
    }
}
