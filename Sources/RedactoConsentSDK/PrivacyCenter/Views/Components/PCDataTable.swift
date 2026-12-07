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

    var body: some View {
        // React's empty state is a cell spanning every column, so it centres on
        // the whole table and scrolls with it.
        ViewThatFits(in: .horizontal) {
            gridWithEmpty
            ScrollView(.horizontal, showsIndicators: false) {
                gridWithEmpty
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.background)
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }

    private var gridWithEmpty: some View {
        VStack(spacing: 0) {
            grid
            if rows.isEmpty {
                empty
            }
        }
    }

    private var grid: some View {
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
                        .frame(maxWidth: .infinity, alignment: column.alignment)
                        .background(theme.surface)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            divider
            ForEach(rows) { row in
                GridRow {
                    ForEach(columns) { column in
                        rowCell(row, column)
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
    private func rowCell(_ row: Row, _ column: PCDataTableColumn) -> some View {
        let content = sizedCell(row, column)
            .padding(.horizontal, advanced ? 12 : 14)
            .padding(.vertical, advanced ? 18 : 14)
            .frame(maxWidth: .infinity, alignment: column.alignment)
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
