import SwiftUI

/// React's line boxes and border for the field sizes (`pcStyles.input`,
/// `inputSm` and the Consent Manager toolbar).
extension PCFieldSize {
    /// The text's CSS line height: inherited 1.5, or the toolbar's 1.25.
    var lineHeight: CGFloat { self == .toolbar ? 1.25 : 1.5 }

    /// React's 1px border, which sits outside the padding.
    static let borderWidth: CGFloat = 1
}
