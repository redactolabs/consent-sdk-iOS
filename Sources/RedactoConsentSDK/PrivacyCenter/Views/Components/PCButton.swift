import SwiftUI

public enum PCButtonVariant {
    case primary, outline, ghost, destructive
}

/// What a PCButton paints. It holds the public variants plus React's
/// `secondary`, kept out of `PCButtonVariant` so a host that switches over
/// that enum still compiles.
enum PCButtonPaint {
    case primary, outline, ghost, destructive
    /// React's `secondary`: the primary colour as border and text on the page.
    case secondary

    init(_ variant: PCButtonVariant) {
        switch variant {
        case .primary: self = .primary
        case .outline: self = .outline
        case .ghost: self = .ghost
        case .destructive: self = .destructive
        }
    }
}

public enum PCButtonSize {
    case regular, compact
}

public struct PCButton: View {
    @Environment(\.privacyCenterTheme) private var theme

    let title: String
    let variant: PCButtonPaint
    let size: PCButtonSize
    let fullWidth: Bool
    let isLoading: Bool
    let isDisabled: Bool
    let leadingIcon: String?
    let trailingIcon: String?
    let action: () -> Void
    /// React's Consent Manager toolbar button: 12 px text in exactly 32 px.
    private var isToolbar = false
    /// React's own icon before the title, in place of `leadingIcon`.
    private var leadingGlyph: PCIconSpec?
    /// React's own icon after the title, in place of `trailingIcon`.
    private var trailingGlyph: PCIconSpec?

    public init(
        _ title: String,
        variant: PCButtonVariant = .primary,
        size: PCButtonSize = .regular,
        fullWidth: Bool? = nil,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        leadingIcon: String? = nil,
        trailingIcon: String? = nil,
        action: @escaping () -> Void
    ) {
        self.init(
            title,
            paint: PCButtonPaint(variant),
            size: size,
            fullWidth: fullWidth,
            isLoading: isLoading,
            isDisabled: isDisabled,
            leadingIcon: leadingIcon,
            trailingIcon: trailingIcon,
            action: action
        )
    }

    init(
        _ title: String,
        paint variant: PCButtonPaint,
        size: PCButtonSize = .regular,
        fullWidth: Bool? = nil,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        leadingIcon: String? = nil,
        trailingIcon: String? = nil,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.variant = variant
        self.size = size
        self.fullWidth = fullWidth ?? (variant == .primary && size == .regular)
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.leadingIcon = leadingIcon
        self.trailingIcon = trailingIcon
        self.action = action
    }

    /// The toolbar look, as React's `.pc-export-button-responsive button`.
    func toolbarSized() -> PCButton {
        var button = self
        button.isToolbar = true
        return button
    }

    /// Draws React's icon after the title instead of the SF Symbol.
    func trailingIcon(_ spec: PCIconSpec) -> PCButton {
        var button = self
        button.trailingGlyph = spec
        return button
    }

    /// Draws React's icon before the title instead of the SF Symbol.
    func leadingIcon(_ spec: PCIconSpec) -> PCButton {
        var button = self
        button.leadingGlyph = spec
        return button
    }

    /// The title's CSS line height: inherited 1.5, or the toolbar's 1.
    private var lineHeight: CGFloat { isToolbar ? 1 : 1.5 }

    private var hasBorder: Bool { variant == .outline || variant == .secondary }
    private var textSize: CGFloat { isToolbar ? 12 : (size == .compact ? 13 : 15) }
    private var iconSize: CGFloat { isToolbar ? 13 : (size == .compact ? 12 : 14) }

    public var body: some View {
        Button(action: { if !isDisabled && !isLoading { action() } }) {
            HStack(spacing: size == .compact ? 6 : 8) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(foregroundColor)
                        .scaleEffect(0.8)
                } else if let leadingGlyph {
                    PCIcon(leadingGlyph)
                } else if let leadingIcon {
                    Image(systemName: leadingIcon)
                        .font(theme.font(size: iconSize, weight: .semibold))
                }
                Text(title)
                    .pcText(theme, size: textSize, weight: .medium, lineHeight: lineHeight)
                if let trailingGlyph, !isLoading {
                    PCIcon(trailingGlyph)
                } else if let trailingIcon, !isLoading {
                    Image(systemName: trailingIcon)
                        .font(theme.font(size: iconSize, weight: .semibold))
                }
            }
            .foregroundColor(foregroundColor)
            // React's border sits outside the padding.
            .padding(.horizontal, (size == .compact ? 10 : 14) + (hasBorder ? 1 : 0))
            .padding(.vertical, isToolbar ? 0 : (size == .compact ? 5 : 7) + (hasBorder ? 1 : 0))
            .frame(minHeight: size == .compact ? 32 : 36)
            .frame(maxHeight: isToolbar ? 32 : nil)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(backgroundColor)
            .overlay(
                RoundedRectangle(cornerRadius: theme.buttonRadius)
                    .strokeBorder(borderColor, lineWidth: hasBorder ? 1 : 0)
            )
            .clipShape(RoundedRectangle(cornerRadius: theme.buttonRadius))
            .opacity(isDisabled ? 0.5 : 1)
        }
        .disabled(isDisabled || isLoading)
        .buttonStyle(PCButtonUndimmedStyle())
    }

    private var foregroundColor: Color {
        switch variant {
        case .primary: return theme.primaryText
        case .outline: return theme.text
        case .ghost: return theme.text
        case .destructive: return Color.white
        case .secondary: return theme.primary
        }
    }

    private var backgroundColor: Color {
        switch variant {
        case .primary: return theme.primary
        case .outline: return Color.clear
        case .ghost: return Color.clear
        case .destructive: return theme.error
        case .secondary: return Color.clear
        }
    }

    private var borderColor: Color {
        switch variant {
        case .outline: return theme.border
        case .secondary: return theme.primary
        default: return Color.clear
        }
    }
}

struct PCButtonUndimmedStyle: SwiftUI.ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}
