import SwiftUI

public enum PCFieldSize {
    case regular, small, toolbar

    var fontSize: CGFloat {
        switch self {
        case .regular: return 15
        case .small: return 13
        case .toolbar: return 12
        }
    }

    var minHeight: CGFloat {
        self == .regular ? 36 : 32
    }

    var horizontalPadding: CGFloat {
        self == .regular ? 10 : 8
    }

    var verticalPadding: CGFloat {
        switch self {
        case .regular: return 7
        case .small: return 5
        case .toolbar: return 4
        }
    }
}

public struct PCInput: View {
    @Environment(\.privacyCenterTheme) private var theme
    @FocusState private var isFocused: Bool

    @Binding var text: String
    let placeholder: String
    let label: String?
    let leadingIcon: String?
    let isSecure: Bool
    let keyboardType: UIKeyboardType
    let errorMessage: String?
    let isDisabled: Bool
    let isReadOnly: Bool
    let isClearable: Bool
    let size: PCFieldSize

    public init(
        text: Binding<String>,
        placeholder: String,
        label: String? = nil,
        leadingIcon: String? = nil,
        isSecure: Bool = false,
        keyboardType: UIKeyboardType = .default,
        errorMessage: String? = nil,
        isDisabled: Bool = false,
        isReadOnly: Bool = false,
        isClearable: Bool? = nil,
        size: PCFieldSize = .regular
    ) {
        self._text = text
        self.placeholder = placeholder
        self.label = label
        self.leadingIcon = leadingIcon
        self.isSecure = isSecure
        self.keyboardType = keyboardType
        self.errorMessage = errorMessage
        self.isDisabled = isDisabled
        self.isReadOnly = isReadOnly
        self.isClearable = isClearable ?? (leadingIcon == Self.searchIcon)
        self.size = size
    }

    private static let searchIcon = "magnifyingglass"

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let label {
                Text(label)
                    .font(theme.font(size: 13, weight: .medium))
                    .foregroundColor(theme.text)
            }
            HStack(spacing: 8) {
                if let leadingIcon {
                    Image(systemName: leadingIcon)
                        .font(theme.font(size: size == .regular ? 14 : 12))
                        .foregroundColor(theme.textTertiary)
                }
                Group {
                    if isReadOnly, isSecure {
                        Text(text.isEmpty ? placeholder : String(repeating: "\u{2022}", count: text.count))
                            .foregroundColor(text.isEmpty ? theme.textSecondary : theme.text)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else if isReadOnly {
                        Text(text.isEmpty ? placeholder : text)
                            .foregroundColor(text.isEmpty ? theme.textSecondary : theme.text)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    } else if isSecure {
                        SecureField(placeholder, text: $text, prompt: Text(placeholder).foregroundColor(Color(hex: "#8F949B")))
                            .focused($isFocused)
                    } else {
                        TextField(placeholder, text: $text, prompt: Text(placeholder).foregroundColor(Color(hex: "#8F949B")))
                            .keyboardType(keyboardType)
                            .modifier(PCSearchFieldTraits(isSearch: leadingIcon == Self.searchIcon))
                            .focused($isFocused)
                    }
                }
                .font(theme.font(size: size.fontSize))
                .foregroundColor(theme.text)
                .disabled(isDisabled)
                if showsClear {
                    Button { text = "" } label: {
                        Image(systemName: "xmark")
                            .font(theme.font(size: 12, weight: .semibold))
                            .foregroundColor(theme.textTertiary)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(PCStrings.clearInput)
                }
            }
            .padding(.horizontal, size.horizontalPadding)
            .padding(.vertical, size.verticalPadding)
            .frame(minHeight: size.minHeight)
            .background(theme.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: theme.controlRadius)
                    .stroke(borderColor, lineWidth: 1)
            )
            .cornerRadius(theme.controlRadius)
            .opacity(isDisabled ? 0.6 : 1)
            .animation(.easeInOut(duration: 0.15), value: isFocused)

            if let errorMessage {
                Text(errorMessage)
                    .font(theme.font(size: 12))
                    .foregroundColor(theme.error)
            }
        }
    }

    private var showsClear: Bool {
        isClearable && !isReadOnly && !isDisabled && !isSecure && !text.isEmpty
    }

    private var borderColor: Color {
        if errorMessage != nil { return theme.error }
        return isFocused ? theme.primary : theme.border
    }
}

private struct PCSearchFieldTraits: ViewModifier {
    let isSearch: Bool

    func body(content: Content) -> some View {
        if isSearch {
            content
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        } else {
            content
        }
    }
}
