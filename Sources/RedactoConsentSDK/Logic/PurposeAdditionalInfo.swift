import Foundation

/// A purpose's additional information: plain text written one bullet per line,
/// drawn below the purpose's data elements once the purpose is open.
enum PurposeAdditionalInfo {
    static let translationKey = "purposes.additional_info"
    static let segmentKeyPrefix = "purpose_additional_info_"

    /// Only the purpose's own text decides, so a translation left over from
    /// text since cleared is never drawn.
    static func has(_ purpose: ActiveConfigPurpose) -> Bool {
        !(purpose.additionalInfo ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The text in the reader's language, empty when the purpose has none.
    static func text(_ purpose: ActiveConfigPurpose, translate: (String, String, String?) -> String) -> String {
        guard has(purpose), let own = purpose.additionalInfo else { return "" }
        return translate(translationKey, own, purpose.uuid).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The notice's talkback key for it: its clip, highlight and scroll target.
    static func segmentKey(_ purposeUuid: String) -> String {
        segmentKeyPrefix + purposeUuid
    }
}

/// What an open purpose row draws below its title, in order, and whether the
/// row carries a chevron to open it.
struct PurposeDisclosure: Equatable {
    enum Item: Hashable {
        case description
        case dataElements
        case additionalInfo
    }

    let items: [Item]
    /// Translated and trimmed, empty when the purpose has none.
    let additionalInfo: String
    let drawsChevron: Bool

    init(
        _ purpose: ActiveConfigPurpose,
        translate: (String, String, String?) -> String,
        showsDataElements: Bool = true,
        descriptionPlacement: PurposeDescriptionPlacement = .always
    ) {
        let description = translate("purposes.description", purpose.description, purpose.uuid)
        // An empty description is nothing to open the row for.
        let disclosesDescription = descriptionPlacement == .expanded
            && !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        additionalInfo = PurposeAdditionalInfo.text(purpose, translate: translate)

        var items: [Item] = []
        if disclosesDescription { items.append(.description) }
        if showsDataElements && !purpose.dataElements.isEmpty { items.append(.dataElements) }
        if !additionalInfo.isEmpty { items.append(.additionalInfo) }
        self.items = items

        // A row with the data elements drawn keeps its chevron even when the
        // purpose carries none, the way every notice published before these
        // fields did.
        drawsChevron = showsDataElements || disclosesDescription || !additionalInfo.isEmpty
    }
}
