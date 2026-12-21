import Foundation

/// The blocks a purpose's description or additional information is drawn in,
/// by what its blank lines draw as. A blank line is empty or only whitespace.
enum DescriptionParagraphs {
    /// `.full` keeps the text whole. `.half` splits it at each run of blank
    /// lines, to be drawn half a line apart, and `.hide` joins what is left
    /// with ordinary line breaks. Both drop blank lines at either end; a single
    /// line break, a bullet line's included, always stays.
    static func blocks(_ text: String, blankLines: DescriptionBlankLines) -> [String] {
        if blankLines == .full { return [text] }
        var paragraphs: [String] = []
        var lines: [Substring] = []
        for line in text.split(omittingEmptySubsequences: false, whereSeparator: isLineBreak) {
            if !line.allSatisfy(\.isWhitespace) {
                lines.append(line)
            } else if !lines.isEmpty {
                paragraphs.append(lines.joined(separator: "\n"))
                lines = []
            }
        }
        if !lines.isEmpty {
            paragraphs.append(lines.joined(separator: "\n"))
        }
        return blankLines == .half ? paragraphs : [paragraphs.joined(separator: "\n")]
    }

    /// "\r\n" is one `Character` in Swift, so it is one break, as on the web.
    private static func isLineBreak(_ character: Character) -> Bool {
        character == "\n" || character == "\r\n" || character == "\r"
    }
}
