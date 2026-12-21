import SwiftUI

public struct ReceiptListScreen: View {
    @Environment(\.privacyCenterTheme) private var theme
    @EnvironmentObject private var store: PrivacyCenterStore
    @StateObject private var vm: ReceiptListViewModel

    @State private var shareURL: URL?
    @State private var showShareSheet = false

    private static let emptyTableMinHeight: CGFloat = 320
    /// React's gap between the header, the filter card and the table.
    private static let sectionSpacing: CGFloat = 14

    public init(store: PrivacyCenterStore) {
        _vm = StateObject(wrappedValue: ReceiptListViewModel(store: store))
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Self.sectionSpacing) {
                header
                // React's My Receipt page starts 4 px under the header's margin.
                filterBar.padding(.top, 4)
                content
            }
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
        .sheet(isPresented: $showShareSheet) {
            if let shareURL {
                ShareSheet(items: [shareURL])
            }
        }
    }

    // MARK: - Header
    @ViewBuilder
    private var header: some View {
        PCPageHeader(title: PCStrings.myReceipt, description: PCStrings.myReceiptSubtitle, stackSpacing: Self.sectionSpacing)
    }

    // MARK: - Filter bar
    private var eventOptions: [PCSelectOption<ReceiptEventFilter>] {
        [
            PCSelectOption(value: .granted, label: PCStrings.consentGranted),
            PCSelectOption(value: .withdrawn, label: PCStrings.consentRevoked),
            PCSelectOption(value: .declined, label: PCStrings.consentDeclined),
            PCSelectOption(value: .expired, label: PCStrings.consentExpired),
        ]
    }

    private var dateOptions: [PCSelectOption<ReceiptDateFilter>] {
        [
            PCSelectOption(value: .today, label: PCStrings.today),
            PCSelectOption(value: .last7Days, label: PCStrings.last7Days),
            PCSelectOption(value: .last30Days, label: PCStrings.last30Days),
            PCSelectOption(value: .last3Months, label: PCStrings.last3Months),
            PCSelectOption(value: .custom, label: PCStrings.customRange),
        ]
    }

    /// React's `.pc-receipts-filters-card` on a phone: the funnel heading and
    /// its hint, Clear filters under them, the two filters, then the total and
    /// the applied chips over a divider.
    @ViewBuilder
    private var filterBar: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                // The hint's own 3 px margin, under a heading whose inline box
                // leaves 3 px more below it.
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        PCIcon(.filter, size: 13, strokeWidth: 1.9)
                        Text(PCStrings.filterReceipts)
                            .pcText(theme, size: 13, weight: .semibold, lineHeight: 1.5)
                    }
                    .foregroundColor(theme.text)
                    Text(PCStrings.receiptFiltersHint)
                        .pcText(theme, size: 12, lineHeight: 1.5)
                        .foregroundColor(theme.textSecondary)
                }
                Button(action: { vm.clearFilters() }) {
                    Text(PCStrings.clearFilters)
                        .font(theme.font(size: 13, weight: .medium))
                        .foregroundColor(theme.primary)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PCButtonUndimmedStyle())
                .disabled(!vm.hasActiveFilters)
                .opacity(vm.hasActiveFilters ? 1 : 0.5)
            }

            PCSelect(
                selection: $vm.eventType,
                options: eventOptions,
                placeholder: PCStrings.all,
                label: PCStrings.event,
                allOptionLabel: PCStrings.all,
                clearable: true,
                size: .small
            )
            PCSelect(
                selection: $vm.datePreset,
                options: dateOptions,
                placeholder: PCStrings.allTime,
                label: PCStrings.dateRange,
                leadingIcon: "calendar",
                allOptionLabel: PCStrings.allTime,
                clearable: true,
                size: .small
            )
            .leadingIcon(PCIconSpec(.calendarDays, size: 12, strokeWidth: 1.8))

            if vm.datePreset == .custom {
                customRange
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(PCStrings.totalRecords(vm.pagination.totalCount))
                    .pcText(theme, size: 12, lineHeight: 1.5)
                    .foregroundColor(theme.textSecondary)
                let chips = vm.activeFilterLabels
                if !chips.isEmpty {
                    FlowLayoutCompat(spacing: 6) {
                        ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                            (Text("\(chip.label): ").font(theme.font(size: 11, weight: .semibold)) + Text(chip.value))
                                .font(theme.font(size: 11))
                                .foregroundColor(theme.text)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(theme.background)
                                .overlay(Capsule().stroke(theme.border, lineWidth: 1))
                                .clipShape(Capsule())
                        }
                    }
                    .accessibilityLabel(PCStrings.filtersApplied)
                }
            }
            // React's 10 px under the 1 px divider.
            .padding(.top, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .top)
        }
        // React's 12 px inside the 1 px border.
        .padding(13)
        .background(theme.background)
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private var customRange: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(PCStrings.from)
                        .font(theme.font(size: 12, weight: .medium))
                        .foregroundColor(theme.textSecondary)
                    DatePicker(
                        "",
                        selection: Binding(
                            get: { vm.customFrom ?? Date() },
                            set: { vm.customFrom = $0; Task { await vm.applyCustomRange() } }
                        ),
                        displayedComponents: [.date]
                    )
                    .labelsHidden()
                    .datePickerStyle(.compact)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(PCStrings.to)
                        .font(theme.font(size: 12, weight: .medium))
                        .foregroundColor(theme.textSecondary)
                    DatePicker(
                        "",
                        selection: Binding(
                            get: { vm.customTo ?? Date() },
                            set: { vm.customTo = $0; Task { await vm.applyCustomRange() } }
                        ),
                        displayedComponents: [.date]
                    )
                    .labelsHidden()
                    .datePickerStyle(.compact)
                }
                Spacer()
            }
            if vm.isCustomRangeInvalid {
                Text(PCStrings.receiptDateRangeInvalid)
                    .font(theme.font(size: 11))
                    .foregroundColor(theme.error)
            }
        }
    }

    // MARK: - Content
    @ViewBuilder
    private var content: some View {
        if vm.isLoading {
            VStack(spacing: 8) { ForEach(0..<5, id: \.self) { _ in PCSkeletonCard(height: 56) } }
        } else if let errorMessage = vm.errorMessage {
            PCEmpty(title: errorMessage, icon: "exclamationmark.triangle")
        } else {
            // React's 14 px gap and the pager's own 4 px margin.
            VStack(spacing: 18) {
                PCDataTable(columns: columns, rows: vm.receipts, emptyMinHeight: Self.emptyTableMinHeight, advanced: true) { receipt, column in
                    receiptCell(receipt, column)
                }
                if !vm.receipts.isEmpty {
                    PCPaginationBar(
                        currentPage: vm.currentPage,
                        totalPages: vm.totalPages,
                        pageSize: vm.pageSize,
                        pageSizeOptions: ReceiptListViewModel.pageSizeOptions,
                        onPage: { vm.goToPage($0) },
                        onPageSize: { vm.setPageSize($0) }
                    )
                }
            }
        }
    }

    private func dateText(_ receipt: Receipt) -> String {
        PrivacyCenterDateFormatters.parse(receipt.createdAt) == nil ? "-" : PrivacyCenterDateFormatters.formatDate(receipt.createdAt)
    }

    private func timeText(_ receipt: Receipt) -> String {
        PrivacyCenterDateFormatters.parse(receipt.createdAt) == nil ? "-" : PrivacyCenterDateFormatters.formatTime(receipt.createdAt)
    }

    // MARK: - Table (React receiptColumns)
    private var columns: [PCDataTableColumn] {
        [
            PCDataTableColumn(id: "event", title: PCStrings.event),
            // React's auto table squeezes the product to its widest word beside the 32 px tile.
            PCDataTableColumn(id: "product", title: PCStrings.product, contentWidth: 32 + 10 + theme.widestWord(vm.receipts.map(productName), size: 13, weight: .medium)),
            PCDataTableColumn(id: "date", title: PCStrings.date, contentWidth: theme.widestWord(vm.receipts.map(dateText), size: 13, weight: .medium)),
            PCDataTableColumn(id: "time", title: PCStrings.time, contentWidth: theme.widestWord(vm.receipts.map(timeText), size: 13)),
            PCDataTableColumn(id: "download", title: PCStrings.download, alignment: .trailing),
        ]
    }

    @ViewBuilder
    private func receiptCell(_ receipt: Receipt, _ column: PCDataTableColumn) -> some View {
        switch column.id {
        case "event":
            eventPill(receipt)
        case "product":
            HStack(spacing: 10) {
                Text(Self.productInitials(productName(receipt)))
                    .font(theme.fixedFont(size: 11, weight: .semibold))
                    .foregroundColor(theme.textSecondary)
                    .frame(width: 32, height: 32)
                    .background(theme.badgeSecondaryBg)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .accessibilityHidden(true)
                Text(PCBidi.paragraph(productName(receipt)))
                    .pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
                    .foregroundColor(theme.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case "date":
            Text(PCBidi.paragraph(dateText(receipt)))
                .pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
                .foregroundColor(theme.text)
        case "time":
            Text(PCBidi.paragraph(timeText(receipt)))
                .pcText(theme, size: 13, lineHeight: 1.5)
                .foregroundColor(theme.textSecondary)
        default:
            downloadButton(receipt)
                .fixedSize()
        }
    }

    /// React's event badge: a dot in the event's colour before its label.
    private func eventPill(_ receipt: Receipt) -> some View {
        let style = eventStyle(receipt)
        return HStack(spacing: 7) {
            Circle().fill(Color(hex: style.dot)).frame(width: 7, height: 7)
            Text(eventLabel(receipt))
                .pcText(theme, size: 12, weight: .semibold, lineHeight: 1)
                .lineLimit(1)
                .fixedSize()
        }
        .foregroundColor(style.text)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(style.background)
        .clipShape(Capsule())
    }

    /// React `EVENT_BADGE_VARIANT` and the `STATUS_COLORS` dot.
    private func eventStyle(_ receipt: Receipt) -> (dot: String, text: Color, background: Color) {
        switch receipt.eventType.uppercased() {
        case "GRANTED": return ("#16a34a", theme.success, Color(red: 16 / 255, green: 185 / 255, blue: 129 / 255).opacity(0.1))
        case "WITHDRAWN", "EXPIRED": return ("#d97706", theme.warning, Color(red: 245 / 255, green: 158 / 255, blue: 11 / 255).opacity(0.1))
        case "DECLINED": return ("#dc2626", theme.error, Color(red: 239 / 255, green: 68 / 255, blue: 68 / 255).opacity(0.1))
        default: return ("#2563eb", theme.info, Color(red: 59 / 255, green: 130 / 255, blue: 246 / 255).opacity(0.1))
        }
    }

    @ViewBuilder
    private func downloadButton(_ receipt: Receipt) -> some View {
        let isDownloading = vm.downloadingUuid == receipt.uuid
        PCButton(
            PCStrings.download,
            variant: .outline,
            size: .compact,
            isLoading: isDownloading,
            isDisabled: vm.downloadingUuid != nil,
            leadingIcon: "arrow.down.to.line"
        ) {
            Task {
                if let url = await vm.downloadReceipt(receipt) {
                    shareURL = url
                    showShareSheet = true
                }
            }
        }
        .leadingIcon(PCIconSpec(.download, size: 15, strokeWidth: 1.9))
    }

    // MARK: - Helpers
    private func productName(_ receipt: Receipt) -> String {
        receipt.productNameDisplay.pcNonEmpty ?? receipt.productName.pcNonEmpty ?? "-"
    }

    /// React `getProductInitials`: the first two letters or digits.
    static func productInitials(_ name: String) -> String {
        let cleaned = name.filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        let initials = String(cleaned.prefix(2)).uppercased()
        return initials.isEmpty ? "?" : initials
    }

    /// React's receipt event label: the server's display, then our
    /// translation for the four known events, then the raw value.
    private func eventLabel(_ receipt: Receipt) -> String {
        if let display = receipt.eventTypeDisplay.pcNonEmpty { return display }
        switch receipt.eventType.uppercased() {
        case "GRANTED": return PCStrings.consentGranted
        case "WITHDRAWN": return PCStrings.consentRevoked
        case "DECLINED": return PCStrings.consentDeclined
        case "EXPIRED": return PCStrings.consentExpired
        default: return receipt.eventType.isEmpty ? "-" : receipt.eventType
        }
    }
}
