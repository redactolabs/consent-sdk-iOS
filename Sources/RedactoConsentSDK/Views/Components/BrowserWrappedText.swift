import SwiftUI
import UIKit

/// A paragraph broken into lines the way a browser breaks it: greedily, word
/// by word. iOS otherwise pulls a word down so a lone word never ends the
/// paragraph ("…queries / Click here" where the web shows "…queries Click / here").
/// It stays one Text, so its links, colours and VoiceOver reading are unchanged.
struct BrowserWrappedText: View {
    let text: AttributedString
    /// The notice style's size before scaling, as `noticeFont` takes it.
    let size: CGFloat
    @Environment(\.noticeFontFamily) private var family
    @Environment(\.noticeTextScale) private var scale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var width: CGFloat = 0

    var body: some View {
        Text(width > 0 ? BrowserLineBreaker.wrap(text, font: font, width: width) : text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GeometryReader { proxy in
                Color.clear.preference(key: BrowserWrappedWidthKey.self, value: proxy.size.width)
            })
            .onPreferenceChange(BrowserWrappedWidthKey.self) { width = $0 }
    }

    /// The face `noticeFont` draws at this size.
    private var font: UIFont {
        let scaled = (size * scale * 10).rounded() / 10 * NoticeDynamicType.factor(dynamicTypeSize)
        return family.map { UIFont(descriptor: UIFontDescriptor(fontAttributes: [.family: $0]), size: scaled) }
            ?? .systemFont(ofSize: scaled)
    }
}

private struct BrowserWrappedWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

enum BrowserLineBreaker {
    /// `text` with a newline in place of each space a browser would break at
    /// for `width`. A line within a point of the edge breaks early, so iOS
    /// never adds a break of its own.
    static func wrap(_ text: AttributedString, font: UIFont, width: CGFloat) -> AttributedString {
        let chars = Array(String(text.characters))
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        func measure(_ s: String) -> CGFloat { (s as NSString).size(withAttributes: attributes).width }
        let space = measure(" ")
        var breaks: [Int] = []
        var lineWidth: CGFloat = 0
        var atLineStart = true
        var i = 0
        while i < chars.count {
            if chars[i] == "\n" { atLineStart = true; i += 1; continue }
            if chars[i] == " " { i += 1; continue }
            var j = i
            while j < chars.count, chars[j] != " ", chars[j] != "\n" { j += 1 }
            let wordWidth = measure(String(chars[i..<j]))
            if atLineStart {
                lineWidth = wordWidth
                atLineStart = false
            } else if lineWidth + space + wordWidth > width - 1 {
                breaks.append(i - 1)
                lineWidth = wordWidth
            } else {
                lineWidth += space + wordWidth
            }
            i = j
        }
        var result = text
        for offset in breaks.reversed() {
            let start = result.characters.index(result.startIndex, offsetBy: offset)
            let range = start..<result.characters.index(after: start)
            let attributes = result[range].runs.first?.attributes ?? AttributeContainer()
            result.replaceSubrange(range, with: AttributedString("\n", attributes: attributes))
        }
        return result
    }
}
