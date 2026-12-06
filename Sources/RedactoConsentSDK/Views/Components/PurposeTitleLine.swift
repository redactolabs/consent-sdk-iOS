import SwiftUI

extension VerticalAlignment {
    private enum PurposeTitleLine: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat {
            context[VerticalAlignment.center]
        }
    }

    /// The middle of a purpose title's first line, which the purpose's chevron
    /// centres on however far the title and its description wrap.
    static let purposeTitleLine = VerticalAlignment(PurposeTitleLine.self)
}

extension View {
    /// Marks this text as the purpose title its row's chevron centres on.
    func purposeTitleLineGuide() -> some View {
        alignmentGuide(.purposeTitleLine) { context in
            // Text puts no line gap below its last line, so the depth below the
            // last baseline is the descent of the first line too.
            (context[.firstTextBaseline] + context.height - context[.lastTextBaseline]) / 2
        }
    }
}
