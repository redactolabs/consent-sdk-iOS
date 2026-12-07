import SwiftUI

/// A case's page (React PrivacyCenterCaseDetailsPage).
public struct CaseDetailsScreen: View {
    @Environment(\.privacyCenterTheme) private var theme
    @EnvironmentObject private var store: PrivacyCenterStore
    @StateObject private var vm: CaseDetailsViewModel

    public init(store: PrivacyCenterStore, caseRequest: CaseRequest) {
        _vm = StateObject(wrappedValue: CaseDetailsViewModel(store: store, caseRequest: caseRequest))
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                PCPageHeader(title: PCStrings.caseDetails, description: PCStrings.yourPrivacyCenter)
                    .padding(.bottom, 12)
                Button(action: { store.isRequestFormOpen = false; store.navigate(to: .form) }) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.left").font(theme.font(size: 14, weight: .medium))
                        Text(PCStrings.backToHome).font(theme.font(size: 13, weight: .medium))
                    }
                    .foregroundColor(theme.primary)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.bottom, 16)
                header
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            tabs
                .padding(.horizontal, 16)
            Group {
                switch vm.activeTab {
                case .requestDetails: RequestDetailsTab(vm: vm)
                case .messages: MessagesTab(vm: vm)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(theme.background)
        .onReceive(NotificationCenter.default.publisher(for: .privacyCenterLanguageChanged)) { _ in
            Task { await vm.rehydrate() }
        }
    }

    private var header: some View {
        FlowLayoutCompat(spacing: 8) {
            Text(vm.caseId)
                .font(theme.font(size: 13, weight: .semibold))
                .foregroundColor(theme.text)
            separator
            Text(vm.requestType).font(theme.font(size: 13)).foregroundColor(theme.textSecondary)
            separator
            Text("\(PCStrings.submitted) \(vm.createdAt)").font(theme.font(size: 13)).foregroundColor(theme.textSecondary)
            if let due = vm.dueDate {
                separator
                Text("\(PCStrings.responseDue) \(due)")
                    .font(theme.font(size: 13))
                    .foregroundColor(vm.isDueDateOverdue ? Color(red: 220 / 255, green: 38 / 255, blue: 38 / 255) : theme.textSecondary)
            }
            separator
            PCBadge(vm.statusLabel, variant: caseStatusVariant(vm.caseRequest.rawStatus ?? ""))
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .bottom)
    }

    private var separator: some View {
        Text("\u{00B7}").font(theme.font(size: 13)).foregroundColor(theme.textSecondary)
    }

    private var tabs: some View {
        HStack(spacing: 0) {
            tabButton(.requestDetails, label: PCStrings.requestDetails)
            tabButton(.messages, label: PCStrings.messages)
            Spacer(minLength: 0)
        }
        .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .bottom)
    }

    private func tabButton(_ tab: CaseDetailsViewModel.Tab, label: String) -> some View {
        let isActive = vm.activeTab == tab
        return Button(action: { vm.activeTab = tab }) {
            Text(label)
                .font(theme.font(size: 13, weight: isActive ? .semibold : .medium))
                .foregroundColor(isActive ? theme.primary : theme.textSecondary)
                .lineLimit(1)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
                .overlay(Rectangle().fill(isActive ? theme.primary : Color.clear).frame(height: 2), alignment: .bottom)
        }
        .buttonStyle(.plain)
    }
}
