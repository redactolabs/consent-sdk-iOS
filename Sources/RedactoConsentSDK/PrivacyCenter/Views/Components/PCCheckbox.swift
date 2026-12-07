import SwiftUI

public struct PCCheckbox: View {
    @Environment(\.privacyCenterTheme) private var theme

    @Binding var isOn: Bool
    let label: String
    let isDisabled: Bool
    private var isRequired = false
    private var isCompact = false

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

    func compact(_ isCompact: Bool = true) -> PCCheckbox {
        var copy = self
        copy.isCompact = isCompact
        return copy
    }

    public var body: some View {
        Button(action: { if !isDisabled { isOn.toggle() } }) {
            HStack(alignment: .center, spacing: isCompact ? 8 : 10) {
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
                (Text(label).foregroundColor(theme.text)
                    + Text(isRequired ? " *" : "").foregroundColor(theme.error))
                    .font(theme.font(size: isCompact ? 13 : 14))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: isCompact ? 21 : 44, alignment: .leading)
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
