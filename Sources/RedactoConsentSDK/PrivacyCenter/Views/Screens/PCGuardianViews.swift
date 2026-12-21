import SwiftUI

/// Shown on every Privacy Center page while a guardian acts in a child's
/// account, so it is always clear whose consents are on screen. Port of
/// React's `GuardianActingBanner`.
struct PCGuardianActingBanner: View {
    @Environment(\.privacyCenterTheme) private var theme
    @EnvironmentObject private var store: PrivacyCenterStore
    let state: PCGuardianBannerState

    private var detail: String {
        let detail = PCStrings.guardianBannerDetail(state.childLabel)
        guard let until = PCProfileGate.formatCalendarDate(state.adulthoodAt, language: store.language) else {
            return detail
        }
        return "\(detail) \(PCStrings.guardianBannerUntil(name: state.childLabel, date: until))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "checkmark.shield")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(theme.primary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(PCStrings.managingChildAsGuardian(state.childLabel))
                        .font(theme.font(size: 14, weight: .semibold))
                        .foregroundColor(theme.text)
                    Text(detail)
                        .font(theme.font(size: 12))
                        .foregroundColor(theme.textSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
            HStack(spacing: 8) {
                if state.offersSwitchProfile {
                    PCButton(PCStrings.switchProfile, variant: .outline, size: .compact, isDisabled: state.busy) {
                        store.switchProfile()
                    }
                }
                PCButton(PCStrings.switchToMyAccount, variant: .outline, size: .compact, isDisabled: state.busy) {
                    Task { await store.switchBackToSelf() }
                }
            }
            if let error = state.error {
                Text(error)
                    .font(theme.font(size: 12))
                    .foregroundColor(theme.error)
                    .onAppear { UIAccessibility.post(notification: .announcement, argument: error) }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.primary.opacity(0.08))
        .cornerRadius(8)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

/// Shown in place of the Privacy Center to a child whose consents a guardian
/// manages: under DPDP section 9 only the guardian may change them until the
/// child turns 18. The exits match the session-expired screen: the host's
/// `onBack`, else the built-in sign-in so another account can sign in. Port
/// of React's `GuardianManagedNotice`.
struct PCGuardianManagedView: View {
    @Environment(\.privacyCenterTheme) private var theme
    @EnvironmentObject private var store: PrivacyCenterStore

    private var description: String {
        guard let date = PCProfileGate.formatCalendarDate(store.guardianManagedUntil, language: store.language) else {
            return PCStrings.guardianManagedDescriptionNoDate
        }
        return PCStrings.guardianManagedDescription(date)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                Circle()
                    .fill(theme.primary.opacity(0.08))
                    .frame(width: 144, height: 144)
                    .overlay(
                        Image(systemName: "checkmark.shield")
                            .font(theme.font(size: 64, weight: .light))
                            .foregroundColor(theme.primary)
                    )
                    .accessibilityHidden(true)
                VStack(spacing: 8) {
                    Text(PCStrings.guardianManagedTitle)
                        .font(theme.font(size: 24, weight: .bold))
                        .foregroundColor(theme.text)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text(description)
                        .font(theme.font(size: 15))
                        .foregroundColor(theme.textSecondary)
                        .multilineTextAlignment(.center)
                    Text(PCStrings.guardianManagedHint)
                        .font(theme.font(size: 13))
                        .foregroundColor(theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                if let onBack = store.effectiveOnBack {
                    PCButton(
                        onBack == .back ? PCStrings.back : PCStrings.signOut,
                        fullWidth: false,
                        leadingIcon: onBack == .back ? "arrow.left" : "rectangle.portrait.and.arrow.right"
                    ) {
                        store.performExitAction()
                    }
                } else if store.canSignInAgain {
                    PCButton(PCStrings.signInWithAnotherAccount, fullWidth: false, leadingIcon: "person.crop.circle.badge.checkmark") {
                        store.restartSignIn()
                    }
                }
            }
            .frame(maxWidth: 460)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.vertical, 48)
        }
    }
}
