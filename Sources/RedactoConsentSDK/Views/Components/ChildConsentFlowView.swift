import SwiftUI

/// Under 18 on a ledger notice: the child names a guardian, who either gets a
/// link or, when the workspace allows it, takes over on this device. Port of
/// React's `ChildConsentFlow`.
struct ChildConsentFlowView: View {
    @ObservedObject var viewModel: ConsentNoticeViewModel

    private var guardianName: String {
        viewModel.childFormData.guardianName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        switch viewModel.childFlowStep {
        case .details:
            ChildConsentFormView(viewModel: viewModel)
        case .method:
            GuardianMethodChoiceView(viewModel: viewModel, guardianName: guardianName)
        case .link:
            GuardianLinkFormView(viewModel: viewModel, guardianName: guardianName)
        case .handover:
            GuardianHandoverView(viewModel: viewModel, guardianName: guardianName)
        case .handedOver:
            if let request = viewModel.childRequest,
               viewModel.guardianHandover != nil,
               !viewModel.accessToken.isEmpty,
               let ledgerBaseUrl = viewModel.childConsentLedgerBaseUrl {
                GuardianHandedOverView(viewModel: viewModel, request: request, ledgerBaseUrl: ledgerBaseUrl)
            }
        case .invited:
            if let request = viewModel.childRequest,
               !viewModel.accessToken.isEmpty,
               let ledgerBaseUrl = viewModel.childConsentLedgerBaseUrl {
                GuardianInvitedView(viewModel: viewModel, request: request, ledgerBaseUrl: ledgerBaseUrl)
            }
        }
    }
}
