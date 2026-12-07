import SwiftUI

struct ProductSectionView<Rows: View>: View {
    let name: String
    let isRequired: Bool
    let summary: ProductSectionSummary
    let collapsed: Bool
    let locked: Bool
    let settings: ConsentSettings?
    let accentColor: String
    var selectionControl: SelectionControlType = .checkbox
    var controlPosition: NoticeControlPosition = .right
    let onToggleCollapse: () -> Void
    let onSelect: (Bool) -> Void
    @ViewBuilder let rows: () -> Rows

    @Environment(\.noticeTheme) private var environmentTheme

    private var theme: NoticeTheme { environmentTheme ?? .classic }

    private var selectLabel: String {
        summary.requiredOnly
            ? ProductSectionCopy.toggleRequired(name, summary.purposeCount)
            : ProductSectionCopy.toggleSelection(name, summary.purposeCount)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(theme.isGlass
                    ? (theme.isPhone ? EdgeInsets(top: 14, leading: 10, bottom: 10, trailing: 14)
                        : EdgeInsets(top: 16, leading: 12, bottom: 10, trailing: 16))
                    : EdgeInsets(top: 0, leading: 0, bottom: 8, trailing: 0))
            if !collapsed {
                VStack(spacing: theme.isGlass ? 0 : 10) {
                    rows()
                }
                .padding(.leading, theme.isGlass ? 12 : 18)
                .padding(.bottom, theme.isGlass ? 0 : 14)
            }
        }
    }

    /// The whole row opens the section, the gap beside a short name included;
    /// only the control answers for the purposes.
    private var header: some View {
        let leading = controlPosition == .left
        return HStack(alignment: .center, spacing: 12) {
            if leading { control }
            Button(action: onToggleCollapse) {
                HStack(alignment: .center, spacing: 12) {
                    if !leading { chevron }

                    (Text(noticeParagraph: name) + (isRequired ? Text(" *").foregroundColor(.red) : Text("")))
                        .noticeFont(size: theme.size(.optionTitle), weight: theme.sectionTitleWeight, lineBox: true, tracking: NoticeTracking.react)
                        .foregroundColor(theme.heading)
                        .multilineTextAlignment(.leading)

                    if leading { chevron }

                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(collapsed ? ProductSectionCopy.expand(name) : ProductSectionCopy.collapse(name))
            .accessibilityAddTraits(.isHeader)

            if !leading { control }
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(theme.heading)
            .rotationEffect(.degrees(collapsed ? 0 : 90))
            // React's 7 x 12 chevron with a 5 px margin before it; the name's line box sets the row height.
            .frame(width: 7, height: 12)
            .padding(.leading, 5)
    }

    private var control: some View {
        SelectionControlView(
            control: selectionControl,
            checked: summary.allSelected,
            indeterminate: summary.mixed,
            locked: locked,
            level: .product,
            label: selectLabel,
            lockedLabel: ProductSectionCopy.settled(name),
            accentColor: accentColor,
            onSelect: onSelect
        )
    }
}
