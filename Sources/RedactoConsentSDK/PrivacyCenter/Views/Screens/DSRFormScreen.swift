import SwiftUI
import UniformTypeIdentifiers

extension PCUploadValidation {
    /// The picker opens on the accepted types only.
    static var allowedContentTypes: [UTType] {
        allowedMimeTypes.compactMap { UTType(mimeType: $0) }
    }
}

extension RequestType {
    /// React `useRequestTypeLabels`.
    var label: String {
        switch self {
        case .access: return PCStrings.access
        case .correction: return PCStrings.correction
        case .erasure: return PCStrings.erasure
        case .grievance: return PCStrings.grievance
        case .nomination: return PCStrings.nomination
        }
    }
}

extension GrievanceType {
    /// React translates the option by its value, not the server's label.
    var label: String {
        switch self {
        case .consentViolation: return PCStrings.consentViolation
        case .unlawfulProcessing: return PCStrings.unlawfulProcessing
        case .dataBreach: return PCStrings.dataBreach
        }
    }
}

/// The data-request form (Android DsrFormScreen) and its success card
/// (DsrSuccessScreen).
public struct DSRFormScreen: View {
    @Environment(\.privacyCenterTheme) var theme
    @Environment(\.layoutDirection) var layoutDirection
    @EnvironmentObject var store: PrivacyCenterStore
    @StateObject var vm: DSRFormViewModel
    @State private var showFilePicker: Bool = false
    @State var expandedPurposes: Set<String> = []
    @State private var isRequestDetailsExpanded = true
    let onBack: (() -> Void)?

    public init(store: PrivacyCenterStore, onBack: (() -> Void)? = nil) {
        _vm = StateObject(wrappedValue: DSRFormViewModel(store: store))
        self.onBack = onBack
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                pageTop
                if vm.caseSubmitted {
                    successView
                } else if vm.isLoading {
                    PCLoader(label: PCStrings.loading).padding(.top, 40)
                } else {
                    form
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 32)
            .pcKeyboardDismissal()
            .pcPageFooter()
        }
        .scrollDismissesKeyboard(.interactively)
        .background(theme.background)
        .task { await vm.loadFormData() }
        .onReceive(NotificationCenter.default.publisher(for: .privacyCenterLanguageChanged)) { _ in
            Task { await vm.applyLanguageChange() }
        }
        .onChange(of: vm.requestType) { _ in
            expandedPurposes = []
            isRequestDetailsExpanded = true
        }
        .onChange(of: store.settings) { _ in vm.dropUnofferedRequestType() }
        .onChange(of: vm.serverRequestTypes) { _ in vm.dropUnofferedRequestType() }
        .sheet(isPresented: $showFilePicker) {
            FilePickerView(
                allowedTypes: PCUploadValidation.allowedContentTypes,
                onPick: { picked in
                    showFilePicker = false
                    Task {
                        await vm.uploadDocument(fileData: picked.data, filename: picked.fileName, mimeType: picked.mimeType)
                    }
                },
                onCancel: { showFilePicker = false }
            )
        }
        .sheet(isPresented: $vm.isErasureModalOpen) {
            erasureModal
                .environment(\.privacyCenterTheme, theme)
                .presentationDetents([.medium, .large])
                .interactiveDismissDisabled(vm.isSubmitting)
        }
    }

    // MARK: - Form

    /// React's form page chrome: the heading reads "Your Privacy Center", as
    /// React's override sets it while the form is open, over a back link.
    private var pageTop: some View {
        VStack(alignment: .leading, spacing: 12) {
            PCPageHeader(title: PCStrings.yourPrivacyCenter, description: PCStrings.yourRightsOverDataSimplified)
            if let onBack {
                // React's small text button (5 px padding, 1 px border), then its 14 px margin and the page's 20 px gap.
                Button(action: onBack) {
                    HStack(spacing: 8) {
                        PCIcon(.ioArrowBack, size: 16)
                        Text(PCStrings.backToHome)
                            .pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
                    }
                    .foregroundColor(theme.textSecondary)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.bottom, 20)
            }
        }
    }

    /// The intro over a bordered card headed "Raise a Data Request".
    private var form: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(PCStrings.description)
                .font(theme.font(size: 13))
                .foregroundColor(theme.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            formCard
        }
    }

    private var formCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(PCStrings.raiseDataRequest)
                .pcText(theme, size: 13, weight: .semibold, lineHeight: 1.5)
                .foregroundColor(theme.text)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.surface)
            VStack(alignment: .leading, spacing: 20) {
                labeledField(PCStrings.contact, isRequired: true) {
                    PCInput(text: .constant(vm.contact), placeholder: PCStrings.contactPlaceholder, isReadOnly: true)
                }
                labeledField(PCStrings.requestType, isRequired: true) {
                    PCSelect(
                        selection: $vm.requestType,
                        options: vm.requestTypeOptions.map { PCSelectOption(value: $0.type, label: $0.label) },
                        placeholder: PCStrings.selectRequestType
                    )
                }
                requestDetailsCard
                supportingDocs
                if vm.requestType == .access {
                    labeledField(PCStrings.timePeriod) {
                        PCSelect(
                            selection: Binding(get: { vm.timePeriod.isEmpty ? nil : vm.timePeriod }, set: { vm.timePeriod = $0 ?? "" }),
                            options: [
                                PCSelectOption(value: "1", label: PCStrings.today),
                                PCSelectOption(value: "7", label: PCStrings.last7Days),
                                PCSelectOption(value: "30", label: PCStrings.last30Days),
                                PCSelectOption(value: "90", label: PCStrings.last3Months),
                            ],
                            placeholder: PCStrings.selectPlaceholder
                        )
                    }
                }
                labeledField(PCStrings.additionalNote) {
                    PCTextarea(text: $vm.additionalNote, placeholder: PCStrings.reasonOptional)
                }
                PCCheckbox(isOn: $vm.confirmChecked, label: PCStrings.confirmCheckBox).required()
                HStack(spacing: 8) {
                    Spacer()
                    PCButton(PCStrings.submit, fullWidth: false, isLoading: vm.isSubmitting, isDisabled: !vm.canSubmit) {
                        Task { await vm.submitTapped() }
                    }
                }
            }
            .padding(20)
            // React's FormBlockWrapper puts 14 px between the header band and the body.
            .padding(.top, 14)
        }
        .background(theme.background)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: Color.black.opacity(0.05), radius: 1, x: 0, y: 1)
    }

    /// React's collapsible "Request Details" panel, open by default and
    /// reopened whenever the request type changes.
    private var requestDetailsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: { withAnimation { isRequestDetailsExpanded.toggle() } }) {
                HStack {
                    requiredLabel(PCStrings.requestDetails, spaced: true)
                        .pcText(theme, size: 13, weight: .semibold, lineHeight: 1.5)
                    Spacer()
                    // React's 20 px Feather chevron in a borderless text button (1 px border box).
                    PCIcon(isRequestDetailsExpanded ? .fiChevronUp : .fiChevronDown, size: 20)
                        .foregroundColor(theme.textSecondary)
                        .padding(.vertical, 1)
                        .accessibilityIdentifier(isRequestDetailsExpanded ? "chevron.up" : "chevron.down")
                }
                .padding(14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isRequestDetailsExpanded ? .isSelected : [])
            if isRequestDetailsExpanded {
                Rectangle().fill(theme.border).frame(height: 1)
                VStack(alignment: .leading, spacing: 12) {
                    requestDetailsBody
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Documents (Android DsrAttachmentsSection)

    private var supportingDocs: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(PCStrings.supportingDocumentation)
                .font(theme.font(size: 13, weight: .semibold))
                .foregroundColor(theme.text)
            VStack(alignment: .leading, spacing: 4) {
                ForEach(vm.uploadedDocs) { doc in
                    attachmentRow(doc)
                }
                uploadButton
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
            .background(theme.surface)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func attachmentRow(_ doc: DSRFormViewModel.UploadedDoc) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "paperclip")
                .font(theme.font(size: 16))
                .foregroundColor(theme.textSecondary)
            Text(doc.fileName)
                .font(theme.font(size: 13, weight: .medium))
                .foregroundColor(theme.text)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: { vm.removeDocument(doc.id) }) {
                Image(systemName: "xmark")
                    .font(theme.font(size: 14, weight: .semibold))
                    .foregroundColor(theme.error)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PCStrings.removeAttachment)
        }
        .padding(.horizontal, 8)
        .frame(minHeight: 48)
        .background(theme.background)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    /// React's upload artwork is a fixed blue cloud, whatever the theme.
    private static let uploadIconColor = Color(hex: "#4f87ff")

    private var uploadButton: some View {
        let hasDocs = !vm.uploadedDocs.isEmpty
        return Button(action: { showFilePicker = true }) {
            HStack(spacing: 8) {
                if vm.isUploading {
                    ProgressView().scaleEffect(0.8).tint(theme.primary)
                    Text(PCStrings.uploading)
                } else {
                    if hasDocs {
                        Image(systemName: "square.and.arrow.up")
                            .font(theme.font(size: 16, weight: .bold))
                    } else {
                        Image(systemName: "icloud.and.arrow.up.fill")
                            .font(.system(size: 34))
                            .foregroundColor(Self.uploadIconColor)
                            .frame(width: 44, height: 44)
                    }
                    Text(hasDocs ? PCStrings.uploadFileButton : PCStrings.uploadFile)
                }
            }
            .font(theme.font(size: 13))
            .foregroundColor(theme.textSecondary)
            .padding(hasDocs ? 8 : 20)
            .frame(maxWidth: .infinity, minHeight: hasDocs ? 48 : 72)
            .background(hasDocs ? theme.background : Color.clear)
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(hasDocs ? theme.border : Color.clear, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(vm.isUploading)
        .accessibilityLabel(PCStrings.uploadFile)
    }

    // MARK: - Labels

    /// The label with React's red required asterisk.
    func requiredLabel(_ text: String, spaced: Bool = false) -> Text {
        PCRequiredLabel.text(text, spaced: spaced, textColor: theme.text, markerColor: theme.error, layoutDirection: layoutDirection)
    }

    func fieldLabel(_ text: String, isRequired: Bool = false) -> some View {
        Group {
            if isRequired {
                requiredLabel(text)
            } else {
                Text(text).foregroundColor(theme.text)
            }
        }
        .pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
    }

    func labeledField<Content: View>(_ label: String, isRequired: Bool = false, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            fieldLabel(label, isRequired: isRequired)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
