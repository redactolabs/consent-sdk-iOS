import SwiftUI

/// The notice's language chip. It opens React's small list just under the
/// chip, lined up with its trailing edge, with the current language on a
/// shaded row in semibold. The list sits in a layer over the whole window,
/// so the notice's card never clips it.
struct LanguageSelectorView: View {
    let languages: [String]
    @Binding var selectedLanguage: String
    @Binding var isDropdownOpen: Bool
    let settings: ConsentSettings?
    /// How a language is named in the chip and the menu.
    var label: (String) -> String = { $0 }
    /// The modal notice's themed chip; nil keeps the settings-driven look.
    var chip: NoticeChipPaint?
    /// The modal notice's themed list; nil takes the chip's colours.
    var menu: NoticeLanguageMenuPaint?
    var fontSize: CGFloat = 13
    var isPhone = true

    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.noticeTheme) private var noticeTheme
    @Environment(\.noticeFontFamily) private var noticeFontFamily
    @Environment(\.noticeTextScale) private var noticeTextScale
    @State private var anchor = PCPresentationAnchor()

    private var buttonBg: Color {
        if let chip { return chip.background }
        if let bg = settings?.button?.language?.backgroundColor {
            return Color(hex: bg)
        }
        return Color(hex: "#f2f4f7")
    }

    private var buttonText: Color {
        if let chip { return chip.foreground }
        if let tc = settings?.button?.language?.textColor {
            return Color(hex: tc)
        }
        return Color(hex: "#344054")
    }

    private var borderColor: Color { chip?.border ?? Color(hex: "#d0d5dd") }
    private var radius: CGFloat { chip?.radius ?? 6 }

    private var menuPaint: NoticeLanguageMenuPaint {
        if let menu { return menu }
        let language = settings?.button?.language
        return NoticeLanguageMenuPaint(
            background: buttonBg,
            foreground: buttonText,
            border: borderColor,
            selectedBackground: language?.selectedBackgroundColor.map { Color(hex: $0) } ?? Color(hex: "#f3f4f6"),
            selectedForeground: language?.selectedTextColor.map { Color(hex: $0) } ?? Color(hex: "#344054"),
            divider: Color(hex: "#e5e7eb")
        )
    }

    var body: some View {
        Button(action: handleOpen) {
            // React's `topRight`: the label on a 1.5 line (0.2 px tracking), 5 + 4 px, then a 16 px chevron.
            HStack(spacing: 0) {
                Text(label(selectedLanguage))
                    .noticeFont(size: fontSize, weight: chip == nil ? .medium : .regular, lineHeight: 1.5, lineBox: chip != nil, tracking: NoticeTracking.react)
                    .foregroundColor(buttonText)
                    .lineLimit(1)

                NoticeStrokeIcon(d: "M4 6l4 4 4-4", viewBox: 16, size: 16)
                    .foregroundColor(buttonText)
                    .padding(.leading, chip == nil ? 4 : 9)
            }
            .padding(.horizontal, chip == nil ? 10 : (isPhone ? 6 : 9))
            .padding(.vertical, chip == nil ? 6 : 3)
            .padding(chip == nil ? 0 : 1)
            .frame(minHeight: chip?.height)
            .background(buttonBg)
            .cornerRadius(radius)
            .overlay(
                RoundedRectangle(cornerRadius: radius)
                    .stroke(borderColor, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(PCPresentationAnchorView(anchor: anchor))
        .accessibilityLabel(NoticeCopy.languageChip(label(selectedLanguage)))
        .accessibilityAddTraits(isDropdownOpen ? .isSelected : [])
    }

    private func handleOpen() {
        let selection = $selectedLanguage
        let current = selectedLanguage
        let rows = languages.map { NoticeLanguageMenuRow(code: $0, label: label($0)) }
        let paint = menuPaint
        let size = fontSize
        let phone = isPhone
        let openBinding = $isDropdownOpen
        let presented = PCAnchoredDropdown.present(
            from: anchor.view,
            edge: .trailing,
            environment: overlayEnvironment,
            onDismiss: { openBinding.wrappedValue = false }
        ) { _, close in
            NoticeLanguageMenu(rows: rows, selected: current, paint: paint, fontSize: size, isPhone: phone) { code in
                close()
                if code != current { selection.wrappedValue = code }
            }
        }
        if presented {
            isDropdownOpen = true
        }
    }

    private var overlayEnvironment: (AnyView) -> AnyView {
        let direction = layoutDirection
        let scheme = colorScheme
        let typeSize = dynamicTypeSize
        let theme = noticeTheme
        let family = noticeFontFamily
        let scale = noticeTextScale
        return { view in
            AnyView(
                view
                    .environment(\.layoutDirection, direction)
                    .environment(\.colorScheme, scheme)
                    .environment(\.dynamicTypeSize, typeSize)
                    .environment(\.noticeTheme, theme)
                    .environment(\.noticeFontFamily, family)
                    .environment(\.noticeTextScale, scale)
            )
        }
    }
}

struct NoticeLanguageMenuRow: Identifiable {
    let code: String
    let label: String
    var id: String { code }
}

/// React's `languageDropdown`: a list as wide as its longest language, at
/// most 200pt tall, with a hairline under every row.
struct NoticeLanguageMenu: View {
    let rows: [NoticeLanguageMenuRow]
    let selected: String
    let paint: NoticeLanguageMenuPaint
    let fontSize: CGFloat
    let isPhone: Bool
    let onSelect: (String) -> Void

    private static let maxHeight: CGFloat = 200
    private static let radius: CGFloat = 4

    var body: some View {
        NoticeLanguageMenuFrame(maxHeight: Self.maxHeight) {
            ViewThatFits(in: .vertical) {
                list
                ScrollView { list }
            }
        }
        .background(paint.background)
        .clipShape(RoundedRectangle(cornerRadius: Self.radius))
        .overlay(RoundedRectangle(cornerRadius: Self.radius).stroke(paint.border, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.1), radius: 2, x: 0, y: 2)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(rows) { row in
                rowButton(row)
            }
        }
    }

    private func rowButton(_ row: NoticeLanguageMenuRow) -> some View {
        let isSelected = row.code == selected
        return Button(action: { onSelect(row.code) }) {
            Text(row.label)
                .noticeFont(size: fontSize, weight: isSelected ? .semibold : .regular)
                .foregroundColor(isSelected ? paint.selectedForeground : paint.foreground)
                .lineLimit(1)
                .padding(.horizontal, isPhone ? 10 : 12)
                .padding(.vertical, isPhone ? 6 : 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(isSelected ? paint.selectedBackground : paint.background)
                .overlay(Rectangle().fill(paint.divider).frame(height: 1), alignment: .bottom)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(NoticeCopy.languageOption(row.label))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Sizes the list to its rows, up to `maxHeight`; past that the rows scroll.
private struct NoticeLanguageMenuFrame: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let ideal = content.sizeThatFits(.unspecified)
        return CGSize(width: ideal.width, height: min(ideal.height, maxHeight, proposal.height ?? .infinity))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}
