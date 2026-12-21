import Foundation

/// The notice-chrome choices, read straight off `active_config.appearance`.
///
/// They deliberately stay off `ResolvedNoticeAppearance`: the resolver's output
/// is pinned by `docs/appearance-fixtures.json`, the vectors every notice SDK
/// shares, and none of these keys appear there. Each one is absent-means-today,
/// so a flag is read as "anything but an explicit false" and a notice published
/// before the field existed draws exactly as it did.
struct NoticeChromeOptions: Equatable {
    let showsProductSection: Bool
    let showsDataElements: Bool
    /// Each data element answers on its own tick. Off, they are listed with no
    /// tick, and a purpose's tick grants every one of them: see
    /// `ProductConsent.tickGrant`.
    let showsDataElementControls: Bool
    /// Always `.comma` while the data elements keep their ticks.
    let dataElementLayout: DataElementLayout
    /// Of the purpose description and additional information.
    let descriptionLineSpacing: DescriptionLineSpacing
    let descriptionBlankLines: DescriptionBlankLines
    let descriptionPlacement: PurposeDescriptionPlacement
    let showsPurposeSectionHeading: Bool
    let controlPosition: NoticeControlPosition
    let headerAlign: NoticeHeaderAlign
    let showsTitle: Bool
    let showsAudioButton: Bool
    let showsLogo: Bool
    /// The privacy policy line runs on from the notice text instead of under it.
    let inlinesPolicyLink: Bool
    let privacyCenterAsText: Bool
    /// Draws the hint naming required purposes still owed. Off, the button's
    /// accessibility hint still carries it.
    let showsRequiredHint: Bool

    /// Each `host` value is the app's own choice from `ConsentSettings`, which
    /// wins over the served one.
    init(
        served: NoticeAppearance?,
        hostDataElementLayout: DataElementLayout? = nil,
        hostDescriptionLineSpacing: DescriptionLineSpacing? = nil,
        hostDescriptionBlankLines: DescriptionBlankLines? = nil
    ) {
        showsProductSection = served?.showProductSection != false
        showsDataElements = served?.showDataElements != false
        showsDataElementControls = served?.showDataElementControls != false
        dataElementLayout = showsDataElementControls
            ? .comma
            : hostDataElementLayout
                ?? served?.dataElementLayout.flatMap(DataElementLayout.init(rawValue:))
                ?? .comma
        descriptionLineSpacing = hostDescriptionLineSpacing
            ?? served?.descriptionLineSpacing.flatMap(DescriptionLineSpacing.init(rawValue:))
            ?? .normal
        descriptionBlankLines = hostDescriptionBlankLines
            ?? served?.descriptionBlankLines.flatMap(DescriptionBlankLines.init(rawValue:))
            ?? .full
        descriptionPlacement = served?.purposeDescription
            .flatMap(PurposeDescriptionPlacement.init(rawValue:)) ?? .always
        showsPurposeSectionHeading = served?.showPurposeSectionHeading != false
        controlPosition = served?.controlPosition == NoticeControlPosition.left.rawValue ? .left : .right
        headerAlign = served?.headerAlign == NoticeHeaderAlign.center.rawValue ? .center : .left
        showsTitle = served?.showTitle != false
        showsAudioButton = served?.showAudioButton != false
        showsLogo = served?.showLogo != false
        inlinesPolicyLink = served?.privacyPolicyInline == true
        privacyCenterAsText = served?.privacyCenterAsText == true
        showsRequiredHint = served?.showRequiredHint != false
    }

    var leadsWithControl: Bool { controlPosition == .left }

    var centresHeader: Bool { headerAlign == .center }

    /// With nothing but the controls left in the header, the padding sized for
    /// a masthead reads as dead space above the notice text. Unlike the web,
    /// a native notice draws no bundled mark, so a notice without a `logo_url`
    /// has no masthead either.
    func headerHoldsOnlyControls(hasLogo: Bool) -> Bool {
        !showsTitle && !(showsLogo && hasLogo)
    }
}

/// How data elements with no tick of their own are drawn: one comma-separated
/// line, or one bulleted line each.
public enum DataElementLayout: String {
    case comma
    case list
}

/// The line height of a purpose's description and additional information.
public enum DescriptionLineSpacing: String {
    case compact
    case normal
    case relaxed

    /// As a multiple of the font size; normal is the notice's own.
    var lineHeight: CGFloat {
        switch self {
        case .compact: return 1.25
        case .normal: return NoticeLineHeight.standard
        case .relaxed: return 1.75
        }
    }
}

/// What a blank line in a purpose's description or additional information
/// draws as: a whole line, half a line for each run of them, or nothing.
public enum DescriptionBlankLines: String {
    case full
    case half
    case hide
}

extension ActiveConfig {
    var privacyCenterAsText: Bool {
        NoticeChromeOptions(served: appearance).privacyCenterAsText
    }

    var showsPrivacyCenterEntry: Bool {
        privacyCenterAsText
            ? !(privacyCenterAnchorText ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            : !privacyCenterUrl.isEmpty
    }
}
