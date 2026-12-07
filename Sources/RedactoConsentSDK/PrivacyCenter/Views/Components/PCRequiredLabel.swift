import SwiftUI

/// React's required labels: the text, then its red asterisk ("Contact*", or
/// "Request Details *" when spaced), or the asterisk first ("* Enter correct value").
enum PCRequiredLabel {
    /// Keeps the asterisk after a right-to-left label ("رابطہ*") on a
    /// left-to-right screen, where React's `dir="ltr"` page puts it.
    static let leftToRightMark = "\u{200E}"

    static func text(
        _ label: String,
        isRequired: Bool = true,
        spaced: Bool = false,
        textColor: Color,
        markerColor: Color,
        layoutDirection: LayoutDirection
    ) -> Text {
        let marker = isRequired ? (spaced ? " *" : "*") : ""
        return Text(prefix(for: label, isRequired: isRequired, layoutDirection: layoutDirection) + label)
            .foregroundColor(textColor)
            + Text(marker).foregroundColor(markerColor)
    }

    /// The asterisk before the text, as React's correction prompt ("* Enter correct value").
    static func markerFirst(_ label: String, textColor: Color, markerColor: Color, layoutDirection: LayoutDirection) -> Text {
        Text(prefix(for: label, isRequired: true, layoutDirection: layoutDirection) + "*").foregroundColor(markerColor)
            + Text(" " + label).foregroundColor(textColor)
    }

    /// The left-to-right mark when a required label starts right to left on a left-to-right screen, else "".
    static func prefix(for label: String, isRequired: Bool, layoutDirection: LayoutDirection) -> String {
        isRequired && layoutDirection == .leftToRight && startsRightToLeft(label) ? leftToRightMark : ""
    }

    /// Whether the first letter belongs to a right-to-left script (Hebrew, Arabic and their neighbours).
    static func startsRightToLeft(_ text: String) -> Bool {
        guard let first = text.unicodeScalars.first(where: { $0.properties.isAlphabetic }) else { return false }
        return rightToLeftRanges.contains { $0.contains(first.value) }
    }

    private static let rightToLeftRanges: [ClosedRange<UInt32>] = [
        0x0590...0x08FF,
        0xFB1D...0xFDFF,
        0xFE70...0xFEFF,
        0x10800...0x10FFF,
        0x1E800...0x1EFFF,
    ]
}
