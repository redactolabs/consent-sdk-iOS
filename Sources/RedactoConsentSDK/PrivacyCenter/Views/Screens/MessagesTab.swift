import SwiftUI

/// React CaseDetails/MessagesTab: secure notice, the thread, and a composer
/// locked once the case is finalized.
struct MessagesTab: View {
    @Environment(\.privacyCenterTheme) private var theme
    @Environment(\.openURL) private var openURL
    @ObservedObject var vm: CaseDetailsViewModel
    @State private var showAttachPicker = false
    @State private var uploadRequestUuid: String?
    @State private var noticeHeight: CGFloat = 0
    @State private var listContentHeight: CGFloat = 0
    @State private var composerHeight: CGFloat = 0

    /// React's `.pc-messages-container` is as tall as its content, between 30%
    /// and 60% of the viewport. A ceiling here, so the card still gives way to
    /// the keyboard as before.
    private var cardMaxHeight: CGFloat {
        guard listContentHeight > 0 else { return .infinity }
        let viewport = UIScreen.main.bounds.height
        let content = noticeHeight + listContentHeight + composerHeight + 2
        return min(max(content, viewport * 0.3), viewport * 0.6)
    }

    private func measured(_ height: Binding<CGFloat>) -> some View {
        GeometryReader { proxy in
            Color.clear
                .onAppear { height.wrappedValue = proxy.size.height }
                .onChange(of: proxy.size.height) { height.wrappedValue = $0 }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            notice
                .fixedSize(horizontal: false, vertical: true)
                .background(measured($noticeHeight))
            if vm.messages.isEmpty {
                // No thread yet: the loader, error or empty state sits at its own
                // height, so the card grows to fit it and keeps React's 48 px under
                // "No messages yet" (a measured scroll height could leave it short).
                threadPlaceholder
                    .padding(16)
                    // With no scroll view to give way, keep every part at full
                    // height so the notice keeps wrapping instead of truncating.
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            ForEach(vm.messages) { message in
                                MessageItemView(
                                    message: message,
                                    vm: vm,
                                    onUploadForRequest: { uploadRequestUuid = $0 },
                                    onOpenDocument: { doc in
                                        Task { if let url = await vm.documentURL(for: doc) { openURL(url) } }
                                    }
                                )
                                .id(message.id)
                            }
                        }
                        // React's `.pc-messages-list`: 16 px all round.
                        .padding(16)
                        .background(measured($listContentHeight))
                    }
                    .onChange(of: vm.messages.count) { _ in
                        if let last = vm.messages.last {
                            withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                }
            }
            MessageComposer(vm: vm, onAttach: { showAttachPicker = true })
                .background(measured($composerHeight))
        }
        .frame(maxHeight: vm.messages.isEmpty ? .infinity : cardMaxHeight)
        .background(theme.background)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        // React's `.pc-messages-container`: 16 px under the tabs, in the page's 12 px.
        .padding(.horizontal, 12)
        .padding(.top, 16)
        .padding(.bottom, 16)
        .pcPageFooter(fillsViewport: false)
        .task { vm.startPolling() }
        .onDisappear { vm.stopPolling() }
        .sheet(isPresented: $showAttachPicker) {
            FilePickerView(
                allowedTypes: PCUploadValidation.allowedContentTypes,
                onPick: { picked in
                    showAttachPicker = false
                    Task { await vm.uploadAttachment(fileData: picked.data, filename: picked.fileName, mimeType: picked.mimeType) }
                },
                onCancel: { showAttachPicker = false }
            )
        }
        .sheet(isPresented: Binding(get: { uploadRequestUuid != nil }, set: { if !$0 { uploadRequestUuid = nil } })) {
            FilePickerView(
                allowedTypes: PCUploadValidation.allowedContentTypes,
                onPick: { picked in
                    let request = uploadRequestUuid
                    uploadRequestUuid = nil
                    guard let request else { return }
                    Task {
                        await vm.uploadForDocumentRequest(
                            requestEventUuid: request,
                            fileData: picked.data,
                            filename: picked.fileName,
                            mimeType: picked.mimeType
                        )
                    }
                },
                onCancel: { uploadRequestUuid = nil }
            )
        }
    }

    /// React's `.pc-messages-center`, `.pc-messages-center-text` and `.pc-messages-empty`.
    @ViewBuilder
    private var threadPlaceholder: some View {
        if vm.isLoadingMessages {
            PCLoader()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 48)
        } else if vm.messagesFailed {
            Text(PCStrings.errorLoadingMessages)
                .font(theme.font(size: 13))
                .foregroundColor(theme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 48)
        } else {
            VStack(spacing: 12) {
                PCIcon(.ioDocumentText, size: 40)
                    .foregroundColor(theme.textSecondary)
                    .opacity(0.3)
                    .accessibilityHidden(true)
                Text(PCStrings.noMessagesYet)
                    .pcText(theme, size: 13, lineHeight: 1.5)
                    .foregroundColor(theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 48)
        }
    }

    private var notice: some View {
        HStack(spacing: 8) {
            // React's notice: the emoji and text at 13 px on 1.5 lines, then a 16 px IoRefresh.
            Text("🔒")
                .pcText(theme, size: 13, lineHeight: 1.5)
            Text(vm.isCaseFinalized ? PCStrings.caseFinalizedMessagesTooltip : PCStrings.secureMessagesNotice)
                .pcText(theme, size: 13, lineHeight: 1.5)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: { Task { await vm.fetchMessages(initial: false) } }) {
                PCIcon(.ioRefresh, size: 16).padding(4)
            }
            .buttonStyle(.plain)
            .disabled(vm.isFetchingMessages)
            .accessibilityLabel(PCStrings.refreshMessages)
            .accessibilityIdentifier("arrow.clockwise")
        }
        .foregroundColor(Color(hex: "#1d4ed8"))
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(hex: "#eff6ff"))
        .overlay(Rectangle().fill(Color(hex: "#bfdbfe")).frame(height: 1), alignment: .bottom)
    }
}
