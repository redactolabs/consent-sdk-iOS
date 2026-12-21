import SwiftUI

/// Collapsible purpose row with data elements.
/// Port of the PurposeItem sub-component from RedactoNoticeConsent.tsx.
struct PurposeItemView: View {
    let purpose: ActiveConfigPurpose
    let selectedPurposes: [String: Bool]
    let collapsedPurposes: [String: Bool]
    let selectedDataElements: [String: Bool]
    let settings: ConsentSettings?
    let primaryColor: String?
    let onPurposeToggle: (String) -> Void
    let onPurposeCollapse: (String) -> Void
    let onDataElementToggle: (String, String) -> Void
    let getTranslatedText: (String, String, String?) -> String
    let isAlreadyConsented: Bool
    var lockedReason: String?
    var initialDataElementSelections: [String: Bool] = [:]
    var activeTTSSegmentKey: String?
    var productUuid: String?
    var selectionControl: SelectionControlType = .checkbox
    var recordedAnswer: Bool?
    var showsDataElements: Bool = true
    /// Whether each data element carries its own tick. Turned off, they are
    /// listed with nothing to answer, and the purpose's tick takes them all.
    var showsDataElementControls: Bool = true
    var dataElementLayout: DataElementLayout = .comma
    var descriptionLineSpacing: DescriptionLineSpacing = .normal
    var descriptionBlankLines: DescriptionBlankLines = .full
    var descriptionPlacement: PurposeDescriptionPlacement = .always
    var controlPosition: NoticeControlPosition = .right

    @Environment(\.noticeTheme) private var environmentTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var theme: NoticeTheme { environmentTheme ?? .classic }

    private var stateKey: String {
        ProductMatrix.productPurposeKey(productUuid, purpose.uuid)
    }

    private var purposeName: String {
        getTranslatedText("purposes.name", purpose.name, purpose.uuid)
    }

    private var purposeDescriptionText: String {
        getTranslatedText("purposes.description", purpose.description, purpose.uuid)
    }

    /// An unseeded row reads open, as the web's `!collapsed[key]` does.
    private var isCollapsed: Bool {
        collapsedPurposes[stateKey] ?? false
    }

    /// The description and the additional information can sit behind the
    /// chevron too, so the disclosure holds more than the data elements.
    private var disclosure: PurposeDisclosure {
        PurposeDisclosure(
            purpose,
            translate: getTranslatedText,
            showsDataElements: showsDataElements,
            descriptionPlacement: descriptionPlacement
        )
    }

    private var accentColor: String {
        settings?.button?.accept?.backgroundColor ?? primaryColor ?? "#4f87ff"
    }

    var body: some View {
        let row = theme.optionRow
        let leadsWithControl = controlPosition == .left
        let disclosure = self.disclosure
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                if leadsWithControl {
                    purposeControl
                }

                if disclosure.drawsChevron {
                    Button {
                        onPurposeCollapse(purpose.uuid)
                    } label: {
                        rowLabel(leadsWithControl: leadsWithControl, drawsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(isCollapsed ? "Expand" : "Collapse") \(purposeName) details")
                } else {
                    rowLabel(leadsWithControl: leadsWithControl, drawsChevron: false)
                }

                Spacer(minLength: 0)

                if !leadsWithControl {
                    purposeControl
                }
            }
            .padding(row.insets)
            .background(row.fill.map { RoundedRectangle(cornerRadius: row.radius).fill($0) })
            .overlay(alignment: .bottom) {
                if let rule = row.bottomRule {
                    Rectangle().fill(rule).frame(height: 1)
                }
            }

            if let lockedReason {
                Text(noticeParagraph: lockedReason)
                    .noticeFont(size: theme.size(.optionDescription), tracking: NoticeTracking.react)
                    .foregroundColor(theme.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(disclosureInsets)
            }

            if !isCollapsed {
                ForEach(disclosure.items, id: \.self) { item in
                    disclosed(item, disclosure)
                        .transition(.opacity)
                }
            }
        }
        .animation(
            theme.layout.collapsibleSections
                ? NoticeMotion.animation(NoticeMotion.collapse, enabled: NoticeMotion.isEnabled(theme.layout, reduceMotion: reduceMotion))
                : nil,
            value: isCollapsed
        )
    }

    private func rowLabel(leadsWithControl: Bool, drawsChevron: Bool) -> some View {
        HStack(alignment: .purposeTitleLine, spacing: theme.isGlass ? 10 : 12) {
            if !leadsWithControl && drawsChevron {
                chevron
            }

            VStack(alignment: .leading, spacing: theme.isGlass ? 2 : 0) {
                let nameHighlighted = activeTTSSegmentKey == "purpose_name_\(purpose.uuid)"
                (Text(noticeParagraph: purposeName)
                    + (ProductConsent.hasRequiredDataElement(purpose) ? Text(" *").foregroundColor(.red) : Text("")))
                    .noticeFont(size: theme.size(.optionTitle), weight: theme.weight(.optionTitle), tracking: NoticeTracking.react)
                    .foregroundColor(theme.ttsColor(theme.heading, highlighted: nameHighlighted))
                    .multilineTextAlignment(.leading)
                    .purposeTitleLineGuide()
                    .ttsSegmentHighlighted(nameHighlighted)
                    .id("purpose_name_\(purpose.uuid)")

                if descriptionPlacement == .always {
                    descriptionText
                }
            }

            if leadsWithControl && drawsChevron {
                chevron
            }
        }
        .contentShape(Rectangle())
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(theme.heading)
            .rotationEffect(.degrees(isCollapsed ? 0 : 90))
            .frame(width: 12, height: 16)
            .padding(.leading, 5)
    }

    private var descriptionText: some View {
        let highlighted = activeTTSSegmentKey == "purpose_desc_\(purpose.uuid)"
        return prose(purposeDescriptionText)
            .noticeFont(size: theme.size(.optionDescription), lineHeight: descriptionLineSpacing.lineHeight, tracking: NoticeTracking.react)
            .foregroundColor(theme.ttsColor(theme.text, highlighted: highlighted))
            .opacity(theme.isGlass ? 0.85 : 1)
            .multilineTextAlignment(.leading)
            .ttsSegmentHighlighted(highlighted)
            .id("purpose_desc_\(purpose.uuid)")
    }

    /// The description or the additional information, its blank lines drawn
    /// as the notice asks.
    @ViewBuilder
    private func prose(_ text: String) -> some View {
        let blocks = DescriptionParagraphs.blocks(text, blankLines: descriptionBlankLines)
        if blocks.count > 1 {
            NoticeParagraphs(
                paragraphs: blocks,
                size: theme.size(.optionDescription),
                lineHeight: descriptionLineSpacing.lineHeight
            )
        } else {
            Text(noticeParagraph: blocks.first ?? "")
        }
    }

    @ViewBuilder
    private func disclosed(_ item: PurposeDisclosure.Item, _ disclosure: PurposeDisclosure) -> some View {
        switch item {
        case .description:
            descriptionText
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(disclosureInsets)
        case .dataElements:
            dataElements
        case .additionalInfo:
            additionalInfoText(disclosure.additionalInfo)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(disclosureInsets)
        }
    }

    /// Drawn like the description, every line kept.
    private func additionalInfoText(_ text: String) -> some View {
        let key = PurposeAdditionalInfo.segmentKey(purpose.uuid)
        let highlighted = activeTTSSegmentKey == key
        return prose(text)
            .noticeFont(size: theme.size(.optionDescription), lineHeight: descriptionLineSpacing.lineHeight, tracking: NoticeTracking.react)
            .foregroundColor(theme.ttsColor(theme.text, highlighted: highlighted))
            .opacity(theme.isGlass ? 0.85 : 1)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .ttsSegmentHighlighted(highlighted)
            .id(key)
    }

    private var purposeControl: some View {
        SelectionControlView(
            control: selectionControl,
            checked: selectedPurposes[stateKey] ?? false,
            locked: isAlreadyConsented,
            recordedAnswer: recordedAnswer,
            label: "Select all data elements for \(purposeName)",
            lockedLabel: SelectionControlCopy.settled(purposeName),
            lockedHint: lockedReason,
            accentColor: accentColor,
            onSelect: { _ in onPurposeToggle(purpose.uuid) }
        )
    }

    private var disclosureInsets: EdgeInsets {
        theme.isGlass
            ? (theme.isPhone ? EdgeInsets(top: 0, leading: 30, bottom: 12, trailing: 14)
                : EdgeInsets(top: 0, leading: 34, bottom: 14, trailing: 16))
            : EdgeInsets(top: 2, leading: 22, bottom: 2, trailing: 0)
    }

    private var dataElements: some View {
        VStack(spacing: theme.isGlass ? 4 : 0) {
            if showsDataElementControls {
                ForEach(purpose.dataElements, id: \.uuid) { dataElement in
                    dataElementRow(dataElement)
                }
            } else if dataElementLayout == .list {
                ForEach(purpose.dataElements, id: \.uuid) { dataElement in
                    dataElementBullet(dataElement)
                }
            } else {
                dataElementList
            }
        }
        .padding(disclosureInsets)
    }

    /// Listed only: with no tick of their own the data elements follow their
    /// purpose, so there is no answer, given or settled, to draw beside one,
    /// and they read as one comma-separated line that wraps like prose.
    private var dataElementList: some View {
        let name = { (element: ActiveConfigDataElement) in
            getTranslatedText("data_elements.name", element.name, element.uuid)
        }
        return dataElementInset(
            Text(noticeParagraph: DataElementList.line(
                purpose.dataElements,
                name: name,
                isHighlighted: { activeTTSSegmentKey == "element_\($0.uuid)" },
                highlightBackground: theme.ttsHighlight,
                highlightText: theme.ttsText
            ))
            .noticeFont(size: theme.size(.dataElement), weight: theme.weight(.dataElement), tracking: NoticeTracking.react)
            .foregroundColor(theme.text)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(DataElementList.accessibilityLabel(purpose.dataElements, name: name))
            // Talkback scrolls to each element it reads by its own id.
            .background {
                ForEach(purpose.dataElements, id: \.uuid) { element in
                    Color.clear.id("element_\(element.uuid)")
                }
            }
        )
    }

    /// The bullet sits in its own column so a wrapped name stays indented
    /// after it, as the web's `<ul>` does.
    private func dataElementBullet(_ dataElement: ActiveConfigDataElement) -> some View {
        let name = getTranslatedText("data_elements.name", dataElement.name, dataElement.uuid)
        return dataElementInset(
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(DataElementList.bullet)
                    .accessibilityHidden(true)
                Text(noticeParagraph: DataElementList.label(
                    dataElement,
                    name: name,
                    highlighted: activeTTSSegmentKey == "element_\(dataElement.uuid)",
                    highlightBackground: theme.ttsHighlight,
                    highlightText: theme.ttsText
                ))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(DataElementList.accessibilityName(dataElement, name: name))
            }
            .noticeFont(size: theme.size(.dataElement), weight: theme.weight(.dataElement), tracking: NoticeTracking.react)
            .foregroundColor(theme.text)
            .id("element_\(dataElement.uuid)")
        )
    }

    /// The padding and fill a data element row sits in.
    private func dataElementInset<Content: View>(_ content: Content) -> some View {
        let inset = theme.dataElementRow
        return content
            .frame(minHeight: inset == nil ? 24 : 36)
            .padding(.horizontal, inset == nil ? 0 : 10)
            .padding(.vertical, inset == nil ? 2 : 8)
            .background(inset.map { RoundedRectangle(cornerRadius: $0.radius).fill($0.fill) })
    }

    private func dataElementRow(_ dataElement: ActiveConfigDataElement) -> some View {
        let name = getTranslatedText("data_elements.name", dataElement.name, dataElement.uuid)
        let highlighted = activeTTSSegmentKey == "element_\(dataElement.uuid)"
        let leadsWithControl = controlPosition == .left
        return dataElementInset(HStack(spacing: 10) {
            if leadsWithControl {
                elementControl(dataElement, name: name)
            }

            (Text(noticeParagraph: name)
                + (ProductConsent.isBlockingRequiredElement(dataElement) ? Text(" *").foregroundColor(.red) : Text("")))
                .noticeFont(size: theme.size(.dataElement), weight: theme.weight(.dataElement), tracking: NoticeTracking.react)
                .foregroundColor(theme.ttsColor(theme.text, highlighted: highlighted))
                .ttsSegmentHighlighted(highlighted)
                .id("element_\(dataElement.uuid)")

            Spacer(minLength: 0)

            if !leadsWithControl {
                elementControl(dataElement, name: name)
            }
        })
    }

    @ViewBuilder
    private func elementControl(_ dataElement: ActiveConfigDataElement, name: String) -> some View {
        if isAlreadyConsented {
            let wasSelected = initialDataElementSelections["\(stateKey)-\(dataElement.uuid)"] ?? false
            if wasSelected {
                consentedCheckmark(size: 16)
                    .accessibilityLabel("Consented to \(name)")
            } else {
                Circle()
                    .stroke(Color(hex: "#d0d5dd"), lineWidth: 2)
                    .frame(width: 16, height: 16)
                    .accessibilityLabel("Not consented to \(name)")
            }
        } else if selectionControl != .checkbox {
            // The notice's radio or dropdown answers every row, so a
            // purpose and its data elements never ask in two vocabularies.
            SelectionControlView(
                control: selectionControl,
                checked: selectedDataElements["\(stateKey)-\(dataElement.uuid)"] ?? false,
                label: "Select \(name)\(dataElement.required ? " (required)" : "")",
                lockedLabel: SelectionControlCopy.settled(name),
                accentColor: accentColor,
                onSelect: { _ in onDataElementToggle(dataElement.uuid, purpose.uuid) }
            )
        } else if theme.layout.switchControl && environmentTheme != nil {
            NoticeRoundCheckView(
                checked: selectedDataElements["\(stateKey)-\(dataElement.uuid)"] ?? false,
                theme: theme,
                onChange: { onDataElementToggle(dataElement.uuid, purpose.uuid) }
            )
            .accessibilityLabel("Select \(name)\(dataElement.required ? " (required)" : "")")
        } else {
            CheckboxView(
                checked: selectedDataElements["\(stateKey)-\(dataElement.uuid)"] ?? false,
                onChange: { onDataElementToggle(dataElement.uuid, purpose.uuid) },
                size: .small,
                accentColor: accentColor
            )
            .accessibilityLabel("Select \(name)\(dataElement.required ? " (required)" : "")")
        }
    }

    @ViewBuilder
    private func consentedCheckmark(size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(Color(hex: "#10B981"))
                .frame(width: size, height: size)

            Image(systemName: "checkmark")
                .font(.system(size: size * 0.5, weight: .bold))
                .foregroundColor(.white)
        }
    }
}
