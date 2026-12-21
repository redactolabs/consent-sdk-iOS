import SwiftUI

/// The activity timeline (React ActivitiesList + ActivityTimeline).
public struct ActivityListScreen: View {
    @Environment(\.privacyCenterTheme) private var theme
    @EnvironmentObject private var store: PrivacyCenterStore
    @StateObject private var vm: ActivityListViewModel

    public init(store: PrivacyCenterStore) {
        _vm = StateObject(wrappedValue: ActivityListViewModel(store: store))
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PCPageHeader(title: PCStrings.activities, description: PCStrings.activitiesSubtitle)
                // React's Activity page starts 8 px under the header's margin.
                content.padding(.top, 8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
            .pcPageFooter()
        }
        .background(theme.background)
        .task { await vm.loadInitial() }
        .refreshable { await vm.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .privacyCenterLanguageChanged)) { _ in
            Task { await vm.refresh() }
        }
    }

    @ViewBuilder
    private var content: some View {
        if vm.isLoading {
            VStack(spacing: 8) { ForEach(0..<6, id: \.self) { _ in PCSkeletonCard(height: 56) } }
        } else if vm.activities.isEmpty {
            PCEmpty(title: PCStrings.noActivitiesYet, subtitle: PCStrings.noActivitiesDescription, icon: "clock.arrow.circlepath")
        } else {
            let groups = vm.dayGroups
            VStack(alignment: .leading, spacing: 0) {
                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(group.label)
                                .kerning(0.48 * theme.textScale)
                                .pcText(theme, size: 12, weight: .bold, lineHeight: 1.5)
                                .foregroundColor(theme.text)
                                .textCase(.uppercase)
                            Text(PrivacyCenterDateFormatters.timeAgo(group.newest))
                                .pcText(theme, size: 12, lineHeight: 1.5)
                                .foregroundColor(theme.textTertiary)
                        }
                        .padding(.leading, 2)
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(group.rows) { row in
                                TimelineRow(
                                    activity: row.activity,
                                    isLast: row.id == group.rows.last?.id
                                )
                            }
                        }
                    }
                    .padding(.top, group.id == groups.first?.id ? 0 : 20)
                }
                footer
            }
        }
    }

    @ViewBuilder
    private var footer: some View {
        if vm.hasMore {
            ZStack {
                Color.clear.frame(height: 44)
                if vm.isLoadingMore { ProgressView().tint(theme.primary) }
            }
            .onAppear { Task { await vm.loadMore() } }
        } else {
            Text(PCStrings.allCaughtUp)
                .font(theme.font(size: 12))
                .foregroundColor(theme.textTertiary)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
    }
}

/// One timeline entry: time, a category marker on the rail, then content.
private struct TimelineRow: View {
    @Environment(\.privacyCenterTheme) private var theme
    let activity: Activity
    let isLast: Bool
    @State private var isExpanded = false

    /// React `getActivityCategory`: colour by category, not by outcome.
    private var category: (variant: PCBadgeVariant, icon: String, color: Color) {
        let type = activity.activityType.lowercased()
        if type.contains("consent") || type.contains("grant") { return (.success, "checkmark.shield", theme.success) }
        if type.contains("case") { return (.info, "doc.text", theme.info) }
        if type.contains("access") || type.contains("view") { return (.info, "eye", theme.info) }
        if type.contains("grievance") || type.contains("request") { return (.warning, "exclamationmark.bubble", theme.warning) }
        return (.secondary, "waveform.path.ecg", theme.textSecondary)
    }

    var body: some View {
        let cat = category
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .trailing, spacing: 0) {
                Text(PrivacyCenterDateFormatters.formatTime(activity.timestamp))
                    .pcText(theme, size: 13, weight: .medium, lineHeight: 1.3)
                    .foregroundColor(theme.textSecondary)
                    .lineLimit(1)
                Text(PrivacyCenterDateFormatters.timeAgo(activity.timestamp))
                    .pcText(theme, size: 12, lineHeight: 1.3)
                    .foregroundColor(theme.textTertiary)
                    .lineLimit(1)
            }
            .frame(width: 64, alignment: .trailing)
            .padding(.top, 8)
            ZStack(alignment: .top) {
                if !isLast {
                    Rectangle().fill(theme.border).frame(width: 2).padding(.top, 30)
                } else {
                    // React's rail runs on past the last marker, to half a marker
                    // (15 px) above the group's end, fading out over its last 12 px.
                    VStack(spacing: 0) {
                        Rectangle().fill(theme.border)
                        LinearGradient(colors: [theme.border, theme.border.opacity(0)], startPoint: .top, endPoint: .bottom)
                            .frame(height: 12)
                    }
                    .frame(width: 2)
                    .padding(.top, 30)
                    .padding(.bottom, 15)
                }
                Circle()
                    .fill(theme.background)
                    .overlay(Circle().fill(cat.color.opacity(0.12)))
                    .frame(width: 30, height: 30)
                    .overlay(Image(systemName: cat.icon).font(theme.font(size: 13, weight: .semibold)).foregroundColor(cat.color))
                    .padding(.top, 8)
            }
            .frame(width: 34)
            // The rail fills the row but never sets its height: the marker and its 8 px do.
            .frame(minHeight: 38, idealHeight: 38, maxHeight: .infinity, alignment: .top)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(activity.displayTitle)
                        .pcText(theme, size: 13, weight: .semibold, lineHeight: 1.5)
                        .foregroundColor(theme.text)
                        .lineLimit(1)
                    typeBadge(cat)
                }
                if !activity.displayDescription.isEmpty {
                    Text(activity.displayDescription)
                        .pcText(theme, size: 13, lineHeight: 1.5)
                        .foregroundColor(theme.textSecondary)
                        .lineLimit(isExpanded ? nil : 2)
                        .onTapGesture { isExpanded.toggle() }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .padding(.bottom, 8)
        }
        // The rail fills the row, so a page that fills the screen must not stretch it.
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityHint(PrivacyCenterDateFormatters.formatDateTime(activity.timestamp))
    }

    /// React's small badge, 18 px high: 3 by 8 px around a line no taller than
    /// its 12 px text. `PCBadge` is the larger one the other screens show.
    private func typeBadge(_ cat: (variant: PCBadgeVariant, icon: String, color: Color)) -> some View {
        let plain = cat.variant == .secondary
        return Text(activity.displayType)
            .pcText(theme, size: 12, weight: .semibold, lineHeight: 1)
            .lineLimit(1)
            .fixedSize()
            .foregroundColor(plain ? theme.text : cat.color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(plain ? theme.badgeSecondaryBg : cat.color.opacity(0.1))
            .clipShape(Capsule())
    }
}
