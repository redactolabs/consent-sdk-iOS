import SwiftUI

/// The "Request Details" block of the form (Android DsrRequestDetailsBlock).
extension DSRFormScreen {
    @ViewBuilder
    var requestDetailsBody: some View {
        if vm.isProductScoped {
            if !vm.skipProductStep {
                productSection
            }
            if let group = vm.selectedGroup {
                productPanel(group)
            }
        } else if vm.requestType == .grievance {
            grievanceSection
        } else if vm.requestType == .nomination {
            nominationSection
        } else {
            // React: the inherited 15 px text, centred in an 8rem box with 20 px padding.
            Text(PCStrings.selectRequestType)
                .pcText(theme, size: 15, lineHeight: 1.5)
                .foregroundColor(theme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(20)
                .frame(maxWidth: .infinity, minHeight: 128)
        }
    }

    // MARK: - Products (Android DsrProductSection)

    @ViewBuilder
    private var productSection: some View {
        if vm.isTranslating {
            VStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 8).fill(theme.border.opacity(0.5)).frame(height: 48)
                }
            }
        } else if vm.groups.isEmpty {
            PCEmpty(title: PCStrings.noProductsAvailable, subtitle: PCStrings.noProductsAvailableDescription, icon: "shippingbox")
        } else {
            VStack(alignment: .leading, spacing: 14) {
                Text(vm.requestType.map { PCStrings.selectProductsForRequest($0.label) } ?? PCStrings.selectProductsForRequestGeneric)
                    .font(theme.font(size: 12))
                    .foregroundColor(theme.textSecondary)
                FlowLayoutCompat(spacing: 7) {
                    ForEach(vm.directGroups + vm.nominatedGroups) { group in
                        productRow(group)
                    }
                }
            }
        }
    }

    private func productRow(_ group: FormProductGroup) -> some View {
        let isSelected = vm.selectedProductKey == group.id
        return Button(action: { vm.selectProduct(group) }) {
            VStack(alignment: .leading, spacing: 1) {
                Text(group.productName)
                    .font(theme.font(size: 13, weight: .medium))
                    .foregroundColor(theme.text)
                    .lineLimit(1)
                if let nominator = group.nominator {
                    Text(PCStrings.nominationChipSuffix(nominator.name.pcNonEmpty ?? nominator.email ?? ""))
                        .font(theme.font(size: 11, weight: .medium))
                        .foregroundColor(theme.textSecondary)
                        .lineLimit(1)
                }
                Text(PCStrings.activePurposes(DSRFormViewModel.groupPurposes(group).count))
                    .font(theme.font(size: 11))
                    .foregroundColor(theme.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: 184, alignment: .leading)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(isSelected ? theme.primary.opacity(0.1) : theme.surface)
            .overlay(Capsule().stroke(isSelected ? theme.primary : theme.border, lineWidth: 1))
            .clipShape(Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func productPanel(_ group: FormProductGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(group.productName)
                        .font(theme.font(size: 15, weight: .semibold))
                        .foregroundColor(theme.text)
                    if let nominator = group.nominator {
                        Text(PCStrings.actingOnBehalfOfShort(nominator.name.pcNonEmpty ?? nominator.email ?? ""))
                            .font(theme.font(size: 11, weight: .medium))
                            .foregroundColor(theme.textSecondary)
                    }
                }
                Text(PCStrings.selectPurposesForThisProduct)
                    .font(theme.font(size: 12))
                    .foregroundColor(theme.textSecondary)
            }
            if vm.requestType == .correction {
                correctionSection
            } else {
                purposeSection
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Purposes (Android DsrPurposeSection)

    @ViewBuilder
    private var purposeSection: some View {
        let isErasure = vm.requestType == .erasure
        Text(isErasure ? PCStrings.whatDataToDelete : PCStrings.whatDataToAccess)
            .font(theme.font(size: 12))
            .foregroundColor(theme.textSecondary)
        Text(PCStrings.revocationNotDeletionNote)
            .font(theme.font(size: 12))
            .foregroundColor(theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 8)
            .overlay(alignment: .leading) { Rectangle().fill(theme.primary).frame(width: 2) }
        if !isErasure {
            PCCheckbox(
                isOn: Binding(get: { vm.isAllSelected && !vm.purposes.isEmpty }, set: { vm.setAllPurposes(selected: $0) }),
                label: PCStrings.selectAll
            )
        }
        VStack(spacing: 4) {
            ForEach(vm.purposes) { purpose in
                purposeRow(purpose, isErasure: isErasure)
            }
        }
    }

    private func purposeRow(_ purpose: PrivacyPurpose, isErasure: Bool) -> some View {
        let isOpen = expandedPurposes.contains(purpose.uuid)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 0) {
                PCCheckbox(
                    isOn: Binding(get: { vm.isPurposeFullySelected(purpose) }, set: { vm.setPurpose(purpose, selected: $0) }),
                    label: purpose.name.pcCapitalized
                )
                Button(action: {
                    if isOpen { expandedPurposes.remove(purpose.uuid) } else { expandedPurposes.insert(purpose.uuid) }
                }) {
                    Image(systemName: "chevron.down")
                        .font(theme.font(size: 14, weight: .semibold))
                        .foregroundColor(theme.textSecondary)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if isOpen {
                VStack(alignment: .leading, spacing: 4) {
                    Text(PCStrings.dataCollected)
                        .font(theme.font(size: 13, weight: .medium))
                        .foregroundColor(theme.text)
                    if purpose.dataElements.isEmpty {
                        Text(PCStrings.noDataElementsAvailable)
                            .font(theme.font(size: 13))
                            .foregroundColor(theme.textSecondary)
                    }
                    ForEach(purpose.dataElements) { element in
                        if isErasure {
                            Text(element.name.pcCapitalized)
                                .font(theme.font(size: 13))
                                .foregroundColor(theme.text)
                        } else {
                            PCCheckbox(
                                isOn: Binding(
                                    get: { vm.selectedElements[purpose.uuid]?.contains(element.uuid) ?? false },
                                    set: { _ in vm.toggleDataElement(purpose: purpose, elementUuid: element.uuid) }
                                ),
                                label: element.name.pcCapitalized
                            )
                        }
                    }
                }
                .padding(.leading, 12)
                .padding(.trailing, 6)
                .padding(.bottom, 4)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Correction (Android DsrCorrectionSection)

    @ViewBuilder
    private var correctionSection: some View {
        Text(PCStrings.selectFieldsToUpdate)
            .font(theme.font(size: 12))
            .foregroundColor(theme.textSecondary)
        // React's CorrectionDataSection: small boxes, "Select all" (medium) 28 px
        // above the fields, which sit 14 px apart.
        VStack(alignment: .leading, spacing: 0) {
            PCCheckbox(
                isOn: Binding(get: { vm.isAllCorrectionSelected }, set: { vm.setAllCorrectionFields(selected: $0) }),
                label: PCStrings.selectAll
            )
            .compact()
            .labelWeight(.medium)
            .padding(.bottom, 28)
            VStack(alignment: .leading, spacing: 14) {
                ForEach(vm.correctionFields) { field in
                    PCCheckbox(
                        isOn: Binding(
                            get: { vm.selectedCorrectionNames.contains(field.element.name) },
                            set: { _ in vm.toggleCorrectionField(field.element.name) }
                        ),
                        label: field.element.name.pcCapitalized
                    )
                    .compact()
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        if !vm.selectedCorrectionNames.isEmpty {
            Divider()
            PCRequiredLabel.markerFirst(PCStrings.enterCorrectValue, textColor: theme.text, markerColor: theme.error, layoutDirection: layoutDirection)
                .font(theme.font(size: 13, weight: .medium))
            ForEach(vm.selectedCorrectionNames, id: \.self) { name in
                VStack(alignment: .leading, spacing: 6) {
                    Text(name)
                        .font(theme.font(size: 13, weight: .medium))
                        .foregroundColor(theme.text)
                    PCInput(
                        text: Binding(get: { vm.correctionValues[name]?.current ?? "" }, set: { vm.updateCorrection(name: name, current: $0) }),
                        placeholder: PCStrings.currentValuePlaceholder,
                        size: .small
                    )
                    PCInput(
                        text: Binding(get: { vm.correctionValues[name]?.updated ?? "" }, set: { vm.updateCorrection(name: name, updated: $0) }),
                        placeholder: PCStrings.updatedValuePlaceholder,
                        size: .small
                    )
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }
        }
    }

    // MARK: - Grievance / Nomination

    private var grievanceSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(PCStrings.selectGrievance)
                .font(theme.font(size: 12))
                .foregroundColor(theme.textSecondary)
            // React's GrievanceDataSection: "Select all" (medium), then the options 4 px apart.
            VStack(alignment: .leading, spacing: 0) {
                PCCheckbox(
                    isOn: Binding(get: { vm.isAllGrievancesSelected }, set: { vm.setAllGrievances(selected: $0) }),
                    label: PCStrings.selectAll
                )
                .compact()
                .labelWeight(.medium)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(vm.grievanceOptions) { option in
                        PCCheckbox(
                            isOn: Binding(get: { vm.selectedGrievances.contains(option.value) }, set: { _ in vm.toggleGrievance(option.value) }),
                            label: option.value.label
                        )
                        .compact()
                    }
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.surface)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private var nominationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(PCStrings.enterNomineeDetails)
                .font(theme.font(size: 12))
                .foregroundColor(theme.textSecondary)
            labeledField(PCStrings.nomineeEmail) {
                PCInput(
                    text: $vm.nominationData.nomineeEmail,
                    placeholder: PCStrings.nomineeEmailPlaceholder,
                    keyboardType: .emailAddress
                )
            }
            labeledField(PCStrings.nomineeMobile) {
                PCInput(
                    text: Binding(
                        get: { vm.nominationData.nomineeMobile ?? "" },
                        set: { vm.nominationData.nomineeMobile = $0.isEmpty ? nil : $0 }
                    ),
                    placeholder: PCStrings.nomineeMobilePlaceholder,
                    keyboardType: .phonePad
                )
            }
        }
    }
}
