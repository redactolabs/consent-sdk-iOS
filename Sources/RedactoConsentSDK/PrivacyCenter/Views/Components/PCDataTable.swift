import SwiftUI

struct PCDataTableColumn: Identifiable {
    let id: String
    let title: String
    var alignment: Alignment = .leading
}

/// React's PCTable as a phone shows it: a bordered table with a grey header
/// row that scrolls sideways when its columns are wider than the screen. With
/// no rows it keeps the header and shows "No Data" under it.
struct PCDataTable<Row: Identifiable, Cell: View>: View {
    @Environment(\.privacyCenterTheme) private var theme
    let columns: [PCDataTableColumn]
    let rows: [Row]
    var onRowTap: ((Row) -> Void)? = nil
    var emptyMinHeight: CGFloat? = nil
    @ViewBuilder let cell: (Row, PCDataTableColumn) -> Cell

    var body: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                grid
                ScrollView(.horizontal, showsIndicators: false) {
                    grid
                }
            }
            if rows.isEmpty {
                empty
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.background)
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }

    private var grid: some View {
        Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ForEach(columns) { column in
                    Text(column.title)
                        .font(theme.font(size: 13, weight: .semibold))
                        .foregroundColor(theme.text)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(14)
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
        let content = cell(row, column)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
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

    /// React's empty cell: three grey bars over "No Data".
    private var empty: some View {
        VStack(spacing: 0) {
            PCNoDataGlyph()
                .foregroundColor(theme.textTertiary)
                .opacity(0.5)
                .padding(.bottom, 14)
                .accessibilityHidden(true)
            Text(PCStrings.noData)
                .font(theme.font(size: 15, weight: .semibold))
                .foregroundColor(theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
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
