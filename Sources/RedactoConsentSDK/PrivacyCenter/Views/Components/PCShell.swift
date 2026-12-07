import SwiftUI

/// Page title and description under the top bar (React AppShell/PageHeader),
/// with an optional status chip beside the title.
struct PCPageHeader: View {
    @Environment(\.privacyCenterTheme) private var theme
    let title: String
    let description: String?
    var status: (label: String, isSuccess: Bool)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Text(title)
                    .font(theme.font(size: 18, weight: .bold))
                    .foregroundColor(theme.text)
                    .lineLimit(1)
                if let status {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(status.isSuccess ? theme.success : theme.warning)
                            .frame(width: 7, height: 7)
                        Text(status.label)
                            .font(theme.font(size: 11, weight: .semibold))
                    }
                    .foregroundColor(status.isSuccess ? theme.success : theme.badgeWarningText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background((status.isSuccess ? theme.success : theme.warning).opacity(0.12))
                    .overlay(Capsule().stroke((status.isSuccess ? theme.success : theme.warning).opacity(0.35), lineWidth: 1))
                    .clipShape(Capsule())
                }
            }
            if let description, !description.isEmpty {
                Text(description)
                    .font(theme.font(size: 13))
                    .foregroundColor(theme.textSecondary)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 14)
        .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .bottom)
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
    var spreadsPageInfo = false
    let onPage: (Int) -> Void
    let onPageSize: (Int) -> Void

    var body: some View {
        VStack(spacing: 8) {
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
                        Text("\(pageSize)")
                            .font(theme.font(size: 13, weight: .medium))
                            .lineLimit(1)
                            .frame(minWidth: Self.pageSizeTextMinWidth, alignment: .leading)
                        Image(systemName: "chevron.down").font(theme.font(size: 10, weight: .semibold))
                    }
                    .foregroundColor(theme.text)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 32)
                    .fixedSize()
                    .overlay(RoundedRectangle(cornerRadius: theme.controlRadius).stroke(theme.border, lineWidth: 1))
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 12) {
                Text(PCStrings.pageOf(currentPage, total: max(totalPages, 1)))
                    .font(theme.font(size: 13))
                    .foregroundColor(theme.textSecondary)
                if spreadsPageInfo {
                    Spacer(minLength: 0)
                }
                HStack(spacing: 4) {
                    pageButton("chevron.left.2", PCStrings.goToFirstPage, enabled: currentPage > 1) { onPage(1) }
                    pageButton("chevron.left", PCStrings.goToPreviousPage, enabled: currentPage > 1) { onPage(currentPage - 1) }
                    pageButton("chevron.right", PCStrings.goToNextPage, enabled: currentPage < totalPages) { onPage(currentPage + 1) }
                    pageButton("chevron.right.2", PCStrings.goToLastPage, enabled: currentPage < totalPages) { onPage(totalPages) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6)
    }

    /// React AdvancedTablePagination's sizes: a 56 px page-size box, 22 px page buttons.
    private static let pageSizeTextMinWidth: CGFloat = 26
    private static let pageButtonSize: CGFloat = 22

    private func pageButton(_ icon: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(theme.font(size: 10, weight: .semibold))
                .foregroundColor(theme.text)
                .frame(minWidth: Self.pageButtonSize, minHeight: Self.pageButtonSize)
                .background(theme.surfaceElevated)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(PCButtonUndimmedStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.5)
        .accessibilityLabel(label)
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
                    .font(.system(size: cornerRadius == nil ? size * 0.36 : 11, weight: .bold))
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

struct PCLogoAvatar: View {
    @Environment(\.privacyCenterTheme) private var theme
    let url: URL
    let name: String
    var size: CGFloat = 32

    var body: some View {
        PCRemoteImage(url: url) { image in
            ZStack {
                Circle().fill(theme.background)
                Circle().stroke(theme.border, lineWidth: 1)
                image
                    .resizable()
                    .scaledToFit()
                    .frame(width: Self.imageSide(for: size), height: Self.imageSide(for: size))
            }
            .frame(width: size, height: size)
        } placeholder: {
            PCInitialsAvatar(text: PCInitialsAvatar.initials(name), seed: name, size: size)
        }
        .frame(width: size, height: size)
    }

    static func imageSide(for size: CGFloat) -> CGFloat {
        max(0, size / CGFloat(2).squareRoot() - 2)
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
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundColor(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .background(color.opacity(0.12))
        .clipShape(Capsule())
        .fixedSize()
    }
}
