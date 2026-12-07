import SwiftUI

public struct PCSelectOption<Value: Hashable>: Identifiable {
    public let value: Value
    public let label: String

    public var id: Value { value }

    public init(value: Value, label: String) {
        self.value = value
        self.label = label
    }
}

/// A select whose list opens under the field, with the chosen row ticked.
/// `allOptionLabel` adds a first row that clears the selection ("All") and is
/// shown in place of the placeholder; the placeholder itself is never a row.
public struct PCSelect<Value: Hashable>: View {
    @Environment(\.privacyCenterTheme) private var theme
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.colorScheme) private var colorScheme

    @Binding var selection: Value?
    let options: [PCSelectOption<Value>]
    let placeholder: String
    let label: String?
    let leadingIcon: String?
    let allOptionLabel: String?
    let clearable: Bool
    let size: PCFieldSize
    /// React's own icon for the prefix, in place of `leadingIcon`.
    private var leadingGlyph: PCIconSpec?

    @State private var isOpen = false
    @State private var anchor = PCPresentationAnchor()

    public init(
        selection: Binding<Value?>,
        options: [PCSelectOption<Value>],
        placeholder: String,
        label: String? = nil,
        leadingIcon: String? = nil,
        allOptionLabel: String? = nil,
        clearable: Bool = false,
        size: PCFieldSize = .regular
    ) {
        self._selection = selection
        self.options = options
        self.placeholder = placeholder
        self.label = label
        self.leadingIcon = leadingIcon
        self.allOptionLabel = allOptionLabel
        self.clearable = clearable
        self.size = size
    }

    private var showsClear: Bool { clearable && selection != nil }

    /// Draws React's prefix icon instead of the SF Symbol.
    func leadingIcon(_ spec: PCIconSpec) -> PCSelect {
        var select = self
        select.leadingGlyph = spec
        return select
    }

    /// React's chevron and the 4 px gap before it.
    private static var chevronSize: CGFloat { 16 }
    private static var clearGap: CGFloat { 4 }

    private var selectedLabel: String? {
        if let value = selection, let opt = options.first(where: { $0.value == value }) {
            return opt.label
        }
        return allOptionLabel
    }

    private var rows: [PCSelectDropdownRow] {
        var result: [PCSelectDropdownRow] = []
        if let allOptionLabel {
            result.append(PCSelectDropdownRow(id: "all", label: allOptionLabel, isSelected: selection == nil) { selection = nil })
        }
        for (index, option) in options.enumerated() {
            let value = option.value
            result.append(PCSelectDropdownRow(id: "\(index)", label: option.label, isSelected: selection == value) { selection = value })
        }
        return result
    }

    public var body: some View {
        // React's `inputLabel`: 13 px medium on a 1.5 line, 4 px above the field.
        VStack(alignment: .leading, spacing: 4) {
            if let label {
                Text(label)
                    .pcText(theme, size: 13, weight: .medium, lineHeight: 1.5)
                    .foregroundColor(theme.text)
            }
            Button(action: open) {
                HStack(spacing: 0) {
                    // React's prefix keeps 6 px from the label.
                    if let leadingGlyph {
                        PCIcon(leadingGlyph)
                            .foregroundColor(theme.textSecondary)
                            .padding(.trailing, 6)
                    } else if let leadingIcon {
                        Image(systemName: leadingIcon)
                            .font(theme.font(size: 13, weight: .medium))
                            .foregroundColor(theme.textSecondary)
                            .padding(.trailing, 6)
                    }
                    Text(selectedLabel ?? placeholder)
                        .pcText(theme, size: size.fontSize, lineHeight: size.lineHeight)
                        .foregroundColor(selectedLabel == nil ? theme.textSecondary : theme.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if showsClear {
                        Color.clear.frame(width: 24, height: 16)
                            .padding(.trailing, Self.clearGap)
                    }
                    PCIcon(.chevronDown, size: Self.chevronSize)
                        .foregroundColor(theme.textSecondary)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .padding(.horizontal, size.horizontalPadding + PCFieldSize.borderWidth)
                .padding(.vertical, size.verticalPadding + PCFieldSize.borderWidth)
                .frame(minHeight: size.minHeight)
                .background(theme.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: theme.controlRadius)
                        .strokeBorder(theme.border, lineWidth: PCFieldSize.borderWidth)
                )
                .cornerRadius(theme.controlRadius)
                .contentShape(Rectangle())
                .background(PCPresentationAnchorView(anchor: anchor))
            }
            .buttonStyle(.plain)
            .accessibilityValue(selectedLabel ?? placeholder)
            .accessibilityHint(label ?? placeholder)
            .overlay(alignment: .trailing) {
                if showsClear {
                    Button(action: { selection = nil }) {
                        PCIcon(.x, size: 16)
                            .foregroundColor(theme.textSecondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, size.horizontalPadding + PCFieldSize.borderWidth + Self.chevronSize * theme.textScale + Self.clearGap)
                    .accessibilityLabel(PCStrings.clearSelection)
                    .accessibilityIdentifier("xmark")
                }
            }
        }
    }

    private func open() {
        let presented = PCSelectDropdownPresenter.present(
            from: anchor.view,
            rows: rows,
            overlay: PCOverlayEnvironment(theme: theme, layoutDirection: layoutDirection, colorScheme: colorScheme),
            onDismiss: { withAnimation(.easeOut(duration: 0.18)) { isOpen = false } }
        )
        if presented {
            withAnimation(.easeOut(duration: 0.18)) { isOpen = true }
        }
    }
}
