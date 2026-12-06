import SwiftUI

/// A purpose's data elements as the one line a notice draws once they carry no
/// tick of their own (`show_data_element_controls: false`): the names,
/// comma-separated, each mandatory one followed by the required marker, and
/// the one talkback is reading highlighted. `data_element_layout: "list"`
/// draws each element's `label` on its own line after a `bullet` instead.
enum DataElementList {
    static let separator = ", "
    static let requiredMarker = " *"
    static let bullet = "•"

    static func line(
        _ elements: [ActiveConfigDataElement],
        name: (ActiveConfigDataElement) -> String,
        isHighlighted: (ActiveConfigDataElement) -> Bool,
        highlightBackground: Color,
        highlightText: Color?
    ) -> AttributedString {
        var line = AttributedString()
        for (index, element) in elements.enumerated() {
            if index > 0 {
                line.append(AttributedString(separator))
            }
            line.append(label(
                element,
                name: name(element),
                highlighted: isHighlighted(element),
                highlightBackground: highlightBackground,
                highlightText: highlightText
            ))
        }
        return line
    }

    /// One element as the line draws it.
    static func label(
        _ element: ActiveConfigDataElement,
        name: String,
        highlighted: Bool,
        highlightBackground: Color,
        highlightText: Color?
    ) -> AttributedString {
        var label = AttributedString(name)
        if highlighted, let highlightText {
            label.foregroundColor = highlightText
        }
        if ProductConsent.isBlockingRequiredElement(element) {
            var marker = AttributedString(requiredMarker)
            marker.foregroundColor = Color.red
            label.append(marker)
        }
        if highlighted {
            label.backgroundColor = highlightBackground
        }
        return label
    }

    /// What VoiceOver reads for the line: the names, a mandatory one said so.
    static func accessibilityLabel(
        _ elements: [ActiveConfigDataElement],
        name: (ActiveConfigDataElement) -> String
    ) -> String {
        elements
            .map { accessibilityName($0, name: name($0)) }
            .joined(separator: separator)
    }

    /// What VoiceOver reads for one element.
    static func accessibilityName(_ element: ActiveConfigDataElement, name: String) -> String {
        ProductConsent.isBlockingRequiredElement(element) ? "\(name) (required)" : name
    }
}
