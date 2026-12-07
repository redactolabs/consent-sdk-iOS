import SwiftUI

/// The erasure question and the success card (Android ErasureRevokeDialog and
/// DsrSuccessScreen).
extension DSRFormScreen {
    // MARK: - Erasure modal

    var erasureModal: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle")
                        .font(theme.font(size: 24))
                        .foregroundColor(theme.warning)
                    Text(PCStrings.revokeConsentModalTitle)
                        .font(theme.font(size: 17, weight: .semibold))
                        .foregroundColor(theme.text)
                        .multilineTextAlignment(.center)
                    Text(PCStrings.revokeConsentModalQuestion)
                        .font(theme.font(size: 14))
                        .foregroundColor(theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 6) {
                    Text(PCStrings.revokeConsentModalPurposesLabel)
                        .font(theme.font(size: 12, weight: .semibold))
                        .foregroundColor(theme.textSecondary)
                    let names = vm.selectedErasurePurposeNames
                    if names.isEmpty {
                        Text(PCStrings.revokeConsentModalYourPurposes)
                            .font(theme.font(size: 13))
                            .foregroundColor(theme.textSecondary)
                    } else {
                        ForEach(names.prefix(DSRFormViewModel.maxErasurePurposeNames), id: \.self) { name in
                            Text(name)
                                .font(theme.font(size: 14, weight: .medium))
                                .foregroundColor(theme.text)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(theme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                        if names.count > DSRFormViewModel.maxErasurePurposeNames {
                            Text(PCStrings.revokeConsentModalAndMore(names.count - DSRFormViewModel.maxErasurePurposeNames))
                                .font(theme.font(size: 13))
                                .foregroundColor(theme.textSecondary)
                        }
                    }
                }
                (Text(PCStrings.revokeConsentModalIfYesLabel).fontWeight(.semibold) + Text(" \(PCStrings.revokeConsentModalIfYesBody)"))
                    .font(theme.font(size: 13))
                    .foregroundColor(theme.badgeWarningText)
                    .padding(12)
                    .background(theme.badgeWarningBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                HStack(spacing: 10) {
                    PCButton(PCStrings.revokeConsentNo, variant: .outline, isDisabled: vm.isSubmitting) {
                        Task { await vm.chooseErasureRevoke(false) }
                    }
                    PCButton(PCStrings.revokeConsentYes, fullWidth: true, isLoading: vm.isSubmitting) {
                        Task { await vm.chooseErasureRevoke(true) }
                    }
                }
            }
            .padding(20)
        }
        .background(theme.background)
    }

    // MARK: - Success (React RequestSubmit)

    var successView: some View {
        VStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 14) {
                    // React's 40 px box has no visible fill (its tint is invalid CSS), so only the tick shows.
                    SubmittedTick()
                        .frame(width: SubmittedTick.size, height: SubmittedTick.size)
                        .frame(width: SubmittedTick.boxSize, height: SubmittedTick.boxSize)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(PCStrings.requestSubmittedSuccessfully)
                            .font(theme.font(size: 15, weight: .semibold))
                            .foregroundColor(theme.text)
                            .padding(.bottom, 4)
                        Text("\(PCStrings.thankYouForSubmittingYourRequest).")
                            .font(theme.font(size: 13, weight: .medium))
                            .foregroundColor(theme.textSecondary)
                        if let submitted = vm.submittedCase {
                            VStack(alignment: .leading, spacing: 4) {
                                if !submitted.productName.isEmpty {
                                    Text(submitted.productName)
                                        .font(theme.font(size: 13, weight: .medium))
                                        .foregroundColor(theme.text)
                                }
                                Text("\(PCStrings.caseID): \(submitted.caseId)")
                                    .font(theme.font(size: 15, weight: .bold))
                                    .foregroundColor(theme.primary)
                                    .textSelection(.enabled)
                                Text("\(PCStrings.saveThisID).")
                                    .font(theme.font(size: 12, weight: .medium))
                                    .foregroundColor(theme.textSecondary)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(theme.surface)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.border, lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .padding(.top, 16)
                        }
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "envelope")
                                .font(theme.font(size: 14))
                                .foregroundColor(theme.textSecondary)
                                .padding(.top, 2)
                            Text("\(PCStrings.confirmationSentTo): \(vm.contact)")
                                .font(theme.font(size: 12, weight: .medium))
                                .foregroundColor(theme.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .padding(.top, 16)
                        Text("\(PCStrings.processRequest).")
                            .font(theme.font(size: 12, weight: .medium))
                            .foregroundColor(theme.textSecondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 16)
                        if vm.revokeConsentOnFulfilment {
                            Text(PCStrings.erasureConsentRevokeNotice(vm.erasurePurposeSummary))
                                .font(theme.font(size: 12, weight: .medium))
                                .foregroundColor(theme.text)
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(theme.warning.opacity(0.1))
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.warning, lineWidth: 1))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .padding(.top, 16)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                PCButton(PCStrings.backToHome, fullWidth: true) {
                    vm.reset()
                    onBack?()
                }
            }
            .padding(16)
            .background(theme.background)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            Text("\(PCStrings.yourDataIsSafeWithUs).")
                .font(theme.font(size: 12, weight: .medium))
                .foregroundColor(theme.textTertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .padding(.top, 16)
    }
}

/// React's greenTick.svg: a green disc with a thin white tick.
private struct SubmittedTick: View {
    static let size: CGFloat = 24
    static let boxSize: CGFloat = 40
    /// The svg's grid: the tick's points below are in these units.
    private static let grid: CGFloat = 28
    private static let green = Color(red: 0, green: 180 / 255, blue: 29 / 255)

    var body: some View {
        GeometryReader { proxy in
            let unit = min(proxy.size.width, proxy.size.height) / Self.grid
            ZStack {
                Circle().fill(Self.green)
                Path { path in
                    path.move(to: CGPoint(x: 10 * unit, y: 14.83 * unit))
                    path.addLine(to: CGPoint(x: 12.14 * unit, y: 17 * unit))
                    path.addLine(to: CGPoint(x: 18 * unit, y: 11 * unit))
                }
                .stroke(Color.white, style: StrokeStyle(lineWidth: 1.63 * unit, lineCap: .round, lineJoin: .round))
            }
        }
    }
}
