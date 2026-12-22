import SwiftUI

public struct PCAvatar: View {
    @Environment(\.privacyCenterTheme) private var theme
    let initial: String
    let size: CGFloat
    private var style: Style = .soft

    enum Style {
        case soft
        case solid
    }

    public init(initial: String, size: CGFloat = 36) {
        self.initial = initial
        self.size = size
    }

    /// `solid` is the Android PCAvatar's INFO disc: the brand colour with text on it.
    init(initial: String, size: CGFloat, style: Style) {
        self.initial = initial
        self.size = size
        self.style = style
    }

    public var body: some View {
        Circle()
            .fill(style == .solid ? theme.info : theme.primarySoft)
            .frame(width: size, height: size)
            .overlay(
                Text(initial.uppercased())
                    // The circle keeps its size at every text size, so its letter does too.
                    .font(theme.fixedFont(size: style == .solid ? solidFontSize : size * 0.42, weight: .semibold))
                    .foregroundColor(style == .solid ? theme.primaryText : theme.primary)
            )
    }

    /// React's avatar text: 12px at `sm` (24), 13px at `md` (32), 15px at `lg` (48).
    private var solidFontSize: CGFloat {
        if size <= 24 { return 12 }
        if size <= 32 { return 13 }
        return 15
    }

    /// The account avatar's letter, as React's UserMenu draws it: the first
    /// letter of the signed-in contact's handle, else the brand's initials.
    static func accountInitial(contact: String?, orgUserId: String?, brand: String) -> String {
        if let contact = displayContact(contact, orgUserId: orgUserId) {
            let initials = initials(fromContact: contact)
            if let first = initials.first, initials != "?" { return String(first) }
        }
        return brandInitials(brand)
    }

    /// The contact line of the account menu, as React's UserMenu shows it: the
    /// signed-in contact, which falls back to the `org_user_id` when the token
    /// carries no email or mobile. Shown even when it is that ID, so an
    /// ID-only person sees it above "User ID: …" too, as on React and Android.
    static func menuContact(_ contact: String?) -> String? {
        (contact?.trimmingCharacters(in: .whitespacesAndNewlines)).pcNonEmpty
    }

    /// The contact the account letter is taken from. An `org_user_id`
    /// that is only an opaque id (a UUID) is left out, so it never reads as
    /// "0"; one that is an email or a mobile number is the person's contact.
    static func displayContact(_ contact: String?, orgUserId: String?) -> String? {
        guard let contact = (contact?.trimmingCharacters(in: .whitespacesAndNewlines)).pcNonEmpty else { return nil }
        let trimmedOrgUserId = orgUserId?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard contact == trimmedOrgUserId else { return contact }
        let isPhone = contact.allSatisfy { $0.isNumber || $0 == "+" || $0 == " " || $0 == "-" }
        return contact.contains("@") || isPhone ? contact : nil
    }

    /// React PCAvatar `getInitials`: the first letter of each of the first
    /// two words.
    static func brandInitials(_ name: String) -> String {
        let letters = name.split(whereSeparator: { $0.isWhitespace }).compactMap(\.first)
        guard !letters.isEmpty else { return "?" }
        return String(letters.prefix(2)).uppercased()
    }

    /// Android's `initialsFromEmail`: the first letters of a dotted handle, else
    /// its first character. A mobile number gives its first digit.
    static func initials(fromContact contact: String) -> String {
        let trimmed = contact.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "?" }
        let handle = trimmed.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? trimmed
        let parts = handle.split(whereSeparator: { $0 == "." || $0 == "_" || $0 == "-" })
        if parts.count >= 2, let a = parts[0].first, let b = parts[1].first {
            return "\(a)\(b)".uppercased()
        }
        if let first = handle.first(where: { $0.isLetter || $0.isNumber }) {
            return String(first).uppercased()
        }
        return "?"
    }
}
