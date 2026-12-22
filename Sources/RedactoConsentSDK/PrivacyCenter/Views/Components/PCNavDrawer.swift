import SwiftUI

/// The phone navigation React opens from the header's menu button
/// (MobileNavDrawer): a drawer from the leading edge, or a bottom sheet on
/// glass, with the logo and a close button over the enabled sections.
struct PCNavDrawer: View {
    @Environment(\.privacyCenterTheme) private var theme
    @EnvironmentObject private var store: PrivacyCenterStore
    let isOpen: Bool
    let onClose: () -> Void

    private static let drawerWidth: CGFloat = 280

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: theme.isGlass ? .bottom : .leading) {
                if isOpen {
                    Color.black.opacity(0.5)
                        .ignoresSafeArea()
                        .onTapGesture(perform: onClose)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                    panel
                        .frame(
                            width: theme.isGlass ? proxy.size.width : min(Self.drawerWidth, proxy.size.width * 0.85)
                        )
                        .frame(maxHeight: theme.isGlass ? proxy.size.height * 0.85 : .infinity, alignment: .top)
                        .transition(.move(edge: theme.isGlass ? .bottom : .leading))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: theme.isGlass ? .bottom : .leading)
        }
        .allowsHitTesting(isOpen)
        .accessibilityAction(.escape, onClose)
    }

    private var panel: some View {
        VStack(spacing: 0) {
            header
            ViewThatFits(in: .vertical) {
                navList
                ScrollView { navList }
            }
            .frame(maxHeight: theme.isGlass ? nil : .infinity, alignment: .top)
        }
        .background(panelShape.fill(theme.background).ignoresSafeArea(edges: theme.isGlass ? .bottom : .vertical))
        .overlay(alignment: .trailing) {
            if !theme.isGlass {
                Rectangle().fill(theme.border).frame(width: 1).ignoresSafeArea()
            }
        }
        // One shadow off the panel's edge, as React's sidebar; without the group every row cast its own.
        .compositingGroup()
        .shadow(color: Color(hex: "#0f172a").opacity(0.18), radius: 16, x: theme.isGlass ? 0 : 12, y: 0)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(PCStrings.openSidebarMenu)
        .accessibilityAddTraits(.isModal)
    }

    private var navList: some View {
        VStack(spacing: 4) {
            ForEach(items, id: \.page) { item in
                navItem(item)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 24)
    }

    /// Only the bottom sheet's top corners are rounded.
    private var panelShape: NoticeCardShape {
        NoticeCardShape(radius: theme.isGlass ? GlassPalette.Radius.panel : 0, docked: true)
    }

    private var header: some View {
        HStack(spacing: 12) {
            brandMark
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 18, weight: .regular))
                    .foregroundColor(theme.text)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PCStrings.closeSidebarMenu)
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .frame(height: 56)
        .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .bottom)
    }

    @ViewBuilder
    private var brandMark: some View {
        if store.isBrandMarkPending {
            // As the top bar: held empty until the branding answers, so "?" never shows first.
            Color.clear.frame(width: 36, height: 36)
        } else {
            resolvedBrandMark(name: store.displayOrgName)
        }
    }

    @ViewBuilder
    private func resolvedBrandMark(name: String) -> some View {
        switch PCBrandMark.resolve(logoUrl: store.logoUrl, iconUrl: store.iconUrl) {
        case .logo(let logo):
            PCRemoteImage(url: logo) { image in
                PCCappedWidthLayout(maxWidth: 160) {
                    image.resizable().scaledToFit().frame(height: 36)
                }
            } placeholder: {
                Color.clear.frame(width: 36, height: 36)
            }
            .accessibilityLabel(name)
        case .icon(let icon):
            PCLogoAvatar(url: icon, name: name, size: 32)
        case .initials:
            PCAvatar(initial: PCAvatar.brandInitials(name), size: 32, style: .solid)
        }
    }

    private struct Item {
        let page: PrivacyCenterStore.InternalPage
        let label: String
        let icon: PCIconName
    }

    /// The enabled sections in their published order, with React's menu icons
    /// (ShieldCheck, MessageCircleWarning, Activity, ReceiptText).
    private var items: [Item] {
        store.tabSections.compactMap { section in
            PrivacyCenterStore.InternalPage(rawValue: section.key.rawValue).map {
                Item(page: $0, label: store.sectionLabel(section.key), icon: Self.icon(for: $0))
            }
        }
    }

    private static func icon(for page: PrivacyCenterStore.InternalPage) -> PCIconName {
        switch page {
        case .consentManager: return .shieldCheck
        case .form, .caseDetails: return .messageCircleWarning
        case .activity: return .activity
        case .receipts: return .receiptText
        }
    }

    private func isActive(_ page: PrivacyCenterStore.InternalPage) -> Bool {
        guard !store.isNotificationsOpen else { return false }
        return store.visiblePage == page || (page == .form && store.visiblePage == .caseDetails)
    }

    /// React NavItem, expanded: an accent bar, the icon in its own tile, then
    /// the label; the current page in the primary colour on a tinted row.
    private func navItem(_ item: Item) -> some View {
        let active = isActive(item.page)
        return Button {
            store.navigate(to: item.page)
            onClose()
        } label: {
            HStack(spacing: 10) {
                // React's 18 px Lucide icons, stroke 1.75.
                PCIcon(item.icon, size: 18, strokeWidth: 1.75)
                    .foregroundColor(active ? theme.primary : theme.textSecondary)
                    .frame(width: 32, height: 32)
                    .background(active ? theme.badgeSecondaryBg : theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                Text(item.label)
                    .font(theme.font(size: 14, weight: active ? .semibold : .medium))
                    .foregroundColor(active ? theme.primary : theme.text)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, 14)
            .padding(.trailing, 12)
            .frame(height: 44)
            // React's current row: --pc-bg-hover, a very light grey.
            .background(active ? theme.surface : Color.clear)
            .overlay(alignment: .leading) {
                if active {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(theme.primary)
                        .frame(width: 4)
                        .padding(.vertical, 8)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? [.isSelected] : [])
        .accessibilityIdentifier("pc-nav-\(item.page.rawValue)")
    }
}
