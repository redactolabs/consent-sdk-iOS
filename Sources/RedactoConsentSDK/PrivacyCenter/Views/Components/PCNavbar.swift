import SwiftUI

public struct PCNavbar<Trailing: View>: View {
    @Environment(\.privacyCenterTheme) private var theme

    let title: String
    let subtitle: String?
    let onBack: (() -> Void)?
    let onClose: (() -> Void)?
    let trailing: Trailing

    public init(
        title: String,
        subtitle: String? = nil,
        onBack: (() -> Void)? = nil,
        onClose: (() -> Void)? = nil,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.title = title
        self.subtitle = subtitle
        self.onBack = onBack
        self.onClose = onClose
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 10) {
            if let onBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(theme.font(size: 16, weight: .semibold))
                        .foregroundColor(theme.text)
                        .frame(width: 32, height: 32)
                        .background(theme.surface)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(theme.font(size: 17, weight: .semibold))
                    .foregroundColor(theme.text)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(theme.font(size: 11, weight: .medium))
                        .foregroundColor(theme.primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 4)
            trailing
            if let onClose {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(theme.font(size: 14, weight: .semibold))
                        .foregroundColor(theme.text)
                        .frame(width: 32, height: 32)
                        .background(theme.surface)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(theme.background)
        .overlay(
            Rectangle()
                .fill(theme.border.opacity(0.5))
                .frame(height: 0.5),
            alignment: .bottom
        )
    }
}

/// Round 32x32 icon button used in the navbar.
public struct PCIconButton: View {
    @Environment(\.privacyCenterTheme) private var theme
    let systemName: String
    let action: () -> Void

    public init(systemName: String, action: @escaping () -> Void) {
        self.systemName = systemName
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(theme.font(size: 14, weight: .semibold))
                .foregroundColor(theme.text)
                .frame(width: 34, height: 34)
                .background(theme.surface)
                .overlay(
                    Circle().stroke(theme.border, lineWidth: 1)
                )
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }
}

/// Compact language picker button that opens the language list under the pill.
public struct PCLanguagePickerButton: View {
    @Environment(\.privacyCenterTheme) private var theme
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selectedCode: String
    let options: [PrivacyCenterLanguage]
    let onSelect: (String) -> Void
    @State private var anchor = PCPresentationAnchor()

    public init(
        selectedCode: Binding<String>,
        options: [PrivacyCenterLanguage] = PrivacyCenterLanguages.all,
        onSelect: @escaping (String) -> Void
    ) {
        self._selectedCode = selectedCode
        self.options = options
        self.onSelect = onSelect
    }

    public var body: some View {
        Button(action: handleOpen) {
            PCLanguagePill(code: selectedCode)
        }
        .buttonStyle(.plain)
        .background(PCPresentationAnchorView(anchor: anchor))
        .accessibilityLabel(options.first { $0.code == selectedCode }?.label ?? selectedCode)
    }

    private func handleOpen() {
        let current = selectedCode
        let options = options
        let overlay = PCOverlayEnvironment(theme: theme, layoutDirection: layoutDirection, colorScheme: colorScheme)
        PCAnchoredDropdown.present(from: anchor.view, edge: .trailing, overlay: overlay) { availableHeight, close in
            PCLanguageDropdown(selectedCode: current, options: options, availableHeight: availableHeight) { code in
                close()
                if code != current {
                    selectedCode = code
                    onSelect(code)
                }
            }
        }
    }
}

/// The header's language trigger, as React's CompactLanguageMenu draws it on
/// a phone: the language code and a chevron, no globe.
struct PCLanguagePill: View {
    @Environment(\.privacyCenterTheme) private var theme
    let code: String

    var body: some View {
        HStack(spacing: 4) {
            Text(Self.shortCode(code))
                .font(theme.font(size: 12, weight: .semibold))
                .tracking(0.24)
                .foregroundColor(theme.text)
                .lineLimit(1)
            PCIcon(.chevronDown, size: 12, strokeWidth: 2)
                .foregroundColor(theme.text)
        }
        .padding(.leading, 10)
        .padding(.trailing, 8)
        .frame(height: PCTopBar.controlHeight)
        .background(theme.background)
        .overlay(Capsule().stroke(theme.border, lineWidth: 1))
        .clipShape(Capsule())
    }

    static func shortCode(_ code: String) -> String {
        String(code.split(separator: "-").first ?? Substring(code)).uppercased()
    }
}

struct PCLanguageSelectField: View {
    @Environment(\.privacyCenterTheme) private var theme
    let label: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "globe")
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(theme.textSecondary)
            Text(label)
                .font(theme.font(size: 13))
                .foregroundColor(theme.text)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            Image(systemName: "chevron.down")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(theme.textSecondary)
        }
        .padding(.horizontal, 10)
        .frame(minWidth: 120, maxWidth: 180)
        .frame(height: PCTopBar.controlHeight)
        .background(theme.background)
        .overlay(RoundedRectangle(cornerRadius: theme.controlRadius).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: theme.controlRadius))
    }
}

/// The language list Android opens under the pill: one row per language,
/// the selected one in the primary colour with a tick at the end.
struct PCLanguageDropdown: View {
    @Environment(\.privacyCenterTheme) private var theme
    let selectedCode: String
    let options: [PrivacyCenterLanguage]
    var availableHeight: CGFloat = .infinity
    let onSelect: (String) -> Void

    /// React's CompactLanguageMenu: 13 px rows, 8 by 10 px, in a 200 px card
    /// with 6 px padding, 12 px corners and a soft shadow, at most 320 tall.
    private var rowHeight: CGFloat { (13 * 1.5 + 16) * theme.textScale }
    private static let maxHeight: CGFloat = 320
    private static let padding: CGFloat = 6

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(options) { lang in
                    row(lang)
                }
            }
            .padding(Self.padding)
        }
        .frame(width: 200 * theme.textScale, height: listHeight)
        .background(theme.background)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(theme.border, lineWidth: 1))
        .shadow(color: Color(red: 15 / 255, green: 23 / 255, blue: 42 / 255).opacity(0.15), radius: 12, x: 0, y: 8)
    }

    private var listHeight: CGFloat {
        let wanted = min(CGFloat(options.count) * rowHeight + Self.padding * 2 + 2, Self.maxHeight)
        return max(rowHeight, min(wanted, availableHeight))
    }

    private func row(_ lang: PrivacyCenterLanguage) -> some View {
        let selected = lang.code == selectedCode
        return Button {
            onSelect(lang.code)
        } label: {
            HStack(spacing: 8) {
                Text(lang.label)
                    .pcText(theme, size: 13, weight: selected ? .semibold : .medium, lineHeight: 1.5)
                    .foregroundColor(selected ? theme.primary : theme.text)
                    .lineLimit(1)
                Spacer(minLength: 8)
                if selected {
                    PCIcon(.check, size: 14, strokeWidth: 2)
                        .foregroundColor(theme.primary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(selected ? theme.surface : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension View {
    /// The surface of a Material DropdownMenu: the page background, small
    /// corners and a soft shadow, with 8pt above and below the rows.
    func pcDropdownCard() -> some View {
        modifier(PCDropdownCard())
    }
}

private struct PCDropdownCard: ViewModifier {
    @Environment(\.privacyCenterTheme) private var theme

    func body(content: Content) -> some View {
        content
            .padding(.vertical, 8)
            .background(theme.background)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .shadow(color: Color.black.opacity(0.16), radius: 8, x: 0, y: 3)
    }
}
