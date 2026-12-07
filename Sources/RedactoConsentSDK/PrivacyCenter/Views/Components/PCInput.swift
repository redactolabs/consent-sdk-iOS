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
    /// React's own icon for the prefix, in place of `leadingIcon`.
    private var leadingGlyph: PCIconSpec?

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

    /// Draws React's prefix icon instead of the SF Symbol.
    func leadingIcon(_ spec: PCIconSpec) -> PCInput {
        var input = self
        input.leadingGlyph = spec
        return input
    }

    public var body: some View {
        // React's `inputLabel`: 13 px medium on a 1.5 line, 4 px above the field.
        VStack(alignment: .leading, spacing: 4) {
            if let label {
                Text(label)
                    .pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
                    .foregroundColor(theme.text)
            }
            HStack(spacing: 8) {
                if let leadingGlyph {
                    PCIcon(leadingGlyph)
                        .foregroundColor(theme.textSecondary)
                } else if let leadingIcon {
                    Image(systemName: leadingIcon)
                        .font(theme.font(size: size == .regular ? 14 : 12))
                        .foregroundColor(theme.textSecondary)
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
                // The CSS line box exactly, whatever height an empty field's prompt asks for.
                .frame(height: size.fontSize * size.lineHeight * theme.textScale)
                // React's prefix pads 8 px each side; the toolbar's input adds its own 8 px.
                .padding(.leading, size == .toolbar && (leadingGlyph != nil || leadingIcon != nil) ? 8 : 0)
                .foregroundColor(theme.text)
                .disabled(isDisabled)
                if showsClear {
                    Button { text = "" } label: {
                        // React's 16 px X in a button with 4 px padding.
                        PCIcon(.x, size: 16)
                            .foregroundColor(theme.textSecondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(PCStrings.clearInput)
                    .accessibilityIdentifier("xmark")
                }
            }
            .padding(.horizontal, size.horizontalPadding + PCFieldSize.borderWidth)
            .padding(.vertical, size.verticalPadding + PCFieldSize.borderWidth)
            .frame(minHeight: size.minHeight)
            .background(theme.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: theme.controlRadius)
                    .strokeBorder(borderColor, lineWidth: PCFieldSize.borderWidth)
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
        // React's classic theme drops the focus ring and border change
        // (`.pc-input:focus`); only glass marks the focused field in the primary colour.
        return isFocused && theme.isGlass ? theme.primary : theme.border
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
