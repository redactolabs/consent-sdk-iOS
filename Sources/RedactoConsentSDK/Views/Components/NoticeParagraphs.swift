import SwiftUI

/// Paragraphs of notice text, each half a line below the one before, where
/// the text had a run of blank lines. `noticeFont` goes around it as around
/// one `Text`, and VoiceOver reads it as one element, in order.
struct NoticeParagraphs: View {
    let paragraphs: [String]
    /// The notice style's size before scaling, as `noticeFont` takes it.
    let size: CGFloat
    /// The line height `noticeFont` draws the paragraphs at.
    let lineHeight: CGFloat
    @Environment(\.noticeFontFamily) private var family
    @Environment(\.noticeTextScale) private var scale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let scaled = noticeScaledSize(size, scale: scale, dynamicTypeSize: dynamicTypeSize)
        VStack(alignment: .leading, spacing: Self.spacing(scaled, family: family, lineHeight: lineHeight)) {
            ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                Text(noticeParagraph: paragraph)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The space between two paragraphs of `size` text: the gap an ordinary
    /// line break leaves, plus half a line.
    static func spacing(_ size: CGFloat, family: String?, lineHeight: CGFloat) -> CGFloat {
        noticeLineGap(size, family: family, lineHeight: lineHeight) + size * lineHeight / 2
    }
}
