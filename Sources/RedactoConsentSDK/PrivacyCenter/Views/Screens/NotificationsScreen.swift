import SwiftUI

/// The notification hub page (React NotificationsPage.tsx).
struct NotificationsScreen: View {
    @Environment(\.privacyCenterTheme) private var theme
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var store: PrivacyCenterStore
    @ObservedObject var vm: NotificationsViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PCPageHeader(title: PCStrings.notificationHub, description: PCStrings.notificationHubSubtitle)
                backToConsentManager
                HStack(alignment: .top, spacing: 8) {
                    stat(vm.summary.total, PCStrings.total)
                    stat(vm.summary.unread, PCStrings.unread)
                    stat(vm.summary.actionNeeded, PCStrings.actionNeeded)
                    stat(vm.summary.acknowledged, PCStrings.acknowledged)
                }

                panel
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .pcPageFooter()
        }
        .background(theme.background)
        .refreshable { await vm.refreshPage() }
        .task {
            await vm.load(includeSummary: true)
            vm.startPagePolling()
        }
        .onDisappear {
            vm.stopPolling()
            vm.startBellPolling()
        }
        .onReceive(NotificationCenter.default.publisher(for: .privacyCenterLanguageChanged)) { _ in
            Task { await vm.load(includeSummary: true) }
        }
    }

    /// React's `.pc-notification-back-btn`: chevron and text in the primary colour, 13 px medium.
    private var backToConsentManager: some View {
        Button(action: { store.navigate(to: .consentManager) }) {
            HStack(spacing: 4) {
                Image(systemName: "chevron.left").font(theme.font(size: 12, weight: .medium))
                Text(PCStrings.backToManageConsent).font(theme.font(size: 13, weight: .medium))
            }
            .foregroundColor(theme.primary)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 6) {
            Text("\(value)")
                .font(theme.font(size: 28, weight: .bold))
                .foregroundColor(theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(theme.font(size: 13, weight: .medium))
                .foregroundColor(theme.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, minHeight: 88)
        .padding(.horizontal, 4)
        .padding(.vertical, 12)
        .background(theme.background)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("\(PCStrings.notifications) (\(vm.totalCount))")
                    .font(theme.font(size: 15, weight: .semibold))
                    .foregroundColor(theme.text)
                Spacer()
                NotificationRefreshButton(isRefreshing: vm.isRefreshing) { Task { await vm.refreshPage() } }
                Button(PCStrings.markAllAsRead) { Task { await vm.markAllRead() } }
                    .font(theme.font(size: 12, weight: .semibold))
                    .foregroundColor(theme.primary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            NotificationTabRow(selection: vm.activeTab, onSelect: { vm.setTab($0) })
            Group {
                if vm.isLoading && !vm.isRefreshing {
                    Text(PCStrings.loadingNotifications)
                        .font(theme.font(size: 13))
                        .foregroundColor(theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                } else if vm.notifications.isEmpty {
                    PCEmpty(title: PCStrings.noNotificationsInCategory, subtitle: PCStrings.noNotificationsHint, icon: "bell")
                } else {
                    notificationList
                }
            }
            .padding(.horizontal, 14)
            if vm.totalCount > NotificationsViewModel.pageSize {
                pagination
            }
        }
        .background(theme.panelFill)
        .overlay(RoundedRectangle(cornerRadius: theme.panelRadius).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: theme.panelRadius))
    }

    private var notificationList: some View {
        VStack(spacing: 0) {
            ForEach(vm.notifications) { notification in
                NotificationRowView(notification: notification, large: true, onTap: {
                    Task { await vm.open(notification, fromPage: true) }
                }, onCTA: { cta in
                    Task { await runCTA(cta, notification) }
                })
                Divider()
            }
        }
    }

    private var pagination: some View {
        HStack {
            PCButton(PCStrings.previous, variant: .outline, size: .compact, isDisabled: vm.skip == 0) {
                vm.setSkip(vm.skip - NotificationsViewModel.pageSize)
            }
            Spacer()
            Text(PCStrings.paginationRange(vm.skip + 1, end: min(vm.skip + NotificationsViewModel.pageSize, vm.totalCount), total: vm.totalCount))
                .font(theme.font(size: 12))
                .foregroundColor(theme.textSecondary)
            Spacer()
            PCButton(PCStrings.next, variant: .outline, size: .compact, isDisabled: !vm.hasMore) {
                vm.setSkip(vm.skip + NotificationsViewModel.pageSize)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private func runCTA(_ cta: PrivacyNotificationCTA, _ notification: PrivacyNotification) async {
        let result = await vm.performCTA(cta, on: notification, fromPage: true)
        if case .opened(let url) = result { openURL(url) }
    }
}

/// The category tabs, underlined like Android's Material tab row.
private struct NotificationTabRow: View {
    @Environment(\.privacyCenterTheme) private var theme
    let selection: NotificationsViewModel.FilterTab
    let onSelect: (NotificationsViewModel.FilterTab) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(NotificationsViewModel.FilterTab.allCases, id: \.self) { tab in
                    let isActive = tab == selection
                    Button(action: { onSelect(tab) }) {
                        Text(tab.label)
                            .font(theme.font(size: 14, weight: isActive ? .semibold : .medium))
                            .foregroundColor(isActive ? theme.primary : theme.textSecondary)
                            .lineLimit(1)
                            .padding(.horizontal, 16)
                            .frame(minWidth: 90, minHeight: 48)
                            .overlay(alignment: .bottom) {
                                if isActive {
                                    Rectangle().fill(theme.primary).frame(height: 3)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isActive ? .isSelected : [])
                }
            }
        }
        .background(alignment: .bottom) {
            Rectangle().fill(theme.border).frame(height: 1)
        }
    }
}

/// The bell's recent notifications (React NotificationDropdown), in the
/// dropdown the top bar opens under the bell.
struct NotificationDropdown: View {
    @Environment(\.privacyCenterTheme) private var theme
    @Environment(\.openURL) private var openURL
    @ObservedObject var vm: NotificationsViewModel
    let onViewAll: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(PCStrings.notifications)
                    .font(theme.font(size: 16, weight: .semibold))
                    .foregroundColor(theme.text)
                Spacer()
                NotificationRefreshButton(isRefreshing: vm.isRefreshing) { Task { await vm.refreshRecent() } }
                Button(PCStrings.markAllAsRead) { Task { await vm.markAllRead() } }
                    .font(theme.font(size: 12, weight: .semibold))
                    .foregroundColor(theme.primary)
            }
            .padding(16)
            Divider()
            ViewThatFits(in: .vertical) {
                recentList
                ScrollView { recentList }
            }
            Divider()
            Button(action: onViewAll) {
                Text("\(PCStrings.viewAllNotifications) →")
                    .font(theme.font(size: 13, weight: .semibold))
                    .foregroundColor(theme.primary)
                    .frame(maxWidth: .infinity)
                    .padding(14)
            }
            .buttonStyle(.plain)
        }
        .background(theme.background)
    }

    private var recentList: some View {
        VStack(spacing: 0) {
            if vm.recent.isEmpty {
                Text(PCStrings.noNotificationsYet)
                    .font(theme.font(size: 13))
                    .foregroundColor(theme.textSecondary)
                    .padding(.vertical, 32)
            } else {
                ForEach(vm.recent) { notification in
                    NotificationRowView(notification: notification, large: false, onTap: {
                        Task { await vm.open(notification, fromPage: false) }
                    }, onCTA: { cta in
                        Task {
                            let result = await vm.performCTA(cta, on: notification, fromPage: false)
                            switch result {
                            case .opened(let url): openURL(url)
                            case .navigated: onClose()
                            default: break
                            }
                        }
                    })
                    Divider()
                }
            }
        }
    }
}

struct NotificationRefreshButton: View {
    @Environment(\.privacyCenterTheme) private var theme
    let isRefreshing: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.clockwise")
                .font(theme.font(size: 14, weight: .semibold))
                .foregroundColor(theme.textSecondary)
                .rotationEffect(.degrees(isRefreshing ? 180 : 0))
                .animation(isRefreshing ? .linear(duration: 0.6).repeatForever(autoreverses: false) : .default, value: isRefreshing)
        }
        .buttonStyle(.plain)
        .disabled(isRefreshing)
        .accessibilityLabel(PCStrings.refreshNotifications)
    }
}

struct NotificationRowView: View {
    @Environment(\.privacyCenterTheme) private var theme
    let notification: PrivacyNotification
    let large: Bool
    let onTap: () -> Void
    let onCTA: (PrivacyNotificationCTA) -> Void

    var body: some View {
        let category = PrivacyNotificationIconCategory(notificationType: notification.notificationType)
        let color = Color(hex: category.hex)
        Button(action: onTap) {
            HStack(alignment: .top, spacing: large ? 16 : 12) {
                Circle()
                    .fill(color.opacity(0.08))
                    .frame(width: large ? 40 : 34, height: large ? 40 : 34)
                    .overlay(Image(systemName: category.systemImage).font(.system(size: large ? 16 : 14)).foregroundColor(color))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(notification.title)
                            .font(theme.font(size: 14, weight: notification.isRead ? .regular : .semibold))
                            .foregroundColor(theme.text)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if !notification.isRead {
                            Circle()
                                .fill(theme.primary)
                                .frame(width: large ? 6 : 8, height: large ? 6 : 8)
                                .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1 }
                        }
                    }
                    if let status = notification.displayStatusLabel {
                        Text(status)
                            .font(theme.font(size: 11, weight: .medium))
                            .foregroundColor(Color(hex: "#2563eb"))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color(hex: "#eff6ff"))
                            .clipShape(Capsule())
                    }
                    if !notification.description.isEmpty {
                        Text(notification.description)
                            .font(theme.font(size: 13))
                            .foregroundColor(theme.textSecondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !large {
                        Text(PrivacyCenterDateFormatters.timeAgo(notification.createdAt))
                            .font(theme.font(size: 11))
                            .foregroundColor(theme.textTertiary)
                    }
                    let ctas = notification.ctas.filter(NotificationsViewModel.isActionable)
                    if !ctas.isEmpty {
                        HStack(spacing: 8) {
                            ForEach(ctas, id: \.self) { cta in
                                ctaButton(cta)
                            }
                        }
                        .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if large {
                    Text(PrivacyCenterDateFormatters.timeAgo(notification.createdAt))
                        .font(theme.font(size: 12))
                        .foregroundColor(theme.textTertiary)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.top, 2)
                }
            }
            .padding(.horizontal, large ? 0 : 16)
            .padding(.vertical, large ? 16 : 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(notification.isRead ? Color.clear : theme.primary.opacity(0.03))
        }
        .buttonStyle(.plain)
    }

    private func ctaButton(_ cta: PrivacyNotificationCTA) -> some View {
        let fill: Color
        let border: Color
        let text: Color
        switch cta.style {
        case .primary:
            fill = theme.primary; border = theme.primary; text = theme.primaryText
        case .danger:
            fill = Color(hex: "#dc2626"); border = Color(hex: "#dc2626"); text = .white
        default:
            fill = .clear; border = theme.border; text = theme.textSecondary
        }
        return Button(action: { onCTA(cta) }) {
            Text(cta.label)
                .font(theme.font(size: 12, weight: .medium))
                .foregroundColor(text)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(fill)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(border, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
    }
}
