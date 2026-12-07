import SwiftUI
import UIKit

public enum PrivacyCenterThemeMode: String, Sendable, Equatable {
    case light, dark
}

public struct PrivacyCenterTheme: Sendable, Equatable {
    public let mode: PrivacyCenterThemeMode
    public let background: Color
    public let surface: Color
    public let surfaceElevated: Color
    public let text: Color
    public let textSecondary: Color
    public let textTertiary: Color
    public let border: Color
    public var primary: Color
    public var primaryText: Color
    public var primarySoft: Color
    public let error: Color
    public let success: Color
    public let warning: Color
    public var info: Color
    public let badgeSuccessBg: Color
    public let badgeSuccessText: Color
    public let badgeErrorBg: Color
    public let badgeErrorText: Color
    public let badgeWarningBg: Color
    public let badgeWarningText: Color
    public let badgeInfoBg: Color
    public let badgeInfoText: Color
    public let badgeSecondaryBg: Color
    public let badgeSecondaryText: Color
    /// Classic or glass (React `settings.theme`, now `branding.style`).
    public var appearance: AppearanceStyle = .classic
    /// The settings' accent colour, which links take; nil uses the primary.
    public var accent: Color?
    /// The organisation's font family, resolved to one installed on the
    /// device; nil draws React's default, Inter.
    public var fontFamily: String?
    /// The settings' corner radius, which scales every built-in radius; nil
    /// keeps them.
    public var cornerRadius: CGFloat?
    public var textScale: CGFloat = 1

    public var isGlass: Bool { appearance == .glass }
    public var link: Color { accent ?? primary }
    /// Cards and panels: glass rounds them further (GLASS_RADIUS.panel).
    public var panelRadius: CGFloat {
        cornerRadius.map { ($0 * 1.4).rounded() } ?? (isGlass ? GlassPalette.Radius.panel : 12)
    }
    public var controlRadius: CGFloat {
        cornerRadius.map { ($0 * 0.7).rounded() } ?? (isGlass ? GlassPalette.Radius.control : 7)
    }
    public var buttonRadius: CGFloat { cornerRadius ?? (isGlass ? GlassPalette.Radius.pill : 7) }

    /// The Privacy Center's text at `size`, in the organisation's font when it
    /// set one, otherwise React's Inter.
    public func font(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        fixedFont(size: size * textScale, weight: weight)
    }

    /// `font(size:)` without the text scale, for text inside a fixed-size mark such as an avatar.
    func fixedFont(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        guard let fontFamily, fontFamily != PCInterFont.family else {
            return PCInterFont.isAvailable ? PCInterFont.font(size: size, weight: weight) : .system(size: size, weight: weight)
        }
        return Font.custom(fontFamily, fixedSize: size).weight(weight)
    }

    /// The face `font(size:)` draws, at the same weight, for its line metrics and widths.
    func uiFont(size: CGFloat, weight: Font.Weight = .regular) -> UIFont {
        let scaled = size * textScale
        let uiWeight = Self.uiFontWeight(weight)
        guard let fontFamily, fontFamily != PCInterFont.family else {
            return PCInterFont.isAvailable ? PCInterFont.ctFont(size: scaled, weight: weight) as UIFont : .systemFont(ofSize: scaled, weight: uiWeight)
        }
        let descriptor = UIFontDescriptor(fontAttributes: [
            .family: fontFamily,
            .traits: [UIFontDescriptor.TraitKey.weight: uiWeight],
        ])
        return UIFont(descriptor: descriptor, size: scaled)
    }

    /// UIKit's weight for SwiftUI's.
    static func uiFontWeight(_ weight: Font.Weight) -> UIFont.Weight {
        switch weight {
        case .ultraLight: return .ultraLight
        case .thin: return .thin
        case .light: return .light
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        case .black: return .black
        default: return .regular
        }
    }

    /// The widest single word of `texts`: a CSS auto table's narrowest column.
    func widestWord(_ texts: [String], size: CGFloat, weight: Font.Weight = .regular) -> CGFloat {
        let font = uiFont(size: size, weight: weight)
        return texts
            .flatMap { $0.split(separator: " ") }
            .map { (String($0) as NSString).size(withAttributes: [.font: font]).width }
            .max()
            .map { ceil($0) } ?? 0
    }

    func scaled(for dynamicTypeSize: DynamicTypeSize) -> PrivacyCenterTheme {
        var theme = self
        let traits = UITraitCollection(preferredContentSizeCategory: dynamicTypeSize.pcContentSizeCategory)
        theme.textScale = UIFontMetrics(forTextStyle: .body).scaledValue(for: 17, compatibleWith: traits) / 17
        return theme
    }
    /// A frosted fill on glass, the plain surface on classic.
    public var panelFill: AnyShapeStyle { isGlass ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(surface) }

    public static let light = PrivacyCenterTheme(
        mode: .light,
        background: Color(hex: "#ffffff"),
        surface: Color(hex: "#f9fafb"),
        surfaceElevated: Color(hex: "#ffffff"),
        text: Color(hex: "#111827"),
        textSecondary: Color(hex: "#6b7280"),
        textTertiary: Color(hex: "#9ca3af"),
        border: Color(hex: "#e5e7eb"),
        primary: Color(hex: "#3b82f6"),
        primaryText: Color(hex: "#ffffff"),
        primarySoft: Color(hex: "#eaf1ff"),
        error: Color(hex: "#ef4444"),
        success: Color(hex: "#10B981"),
        warning: Color(hex: "#F59E0B"),
        info: Color(hex: "#3b82f6"),
        badgeSuccessBg: Color(hex: "#d1fae5"),
        badgeSuccessText: Color(hex: "#059669"),
        badgeErrorBg: Color(hex: "#fee2e2"),
        badgeErrorText: Color(hex: "#DC2626"),
        badgeWarningBg: Color(hex: "#fef3c7"),
        badgeWarningText: Color(hex: "#92400e"),
        badgeInfoBg: Color(hex: "#dbeafe"),
        badgeInfoText: Color(hex: "#1d4ed8"),
        badgeSecondaryBg: Color(hex: "#f3f4f6"),
        badgeSecondaryText: Color(hex: "#374151")
    )

    public static let dark = PrivacyCenterTheme(
        mode: .dark,
        background: Color(hex: "#1a1a2e"),
        surface: Color(hex: "#16213e"),
        surfaceElevated: Color(hex: "#1e2a4a"),
        text: Color(hex: "#e2e8f0"),
        textSecondary: Color(hex: "#94a3b8"),
        textTertiary: Color(hex: "#64748b"),
        border: Color(hex: "#334155"),
        primary: Color(hex: "#4f87ff"),
        primaryText: Color(hex: "#ffffff"),
        primarySoft: Color(hex: "#1e3a8a").opacity(0.4),
        error: Color(hex: "#f87171"),
        success: Color(hex: "#34d399"),
        warning: Color(hex: "#fbbf24"),
        info: Color(hex: "#60a5fa"),
        badgeSuccessBg: Color(hex: "#10B981").opacity(0.18),
        badgeSuccessText: Color(hex: "#34d399"),
        badgeErrorBg: Color(hex: "#DC2626").opacity(0.18),
        badgeErrorText: Color(hex: "#f87171"),
        badgeWarningBg: Color(hex: "#F59E0B").opacity(0.18),
        badgeWarningText: Color(hex: "#fbbf24"),
        badgeInfoBg: Color(hex: "#3b82f6").opacity(0.18),
        badgeInfoText: Color(hex: "#60a5fa"),
        badgeSecondaryBg: Color(hex: "#334155").opacity(0.6),
        badgeSecondaryText: Color(hex: "#cbd5e1")
    )

    public static func from(mode: PrivacyCenterThemeMode) -> PrivacyCenterTheme {
        mode == .dark ? .dark : .light
    }

    /// Workspace branding over the defaults (React applyBrandingTheme). The
    /// branding palette is built for a light surface, so on dark only the
    /// identity colours (primary, status hues) apply; its surface, text and
    /// border would turn a dark Privacy Center white.
    public static func from(
        mode: PrivacyCenterThemeMode,
        branding: OrgBrandingTheme?,
        appearance: AppearanceStyle = .classic
    ) -> PrivacyCenterTheme {
        let base = from(mode: mode)
        func pick(_ raw: String?, _ fallback: Color) -> Color {
            AppearanceColor.parse(raw)?.color ?? fallback
        }
        let surfaces = mode == .light ? branding : nil
        let primary = pick(branding?.primary, base.primary)
        let primaryRGBA = AppearanceColor.parse(branding?.primary)
        var theme = PrivacyCenterTheme(
            mode: mode,
            background: pick(surfaces?.surface, base.background),
            surface: base.surface,
            surfaceElevated: pick(surfaces?.surface, base.surfaceElevated),
            text: pick(surfaces?.text, base.text),
            textSecondary: pick(surfaces?.textMuted, base.textSecondary),
            textTertiary: base.textTertiary,
            border: pick(surfaces?.border, base.border),
            primary: primary,
            primaryText: pick(branding?.primaryContrast, base.primaryText),
            primarySoft: primaryRGBA.map { AppearanceColor.withAlpha($0, mode == .light ? 0.1 : 0.25).color } ?? base.primarySoft,
            error: pick(branding?.danger, base.error),
            success: pick(branding?.success, base.success),
            warning: pick(branding?.warning, base.warning),
            info: primaryRGBA == nil ? base.info : primary,
            badgeSuccessBg: base.badgeSuccessBg,
            badgeSuccessText: base.badgeSuccessText,
            badgeErrorBg: base.badgeErrorBg,
            badgeErrorText: base.badgeErrorText,
            badgeWarningBg: base.badgeWarningBg,
            badgeWarningText: base.badgeWarningText,
            badgeInfoBg: base.badgeInfoBg,
            badgeInfoText: base.badgeInfoText,
            badgeSecondaryBg: base.badgeSecondaryBg,
            badgeSecondaryText: base.badgeSecondaryText
        )
        theme.appearance = appearance
        return theme
    }

    /// The published settings over workspace branding (React
    /// `settingsThemeVars`): their colours once they stop inheriting them, the
    /// font, and one corner radius that scales the rest. Defaults change
    /// nothing. The workspace's own font applies first, resolved through the
    /// catalogue the notice uses.
    func applying(
        _ settings: PrivacyCenterBrandingSettings,
        workspaceFont: String?,
        resolveFont: (String) -> String? = PrivacyCenterTheme.installedFont
    ) -> PrivacyCenterTheme {
        var theme = self
        theme.appearance = settings.style
        if let font = workspaceFont?.trimmingCharacters(in: .whitespacesAndNewlines), !font.isEmpty {
            theme.fontFamily = resolveFont(font)
        }
        if !settings.inheritFont, let font = settings.fontFamily, let resolved = resolveFont(font) {
            theme.fontFamily = resolved
        }
        if !settings.inheritColors, let raw = settings.primaryColor, let primary = AppearanceColor.parse(raw) {
            theme.primary = primary.color
            theme.info = primary.color
            theme.primaryText = AppearanceColor.parse(PrivacyCenterBrandColors.contrastText(raw))?.color ?? theme.primaryText
            theme.primarySoft = AppearanceColor.withAlpha(primary, mode == .light ? 0.1 : 0.25).color
        }
        if !settings.inheritColors, let raw = settings.accentColor, let accent = AppearanceColor.parse(raw) {
            theme.accent = accent.color
        }
        theme.cornerRadius = settings.cornerRadius.map { CGFloat($0) }
        return theme
    }

    /// A family from the font catalogue, as installed on this device.
    static func installedFont(_ family: String) -> String? {
        // The bundled Inter counts as installed once registered.
        _ = PCInterFont.isAvailable
        return NoticeFontResolver.resolve(hostFont: nil, noticeFont: family, installed: NoticeFontResolver.installedFamily)
    }
}

private struct PrivacyCenterThemeKey: EnvironmentKey {
    static let defaultValue: PrivacyCenterTheme = .light
}

public extension EnvironmentValues {
    var privacyCenterTheme: PrivacyCenterTheme {
        get { self[PrivacyCenterThemeKey.self] }
        set { self[PrivacyCenterThemeKey.self] = newValue }
    }
}

private extension DynamicTypeSize {
    var pcContentSizeCategory: UIContentSizeCategory {
        switch self {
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
