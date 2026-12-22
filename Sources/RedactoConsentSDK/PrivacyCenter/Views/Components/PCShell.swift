import SwiftUI

/// Page title and description under the top bar (React AppShell/PageHeader),
/// with an optional status chip beside the title.
struct PCPageHeader: View {
    /// React's margin under the header's divider.
    static let marginBottom: CGFloat = 16

    @Environment(\.privacyCenterTheme) private var theme
    let title: String
    let description: String?
    var status: (label: String, isSuccess: Bool)? = nil
    /// The spacing the screen's stack already puts after the header; the header adds the rest of React's margin.
    var stackSpacing: CGFloat = PCPageHeader.marginBottom

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Text(title)
                    .pcText(theme, size: 18, weight: .bold, lineHeight: 1.25)
                    .foregroundColor(theme.text)
                    .lineLimit(1)
                if let status {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(status.isSuccess ? theme.success : theme.warning)
                            .frame(width: 7, height: 7)
                        Text(status.label)
                            .pcText(theme, size: 11, weight: .semibold, lineHeight: 1.2)
                    }
                    .foregroundColor(status.isSuccess ? theme.success : theme.badgeWarningText)
                    // React's 4px by 10px padding inside a 1px border.
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background((status.isSuccess ? theme.success : theme.warning).opacity(0.12))
                    .overlay(Capsule().stroke((status.isSuccess ? theme.success : theme.warning).opacity(0.35), lineWidth: 1))
                    .clipShape(Capsule())
                }
            }
            if let description, !description.isEmpty {
                // One line with an ellipsis, as React's nowrap description.
                Text(description)
                    .pcText(theme, size: 13, lineHeight: 1.4)
                    .foregroundColor(theme.textSecondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .bottom)
        .padding(.bottom, max(0, Self.marginBottom - stackSpacing))
    }
}

/// "Rows per page" and "Page X of Y" with first/previous/next/last (React
/// AdvancedTablePagination, mobile layout).
struct PCPaginationBar: View {
    @Environment(\.privacyCenterTheme) private var theme
    let currentPage: Int
    let totalPages: Int
    let pageSize: Int
    var pageSizeOptions: [Int] = [5, 10, 15, 20, 25]
    /// The Privacy Requests pager: the size row at the start, as QA's React and Kotlin show it,
    /// then "Page X of Y" at the start and the buttons at the end.
    var spreadsPageInfo = false
    let onPage: (Int) -> Void
    let onPageSize: (Int) -> Void

    var body: some View {
        // React sets its two rows one right under the other on a phone.
        VStack(spacing: spreadsPageInfo ? 8 : 0) {
            HStack(spacing: 8) {
                Text(PCStrings.rowsPerPage)
                    .font(theme.font(size: 13))
                    .foregroundColor(theme.textSecondary)
                Menu {
                    ForEach(pageSizeOptions, id: \.self) { size in
                        Button {
                            onPageSize(size)
                        } label: {
                            if size == pageSize { Label("\(size)", systemImage: "checkmark") } else { Text("\(size)") }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("\(pageSize)").font(theme.font(size: 13, weight: .medium))
                            .lineLimit(1)
                            .fixedSize()
                        Spacer(minLength: 0)
                        PCIcon(.chevronDown, size: 12, strokeWidth: 2)
                    }
                    .foregroundColor(theme.text)
                    .padding(.horizontal, 8)
                    // The box grows with the text, so a large size never cuts "10" to "...".
                    .frame(minWidth: (spreadsPageInfo ? 60 : Self.pageSizeBoxWidth) * theme.textScale, minHeight: 32 * theme.textScale)
                    .overlay(RoundedRectangle(cornerRadius: theme.controlRadius).stroke(theme.border, lineWidth: 1))
                    .fixedSize()
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // At the largest text sizes the label moves above the buttons rather than truncating.
            ViewThatFits(in: .horizontal) {
                if spreadsPageInfo {
                    HStack(spacing: 8) {
                        pageLabel
                        Spacer(minLength: 0)
                        pageButtons
                    }
                } else {
                    // React centres "Page X of Y" and its four buttons on a line of their own.
                    HStack(spacing: 12) {
                        pageLabel
                        pageButtons
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }
                VStack(spacing: 8) {
                    pageLabel
                    pageButtons
                }
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, spreadsPageInfo ? 14 : 6)
        .padding(.bottom, spreadsPageInfo ? 14 : 2)
    }

    private var pageLabel: some View {
        Text(PCStrings.pageOf(currentPage, total: max(totalPages, 1)))
            .font(theme.font(size: 13))
            .foregroundColor(theme.textSecondary)
            .lineLimit(1)
            .fixedSize()
    }

    private var pageButtons: some View {
        HStack(spacing: 4) {
            pageButton(.piCaretDoubleLeftBold, legacyID: "chevron.left.2", PCStrings.goToFirstPage, enabled: currentPage > 1) { onPage(1) }
            pageButton(.piCaretLeftBold, legacyID: "chevron.left", PCStrings.goToPreviousPage, enabled: currentPage > 1) { onPage(currentPage - 1) }
            pageButton(.piCaretRightBold, legacyID: "chevron.right", PCStrings.goToNextPage, enabled: currentPage < totalPages) { onPage(currentPage + 1) }
            pageButton(.piCaretDoubleRightBold, legacyID: "chevron.right.2", PCStrings.goToLastPage, enabled: currentPage < totalPages) { onPage(totalPages) }
        }
    }

    /// React AdvancedTablePagination's sizes: a 56 px page-size box, 22 px page buttons.
    private static let pageSizeBoxWidth: CGFloat = 56
    private static let pageButtonSize: CGFloat = 22

    /// React's PCActionIcon, small and outlined: 22 px, 6 px corners, a 16 px Phosphor caret.
    private func pageButton(_ icon: PCIconName, legacyID: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PCIcon(icon, size: 16)
                .foregroundColor(theme.text)
                .frame(width: Self.pageButtonSize * theme.textScale, height: Self.pageButtonSize * theme.textScale)
                .background(theme.surfaceElevated)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(theme.border, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(PCButtonUndimmedStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.5)
        .accessibilityLabel(label)
        // The id 2.6.0's symbol gave the button.
        .accessibilityIdentifier(legacyID)
    }
}

/// The toast React raises: a solid colour block with white text, no icon.
struct PCToastView: View {
    /// React's toast container sits this far from the top and the right.
    static let margin: CGFloat = 20

    @Environment(\.privacyCenterTheme) private var theme
    let toast: PCToastMessage

    var body: some View {
        Text(toast.text)
            .font(theme.font(size: 14, weight: .medium))
            .foregroundColor(.white)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minWidth: 200)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .shadow(color: Color.black.opacity(0.1), radius: 15, x: 0, y: 10)
            .padding(.horizontal, Self.margin)
            .accessibilityElement(children: .combine)
    }

    private var background: Color {
        switch toast.kind {
        case .success: return Color(red: 16 / 255, green: 185 / 255, blue: 129 / 255)
        case .error: return Color(red: 239 / 255, green: 68 / 255, blue: 68 / 255)
        case .info: return Color(red: 59 / 255, green: 130 / 255, blue: 246 / 255)
        }
    }
}

extension View {
    /// Shows `toast` where React does: top right, over the header, sliding in from the right.
    func pcToast(_ toast: PCToastMessage?, onTap: @escaping () -> Void) -> some View {
        overlay(alignment: .topTrailing) {
            ZStack {
                if let toast = toast {
                    PCToastView(toast: toast)
                        .padding(.top, PCToastView.margin)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                        .onTapGesture(perform: onTap)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: toast)
        }
    }
}

/// Segmented pill tabs (case list statuses, notification categories).
struct PCSegmentedTabs<Value: Hashable>: View {
    @Environment(\.privacyCenterTheme) private var theme
    let options: [(value: Value, label: String)]
    let selection: Value
    let onSelect: (Value) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                    let isActive = option.value == selection
                    Button(action: { onSelect(option.value) }) {
                        Text(option.label)
                            .font(theme.font(size: 12, weight: .semibold))
                            .foregroundColor(isActive ? theme.primaryText : theme.textSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(isActive ? theme.primary : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: theme.isGlass ? 999 : 6))
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(6)
            .background(theme.surface)
            .overlay(RoundedRectangle(cornerRadius: theme.isGlass ? 999 : 8).stroke(theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: theme.isGlass ? 999 : 8))
        }
    }
}

/// A circle with initials, tinted by a hash of the seed (React product avatar).
/// With a `cornerRadius` it is React's phone product tile, a rounded square.
struct PCInitialsAvatar: View {
    @Environment(\.privacyCenterTheme) private var theme
    let text: String
    let seed: String
    var size: CGFloat = 36
    var cornerRadius: CGFloat? = nil

    private static let palette = ["#4f46e5", "#0ea5e9", "#10b981", "#f59e0b", "#ec4899", "#6b7280"]

    static func initials(_ name: String) -> String {
        let words = name.split(whereSeparator: { $0.isWhitespace })
        if words.count >= 2, let a = words[0].first, let b = words[1].first {
            return "\(a)\(b)".uppercased()
        }
        return String(name.prefix(2)).uppercased()
    }

    var body: some View {
        var hash: Int32 = 0
        for scalar in seed.unicodeScalars {
            hash = (hash &<< 5) &- hash &+ Int32(truncatingIfNeeded: scalar.value)
        }
        let color = Self.palette[Int(abs(Int(hash)) % Self.palette.count)]
        return RoundedRectangle(cornerRadius: cornerRadius ?? size / 2)
            .fill(Color(hex: color))
            .frame(width: size, height: size)
            .overlay(
                Text(text)
                    // The tile keeps its size at every text size, so its initials do too.
                    .font(theme.fixedFont(size: cornerRadius == nil ? size * 0.36 : 11, weight: .bold))
                    .foregroundColor(.white)
            )
    }
}

enum PCBrandMark: Equatable {
    case logo(URL)
    case icon(URL)
    case initials

    static func resolve(logoUrl: String?, iconUrl: String?) -> PCBrandMark {
        if let logo = logoUrl.flatMap(URL.init(string:)) { return .logo(logo) }
        if let icon = iconUrl.flatMap(URL.init(string:)) { return .icon(icon) }
        return .initials
    }
}

/// React's image `PCAvatar`: the picture fitted 3px inside a ringed disc and
/// cut to the circle, so a square logo reads as round (as on Android). While
/// it loads only the empty ring shows, never initials: those come in only if
/// the image fails, as React's `onError` does.
struct PCLogoAvatar: View {
    @Environment(\.privacyCenterTheme) private var theme
    let url: URL
    let name: String
    var size: CGFloat = 32

    var body: some View {
        PCRemoteImage(url: url) { image in
            image
                .resizable()
                .scaledToFit()
                .frame(width: Self.imageSide(for: size), height: Self.imageSide(for: size))
                .frame(width: size, height: size)
                .background(Circle().fill(theme.background))
                .clipShape(Circle())
                .overlay(Circle().stroke(theme.border, lineWidth: 1))
        } placeholder: {
            PCAvatarRing(size: size)
        } failure: {
            AnyView(PCInitialsAvatar(text: PCInitialsAvatar.initials(name), seed: name, size: size))
        }
        .frame(width: size, height: size)
    }

    /// React's `avatarImage` padding: 3px on each side.
    static func imageSide(for size: CGFloat) -> CGFloat {
        max(0, size - 6)
    }
}

/// The empty ringed disc an avatar sits in, held while its picture or the
/// workspace branding is on the way.
struct PCAvatarRing: View {
    @Environment(\.privacyCenterTheme) private var theme
    var size: CGFloat = 32

    var body: some View {
        Circle()
            .fill(theme.background)
            .overlay(Circle().stroke(theme.border, lineWidth: 1))
            .frame(width: size, height: size)
    }
}

/// React's circular status pill with a leading dot (ConsentManagerCells).
struct PCConsentStatusPill: View {
    @Environment(\.privacyCenterTheme) private var theme
    let consent: UserConsent

    var body: some View {
        let color: Color = {
            switch consent.status {
            case .active: return theme.success
            case .withdrawn: return theme.error
            case .expired, .declined: return theme.warning
            case .unknown: return theme.textSecondary
            }
        }()
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(ConsentManagerViewModel.statusLabel(consent))
                .pcText(theme, size: 11, weight: .semibold, lineHeight: 1.5)
                .lineLimit(1)
        }
        .foregroundColor(color)
        // React's phone override of .pc-status-badge: 0.2rem by 0.4rem.
        .padding(.horizontal, 6.4)
        .padding(.vertical, 3.2)
        .background(color.opacity(0.12))
        .clipShape(Capsule())
        .fixedSize()
    }
}
