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
                PCPageHeader(title: PCStrings.caseDetails, description: PCStrings.yourPrivacyCenter, stackSpacing: 0)
                // React's small text button: 10 px + its border in, the 16 px arrow, 8 + 8 px, then the label.
                Button(action: { store.isRequestFormOpen = false; store.navigate(to: .form) }) {
                    HStack(spacing: 16) {
                        PCIcon(.ioArrowBack, size: 16)
                        Text(PCStrings.backToHome).pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
                    }
                    .foregroundColor(theme.primary)
                    .padding(.leading, 11)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.bottom, 16)
                header
            }
            .padding(.horizontal, 12)
            tabs
                .padding(.horizontal, 12)
            Group {
                switch vm.activeTab {
                case .requestDetails: RequestDetailsTab(vm: vm)
                case .messages: MessagesTab(vm: vm)
                }
            }
            // The tab's content starts under the tabs, as React's page flows.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .background(theme.background)
        .onReceive(NotificationCenter.default.publisher(for: .privacyCenterLanguageChanged)) { _ in
            Task { await vm.rehydrate() }
        }
    }

    private var header: some View {
        FlowLayout(spacing: 8, centersInRow: true) {
            Text(vm.caseId)
                .pcText(theme, size: 13, weight: .semibold, lineHeight: 1.5)
                .foregroundColor(theme.text)
            separator
            Text(vm.requestType).pcText(theme, size: 13, lineHeight: 1.5).foregroundColor(theme.textSecondary)
            separator
            Text("\(PCStrings.submitted) \(vm.createdAt)").pcText(theme, size: 13, lineHeight: 1.5).foregroundColor(theme.textSecondary)
            if let due = vm.dueDate {
                separator
                Text("\(PCStrings.responseDue) \(due)")
                    .pcText(theme, size: 13, lineHeight: 1.5)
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
                .pcText(theme, size: 13, weight: isActive ? .semibold : .medium, lineHeight: 1.5)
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
