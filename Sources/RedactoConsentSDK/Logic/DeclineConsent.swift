import Foundation

enum DeclineConsent {
    static func canRecord(
        purposeSelections: [String: PurposeSelection]?,
        productPurposeSelections: [String: [String: PurposeSelection]]?,
        validateAgainst: String,
        isMultiProduct: Bool = false
    ) -> Bool {
        guard validateAgainst == ValidateAgainst.all.rawValue, let purposeSelections else {
            return false
        }
        if isMultiProduct && productPurposeSelections == nil && purposeSelections.values.contains(where: holdsRecordedState) {
            return false
        }
        let perProduct = (productPurposeSelections ?? [:]).values.flatMap { $0.values }
        return !(Array(purposeSelections.values) + perProduct).contains(where: holdsGrant)
    }

    static func holdsGrant(_ selection: PurposeSelection) -> Bool {
        selection.selected || selection.status == PurposeStatus.active
    }

    static func holdsRecordedState(_ selection: PurposeSelection) -> Bool {
        selection.selected || PurposePreselectionLogic.hasRecordedState(selection)
    }

    static func purposes(rows: [NoticePurposeRow]) -> [Purpose] {
        ProductConsent.submissionPurposes(
            rows: rows,
            selection: SelectionState(selectedPurposes: [:], selectedDataElements: [:]),
            mode: .all,
            recordedPurposeSelections: [:],
            initialDataElementSelections: [:]
        )
    }
}
