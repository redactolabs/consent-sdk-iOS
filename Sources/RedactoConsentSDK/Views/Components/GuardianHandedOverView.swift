import SwiftUI

/// The guardian confirmed their code on the child's device. DigiLocker and
/// the grant run on the hosted guardian page, which opens in the browser while
/// this screen waits for the grant. A ledger too old to name that page leaves
/// a link, where one can be sent, or waiting for the attempt to run out.
/// Port of React's `GuardianHandedOver`. The polling runs as this view's task,
/// as on `GuardianInvitedView`; coming back to the app checks once at once.
struct GuardianHandedOverView: View {
    @ObservedObject var viewModel: ConsentNoticeViewModel
    let request: ChildConsentRequest
    let ledgerBaseUrl: String

    @Environment(\.noticeTheme) private var environmentTheme

    private var theme: NoticeTheme { environmentTheme ?? .classic }
    private var view: GuardianInviteView { viewModel.guardianInviteView }
    private var hasPage: Bool { viewModel.guardianHandover?.guardianUrl != nil }

    private struct PollKey: Equatable {
        let requestUuid: String
        let ledgerBaseUrl: String
        let view: GuardianInviteView
    }

    private var title: String {
        view == .waiting && !hasPage ? ChildConsentCopy.HandedOver.noPageTitle : ChildConsentCopy.HandedOver.title(view)
    }

    private var description: String {
        guard view == .waiting && !hasPage else {
            return ChildConsentCopy.HandedOver.description(view)
        }
        if viewModel.canSendGuardianLinkInstead {
            return ChildConsentCopy.HandedOver.noPageLink
        }
        let expiresAt = viewModel.childRequestLatest?.expiresAt ?? request.expiresAt
        return ChildConsentCopy.Templates.noPageRetry(ChildConsent.formatExpiry(expiresAt))
    }

    var body: some View {
        let sending = viewModel.isSubmittingChild
        ChildFlowScreen(viewModel: viewModel, title: title) {
            ChildFlowStyle.paragraph(description, theme: theme)

            if viewModel.canSendGuardianLinkInstead {
                VStack(alignment: .leading, spacing: 4) {
                    ChildFlowStyle.textButton(
                        sending ? ChildConsentCopy.HandedOver.sendingLink : ChildConsentCopy.HandedOver.sendLink,
                        theme: theme,
                        disabled: sending
                    ) {
                        viewModel.sendGuardianLinkInstead()
                    }
                    ChildFlowStyle.hint(ChildConsentCopy.HandedOver.sendLinkHint)
                }
            }

            if let error = viewModel.childFlowError {
                ChildFlowStyle.errorBox(error)
            }
        } actions: {
            actions(sending: sending)
        }
        .task(id: PollKey(requestUuid: request.requestUuid, ledgerBaseUrl: ledgerBaseUrl, view: view)) {
            await viewModel.pollGuardianRequest(
                requestUuid: request.requestUuid,
                ledgerBaseUrl: ledgerBaseUrl,
                notFoundView: .expired
            )
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            Task {
                await viewModel.checkGuardianRequestNow(
                    requestUuid: request.requestUuid,
                    ledgerBaseUrl: ledgerBaseUrl,
                    notFoundView: .expired
                )
            }
        }
        .onChange(of: view) { next in
            UIAccessibility.post(notification: .announcement, argument: "\(title). \(ChildConsentCopy.HandedOver.description(next))")
        }
    }

    /// Granted: Continue alone. Expired: Start again, then Close. Otherwise
    /// the guardian page when there is one, then Close.
    @ViewBuilder
    private func actions(sending: Bool) -> some View {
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
                title: ChildConsentCopy.HandedOver.restart,
                paint: theme.acceptAll,
                theme: theme,
                action: viewModel.restartChildFlow
            )
            NoticeActionButton(
                title: ChildConsentCopy.Invited.close,
                paint: theme.decline,
                theme: theme,
                action: viewModel.dismissNotice
            )
        case .waiting, .unavailable:
            if view == .waiting && viewModel.guardianPageURL != nil {
                NoticeActionButton(
                    title: ChildConsentCopy.HandedOver.open,
                    paint: theme.acceptAll,
                    theme: theme,
                    disabled: sending,
                    action: viewModel.openGuardianPage
                )
            }
            NoticeActionButton(
                title: ChildConsentCopy.Invited.close,
                paint: view == .waiting && viewModel.guardianPageURL != nil ? theme.decline : theme.acceptAll,
                theme: theme,
                disabled: sending,
                action: viewModel.dismissNotice
            )
        }
    }
}
