import CoreText
import SwiftUI
import UIKit

/// Inter, the font React's Privacy Center loads by default, from the SDK's
/// bundled variable font. React's Google Fonts copy is fixed at the text
/// optical size, so every size here is drawn at opsz 14, as React draws it.
enum PCInterFont {
    static let family = "Inter"

    /// The `wght` and `opsz` variation axes.
    private static let weightAxis = 0x7767_6874
    private static let opticalSizeAxis = 0x6F70_737A
    private static let opticalSize = 14

    /// Registers the bundled font for this process, once.
    static let isAvailable: Bool = {
        if UIFont.familyNames.contains(family) { return true }
        guard let url = SDKResources.bundle.url(forResource: "InterVariable", withExtension: "ttf") else { return false }
        return CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) || UIFont.familyNames.contains(family)
    }()

    static func font(size: CGFloat, weight: Font.Weight) -> Font {
        Font(ctFont(size: size, weight: weight))
    }

    static func ctFont(size: CGFloat, weight: Font.Weight) -> CTFont {
        _ = isAvailable
        let variation: [Int: Int] = [weightAxis: cssWeight(weight), opticalSizeAxis: opticalSize]
        let attributes: [CFString: Any] = [
            kCTFontFamilyNameAttribute: family,
            kCTFontVariationAttribute: variation,
        ]
        return CTFontCreateWithFontDescriptor(CTFontDescriptorCreateWithAttributes(attributes as CFDictionary), size, nil)
    }

    /// CSS's numeric weight for SwiftUI's named one.
    static func cssWeight(_ weight: Font.Weight) -> Int {
        switch weight {
        case .ultraLight: return 200
        case .thin: return 100
        case .light: return 300
        case .medium: return 500
        case .semibold: return 600
        case .bold: return 700
        case .heavy: return 800
        case .black: return 900
        default: return 400
        }
    }
}
