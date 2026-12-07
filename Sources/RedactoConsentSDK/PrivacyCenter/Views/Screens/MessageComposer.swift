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
                // The browser's line box under the inline textarea: React's actions sit 16 px below it.
                .padding(.bottom, 7)
            HStack {
                PCButton(
                    PCStrings.attachFile,
                    variant: .outline,
                    size: .compact,
                    fullWidth: false,
                    isLoading: isAttachLoading,
                    isDisabled: isAttachDisabled,
                    action: onAttach
                )
                .leadingIcon(PCIconSpec(.ioAttach, size: 16))
                Spacer()
                PCButton(
                    PCStrings.send,
                    size: .compact,
                    fullWidth: false,
                    isLoading: vm.isSendingMessage,
                    isDisabled: !vm.canSend,
                    action: { Task { await vm.sendMessage() } }
                )
                .trailingIcon(PCIconSpec(.ioSend, size: 14))
                // The id 2.6.0's symbol gave the button, which UI tests tap.
                .accessibilityIdentifier("paperplane.fill")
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

    /// React's `.pc-composer-textarea`: three 13 px rows on 1.5 lines, no inner
    /// padding, a 1 px border with 8 px corners and the browser's grey placeholder.
    private var field: some View {
        TextField(
            vm.isCaseFinalized ? PCStrings.caseFinalizedMessagesTooltip : PCStrings.writeMessagePlaceholder,
            text: $vm.draftMessage,
            prompt: Text(vm.isCaseFinalized ? PCStrings.caseFinalizedMessagesTooltip : PCStrings.writeMessagePlaceholder)
                .foregroundColor(Color(hex: "#8F949B")),
            axis: .vertical
        )
        .lineLimit(3, reservesSpace: true)
        .pcText(theme, size: 13, lineHeight: 1.5)
        // rows={3}: three 19.5 px lines, whatever the empty field reports.
        .frame(minHeight: 3 * 13 * 1.5 * theme.textScale, alignment: .topLeading)
        .foregroundColor(theme.text)
        .padding(1)
        .background(Color.clear)
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.border, lineWidth: 1))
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
