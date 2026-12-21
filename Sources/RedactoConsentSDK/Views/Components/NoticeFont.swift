import SwiftUI

private struct NoticeFontFamilyKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    var noticeFontFamily: String? {
        get { self[NoticeFontFamilyKey.self] }
        set { self[NoticeFontFamilyKey.self] = newValue }
    }
}

private struct NoticeFontModifier: ViewModifier {
    @Environment(\.noticeFontFamily) private var family
    @Environment(\.noticeTextScale) private var scale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let size: CGFloat
    let weight: Font.Weight
    let lineHeight: CGFloat
    let lineBox: Bool
    let tracking: CGFloat

    func body(content: Content) -> some View {
        let scaled = noticeScaledSize(size, scale: scale, dynamicTypeSize: dynamicTypeSize)
        let gap = noticeLineGap(scaled, family: family, lineHeight: lineHeight)
        content
            .font(NoticeFontResolver.font(family: family, size: scaled, weight: weight))
            .lineSpacing(gap)
            .tracking(tracking)
            .padding(.vertical, lineBox ? gap / 2 : 0)
    }
}

/// `size` as `noticeFont` draws it: scaled by the notice's text scale and
/// rounded to one decimal place, as the web SDK rounds its scaled px sizes,
/// then grown with Dynamic Type.
func noticeScaledSize(_ size: CGFloat, scale: CGFloat, dynamicTypeSize: DynamicTypeSize) -> CGFloat {
    (size * scale * 10).rounded() / 10 * NoticeDynamicType.factor(dynamicTypeSize)
}

extension View {
    /// The notice's text style. With `lineBox`, the text also takes the half
    /// gap above its first line and below its last that a CSS line box has.
    func noticeFont(
        size: CGFloat,
        weight: Font.Weight = .regular,
        lineHeight: CGFloat = NoticeLineHeight.standard,
        lineBox: Bool = false,
        tracking: CGFloat = 0
    ) -> some View {
        modifier(NoticeFontModifier(size: size, weight: weight, lineHeight: lineHeight, lineBox: lineBox, tracking: tracking))
    }
}

/// React's `letterSpacing: 0.2px` on the title, headings, purpose text, chip and buttons.
enum NoticeTracking {
    static let react: CGFloat = 0.2
}

/// The web SDK's CSS line heights, as multiples of the font size.
enum NoticeLineHeight {
    /// Notice text: 150%, so 14px text sits on 21px lines.
    static let standard: CGFloat = 1.5
    /// The footer (privacy centre, grievance and DPO lines).
    static let footer: CGFloat = 1.4
    /// The confirm hint: 13px text on 18px lines.
    static let confirmHint: CGFloat = 18.0 / 13.0
}

/// The space a CSS line box of `lineHeight` × `size` leaves between two lines:
/// SwiftUI stacks lines by the face's ascender plus descender, so the rest of
/// the box goes between them, inside a paragraph and between one-line items.
func noticeLineGap(_ size: CGFloat, family: String?, lineHeight: CGFloat = NoticeLineHeight.standard) -> CGFloat {
    let face = family.map { UIFont(descriptor: UIFontDescriptor(fontAttributes: [.family: $0]), size: size) }
        ?? .systemFont(ofSize: size)
    return max(0, size * lineHeight - (face.ascender - face.descender))
}

/// The user's text-size setting. At the default size the factor is exactly 1, so
/// the notice measures as the web SDK's does; a larger setting grows it along
/// iOS's body-text curve, capped where the card and its buttons still work.
enum NoticeDynamicType {
    static let maxFactor: CGFloat = 2

    static func factor(_ size: DynamicTypeSize) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: category(size))
        let body = UIFontMetrics(forTextStyle: .body).scaledValue(for: 17, compatibleWith: traits)
        return min(maxFactor, body / 17)
    }

    static func category(_ size: DynamicTypeSize) -> UIContentSizeCategory {
        switch size {
        case .xSmall: return .extraSmall
        case .small: return .small
        case .medium: return .medium
        case .large: return .large
        case .xLarge: return .extraLarge
        case .xxLarge: return .extraExtraLarge
        case .xxxLarge: return .extraExtraExtraLarge
        case .accessibility1: return .accessibilityMedium
        case .accessibility2: return .accessibilityLarge
        case .accessibility3: return .accessibilityExtraLarge
        case .accessibility4: return .accessibilityExtraExtraLarge
        case .accessibility5: return .accessibilityExtraExtraExtraLarge
        @unknown default: return .large
        }
    }
}
