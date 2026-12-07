import SwiftUI

/// React's Privacy Center keeps a left-to-right base direction for Urdu,
/// Sindhi and Kashmiri unless its settings mirror the layout; iOS would take
/// each paragraph's direction from its first letter instead, so text mixing
/// the script with digits ("1 فعال", "دسمبر 7, 2026 • 4:56 PM") would read the
/// other way. A left-to-right mark in front gives the web's order.
enum PCBidi {
    /// Whether the Privacy Center's layout is mirrored (set where it applies it).
    static var layoutMirrored = false

    static func paragraph(_ text: String) -> String {
        guard !layoutMirrored, PrivacyCenterLanguagePolicy.isRightToLeft(PCStrings.currentLanguage) else { return text }
        return "\u{200E}" + text
    }

    /// The notice's language (its name, as the notice keeps it), set where it draws.
    static var noticeLanguage = ""

    /// The notice never mirrors, so in Urdu, Sindhi or Kashmiri every paragraph
    /// takes React's left-to-right base.
    static var noticeIsRightToLeft: Bool {
        PrivacyCenterLanguagePolicy.isRightToLeft(NoticeLanguageCodes.nameToBcp47[noticeLanguage] ?? noticeLanguage)
    }

    static func notice(_ text: String) -> String {
        noticeIsRightToLeft ? "\u{200E}" + text : text
    }

    static func notice(_ text: AttributedString) -> AttributedString {
        noticeIsRightToLeft ? AttributedString("\u{200E}") + text : text
    }
}

extension Text {
    /// A notice paragraph with React's left-to-right base in a right-to-left language.
    init(noticeParagraph text: String) { self.init(PCBidi.notice(text)) }
    init(noticeParagraph text: AttributedString) { self.init(PCBidi.notice(text)) }
}
