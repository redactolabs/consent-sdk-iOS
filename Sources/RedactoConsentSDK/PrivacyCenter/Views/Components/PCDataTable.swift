import SwiftUI

struct PCDataTableColumn: Identifiable {
    let id: String
    let title: String
    let width: CGFloat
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
    @ViewBuilder let cell: (Row, PCDataTableColumn) -> Cell

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    ForEach(rows) { row in
                        rowView(row)
                    }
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

    private var header: some View {
        HStack(spacing: 0) {
            ForEach(columns) { column in
                Text(column.title)
                    .font(theme.font(size: 13, weight: .semibold))
                    .foregroundColor(theme.text)
                    .lineLimit(1)
                    .padding(14)
                    .frame(width: column.width, alignment: column.alignment)
            }
        }
        .background(theme.surface)
        .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .bottom)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func rowView(_ row: Row) -> some View {
        let cells = HStack(alignment: .center, spacing: 0) {
            ForEach(columns) { column in
                cell(row, column)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .frame(width: column.width, alignment: column.alignment)
            }
        }
        .overlay(Rectangle().fill(theme.border).frame(height: 1), alignment: .bottom)
        if let onRowTap {
            Button(action: { onRowTap(row) }) {
                cells.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            cells
        }
    }

    /// React's empty cell: a list glyph over "No Data".
    private var empty: some View {
        VStack(spacing: 8) {
            Image(systemName: "list.bullet.rectangle")
                .font(.system(size: 44, weight: .light))
                .foregroundColor(theme.textTertiary)
            Text(PCStrings.noData)
                .font(theme.font(size: 15, weight: .semibold))
                .foregroundColor(theme.text)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
}
