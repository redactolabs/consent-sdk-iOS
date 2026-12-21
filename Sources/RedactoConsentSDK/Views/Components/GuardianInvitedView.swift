import SwiftUI

/// Waits for the guardian after the link went out, then shows their answer.
/// Port of React's `GuardianInvited`. The polling runs as this view's task:
/// SwiftUI cancels it when the screen goes away, and starts it again when the
/// request or the screen's state changes (the same person's refreshed token
/// takes an unavailable screen back to waiting). Each poll reads the notice's
/// current token, so a refresh needs no restart.
struct GuardianInvitedView: View {
    @ObservedObject var viewModel: ConsentNoticeViewModel
    let request: ChildConsentRequest
    let ledgerBaseUrl: String

    @Environment(\.noticeTheme) private var environmentTheme

    private var theme: NoticeTheme { environmentTheme ?? .classic }
    private var view: GuardianInviteView { viewModel.guardianInviteView }

    private struct PollKey: Equatable {
        let requestUuid: String
        let ledgerBaseUrl: String
        let view: GuardianInviteView
    }

    var body: some View {
        VStack(spacing: 0) {
            topSection

            FittedScrollView {
                middleSection
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            bottomSection
        }
        .task(id: PollKey(requestUuid: request.requestUuid, ledgerBaseUrl: ledgerBaseUrl, view: view)) {
            await viewModel.pollGuardianRequest(
                requestUuid: request.requestUuid,
                ledgerBaseUrl: ledgerBaseUrl
            )
        }
        .onChange(of: view) { next in
            // React's region is `role="status"`: the new state is read out.
            UIAccessibility.post(
                notification: .announcement,
                argument: "\(ChildConsentCopy.Invited.title(next)). \(ChildConsentCopy.Invited.description(next))"
            )
        }
    }

    // MARK: - Top Section

    private var topSection: some View {
        HStack(spacing: 10) {
            if let logoUrl = viewModel.logoUrl {
                RemoteLogoView(
                    url: logoUrl,
                    size: theme.appearance.logoHeight(isPhone: theme.isPhone),
                    maxWidth: theme.appearance.logoMaxWidth(isPhone: theme.isPhone)
                )
            }
            Text(ChildConsentCopy.Invited.title(view))
                .noticeFont(size: 16, weight: .semibold)
                .foregroundColor(theme.heading)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
        }
        .padding(.bottom, 15)
    }

    // MARK: - Middle Section

    private var middleSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(ChildConsentCopy.Invited.description(view))
                .noticeFont(size: 13)
                .foregroundColor(theme.text)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            if view == .waiting && !request.expiresAt.isEmpty {
                Text("\(ChildConsentCopy.Invited.expires): \(ChildConsent.formatExpiry(request.expiresAt))")
                    .noticeFont(size: 12)
                    .foregroundColor(Color(hex: "#667085"))
                    .fixedSize(horizontal: false, vertical: true)
            }

            if view == .waiting && viewModel.guardianDevLink != nil {
                devLinkBox
            }
        }
    }

    private var devLinkBox: some View {
        let amber = Color(hex: "#92400E")
        return VStack(alignment: .leading, spacing: 4) {
            Text(ChildConsentCopy.Invited.devLinkBadge)
                .noticeFont(size: 12, weight: .bold)
                .foregroundColor(amber)
            Text(ChildConsentCopy.Invited.devLinkHint)
                .noticeFont(size: 12)
                .foregroundColor(amber)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 4)
            Button {
                viewModel.openGuardianLink()
            } label: {
                Text(ChildConsentCopy.Invited.devLink)
                    .noticeFont(size: 12)
                    .underline()
                    .foregroundColor(amber)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isLink)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: "#FFFBEB"))
        .cornerRadius(theme.buttonRadius)
        .overlay(
            RoundedRectangle(cornerRadius: theme.buttonRadius)
                .stroke(Color(hex: "#F59E0B"), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        )
    }

    // MARK: - Bottom Section

    /// Granted: Continue, and nothing else. Expired: a new link, then Close.
    /// Otherwise Close alone, painted as the primary action.
    @ViewBuilder
    private var bottomSection: some View {
        let buttons = Group {
            switch view {
            case .granted:
                NoticeActionButton(
                    title: ChildConsentCopy.Invited.continueLabel,
                    paint: theme.acceptAll,
                    theme: theme,
                    action: { viewModel.handleGuardianGrantedContinue() }
                )
            case .expired:
                NoticeActionButton(
                    title: ChildConsentCopy.Invited.resend,
                    paint: theme.acceptAll,
                    theme: theme,
                    action: viewModel.handleGuardianInviteResend
                )
                NoticeActionButton(
                    title: ChildConsentCopy.Invited.close,
                    paint: theme.decline,
                    theme: theme,
                    action: viewModel.dismissNotice
                )
            case .waiting, .unavailable:
                NoticeActionButton(
                    title: ChildConsentCopy.Invited.close,
                    paint: theme.acceptAll,
                    theme: theme,
                    action: viewModel.dismissNotice
                )
            }
        }
        Group {
            if theme.isPhone {
                VStack(spacing: 12) { buttons }
            } else {
                HStack(spacing: 16) { buttons }
            }
        }
        .padding(.top, 12)
    }
}
