import SwiftUI
import UIKit

extension PrivacyCenterTheme {
    /// The space a CSS line box of `lineHeight` × `size` leaves between two
    /// lines of this theme's text: SwiftUI stacks lines by the face's ascender
    /// plus descender, so the rest of the box goes between them. Below 0 when
    /// the CSS box is tighter than the face, as with `line-height: 1`.
    func lineGap(size: CGFloat, lineHeight: CGFloat) -> CGFloat {
        let face = uiFont(size: size)
        return size * textScale * lineHeight - (face.ascender - face.descender)
    }
}

extension View {
    /// Text in the theme's font on React's CSS line box: `lineHeight` × `size`
    /// per line, with half the extra above the first line and below the last.
    func pcText(_ theme: PrivacyCenterTheme, size: CGFloat, weight: Font.Weight = .regular, lineHeight: CGFloat) -> some View {
        let gap = theme.lineGap(size: size, lineHeight: lineHeight)
        return font(theme.font(size: size, weight: weight))
            .lineSpacing(max(0, gap))
            .padding(.vertical, gap / 2)
    }
}
