import SwiftUI

public enum PCBadgeVariant {
    case success, error, warning, info, secondary, pending
}

public struct PCBadge: View {
    @Environment(\.privacyCenterTheme) private var theme

    let label: String
    let variant: PCBadgeVariant
    let icon: String?

    public init(_ label: String, variant: PCBadgeVariant = .secondary, icon: String? = nil) {
        self.label = label
        self.variant = variant
        self.icon = icon
    }

    public var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(theme.font(size: 10, weight: .semibold))
            }
            Text(label)
                .font(theme.font(size: 12, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.tail)
                .fixedSize(horizontal: true, vertical: false)
        }
        .foregroundColor(textColor)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(backgroundColor)
        .clipShape(Capsule())
    }

    private var backgroundColor: Color {
        switch variant {
        case .success: return theme.success.opacity(0.1)
        case .error: return theme.error.opacity(0.1)
        case .warning, .pending: return theme.warning.opacity(0.1)
        case .info: return theme.info.opacity(0.1)
        case .secondary: return theme.badgeSecondaryBg
        }
    }

    private var textColor: Color {
        switch variant {
        case .success: return theme.success
        case .error: return theme.error
        case .warning, .pending: return theme.warning
        case .info: return theme.info
        case .secondary: return theme.text
        }
    }
}
