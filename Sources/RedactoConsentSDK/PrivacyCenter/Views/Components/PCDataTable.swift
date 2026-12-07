import SwiftUI

struct PCDataTableColumn: Identifiable {
    let id: String
    let title: String
    var alignment: Alignment = .leading
    /// A width the cell's text wraps at, as React's auto table squeezes a
    /// column to its widest word once the table is wider than the screen.
    var contentWidth: CGFloat? = nil
}

/// React's PCTable as a phone shows it: a bordered table with a grey header
/// row that scrolls sideways when its columns are wider than the screen. With
/// no rows it keeps the header and shows "No Data" under it.
struct PCDataTable<Row: Identifiable, Cell: View>: View {
    @Environment(\.privacyCenterTheme) private var theme
    let columns: [PCDataTableColumn]
    let rows: [Row]
    var onRowTap: ((Row) -> Void)? = nil
    /// React AdvancedTable's 320 px empty body (My Receipt); nil for PCTable's (Privacy Requests).
    var emptyMinHeight: CGFloat? = nil
    /// React's AdvancedTable (My Receipt): 10 by 12 px cells with 8 px more
    /// inside each, and 13 px medium headers. Otherwise PCTable's 14 px cells
    /// and semibold headers (Privacy Requests).
    var advanced = false
    @ViewBuilder let cell: (Row, PCDataTableColumn) -> Cell
    /// Each column's widest cell, padding included, while the table scrolls.
    @State private var columnWidths: [String: CGFloat] = [:]

    var body: some View {
        // React's empty state is a cell spanning every column, so it centres on
        // the whole table and scrolls with it.
        ViewThatFits(in: .horizontal) {
            gridWithEmpty(scrolls: false)
            ScrollView(.horizontal, showsIndicators: false) {
                // Every column pinned to its widest cell, as React's auto table
                // sizes a wider-than-screen table. Left to the Grid, the flexible
                // cells came out about 92 pt wider than their content in all
                // (My Receipt's Date and Time about 100 pt, not 57 and 55).
                gridWithEmpty(scrolls: true)
                    .onPreferenceChange(PCColumnWidthKey.self) { columnWidths = $0 }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.background)
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }

    private func gridWithEmpty(scrolls: Bool) -> some View {
        VStack(spacing: 0) {
            grid(scrolls: scrolls)
            if rows.isEmpty {
                empty
            }
        }
    }

    private func grid(scrolls: Bool) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ForEach(columns) { column in
                    Text(column.title)
                        .pcText(theme, size: 13, weight: advanced ? .medium : .semibold, lineHeight: 1.5)
                        .foregroundColor(theme.text)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, advanced ? 12 : 14)
                        .padding(.vertical, advanced ? 10 : 14)
                        .modifier(PCColumnFrame(id: column.id, alignment: column.alignment, width: scrolls ? columnWidths[column.id] : nil))
                        .background(theme.surface)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            divider
            ForEach(rows) { row in
                GridRow {
                    ForEach(columns) { column in
                        rowCell(row, column, scrolls: scrolls)
                    }
                }
                divider
            }
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(theme.border)
            .frame(height: 1)
            .gridCellUnsizedAxes(.horizontal)
    }

    @ViewBuilder
    private func rowCell(_ row: Row, _ column: PCDataTableColumn, scrolls: Bool) -> some View {
        let content = sizedCell(row, column)
            .padding(.horizontal, advanced ? 12 : 14)
            .padding(.vertical, advanced ? 18 : 14)
            .modifier(PCColumnFrame(id: column.id, alignment: column.alignment, width: scrolls ? columnWidths[column.id] : nil))
        if let onRowTap {
            Button { onRowTap(row) } label: {
                content.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            content
        }
    }

    @ViewBuilder
    private func sizedCell(_ row: Row, _ column: PCDataTableColumn) -> some View {
        if let width = column.contentWidth {
            cell(row, column)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: width, alignment: column.alignment)
        } else {
            cell(row, column).fixedSize(horizontal: true, vertical: false)
        }
    }

    /// React's empty cell: three grey bars over "No Data".
    private var empty: some View {
        VStack(spacing: 0) {
            PCNoDataGlyph()
                .foregroundColor(theme.textTertiary)
                .opacity(0.5)
                .padding(.bottom, 14)
                .accessibilityHidden(true)
            Text(PCStrings.noData)
                .pcText(theme, size: 15, weight: .semibold, lineHeight: 1.5)
                .foregroundColor(theme.textSecondary)
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity)
        // The cell's 40 px and PCEmpty's own 40 px.
        .padding(.vertical, 80)
        .frame(minHeight: emptyMinHeight)
    }
}

/// Reports a cell's own width for its column, then fills the column: to the
/// measured width while the table scrolls, otherwise as wide as the Grid gives.
private struct PCColumnFrame: ViewModifier {
    let id: String
    let alignment: Alignment
    let width: CGFloat?

    @ViewBuilder
    func body(content: Content) -> some View {
        let measured = content.background(
            GeometryReader { proxy in
                Color.clear.preference(key: PCColumnWidthKey.self, value: [id: proxy.size.width])
            }
        )
        if let width {
            measured.frame(width: width, alignment: alignment)
        } else {
            measured.frame(maxWidth: .infinity, alignment: alignment)
        }
    }
}

private struct PCColumnWidthKey: PreferenceKey {
    static let defaultValue: [String: CGFloat] = [:]
    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue()) { max($0, $1) }
    }
}

struct PCNoDataGlyph: View {
    var body: some View {
        VStack(spacing: 5.3) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 2.7).frame(width: 48, height: 10.7)
            }
        }
        .frame(width: 64, height: 64)
    }
}
