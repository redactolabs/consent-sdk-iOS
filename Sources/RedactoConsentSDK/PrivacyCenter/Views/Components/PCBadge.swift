import SwiftUI

public enum PCBadgeVariant {
    case success, error, warning, info, secondary, pending
}

/// React's `.pc-status-badge` on a phone (max-width 480 px) drops to 11 px text
/// on 0.2rem x 0.4rem padding; `.compact` is that size.
public enum PCBadgeSize {
    case regular, compact
}

public struct PCBadge: View {
    @Environment(\.privacyCenterTheme) private var theme

    let label: String
    let variant: PCBadgeVariant
    let icon: String?
    let size: PCBadgeSize

    public init(_ label: String, variant: PCBadgeVariant = .secondary, icon: String? = nil, size: PCBadgeSize = .regular) {
        self.label = label
        self.variant = variant
        self.icon = icon
        self.size = size
    }

    private var isCompact: Bool { size == .compact }

    public var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(theme.font(size: 10, weight: .semibold))
            }
            Text(label)
                .font(theme.font(size: isCompact ? 11 : 12, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.tail)
                .fixedSize(horizontal: true, vertical: false)
        }
        .foregroundColor(textColor)
        .padding(.horizontal, isCompact ? 6.4 : 10)
        .padding(.vertical, isCompact ? 3.2 : 4)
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
