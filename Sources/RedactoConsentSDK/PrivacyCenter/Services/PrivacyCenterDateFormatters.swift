import Foundation

/// Every date the Privacy Center prints. React formats with dayjs under the
/// picker language (`dayjs.locale(lng)`), so these follow `PCStrings.currentLanguage`
/// rather than the device locale; a language dayjs has no locale for prints
/// English, as it does there.
enum PrivacyCenterDateFormatters {
    static let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    static let iso8601NoFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    /// dayjs locale ids React loads (lib/i18n.ts); anything else prints English.
    private static let dayjsLocales: [String: String] = [
        "hi": "hi", "te": "te", "mr": "mr", "ta": "ta", "ur": "ur", "gu": "gu",
        "kn": "kn", "ml": "ml", "pa": "pa_IN", "ne": "ne", "sd": "sd", "bn": "bn",
        "gom": "kok",
    ]

    /// dayjs prints Latin digits in every locale it ships; ICU would switch to
    /// the script's own digits for several of these.
    static func locale(for language: String = PCStrings.currentLanguage) -> Locale {
        let base = language == "en" ? "en_US" : (dayjsLocales[language] ?? "en_US")
        return Locale(identifier: "\(base)@numbers=latn")
    }

    /// dayjs's `monthsShort` for the locales React loads (dayjs 1.11).
    private static let dayjsMonthsShort: [String: [String]] = [
        "hi": ["जन.", "फ़र.", "मार्च", "अप्रै.", "मई", "जून", "जुल.", "अग.", "सित.", "अक्टू.", "नव.", "दिस."],
        "te": ["జన.", "ఫిబ్ర.", "మార్చి", "ఏప్రి.", "మే", "జూన్", "జులై", "ఆగ.", "సెప్.", "అక్టో.", "నవ.", "డిసె."],
        "mr": ["जाने.", "फेब्रु.", "मार्च.", "एप्रि.", "मे.", "जून.", "जुलै.", "ऑग.", "सप्टें.", "ऑक्टो.", "नोव्हें.", "डिसें."],
        "ta": ["ஜனவரி", "பிப்ரவரி", "மார்ச்", "ஏப்ரல்", "மே", "ஜூன்", "ஜூலை", "ஆகஸ்ட்", "செப்டெம்பர்", "அக்டோபர்", "நவம்பர்", "டிசம்பர்"],
        "ur": ["جنوری", "فروری", "مارچ", "اپریل", "مئی", "جون", "جولائی", "اگست", "ستمبر", "اکتوبر", "نومبر", "دسمبر"],
        "gu": ["જાન્યુ.", "ફેબ્રુ.", "માર્ચ", "એપ્રિ.", "મે", "જૂન", "જુલા.", "ઑગ.", "સપ્ટે.", "ઑક્ટ્.", "નવે.", "ડિસે."],
        "kn": ["ಜನ", "ಫೆಬ್ರ", "ಮಾರ್ಚ್", "ಏಪ್ರಿಲ್", "ಮೇ", "ಜೂನ್", "ಜುಲೈ", "ಆಗಸ್ಟ್", "ಸೆಪ್ಟೆಂ", "ಅಕ್ಟೋ", "ನವೆಂ", "ಡಿಸೆಂ"],
        "ml": ["ജനു.", "ഫെബ്രു.", "മാർ.", "ഏപ്രി.", "മേയ്", "ജൂൺ", "ജൂലൈ.", "ഓഗ.", "സെപ്റ്റ.", "ഒക്ടോ.", "നവം.", "ഡിസം."],
        "pa": ["ਜਨਵਰੀ", "ਫ਼ਰਵਰੀ", "ਮਾਰਚ", "ਅਪ੍ਰੈਲ", "ਮਈ", "ਜੂਨ", "ਜੁਲਾਈ", "ਅਗਸਤ", "ਸਤੰਬਰ", "ਅਕਤੂਬਰ", "ਨਵੰਬਰ", "ਦਸੰਬਰ"],
        "ne": ["जन.", "फेब्रु.", "मार्च", "अप्रि.", "मई", "जुन", "जुलाई.", "अग.", "सेप्ट.", "अक्टो.", "नोभे.", "डिसे."],
        "sd": ["جنوري", "فيبروري", "مارچ", "اپريل", "مئي", "جون", "جولاءِ", "آگسٽ", "سيپٽمبر", "آڪٽوبر", "نومبر", "ڊسمبر"],
        "bn": ["জানু", "ফেব্রু", "মার্চ", "এপ্রিল", "মে", "জুন", "জুলাই", "আগস্ট", "সেপ্ট", "অক্টো", "নভে", "ডিসে"],
        "gom": ["Jan.", "Feb.", "Mars", "Abr.", "Mai", "Jun", "Jul.", "Ago.", "Set.", "Otu.", "Nov.", "Dez."],
    ]

    private static let cacheLock = NSLock()
    private static var cache: [String: DateFormatter] = [:]

    private static func formatter(template: String, language: String, fixedEnglish: String? = nil) -> DateFormatter {
        let key = "\(language)|\(template)"
        cacheLock.lock(); defer { cacheLock.unlock() }
        if let cached = cache[key] { return cached }
        let f = DateFormatter()
        if let fixedEnglish {
            // React's dayjs pattern: the locale's own short months (dayjs, not
            // ICU: "दिस." not "दिस॰"), Latin digits, and dayjs's English AM/PM,
            // which none of its Indian locales override.
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = fixedEnglish
            if let months = dayjsMonthsShort[language] { f.shortMonthSymbols = months }
            f.amSymbol = "AM"
            f.pmSymbol = "PM"
        } else {
            f.locale = locale(for: language)
            f.setLocalizedDateFormatFromTemplate(template)
        }
        cache[key] = f
        return f
    }

    // MARK: - Parsing

    private static let fractionPattern = try? NSRegularExpression(pattern: #"(\.\d{3})\d+"#)
    private static let zonePattern = try? NSRegularExpression(pattern: #"(Z|[+-]\d{2}:?\d{2})$"#)

    private static let naive: [DateFormatter] = [
        "yyyy-MM-dd'T'HH:mm:ss.SSS", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm",
        "yyyy-MM-dd HH:mm:ss.SSS", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd",
    ].map { format in
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = format
        return f
    }

    /// Accepts what the servers actually send: offsets or `Z`, microsecond
    /// fractions (Python's default), and naive timestamps, which read as local
    /// time the way `new Date()`/dayjs read them.
    static func parse(_ iso: String?) -> Date? {
        guard var value = iso?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        let full = NSRange(value.startIndex..., in: value)
        if let fractionPattern {
            value = fractionPattern.stringByReplacingMatches(in: value, range: full, withTemplate: "$1")
        }
        let range = NSRange(value.startIndex..., in: value)
        if zonePattern?.firstMatch(in: value, range: range) != nil {
            return iso8601.date(from: value) ?? iso8601NoFraction.date(from: value)
        }
        for f in naive {
            if let date = f.date(from: value) { return date }
        }
        return nil
    }

    // MARK: - Formats

    /// "Jan 15, 2025" (React `formatDateTime`, valid-till and receipts).
    static func formatDate(_ iso: String?) -> String {
        guard let date = parse(iso) else { return iso ?? "" }
        return formatter(template: "MMMdyyyy", language: PCStrings.currentLanguage, fixedEnglish: "MMM d, yyyy").string(from: date)
    }

    /// "15 Jan 2025" (React `formatDateShort`, case dates); "-" when absent.
    static func formatDateShort(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty else { return "-" }
        guard let date = parse(iso) else { return iso }
        return formatter(template: "dMMMyyyy", language: "en", fixedEnglish: "d MMM yyyy").string(from: date)
    }

    /// "25 Nov 2026, 22:08" (Android `formatDateTimeShort`, case created/completed); "-" when absent.
    static func formatDateTimeShort(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty else { return "-" }
        guard let date = parse(iso) else { return iso }
        return formatter(template: "dMMMyyyyHHmm", language: PCStrings.currentLanguage, fixedEnglish: "d MMM yyyy, HH:mm").string(from: date)
    }

    /// "Jan 15, 2025 at 2:30 PM" (React `getGivenDateLabel`); "-" when absent.
    static func formatDateTime(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty else { return "-" }
        guard let date = parse(iso) else { return iso }
        return formatter(template: "MMMdyyyyhmma", language: PCStrings.currentLanguage, fixedEnglish: "MMM d, yyyy 'at' h:mm a").string(from: date)
    }

    /// "Nov 25, 2026 10:04 PM" (consent manager given date); "-" when absent.
    static func formatGivenDate(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty else { return "-" }
        guard let date = parse(iso) else { return iso }
        return formatter(template: "yyyyMMMdhmma", language: PCStrings.currentLanguage, fixedEnglish: "MMM d, yyyy h:mm a").string(from: date)
    }

    /// "Jan 15, 2025 • 2:30 PM" (product card latest activity).
    static func formatDateBulletTime(_ iso: String?) -> String {
        guard let date = parse(iso) else { return iso ?? "" }
        let day = formatter(template: "MMMdyyyy", language: PCStrings.currentLanguage, fixedEnglish: "MMM d, yyyy").string(from: date)
        return "\(day) • \(formatTime(iso))"
    }

    /// "2:30 PM".
    static func formatTime(_ iso: String?) -> String {
        guard let date = parse(iso) else { return iso ?? "" }
        return formatter(template: "hmma", language: PCStrings.currentLanguage, fixedEnglish: "h:mm a").string(from: date)
    }

    /// "Mar 24, 2:14 PM" (React `formatMessageTime`).
    static func formatMessageTime(_ iso: String?) -> String {
        guard let date = parse(iso) else { return iso ?? "" }
        let day = formatter(template: "MMMd", language: "en", fixedEnglish: "MMM d").string(from: date)
        let time = formatter(template: "hmma", language: "en", fixedEnglish: "h:mm a").string(from: date)
        return "\(day), \(time)"
    }

    /// Timeline group key, one per calendar day.
    static func dayKey(_ iso: String?) -> String {
        guard let date = parse(iso) else { return iso ?? "" }
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func dayBucketLabel(_ iso: String?) -> String {
        guard let date = parse(iso) else { return iso ?? "" }
        let cal = Calendar.current
        if cal.isDateInToday(date) { return PCStrings.today }
        if cal.isDateInYesterday(date) { return PCStrings.yesterday }
        return formatDate(iso)
    }

    /// "Dec 07, 2026" (React `formatDateTime`, the valid-till date):
    /// `toLocaleString('en-US')` with a two-digit day, in every language.
    static func formatValidTill(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty else { return "-" }
        guard let date = parse(iso) else { return iso }
        return validTillFormatter.string(from: date)
    }

    private static let validTillFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "MMM dd, yyyy"
        return f
    }()

    /// dayjs `fromNow()`: "a few seconds ago", "5 minutes ago", "2 days ago".
    /// dayjs rounds each unit and steps up at its thresholds (44 seconds,
    /// 89 seconds, 44 minutes, 89 minutes, 21 hours, 35 hours, 25 days,
    /// 45 days, 10 months, 17 months), in the words of the dayjs locale React
    /// loads for the language.
    static func relativeTime(_ iso: String?, now: Date = Date()) -> String {
        guard let date = parse(iso) else { return "" }
        return DayjsRelative.bucket(from: date, to: now).localized
    }

    /// React `formatTimeAgo`: the translated "Just now / 5m ago / 3h ago / 2d ago / 1w ago".
    static func timeAgo(_ iso: String?, now: Date = Date()) -> String {
        guard let date = parse(iso) else { return PCStrings.justNow }
        let minutes = Int(now.timeIntervalSince(date) / 60)
        if minutes < 1 { return PCStrings.justNow }
        if minutes < 60 { return PCStrings.minutesAgo(minutes) }
        let hours = minutes / 60
        if hours < 24 { return PCStrings.hoursAgo(hours) }
        let days = hours / 24
        if days < 7 { return PCStrings.daysAgo(days) }
        return PCStrings.weeksAgo(days / 7)
    }

    static func isPast(_ iso: String?, now: Date = Date()) -> Bool {
        guard let date = parse(iso) else { return false }
        return date < now
    }
}

/// dayjs's relativeTime plugin: which unit and count a gap reads as.
struct DayjsRelative: Equatable {
    enum Unit: Equatable {
        case seconds, minute, minutes, hour, hours, day, days, month, months, year, years
    }

    let unit: Unit
    let count: Int
    let isFuture: Bool

    static func bucket(from date: Date, to now: Date) -> DayjsRelative {
        let seconds = date.timeIntervalSince(now)
        let isFuture = seconds > 0
        let abs = Swift.abs(seconds)
        func rounded(_ value: Double) -> Int { Int(value.rounded()) }
        let s = rounded(abs)
        if s <= 44 { return DayjsRelative(unit: .seconds, count: s, isFuture: isFuture) }
        if s <= 89 { return DayjsRelative(unit: .minute, count: 1, isFuture: isFuture) }
        let m = rounded(abs / 60)
        if m <= 44 { return DayjsRelative(unit: m <= 1 ? .minute : .minutes, count: m, isFuture: isFuture) }
        if m <= 89 { return DayjsRelative(unit: .hour, count: 1, isFuture: isFuture) }
        let h = rounded(abs / 3600)
        if h <= 21 { return DayjsRelative(unit: h <= 1 ? .hour : .hours, count: h, isFuture: isFuture) }
        if h <= 35 { return DayjsRelative(unit: .day, count: 1, isFuture: isFuture) }
        let d = rounded(abs / 86400)
        if d <= 25 { return DayjsRelative(unit: d <= 1 ? .day : .days, count: d, isFuture: isFuture) }
        if d <= 45 { return DayjsRelative(unit: .month, count: 1, isFuture: isFuture) }
        let months = rounded(abs / (86400 * 30.436875))
        if months <= 10 { return DayjsRelative(unit: months <= 1 ? .month : .months, count: months, isFuture: isFuture) }
        if months <= 17 { return DayjsRelative(unit: .year, count: 1, isFuture: isFuture) }
        let years = rounded(abs / (86400 * 365.2425))
        return DayjsRelative(unit: years <= 1 ? .year : .years, count: years, isFuture: isFuture)
    }

    var localized: String {
        let count = ["count": String(count)]
        let phrase: String
        switch unit {
        case .seconds: phrase = PCStrings.t("relativeTimeSeconds")
        case .minute: phrase = PCStrings.t("relativeTimeMinute")
        case .minutes: phrase = PCStrings.t("relativeTimeMinutes", vars: count)
        case .hour: phrase = PCStrings.t("relativeTimeHour")
        case .hours: phrase = PCStrings.t("relativeTimeHours", vars: count)
        case .day: phrase = PCStrings.t("relativeTimeDay")
        case .days: phrase = PCStrings.t("relativeTimeDays", vars: count)
        case .month: phrase = PCStrings.t("relativeTimeMonth")
        case .months: phrase = PCStrings.t("relativeTimeMonths", vars: count)
        case .year: phrase = PCStrings.t("relativeTimeYear")
        case .years: phrase = PCStrings.t("relativeTimeYears", vars: count)
        }
        return PCStrings.t(isFuture ? "relativeTimeFuture" : "relativeTimePast", vars: ["time": phrase])
    }

    /// dayjs's `en` locale.
    var english: String {
        let phrase: String
        switch unit {
        case .seconds: phrase = "a few seconds"
        case .minute: phrase = "a minute"
        case .minutes: phrase = "\(count) minutes"
        case .hour: phrase = "an hour"
        case .hours: phrase = "\(count) hours"
        case .day: phrase = "a day"
        case .days: phrase = "\(count) days"
        case .month: phrase = "a month"
        case .months: phrase = "\(count) months"
        case .year: phrase = "a year"
        case .years: phrase = "\(count) years"
        }
        return isFuture ? "in \(phrase)" : "\(phrase) ago"
    }
}
