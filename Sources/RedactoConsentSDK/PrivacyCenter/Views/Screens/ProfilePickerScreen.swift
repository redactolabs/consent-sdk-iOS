import SwiftUI

/// "Choose your profile" picker, shown when the signed-in contact maps to more
/// than one data principal (shared contact) or is a guardian. Each of the
/// visitor's own profiles leads a group, with the children it is guardian of
/// nested under it, so a guardian with shared-contact profiles can move
/// between all of them. A profile of the visitor's own that a guardian manages
/// is shown locked. Port of React's `SelectUser`.
struct ProfilePickerScreen: View {
    @Environment(\.privacyCenterTheme) private var theme
    @ObservedObject var store: PrivacyCenterStore

    private var rows: [IdentityCandidate] { PCProfileGate.selectable(store.profileCandidates) }
    /// Tags appear only for a guardian, so the shared-contact picker reads as before.
    private var isGuardian: Bool { rows.contains { $0.relationship == .child } }

    var body: some View {
        let tree = PCProfileGate.groupProfiles(rows)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(PCStrings.chooseYourProfile)
                    .font(theme.font(size: 20, weight: .bold))
                    .foregroundColor(theme.text)
                    .accessibilityAddTraits(.isHeader)
                Text(isGuardian ? PCStrings.guardianPickerDescription : PCStrings.loginIdentifierLinkedToMultipleProfiles)
                    .font(theme.font(size: 13))
                    .foregroundColor(theme.textSecondary)
                ForEach(tree.groups, id: \.profile.uuid) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        row(
                            group.profile,
                            tag: isGuardian ? PCStrings.you : nil,
                            note: group.profile.underGuardianship ? lockedNote(group.profile) : nil,
                            nested: false,
                            locked: group.profile.underGuardianship
                        )
                        if !group.children.isEmpty {
                            children(group.children, label: PCStrings.childrenManagedBy(PCProfileGate.profileLabel(group.profile)))
                        }
                    }
                }
                if !tree.orphans.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(PCStrings.childrenYouManage)
                            .font(theme.font(size: 12, weight: .semibold))
                            .foregroundColor(theme.textSecondary)
                            .accessibilityHidden(true)
                        children(tree.orphans, label: PCStrings.childrenYouManage)
                    }
                }
                if let error = store.profileSelectError {
                    Text(error)
                        .font(theme.font(size: 12))
                        .foregroundColor(theme.error)
                        .onAppear { UIAccessibility.post(notification: .announcement, argument: error) }
                }
            }
            .padding(16)
        }
        .background(theme.background)
    }

    private func childNote(_ child: IdentityCandidate) -> String? {
        PCProfileGate.formatCalendarDate(child.adulthoodAt, language: store.language).map(PCStrings.youManageUntil)
    }

    private func lockedNote(_ profile: IdentityCandidate) -> String {
        guard let date = PCProfileGate.formatCalendarDate(profile.adulthoodAt, language: store.language) else {
            return PCStrings.managedByGuardian
        }
        return PCStrings.managedByGuardianUntil(date)
    }

    private func children(_ children: [IdentityCandidate], label: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(children) { child in
                row(child, tag: PCStrings.yourChild, note: childNote(child), nested: true, locked: false)
            }
        }
        .padding(.leading, 20)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private func row(_ candidate: IdentityCandidate, tag: String?, note: String?, nested: Bool, locked: Bool) -> some View {
        let labels = PCProfileGate.labels(for: candidate)
        let isBusy = store.profileBusyUuid == candidate.uuid
        Button(action: {
            Task { await store.selectProfile(candidate) }
        }) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(labels.primary)
                            .font(theme.font(size: 14, weight: .semibold))
                            .foregroundColor(theme.text)
                        if let tag {
                            Text(tag)
                                .font(theme.font(size: 11, weight: .medium))
                                .foregroundColor(theme.primary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(theme.primary.opacity(0.08))
                                .cornerRadius(4)
                        }
                    }
                    ForEach(labels.secondary, id: \.self) { value in
                        Text(value)
                            .font(theme.font(size: 12))
                            .foregroundColor(theme.textSecondary)
                    }
                    if let note {
                        Text(note)
                            .font(theme.font(size: 12))
                            .foregroundColor(theme.textSecondary)
                    }
                }
                Spacer(minLength: 8)
                if locked {
                    Image(systemName: "lock")
                        .foregroundColor(theme.textTertiary)
                        .accessibilityHidden(true)
                } else if isBusy {
                    Text(PCStrings.signingInEllipsis)
                        .font(theme.font(size: 12))
                        .foregroundColor(theme.textSecondary)
                } else {
                    Image(systemName: "chevron.right")
                        .foregroundColor(theme.textTertiary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.surfaceElevated)
            .cornerRadius(10)
            .opacity(locked ? 0.7 : 1)
        }
        .buttonStyle(.plain)
        .disabled(locked || store.profileBusyUuid != nil)
    }
}
