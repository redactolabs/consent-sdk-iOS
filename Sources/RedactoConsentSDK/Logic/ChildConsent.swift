import Foundation

/// The under-18 flow's rules and the readings it takes from the child's token
/// and the ledger's answers. Port of React's `utils/childConsent.ts`.
enum ChildConsent {
    private static let emailPattern = #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#

    private static let isoCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private static func dayFormatter(_ timeZone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }

    /// Every age boundary is the Asia/Kolkata calendar date, as the ledger judges it.
    static func istIsoDate(_ date: Date) -> String {
        dayFormatter(ChildConsentConstants.istTimeZone).string(from: date)
    }

    static func todayIST(now: Date = Date()) -> String {
        istIsoDate(now)
    }

    /// The instant an IST calendar date (`YYYY-MM-DD`) starts, for a date
    /// picker that runs in IST; nil when it cannot be read.
    static func istDate(from isoDate: String) -> Date? {
        dayFormatter(ChildConsentConstants.istTimeZone).date(from: isoDate)
    }

    /// The 18th birthday as YYYY-MM-DD. 29 February rolls to 1 March in a
    /// non-leap year, as JavaScript's `Date.UTC` rolls it.
    static func adulthoodDate(_ dateOfBirth: String) -> String {
        let parts = dateOfBirth.split(separator: "-").map { Int($0) }
        guard parts.count == 3, let year = parts[0], let month = parts[1], let day = parts[2] else {
            return ""
        }
        // The first of the month, then the days after it: a day past the
        // month's end carries into the next month.
        guard
            let firstOfMonth = isoCalendar.date(from: DateComponents(year: year + ChildConsentConstants.adulthoodYears, month: month, day: 1)),
            let birthday = isoCalendar.date(byAdding: .day, value: day - 1, to: firstOfMonth)
        else {
            return ""
        }
        let parts18 = isoCalendar.dateComponents([.year, .month, .day], from: birthday)
        return String(format: "%04d-%02d-%02d", parts18.year ?? 0, parts18.month ?? 0, parts18.day ?? 0)
    }

    static func isAdultOn(_ dateOfBirth: String, today: String) -> Bool {
        adulthoodDate(dateOfBirth) <= today
    }

    private static func dateOfBirthError(_ dateOfBirth: String, today: String) -> String? {
        if dateOfBirth.isEmpty {
            return ChildConsentCopy.Errors.required
        }
        if dateOfBirth > today {
            return ChildConsentCopy.Errors.dobFuture
        }
        if isAdultOn(dateOfBirth, today: today) {
            return ChildConsentCopy.Errors.dobAdult
        }
        return nil
    }

    static func guardianEmailError(_ email: String) -> String? {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return ChildConsentCopy.Errors.required
        }
        if trimmed.range(of: emailPattern, options: .regularExpression) == nil {
            return ChildConsentCopy.Errors.email
        }
        return nil
    }

    /// Field errors for the child's details; empty when they can be sent.
    static func validate(_ data: ChildConsentFormData, today: String = todayIST()) -> [ChildConsentFormField: String] {
        var errors: [ChildConsentFormField: String] = [:]
        if data.childName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errors[.childName] = ChildConsentCopy.Errors.required
        }
        if let dobError = dateOfBirthError(data.dateOfBirth, today: today) {
            errors[.dateOfBirth] = dobError
        }
        if data.guardianName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errors[.guardianName] = ChildConsentCopy.Errors.required
        }
        return errors
    }

    static func guardianMethods(of request: ChildConsentRequest) -> [GuardianMethod] {
        if let methods = request.guardianMethods, !methods.isEmpty {
            return methods
        }
        return ChildConsentConstants.defaultGuardianMethods
    }

    /// The ledger names the methods only while the child can still use them,
    /// so a later read that leaves them out keeps the ones named before it.
    static func withKnownMethods(_ next: ChildConsentRequest, known: ChildConsentRequest) -> ChildConsentRequest {
        if next.guardianMethods?.isEmpty == false || known.guardianMethods?.isEmpty != false {
            return next
        }
        return next.withGuardianMethods(known.guardianMethods)
    }

    /// The child is asked how the guardian is reached only when both are offered.
    static func stepAfterDetails(_ methods: [GuardianMethod]) -> ChildFlowStep {
        if methods.contains(.link) && methods.contains(.onDevice) {
            return .method
        }
        return methods.contains(.onDevice) ? .handover : .link
    }

    /// The guardian's typed contact as the ledger takes it, or nil if neither
    /// an email nor a mobile. The Privacy Center sign-in's rules.
    static func guardianContact(from raw: String) -> GuardianContact? {
        guard let channel = PrivacyCenterSignInContact.detectChannel(raw, channels: .both) else {
            return nil
        }
        let contact = PrivacyCenterSignInContact.normalize(
            raw,
            channel: channel,
            countryCode: ChildConsentConstants.guardianMobileCountryCode
        )
        return PrivacyCenterSignInContact.isValid(contact, channel: channel)
            ? GuardianContact(channel: channel, contact: contact)
            : nil
    }

    private static func status(of error: Error) -> Int? {
        (error as? RedactoAPIError)?.statusCode
    }

    /// A 409 is a request already past the age gate, which the ledger keeps
    /// until it runs out.
    static func ageGateError(for error: Error) -> String {
        status(of: error) == ChildConsentConstants.httpConflict
            ? ChildConsentCopy.Errors.requestOpen
            : ChildConsentCopy.Errors.start
    }

    static func codeSendError(for error: Error) -> String {
        status(of: error) == ChildConsentConstants.httpTooManyRequests
            ? ChildConsentCopy.Errors.codeSendLimit
            : ChildConsentCopy.Errors.codeSend
    }

    static func codeCheckError(for error: Error) -> String {
        switch status(of: error) {
        case ChildConsentConstants.httpBadRequest:
            return ChildConsentCopy.Errors.codeWrong
        case ChildConsentConstants.httpGone:
            return ChildConsentCopy.Errors.codeExpired
        case ChildConsentConstants.httpTooManyRequests:
            return ChildConsentCopy.Errors.codeCheckLimit
        default:
            return ChildConsentCopy.Errors.codeConfirm
        }
    }

    /// The code the guardian typed or pasted: digits only, at most six.
    static func guardianCode(from raw: String) -> String {
        String(raw.filter { ("0"..."9").contains($0) }.prefix(ChildConsentConstants.guardianCodeLength))
    }

    /// The guardian page, flagged so handing the device back closes it.
    static func guardianTabUrl(_ guardianUrl: String) -> String {
        guard var components = URLComponents(string: guardianUrl), components.scheme != nil else {
            return guardianUrl
        }
        let param = ChildConsentConstants.guardianTabParam
        let flag = URLQueryItem(name: param, value: ChildConsentConstants.guardianTabValue)
        var items = components.queryItems ?? []
        if let first = items.firstIndex(where: { $0.name == param }) {
            items[first] = flag
            items = items.enumerated().filter { $0.offset == first || $0.element.name != param }.map(\.element)
        } else {
            items.append(flag)
        }
        components.queryItems = items
        return components.string ?? guardianUrl
    }

    /// The ledger turns an on-device attempt into a link only before the
    /// guardian verifies, and only to a proved email: links go by email alone.
    static func canSendLinkInstead(_ request: ChildConsentRequest, provedChannel: PrivacyCenterSignInContact.Channel) -> Bool {
        provedChannel == .email
            && guardianMethods(of: request).contains(.link)
            && request.status != ChildConsentRequestStatus.guardianVerified.rawValue
    }

    /// The ledger leaves a lapsed request's status as it was, so its time decides.
    static func hasRunOut(_ request: ChildConsentRequest, now: Date = Date()) -> Bool {
        guard let expiresAt = parseInstant(request.expiresAt) else {
            return false
        }
        return expiresAt <= now
    }

    static func inviteView(for request: ChildConsentRequest, now: Date = Date()) -> GuardianInviteView {
        if request.status == ChildConsentRequestStatus.granted.rawValue {
            return .granted
        }
        if request.status == ChildConsentRequestStatus.expired.rawValue || hasRunOut(request, now: now) {
            return .expired
        }
        return .waiting
    }

    /// The development-only guardian link as a web address, or nil. The
    /// server sends it, so a link of any other scheme (`javascript:`, an app
    /// scheme) is neither shown nor opened. The scheme is read from the parsed
    /// URL, in any case.
    static func guardianLinkURL(_ link: String?) -> URL? {
        guard let link, let url = URL(string: link), let scheme = url.scheme?.lowercased() else {
            return nil
        }
        if !ChildConsentConstants.guardianLinkSchemes.contains(scheme) {
            return nil
        }
        return url
    }

    private static func parseInstant(_ value: String) -> Date? {
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: value) {
            return date
        }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: value)
    }

    /// The expiry in Indian English and IST ("16 Dec 2026, 03:45 pm"), or the
    /// value as sent when it cannot be read.
    static func formatExpiry(_ expiresAt: String) -> String {
        guard let date = parseInstant(expiresAt) else {
            return expiresAt
        }
        // React's `Intl.DateTimeFormat("en-IN", { day: "numeric", month:
        // "short", year: "numeric", hour: "2-digit", minute: "2-digit" })`,
        // e.g. "11 Dec 2026, 03:30 pm". A localised template drops the
        // two-digit hour, so the en-IN pattern is spelled out.
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_IN")
        formatter.timeZone = ChildConsentConstants.istTimeZone
        formatter.dateFormat = "d MMM yyyy, hh:mm a"
        return formatter.string(from: date)
    }

    /// Whose session a token is, for telling a refreshed token from another
    /// person's. Empty when the token is missing or unreadable.
    static func principalKey(of accessToken: String?) -> String {
        typedPrincipal(of: accessToken)?.value ?? ""
    }

    static func typedPrincipal(of accessToken: String?) -> (type: String, value: String)? {
        guard let accessToken, !accessToken.isEmpty, let claims = PCJwt.claims(accessToken) else {
            return nil
        }
        let userData = claims["user_data"] as? [String: Any] ?? [:]
        let candidates: [(String, Any?)] = [
            ("org_user_id", userData["org_user_id"]),
            ("user_uuid", claims["user_uuid"]),
            ("primary_email", userData["primary_email"]),
            ("primary_mobile", userData["primary_mobile"]),
        ]
        for (type, value) in candidates {
            if let text = value as? String, !text.isEmpty {
                return (type, text)
            }
        }
        return nil
    }

    /// Whose guardian-invite flow a token carries on. A token that names no
    /// one readable cannot be matched to the one before it, so it stands for
    /// itself and any replacement starts the flow over.
    static func flowOwner(of accessToken: String?) -> String {
        let key = principalKey(of: accessToken)
        if !key.isEmpty {
            return key
        }
        return accessToken ?? ""
    }
}
