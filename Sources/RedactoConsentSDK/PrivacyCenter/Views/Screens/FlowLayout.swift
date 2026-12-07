import SwiftUI

/// Simple wrap-content layout (for uploaded-doc pills, product chips and the
/// footer links, whose rows are centred).
struct FlowLayoutCompat<Content: View>: View {
    let spacing: CGFloat
    var centered = false
    @ViewBuilder var content: () -> Content
    var body: some View {
        FlowLayout(spacing: spacing, centered: centered) { content() }
    }
}

struct FlowLayout: Layout {
    let spacing: CGFloat
    var centered = false
    /// Centres each item in its row's height (CSS `align-items: center`).
    var centersInRow = false
    /// An item wider than the row takes the whole row, as a CSS flex item's max-content basis does, so the next item wraps.
    var widensWrappedItems = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for size in Self.measure(subviews, maxWidth: maxWidth, widensWrappedItems: widensWrappedItems) {
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth == .infinity ? x : maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = Self.measure(subviews, maxWidth: bounds.width, widensWrappedItems: widensWrappedItems)
        // The same rows `sizeThatFits` measured: a view moves down once the
        // row it would join runs past the width.
        var rows: [Range<Int>] = []
        var rowStart = 0
        var advance: CGFloat = 0
        for (index, size) in sizes.enumerated() {
            if advance + size.width > bounds.width, advance > 0 {
                rows.append(rowStart..<index)
                rowStart = index
                advance = 0
            }
            advance += size.width + spacing
        }
        if rowStart < sizes.count {
            rows.append(rowStart..<sizes.count)
        }
        var y = bounds.minY
        for row in rows {
            let rowWidth = sizes[row].reduce(CGFloat(0)) { $0 + $1.width } + spacing * CGFloat(row.count - 1)
            var x = bounds.minX + (centered ? max(0, (bounds.width - rowWidth) / 2) : 0)
            let rowHeight = sizes[row].reduce(CGFloat(0)) { max($0, $1.height) }
            for index in row {
                let size = sizes[index]
                let dy = centersInRow ? (rowHeight - size.height) / 2 : 0
                subviews[index].place(at: CGPoint(x: x, y: y + dy), anchor: .topLeading, proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += rowHeight + spacing
        }
    }

    private static func measure(_ subviews: Subviews, maxWidth: CGFloat, widensWrappedItems: Bool) -> [CGSize] {
        subviews.map { view in
            let ideal = view.sizeThatFits(.unspecified)
            guard ideal.width > maxWidth else { return ideal }
            let wrapped = view.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            return widensWrappedItems ? CGSize(width: maxWidth, height: wrapped.height) : wrapped
        }
    }
}
