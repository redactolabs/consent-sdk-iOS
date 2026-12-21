import Foundation

enum PCProfileGate {
    static func resolve(
        candidates: [IdentityCandidate],
        pickedOrgUserId: String?,
        tokenOrgUserId: String?,
        isSandbox: Bool
    ) -> ProfileGatePhase {
        if isSandbox { return .resolved }
        let picked = pickedOrgUserId.pcNonEmpty
        let token = tokenOrgUserId.pcNonEmpty
        let isPinned = picked != nil && picked == token
        return candidates.count > 1 && !isPinned ? .picking : .resolved
    }

    static func isPinned(pickedOrgUserId: String?, tokenOrgUserId: String?) -> Bool {
        guard let picked = pickedOrgUserId.pcNonEmpty else { return false }
        return picked == tokenOrgUserId.pcNonEmpty
    }

    /// The rows the picker shows: a candidate with no uuid can't be selected
    /// (it's the value submitted), so it is dropped rather than shown unclickable.
    static func selectable(_ candidates: [IdentityCandidate]) -> [IdentityCandidate] {
        candidates.filter { !$0.uuid.isEmpty }
    }

    /// Rows the visitor may switch into: everything but their own managed profile.
    static func selectableProfiles(_ candidates: [IdentityCandidate]) -> [IdentityCandidate] {
        candidates.filter { !$0.uuid.isEmpty && !$0.underGuardianship }
    }

    /// Arranges the picker's rows as the visitor's own profiles, each with the
    /// children it is guardian of nested under it. A child whose guardian
    /// profile is not among the rows (an older server that sends no
    /// `guardian_principal_uuid`) is returned in `orphans` rather than dropped.
    static func groupProfiles(_ candidates: [IdentityCandidate]) -> ProfileTree {
        let profiles = candidates.filter { $0.relationship != .child }
        let children = candidates.filter { $0.relationship == .child }
        let groups = profiles.map { profile in
            ProfileGroup(
                profile: profile,
                children: children.filter { child in
                    child.guardianPrincipalUuid.pcNonEmpty != nil && child.guardianPrincipalUuid == profile.uuid
                }
            )
        }
        let nested = Set(groups.flatMap { $0.children.map(\.uuid) })
        return ProfileTree(groups: groups, orphans: children.filter { !nested.contains($0.uuid) })
    }

    /// The label a profile row leads with: its user id, else a contact.
    static func profileLabel(_ candidate: IdentityCandidate) -> String {
        candidate.orgUserId.pcNonEmpty
            ?? candidate.primaryEmail.pcNonEmpty
            ?? candidate.primaryMobile.pcNonEmpty
            ?? candidate.uuid
    }

    /// A `YYYY-MM-DD` date for display in the visitor's language, e.g.
    /// "1 Mar 2031". The date is a calendar day, so it is read and shown in
    /// UTC to keep it from shifting by a day in the device's time zone. Nil
    /// when it is missing or not such a date.
    static func formatCalendarDate(_ isoDate: String?, language: String) -> String? {
        guard let isoDate, isoDate.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil else {
            return nil
        }
        let utc = TimeZone(identifier: "UTC")!
        let parser = DateFormatter()
        parser.calendar = Calendar(identifier: .gregorian)
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.timeZone = utc
        parser.dateFormat = "yyyy-MM-dd"
        parser.isLenient = false
        guard let date = parser.date(from: isoDate) else {
            return nil
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language)
        formatter.timeZone = utc
        formatter.setLocalizedDateFormatFromTemplate("dMMMy")
        return formatter.string(from: date)
    }

    static func labels(for candidate: IdentityCandidate) -> ProfileRowLabels {
        let email = candidate.primaryEmail ?? ""
        let mobile = candidate.primaryMobile ?? ""
        let orgUserId = candidate.orgUserId ?? ""
        let primary: String
        if !orgUserId.isEmpty {
            primary = PCStrings.userIdLabel(orgUserId)
        } else if !email.isEmpty {
            primary = email
        } else if !mobile.isEmpty {
            primary = mobile
        } else {
            primary = candidate.uuid
        }
        var secondary: [String] = []
        for value in [email, mobile] where !value.isEmpty && value != primary && !secondary.contains(value) {
            secondary.append(value)
        }
        return ProfileRowLabels(primary: primary, secondary: secondary)
    }

    static func contact(for candidate: IdentityCandidate, tokenContact: String?, orgUserId: String) -> String {
        tokenContact.pcNonEmpty
            ?? candidate.primaryEmail.pcNonEmpty
            ?? candidate.primaryMobile.pcNonEmpty
            ?? orgUserId
    }

    static func orgUserId(fromToken token: String) -> String? {
        let segments = token.components(separatedBy: ".")
        guard segments.count >= 2 else { return nil }
        var base64 = segments[1]
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }
        guard
            let data = Data(base64Encoded: base64),
            let payload = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
            let userData = payload["user_data"] as? [String: Any],
            let orgUserId = userData["org_user_id"] as? String,
            !orgUserId.isEmpty
        else {
            return nil
        }
        return orgUserId
    }
}
