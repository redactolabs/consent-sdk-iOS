import SwiftUI

/// The top bar, laid out as React's phone header (TopAppBar under 640px): the
/// menu button and the workspace logo, then the language code, the
/// notification bell and the account avatar, each of the last three opening
/// a dropdown under its control. Leaving the Privacy Center sits in the
/// account menu, so there is no close control.
struct PCTopBar: View {
    @Environment(\.privacyCenterTheme) private var theme
    @EnvironmentObject private var store: PrivacyCenterStore
    let showsNotifications: Bool
    @ObservedObject var notifications: NotificationsViewModel
    /// Opens the navigation drawer; nil hides the menu button, as React does
    /// until the person is known to have data.
    var onOpenMenu: (() -> Void)? = nil
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.colorScheme) private var colorScheme
    @State private var languageAnchor = PCPresentationAnchor()
    @State private var bellAnchor = PCPresentationAnchor()
    @State private var accountAnchor = PCPresentationAnchor()

    /// React's `min(380px, 100vw - 16px)`: the panel spans the phone's width.
    private static let bellPreviewWidth: CGFloat = 380
    private static let bellPreviewMaxHeight: CGFloat = 480

    var body: some View {
        bar
            .padding(.horizontal, 8)
            .frame(height: 56)
            .background(theme.isGlass ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(theme.background))
            .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .bottom)
            .task(id: showsNotifications) {
                if showsNotifications { notifications.startBellPolling() }
            }
    }

    /// Lays the logo out where the published `logo_align` puts it, as React's
    /// TopAppBar does: leading by default, centred over the bar, or at the far
    /// edge with the actions ahead of it. The menu button always leads.
    @ViewBuilder
    private var bar: some View {
        switch store.settings.branding.logoAlign {
        case .center:
            PCCenteredLogoLayout(spacing: 8) {
                menuButton
                brandButton
                HStack(spacing: 4) {
                    actions
                }
            }
        case .right:
            HStack(spacing: 8) {
                menuButton
                pinnedActions
                Spacer(minLength: 4)
                brandButton
            }
        case .auto, .left:
            HStack(spacing: 8) {
                menuButton
                brandButton
                Spacer(minLength: 4)
                pinnedActions
            }
        }
    }

    @ViewBuilder
    private var menuButton: some View {
        if let onOpenMenu {
            Button(action: onOpenMenu) {
                PCIcon(.menu, size: 20)
                    .foregroundColor(theme.text)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PCStrings.openSidebarMenu)
            .accessibilityIdentifier("pc-open-menu")
        }
    }

    /// Held at full size so a wide logo shrinks instead of squeezing the controls.
    private var pinnedActions: some View {
        HStack(spacing: 4) {
            actions
        }
        .fixedSize()
    }

    private var brandButton: some View {
        Button(action: { store.navigate(to: store.homePage) }) {
            brandMark
                .padding(4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(store.displayOrgName)
    }

    @ViewBuilder
    private var actions: some View {
        if store.showsLanguageSwitcher {
            languageButton
        }
        if showsNotifications {
            bell
        }
        userMenu
    }

    /// The dropdowns open from the control's far edge, which sits inside the
    /// bar; with the controls on the leading side they open from the near edge.
    private var dropdownEdge: PCAnchoredDropdownEdge {
        store.settings.branding.logoAlign == .right ? .leading : .trailing
    }

    private var overlayEnvironment: PCOverlayEnvironment {
        PCOverlayEnvironment(theme: theme, layoutDirection: layoutDirection, colorScheme: colorScheme)
    }

    private var languageButton: some View {
        Button(action: handleOpenLanguage) {
            if onOpenMenu == nil {
                PCLanguageSelectField(label: store.languageOptions.first { $0.code == store.language }?.label ?? store.language)
            } else {
                PCLanguagePill(code: store.language)
            }
        }
        .buttonStyle(.plain)
        .background(PCPresentationAnchorView(anchor: languageAnchor))
        .accessibilityLabel(PCLanguagePill.shortCode(store.language))
        .accessibilityValue(store.languageOptions.first { $0.code == store.language }?.label ?? store.language)
    }

    private func handleOpenLanguage() {
        let store = store
        let current = store.language
        let options = store.languageOptions
        PCAnchoredDropdown.present(from: languageAnchor.view, edge: dropdownEdge, overlay: overlayEnvironment, gap: PCAnchoredDropdown.topBarGap) { availableHeight, close in
            PCLanguageDropdown(selectedCode: current, options: options, availableHeight: availableHeight) { code in
                close()
                if code != current { store.chooseLanguage(code) }
            }
        }
    }

    private func handleOpenBell() {
        let store = store
        let notifications = notifications
        Task { await notifications.loadRecent() }
        PCAnchoredDropdown.present(from: bellAnchor.view, edge: dropdownEdge, overlay: overlayEnvironment, gap: PCAnchoredDropdown.topBarGap) { availableHeight, close in
            NotificationDropdown(
                vm: notifications,
                onViewAll: { close { store.openNotifications() } },
                onClose: { close() }
            )
            .frame(idealWidth: Self.bellPreviewWidth, maxWidth: Self.bellPreviewWidth)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .shadow(color: Color.black.opacity(0.16), radius: 8, x: 0, y: 3)
            .frame(maxHeight: min(availableHeight, Self.bellPreviewMaxHeight), alignment: .top)
            .environmentObject(store)
        }
    }

    private func handleOpenAccount() {
        let store = store
        let contact = userContact
        let initials = accountInitials
        PCAnchoredDropdown.present(from: accountAnchor.view, edge: dropdownEdge, overlay: overlayEnvironment, gap: PCAnchoredDropdown.topBarGap) { _, close in
            PCAccountMenuCard(contact: contact, initials: initials, onClose: close)
                .environmentObject(store)
        }
    }

    /// The published logo height, capped at what the 56pt bar can hold.
    private var logoHeight: CGFloat {
        store.settings.branding.logoHeight.map { CGFloat(min($0, 40)) } ?? 32
    }

    @ViewBuilder
    private var brandMark: some View {
        let name = store.displayOrgName
        if store.isBrandMarkPending {
            // Held empty until the branding answers, so "?" never shows first.
            Color.clear.frame(width: logoHeight, height: logoHeight)
        } else {
            resolvedBrandMark(name: name)
        }
    }

    @ViewBuilder
    private func resolvedBrandMark(name: String) -> some View {
        switch PCBrandMark.resolve(logoUrl: store.logoUrl, iconUrl: store.iconUrl) {
        case .logo(let logo):
            PCRemoteImage(url: logo) { image in
                PCCappedWidthLayout(maxWidth: 200) {
                    image.resizable().scaledToFit().frame(height: logoHeight)
                }
            } placeholder: {
                Color.clear.frame(width: logoHeight, height: logoHeight)
            }
        case .icon(let icon):
            PCLogoAvatar(url: icon, name: name, size: 32)
        case .initials:
            PCAvatar(initial: PCAvatar.brandInitials(name), size: 32, style: .solid)
        }
    }

    private var bell: some View {
        Button(action: handleOpenBell) {
            PCIcon(.ioNotificationsOutline, size: 18)
                .foregroundColor(theme.text)
                .frame(width: Self.controlHeight, height: Self.controlHeight)
                .background(theme.background)
                .overlay(Circle().stroke(theme.border, lineWidth: 1))
                .clipShape(Circle())
                .overlay(alignment: .topTrailing) {
                    if notifications.unreadCount > 0 {
                        Text(notifications.unreadCount > 9 ? "9+" : "\(notifications.unreadCount)")
                            // React's 0.625rem badge keeps its size; scaled with Dynamic
                            // Type it grew past the bell and into the avatar.
                            .font(theme.fixedFont(size: 10, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 5)
                            .frame(minWidth: 17, minHeight: 17)
                            .background(theme.error)
                            .clipShape(Capsule())
                            .offset(x: 5, y: -5)
                    }
                }
        }
        .buttonStyle(.plain)
        .background(PCPresentationAnchorView(anchor: bellAnchor))
        .accessibilityLabel(PCStrings.notifications)
        // The id 2.6.0's "bell" symbol gave it, which UI tests tap.
        .accessibilityIdentifier("bell")
    }

    /// React's 2rem phone controls: the language pill, the bell and the avatar.
    static let controlHeight: CGFloat = 32

    /// The signed-in contact, as React's menu shows it in bold.
    private var userContact: String? {
        PCAvatar.menuContact(store.contact)
    }

    private var accountInitials: String {
        PCAvatar.accountInitial(
            contact: store.contact,
            orgUserId: store.currentOrgUserId,
            brand: store.displayOrgName
        )
    }

    /// A plain round avatar, as React's `.pc-navbar-avatar-btn`: the brand
    /// icon when the workspace has one, else the person's letter.
    private var userMenu: some View {
        Button(action: handleOpenAccount) {
            Group {
                if store.isBrandMarkPending {
                    // The workspace icon may be what goes here: an empty ring
                    // until the branding answers, not the person's initial.
                    PCAvatarRing(size: Self.controlHeight)
                } else if let icon = store.iconUrl.flatMap(URL.init(string:)) {
                    PCLogoAvatar(url: icon, name: accountInitials, size: Self.controlHeight)
                } else {
                    PCAvatar(initial: accountInitials, size: Self.controlHeight, style: .solid)
                }
            }
            .frame(width: Self.controlHeight, height: Self.controlHeight)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .background(PCPresentationAnchorView(anchor: accountAnchor))
        .accessibilityLabel(PCStrings.accountMenu)
    }
}

/// React's UserMenu card: a "Privacy Center" header over the brand name, the
/// signed-in user's row (contact in bold, User ID in monospace), then the
/// actions.
struct PCAccountMenuCard: View {
    @Environment(\.privacyCenterTheme) private var theme
    @EnvironmentObject private var store: PrivacyCenterStore
    let contact: String?
    let initials: String
    let onClose: PCDropdownDismiss

    /// React's UserMenu: 280 to 320 px; a signed-in email fills it.
    private static let width: CGFloat = 320

    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Rectangle().fill(theme.border).frame(height: 1)
            if contact != nil || store.currentOrgUserId != nil {
                identityRow
                if store.canSwitchProfile || store.exitAction != nil {
                    Rectangle().fill(theme.border).frame(height: 1)
                }
            }
            if store.canSwitchProfile {
                actionRow(PCStrings.switchProfile, icon: "person.2") {
                    store.switchProfile()
                }
            }
            if let exit = store.exitAction {
                let signsOut = exit == .signout
                actionRow(
                    signsOut ? PCStrings.signOut : PCStrings.back,
                    icon: signsOut ? "rectangle.portrait.and.arrow.right" : "arrow.left"
                ) {
                    store.performExitAction()
                }
            }
        }
    }

    /// At its natural height when it fits in the room the dropdown layer
    /// offers under the pill, else scrolling within that room.
    var body: some View {
        ViewThatFits(in: .vertical) {
            rows
            ScrollView { rows }
        }
        .frame(width: Self.width)
        .pcDropdownCard()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(PCStrings.privacyCenter.uppercased())
                .font(theme.font(size: 10, weight: .semibold))
                .tracking(1)
                .foregroundColor(theme.textSecondary)
                .opacity(0.85)
            Text(store.displayOrgName.isEmpty ? "-" : store.displayOrgName)
                .font(theme.font(size: 16, weight: .semibold))
                .tracking(-0.16)
                .foregroundColor(theme.text)
                .lineLimit(3)
                .truncationMode(.tail)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [theme.primary.opacity(0.06), theme.primary.opacity(0)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .background(theme.background)
        )
    }

    private var identityRow: some View {
        HStack(spacing: 10) {
            PCAvatar(initial: initials, size: 24, style: .solid)
            VStack(alignment: .leading, spacing: 2) {
                if let contact {
                    Text(contact)
                        .font(theme.font(size: 13, weight: .semibold))
                        .foregroundColor(theme.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                if let id = store.currentOrgUserId {
                    Text(PCStrings.userIdLabel(id))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private func actionRow(_ label: String, icon: String, action: @escaping () -> Void) -> some View {
        Button {
            onClose(then: action)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(theme.text)
                    .frame(width: 16, height: 16)
                Text(label)
                    .font(theme.font(size: 14, weight: .medium))
                    .foregroundColor(theme.text)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }
}

/// Offers its child at most `maxWidth` and takes the child's own size, so a
/// wide logo is capped without the slot growing to the cap (a `maxWidth`
/// frame fills it, which pushed the brand name toward the middle).
struct PCCappedWidthLayout: Layout {
    var maxWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let width = min(proposal.width ?? maxWidth, maxWidth)
        return child.sizeThatFits(ProposedViewSize(width: width, height: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: ProposedViewSize(bounds.size))
    }
}

struct PCTopBarLogoSlot: Equatable {
    let x: CGFloat
    let width: CGFloat
    let centered: Bool

    /// `leadingWidth` is the menu button ahead of the logo, which React keeps
    /// out of the centring: the logo sits on the middle of the whole bar.
    static func resolve(barWidth: CGFloat, actionsWidth: CGFloat, logoWidth: CGFloat, spacing: CGFloat, leadingWidth: CGFloat = 0) -> PCTopBarLogoSlot {
        let room = barWidth - 2 * (max(actionsWidth, leadingWidth) + spacing)
        if logoWidth <= room {
            return PCTopBarLogoSlot(x: (barWidth - logoWidth) / 2, width: logoWidth, centered: true)
        }
        let x = leadingWidth > 0 ? leadingWidth + spacing : 0
        let leadingRoom = max(0, barWidth - x - actionsWidth - spacing)
        return PCTopBarLogoSlot(x: x, width: min(logoWidth, leadingRoom), centered: false)
    }
}

struct PCCenteredLogoLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let width = proposal.width ?? sizes.map(\.width).reduce(spacing, +)
        let height = proposal.height ?? (sizes.map(\.height).max() ?? 0)
        return CGSize(width: width, height: height)
    }

    /// The subviews are the logo and the actions, after the menu button when
    /// there is one.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 || subviews.count == 3 else { return }
        let leading = subviews.count == 3 ? subviews[0] : nil
        let logo = subviews[subviews.count - 2]
        let actions = subviews[subviews.count - 1]
        let actionsSize = actions.sizeThatFits(.unspecified)
        let leadingSize = leading?.sizeThatFits(.unspecified) ?? .zero
        let slot = PCTopBarLogoSlot.resolve(
            barWidth: bounds.width,
            actionsWidth: actionsSize.width,
            logoWidth: logo.sizeThatFits(.unspecified).width,
            spacing: spacing,
            leadingWidth: leadingSize.width
        )
        leading?.place(
            at: CGPoint(x: bounds.minX, y: bounds.midY),
            anchor: .leading,
            proposal: ProposedViewSize(leadingSize)
        )
        actions.place(
            at: CGPoint(x: bounds.maxX, y: bounds.midY),
            anchor: .trailing,
            proposal: ProposedViewSize(actionsSize)
        )
        logo.place(
            at: CGPoint(x: bounds.minX + slot.x, y: bounds.midY),
            anchor: .leading,
            proposal: ProposedViewSize(width: slot.width, height: bounds.height)
        )
    }
}
