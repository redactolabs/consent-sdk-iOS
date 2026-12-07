import SwiftUI

/// React MessageComposer: pending-upload pill, a three-line box, then
/// "Attach file" and "Send", and the secure footer under a divider.
struct MessageComposer: View {
    @Environment(\.privacyCenterTheme) private var theme
    @ObservedObject var vm: CaseDetailsViewModel
    let onAttach: () -> Void

    private var isAttachLoading: Bool { vm.isUploading && vm.submittingForRequest == nil }
    private var isAttachDisabled: Bool { vm.isUploading || vm.isSendingMessage || vm.isCaseFinalized }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let pending = vm.pendingUpload {
                pendingPill(pending)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
            }
            field
                .padding(.horizontal, 16)
                .padding(.top, 12)
            HStack {
                PCButton(
                    PCStrings.attachFile,
                    variant: .outline,
                    size: .compact,
                    fullWidth: false,
                    isLoading: isAttachLoading,
                    isDisabled: isAttachDisabled,
                    leadingIcon: "paperclip",
                    action: onAttach
                )
                Spacer()
                PCButton(
                    PCStrings.send,
                    size: .compact,
                    fullWidth: false,
                    isLoading: vm.isSendingMessage,
                    isDisabled: !vm.canSend,
                    trailingIcon: "paperplane.fill",
                    action: { Task { await vm.sendMessage() } }
                )
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
            Text(PCStrings.messagesSecureFooter)
                .font(theme.font(size: 12))
                .foregroundColor(theme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(6)
                .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .top)
        }
        .background(theme.background)
        .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .top)
    }

    private var field: some View {
        TextField(
            vm.isCaseFinalized ? PCStrings.caseFinalizedMessagesTooltip : PCStrings.writeMessagePlaceholder,
            text: $vm.draftMessage,
            prompt: Text(vm.isCaseFinalized ? PCStrings.caseFinalizedMessagesTooltip : PCStrings.writeMessagePlaceholder)
                .foregroundColor(theme.textSecondary),
            axis: .vertical
        )
        .lineLimit(3...6)
        .font(theme.font(size: 13))
        .foregroundColor(theme.text)
        .padding(8)
        .background(Color.clear)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 1))
        .disabled(vm.isCaseFinalized || vm.isSendingMessage)
        .opacity(vm.isCaseFinalized ? 0.6 : 1)
    }

    private func pendingPill(_ pending: PendingUpload) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "doc").font(theme.font(size: 13)).foregroundColor(theme.info)
            Text(pending.fileName)
                .font(theme.font(size: 12))
                .foregroundColor(theme.text)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(PCFileSize.format(pending.fileSize)).font(theme.font(size: 12)).foregroundColor(theme.textTertiary)
            Button(action: { vm.clearPendingUpload() }) {
                Image(systemName: "xmark")
                    .font(theme.font(size: 13, weight: .semibold))
                    .foregroundColor(theme.textSecondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PCStrings.removeAttachment)
        }
        .padding(.leading, 8)
        .background(theme.info.opacity(0.08))
        .overlay(RoundedRectangle(cornerRadius: theme.controlRadius).stroke(theme.info, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: theme.controlRadius))
        .padding(.bottom, 4)
    }
}
