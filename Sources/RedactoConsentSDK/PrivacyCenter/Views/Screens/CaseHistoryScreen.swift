import SwiftUI

/// Badge colour for a case status (React `getCaseStatusVariant`).
func caseStatusVariant(_ status: String) -> PCBadgeVariant {
    let normalized = status.lowercased().replacingOccurrences(of: "_", with: "")
    switch normalized {
    case "completed": return .success
    case "rejected", "declined": return .error
    case "processing", "inprogress", "expired": return .warning
    case "initiated": return .info
    default: return .secondary
    }
}

/// The requests list (React CaseHistory on a phone): the page heading, a
/// full-width New Request, search, the status bar and the type filter over
/// the requests table.
public struct CaseHistoryScreen: View {
    @Environment(\.privacyCenterTheme) private var theme
    @EnvironmentObject private var store: PrivacyCenterStore
    @ObservedObject private var vm: CaseHistoryViewModel
    let onNewRequest: () -> Void

    public init(store: PrivacyCenterStore, vm: CaseHistoryViewModel, onNewRequest: @escaping () -> Void) {
        self.vm = vm
        self.onNewRequest = onNewRequest
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PCPageHeader(title: PCStrings.grievanceRequests, description: PCStrings.grievanceSubtitle)
                PCButton(PCStrings.newRequest, size: .compact, fullWidth: true) { onNewRequest() }
                    .leadingIcon(PCIconSpec(.ioAdd, size: 15))
                    .padding(.top, 8)
                PCInput(text: $vm.searchText, placeholder: PCStrings.searchCasesByID, leadingIcon: "magnifyingglass")
                    .leadingIcon(PCIconSpec(.fiSearch, size: 20, strokeWidth: 1.2))
                VStack(alignment: .leading, spacing: 8) {
                    statusTabs
                    typeFilter
                }
                content
                if !vm.isLoading && vm.errorMessage == nil && !vm.pagedCases.isEmpty {
                    PCPaginationBar(
                        currentPage: vm.pageIndex + 1,
                        totalPages: vm.totalPages,
                        pageSize: vm.pageSize,
                        pageSizeOptions: CaseHistoryViewModel.pageSizeOptions,
                        spreadsPageInfo: true,
                        onPage: { vm.goToPage($0 - 1) },
                        onPageSize: { vm.pageSize = $0 }
                    )
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 24)
            .pcPageFooter()
        }
        .background(theme.background)
        .refreshable { await vm.refresh() }
        .task { await vm.loadInitial() }
        .onReceive(NotificationCenter.default.publisher(for: .privacyCenterLanguageChanged)) { _ in
            Task { await vm.refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .privacyCenterCasesChanged)) { _ in
            Task { await vm.refresh() }
        }
    }

    /// React's `.pc-segmented`: every status in one grey bar, the current one
    /// filled with the primary colour.
    private var statusTabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(CaseRequestStatusFilter.allCases, id: \.self) { filter in
                    let isActive = filter == vm.statusFilter
                    Button(action: { vm.setStatusFilter(filter) }) {
                        Text(label(filter))
                            .pcText(theme, size: 12, weight: .semibold, lineHeight: 1.5)
                            .foregroundColor(isActive ? .white : theme.textSecondary)
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(isActive ? theme.primary : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isActive ? [.isButton, .isSelected] : .isButton)
                }
            }
            // React's `.pc-segmented`: 6 px inside a 1 px border.
            .padding(6)
            .background(theme.surface)
            .padding(1)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private var typeFilter: some View {
        Menu {
            Section(PCStrings.filterByType) {
                ForEach(RequestType.allCases, id: \.self) { type in
                    Button {
                        vm.toggleRequestType(type)
                    } label: {
                        if vm.selectedRequestTypes.contains(type) {
                            Label(type.label, systemImage: "checkmark")
                        } else {
                            Text(type.label)
                        }
                    }
                }
            }
        } label: {
            // React's outline PCButton: 15 px medium text, 7 by 14 px inside a 1 px border.
            HStack(spacing: 8) {
                Text(PCStrings.filter)
                    .pcText(theme, size: 15, weight: .medium, lineHeight: 1.5)
                PCIcon(.fiFilter, size: 16)
            }
            .foregroundColor(theme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(theme.background)
            .padding(1)
            .overlay(RoundedRectangle(cornerRadius: theme.buttonRadius).strokeBorder(theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: theme.buttonRadius))
            .contentShape(Rectangle())
        }
    }

    private var columns: [PCDataTableColumn] {
        [
            PCDataTableColumn(id: "case_id", title: PCStrings.caseID),
            PCDataTableColumn(id: "request_type", title: PCStrings.requestType),
            PCDataTableColumn(id: "status", title: PCStrings.status),
            PCDataTableColumn(id: "created_at", title: PCStrings.submittedOn),
            PCDataTableColumn(id: "action", title: PCStrings.action, alignment: .trailing),
        ]
    }

    @ViewBuilder
    private var content: some View {
        if vm.isLoading {
            PCLoader().frame(minHeight: 240)
        } else if let error = vm.errorMessage {
            VStack(spacing: 8) {
                Text(error).font(theme.font(size: 15)).foregroundColor(theme.error)
                Text(PCStrings.unknownError).font(theme.font(size: 13)).foregroundColor(theme.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 240)
        } else {
            PCDataTable(columns: columns, rows: vm.pagedCases, onRowTap: { store.openCase($0) }) { caseRequest, column in
                caseCell(caseRequest, column)
            }
        }
    }

    @ViewBuilder
    private func caseCell(_ caseRequest: CaseRequest, _ column: PCDataTableColumn) -> some View {
        switch column.id {
        case "case_id":
            VStack(alignment: .leading, spacing: 4) {
                Text(caseRequest.caseId)
                    .font(theme.font(size: 13, weight: .medium))
                    .foregroundColor(theme.text)
                    .lineLimit(1)
                Text(PrivacyCenterDateFormatters.formatDateShort(caseRequest.createdAt))
                    .font(theme.font(size: 12))
                    .foregroundColor(theme.textSecondary)
            }
        case "request_type":
            Text(caseRequest.displayRequestType)
                .font(theme.font(size: 13))
                .foregroundColor(theme.text)
        case "status":
            PCBadge(caseRequest.displayStatus, variant: caseStatusVariant(caseRequest.rawStatus ?? ""))
        case "created_at":
            Text(PrivacyCenterDateFormatters.formatDateShort(caseRequest.createdAt))
                .font(theme.font(size: 14))
                .foregroundColor(theme.textSecondary)
        default:
            disabledDownload
        }
    }

    /// React's action column: a download control that is always disabled,
    /// as no response can be downloaded from the list yet. Like a disabled
    /// button on the web, a tap on it does nothing instead of opening the case;
    /// the rest of the row opens it.
    private var disabledDownload: some View {
        Button(action: {}) {
            Image(systemName: "arrow.down.to.line")
                .font(.system(size: 14))
                .foregroundColor(theme.textSecondary)
                .frame(width: 30, height: 30)
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.border, lineWidth: 1))
                .opacity(0.5)
        }
        .buttonStyle(.plain)
        .disabled(true)
        .accessibilityLabel(PCStrings.downloadResponse)
        .contentShape(Rectangle())
        .onTapGesture {}
    }

    private func label(_ filter: CaseRequestStatusFilter) -> String {
        switch filter {
        case .all: return PCStrings.allRequests
        case .processing: return PCStrings.processing
        case .completed: return PCStrings.completed
        case .rejected: return PCStrings.rejected
        }
    }
}
