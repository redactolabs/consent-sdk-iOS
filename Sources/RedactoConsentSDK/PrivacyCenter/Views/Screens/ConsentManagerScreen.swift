import SwiftUI

/// Consent Manager as React draws it on a phone (ConsentManager.tsx with
/// ConsentManagerProductCards / ConsentManagerPurposeCards).
public struct ConsentManagerScreen: View {
    @Environment(\.privacyCenterTheme) private var theme
    @EnvironmentObject private var store: PrivacyCenterStore
    @StateObject private var vm: ConsentManagerViewModel
    @State private var modifyTarget: UserConsent?
    @State private var exportPrompt: PCExportPrompt?
    @State private var exportURL: URL?

    public init(store: PrivacyCenterStore) {
        _vm = StateObject(wrappedValue: ConsentManagerViewModel(store: store))
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                PCPageHeader(title: PCStrings.manageConsent, description: PCStrings.manageConsentSubtitle, status: headerStatus)
                PCWelcomeBanner()
                tabsRow
                if vm.activeTab == .nominated, !vm.nominatorLabels.isEmpty {
                    (Text("\(PCStrings.managingConsentsFor) ") + Text(vm.nominatorLabels.joined(separator: ", ")).fontWeight(.semibold).foregroundColor(theme.text))
                        .font(theme.font(size: 13))
                        .foregroundColor(theme.textSecondary)
                }
                filters
                content
                if vm.viewMode == .product && !vm.isLoading && vm.detail != nil && (vm.totalCount > 0 || !vm.displayGroups.isEmpty) {
                    PCPaginationBar(
                        currentPage: vm.currentPage,
                        totalPages: vm.totalPages,
                        pageSize: vm.pageSize,
                        pageSizeOptions: ConsentManagerViewModel.pageSizeOptions,
                        onPage: { vm.goToPage($0) },
                        onPageSize: { vm.setPageSize($0) }
                    )
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 24)
            .pcPageFooter()
        }
        .background(theme.background)
        .refreshable { await vm.refresh() }
        .task { await vm.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .privacyCenterLanguageChanged)) { _ in
            Task { await vm.refresh() }
        }
        .pcDialog(item: $modifyTarget) { consent in
            ModifyConsentModal(
                consent: consent,
                nominatorContact: ConsentManagerViewModel.nominatorContact(for: consent.nominatorInfo),
                consentManagerVm: vm,
                onClose: { modifyTarget = nil }
            )
        }
        .pcDialog(item: $exportPrompt) { _ in
            PCModal(
                title: PCStrings.exportConsentData,
                subtitle: PCStrings.exportConsentDataSubtitle,
                onClose: { exportPrompt = nil }
            ) {
                Text(PCStrings.exportingIncludesFilters)
                    .font(theme.font(size: 13))
                    .foregroundColor(theme.textSecondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            } footer: {
                VStack(spacing: 8) {
                    PCButton(PCStrings.export, fullWidth: true) {
                        exportPrompt = nil
                        let url = vm.exportCSV()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { exportURL = url }
                    }
                    PCButton(PCStrings.cancel, paint: .secondary, fullWidth: true) { exportPrompt = nil }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .sheet(isPresented: Binding(get: { exportURL != nil }, set: { if !$0 { exportURL = nil } })) {
            if let exportURL { ShareSheet(items: [exportURL]) }
        }
    }

    /// React pushes the person's `user_status` beside the page title.
    private var headerStatus: (label: String, isSuccess: Bool)? {
        switch vm.userStatus {
        case .active: return (PCStrings.statusActive, true)
        case .transferred: return (PCStrings.statusTransferred, false)
        case nil: return nil
        }
    }

    // MARK: - Tabs

    /// The tabs over the Product / Purpose switch, which takes its own
    /// right-aligned line on a phone (React hides its label under 768px).
    private var tabsRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 0) {
                tab(.direct, PCStrings.myConsents, vm.directBadge)
                tab(.nominated, PCStrings.managing, vm.nominatedBadge)
                Spacer(minLength: 0)
            }
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                HStack(spacing: 0) {
                    viewToggle(.product, PCStrings.product)
                    viewToggle(.purpose, PCStrings.purpose)
                }
                .padding(2)
                .background(theme.surface)
                .overlay(Capsule().stroke(theme.border, lineWidth: 1))
                .clipShape(Capsule())
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 6)
        .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .bottom)
    }

    private func tab(_ tab: ConsentManagerViewModel.ConsentTab, _ label: String, _ badge: Int?) -> some View {
        let isActive = vm.activeTab == tab
        return Button(action: { vm.setActiveTab(tab) }) {
            HStack(spacing: 8) {
                Text(label).font(theme.font(size: 12, weight: .semibold))
                if let badge {
                    Text("\(badge)")
                        .font(theme.font(size: 11))
                        .foregroundColor(theme.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(theme.badgeSecondaryBg)
                        .clipShape(Capsule())
                }
            }
            .foregroundColor(isActive ? theme.primary : theme.textSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .overlay(Rectangle().fill(isActive ? theme.primary : Color.clear).frame(height: 2), alignment: .bottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private func viewToggle(_ mode: ConsentManagerViewModel.ViewMode, _ label: String) -> some View {
        let isActive = vm.viewMode == mode
        return Button(action: { vm.setViewMode(mode) }) {
            Text(label)
                .font(theme.font(size: 11, weight: .semibold))
                .foregroundColor(isActive ? theme.primaryText : theme.textSecondary)
                .padding(.horizontal, 12)
                .frame(minWidth: 84, minHeight: 28)
                .background(isActive ? theme.primary : Color.clear)
                .clipShape(Capsule())
                .shadow(color: isActive ? Color.black.opacity(0.12) : .clear, radius: 1, x: 0, y: 1)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    // MARK: - Filters

    /// React's phone toolbar: search, the two filters, the summary, then a
    /// full-width Export. Refreshing is the pull gesture.
    private var filters: some View {
        VStack(alignment: .leading, spacing: 8) {
            PCInput(
                text: Binding(get: { vm.searchText }, set: { vm.setSearch($0) }),
                placeholder: "\(PCStrings.search) \(PCStrings.consent), \(PCStrings.product), \(PCStrings.purpose)...",
                leadingIcon: "magnifyingglass",
                size: .toolbar
            )
            PCSelect(
                selection: Binding(get: { vm.statusFilter }, set: { vm.setStatusFilter($0) }),
                options: vm.statusOptions.map { PCSelectOption(value: $0, label: statusLabel($0)) },
                placeholder: PCStrings.status,
                leadingIcon: PCFilterIcon.selectIconName,
                allOptionLabel: "\(PCStrings.all) \(PCStrings.status)",
                size: .toolbar
            )
            PCSelect(
                selection: Binding(get: { vm.productFilter }, set: { vm.setProductFilter($0) }),
                options: vm.productOptions.map { PCSelectOption(value: $0.uuid, label: $0.name) },
                placeholder: PCStrings.product,
                leadingIcon: "circle",
                allOptionLabel: "\(PCStrings.all) \(PCStrings.product)",
                size: .toolbar
            )
            Text(vm.summaryText)
                .font(theme.font(size: 11))
                .foregroundColor(theme.textSecondary)
            PCButton(
                PCStrings.export,
                variant: .outline,
                size: .compact,
                fullWidth: true,
                leadingIcon: "arrow.up.to.line"
            ) {
                exportPrompt = PCExportPrompt()
            }
        }
        .padding(.top, 4)
    }

    private func statusLabel(_ status: ConsentStatus) -> String {
        switch status {
        case .active: return PCStrings.statusActive
        case .withdrawn: return PCStrings.statusWithdrawn
        case .expired: return PCStrings.statusExpired
        case .declined: return PCStrings.statusDeclined
        case .unknown: return ""
        }
    }

    // MARK: - Content

    /// React's `.pc-consent-mobile-empty`: "No Data" alone in a bordered card.
    private var emptyCard: some View {
        PCEmpty(title: PCStrings.noData, icon: nil)
            .consentMobileCard()
    }

    @ViewBuilder
    private var content: some View {
        if vm.isLoading {
            VStack(spacing: 8) {
                ForEach(0..<4, id: \.self) { _ in PCSkeletonCard() }
            }
        } else if vm.viewMode == .product {
            let groups = vm.displayGroups
            if groups.isEmpty {
                emptyCard
            } else {
                VStack(spacing: 10) {
                    ForEach(groups) { group in
                        ConsentProductCard(
                            display: group,
                            vm: vm,
                            onModify: { modifyTarget = $0 }
                        )
                    }
                }
            }
        } else {
            let rows = vm.displayRows
            if rows.isEmpty {
                emptyCard
            } else {
                VStack(spacing: 10) {
                    ForEach(rows) { row in
                        ConsentPurposeCard(consent: row, onModify: { modifyTarget = $0 })
                    }
                }
            }
        }
    }
}

struct PCExportPrompt: Identifiable {
    let id = UUID()
}
