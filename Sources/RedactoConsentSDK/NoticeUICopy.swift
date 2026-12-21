import Foundation

/// The English verification panel copy; the notice shows it in the language
/// it is read in (`NoticeChromeCopy`).
public enum OtpGateCopy {
    public static let length = 6
    public static let title = NoticeChromeCopy.english.otpTitle
    public static let description = NoticeChromeCopy.english.otpDescription
    public static let submit = NoticeChromeCopy.english.otpSubmit
    public static let verifying = NoticeChromeCopy.english.otpVerifying
    public static let failed = NoticeChromeCopy.english.otpFailed

    static func digitLabel(_ index: Int) -> String {
        "Digit \(index + 1)"
    }
}

public enum ProductPolicyCopy {
    public static let label = NoticeChromeCopy.english.productPoliciesLabel
    static let translationKey = "product_privacy_policies_label"
}

/// The English yes/no copy; the notice shows it in the language it is read
/// in (`NoticeChromeCopy`).
public enum SelectionControlCopy {
    public static let yes = NoticeChromeCopy.english.yes
    public static let no = NoticeChromeCopy.english.no
    /// The part-answered dropdown row: "Partly", not "Mixed".
    public static let mixed = NoticeChromeCopy.english.mixed

    static func settled(_ name: String) -> String {
        "Already consented to \(name)"
    }
}

/// The English confirm dialog copy; the notice shows it in the language it
/// is read in (`NoticeChromeCopy`).
public enum ConfirmDialogCopy {
    public static let confirm = NoticeChromeCopy.english.yes
    public static let cancel = NoticeChromeCopy.english.no

    public static func title(for action: ConfirmAction) -> String {
        NoticeChromeCopy.english.confirmTitle(action)
    }

    public static func detail(for action: ConfirmAction) -> String {
        NoticeChromeCopy.english.confirmDetail(action)
    }
}

/// Fixed English copy of the modal notice, as the React SDK ships it.
enum NoticeCopy {
    static let bannerHeading = "Privacy Notice"
    static let purposeSectionHeading = "Manage What You Share"
    static let privacyPolicyAnchor = "Privacy Policy"
    static let privacyCenterAnchor = "Privacy Center"
    static let submitting = "Processing..."
    static let reviewContinue = "Continue"
    static let minorVerificationRequired = "Guardian verification is required before consent can be submitted."
    static let submitFailed = "Failed to submit consent. Please try again."
    static let declineFailed = "We couldn't record that you declined. Press Decline again to close."
    static let startTalkback = "Start audio playback"
    static let pauseTalkback = "Pause audio playback"
    static let resumeTalkback = "Resume audio playback"

    static func languageChip(_ label: String) -> String {
        "Select language. Current language: \(label)"
    }

    static func languageOption(_ label: String) -> String {
        "Select \(label) language"
    }
}

/// The dialog shown in place of the notice when it cannot be read.
enum NoticeErrorCopy {
    static let title = "Error Loading Consent Notice"
    static let fallback = "Failed to load consent notice. Please try again."
    static let retry = "Refresh"
    static let retryLabel = "Refresh and retry loading consent notice"
    static let close = "Close error message"
    static let configurationTitle = "Configuration Error"
    static let configurationHint = "Please check your component props and try again."
    static let missingNoticeId = "RedactoNoticeConsent: 'noticeId' prop is required and cannot be empty"
    static let missingAccessToken = "RedactoNoticeConsent: 'accessToken' prop is required and cannot be empty"
}

/// Defaults the DPO block draws when the notice leaves a link label empty.
enum DpoCopy {
    static let grievanceAnchor = "click here"
    static let emailConnector = "or email to"
    static let dpBoardAnchor = "here"
    static let dpoAnchor = "Click here"
}

/// Guardian verification copy for a minor's notice.
enum GuardianCopy {
    static let title = "Guardian Verification"
    static let nameRequired = "Guardian name is required"
    static let contactRequired = "Guardian contact is required"
    static let relationshipRequired = "Relationship to guardian is required"
    static let invalidResponse = "Invalid response from server: missing required fields"
    static let initiateFailed = "Failed to initiate verification. Please try again."
    static let openFailed = "Unable to open DigiLocker. Please try again."
    static let verify = "Verify via DigiLocker"
    static let verifying = "Verifying..."
    static let cancel = "Cancel"
    static let completed = "Verification Completed"
    static let failed = "Verification failed"
    static let continueLabel = "Continue"
    static let changeGuardian = "Change Guardian"
    static let tryAgain = "Try Again"
    static let goBack = "Go Back"
    static let opening = "Opening DigiLocker in Safari..."
    static let waiting = "Please complete the verification in Safari. This screen will update automatically when verification is complete."
    static let takingLonger = "Verification is taking longer than expected. Please try again."
    static let noReference = "Verification completed but no reference received. Please try again."
    static let sessionGone = "Verification session not found or expired. Please try again."
    static let statusUnavailable = "Unable to check verification status. Please try again."

    static func message(errorCode: String?, fallback: String?) -> String {
        switch errorCode {
        case "GUARDIAN_UNDER_18":
            return "The guardian must be 18 years or older. Please provide details of a different guardian."
        case "TOKEN_FAILED":
            return "DigiLocker verification could not be completed. Please try again."
        case "DIGILOCKER_AUTH_FAILED":
            return "DigiLocker authorization was cancelled or failed. Please try again."
        case "NO_AUTH_CODE":
            return "DigiLocker did not return an authorization code. Please try again."
        case "SESSION_EXPIRED":
            return "Verification session has expired. Please try again."
        default:
            if let fallback, !fallback.isEmpty { return fallback }
            return "Verification failed. Please try again."
        }
    }
}

/// Child consent (DPDP §9): the guardian-invite flow. The copy matches the
/// Redacto consent page's child flow, so a child sees the same words either
/// way. English only, as React ships it.
enum ChildConsentCopy {
    enum Form {
        static let title = "Ask your parent or guardian"
        static let description = "Because you are under 18, a parent or guardian has to give consent for you. Tell us who will give consent. They will confirm they are an adult and then choose what to allow."
        static let childName = "Your name"
        static let dateOfBirth = "Your date of birth"
        static let guardianName = "Parent or guardian’s name"
        static let submit = "Continue"
        static let submitting = "Please wait..."
        static let back = "Back"

        static func label(_ field: ChildConsentFormField) -> String {
            switch field {
            case .childName:
                return childName
            case .dateOfBirth:
                return dateOfBirth
            case .guardianName:
                return guardianName
            }
        }
    }

    enum Method {
        static let linkTitle = "Send them a link"
        static let linkDescription = "They finish on their own phone or computer, now or later."
        static let deviceTitle = "They are here with me"
        static let deviceDescription = "Hand them this device. They confirm a code, then verify with DigiLocker."
        static let back = "Back"
    }

    enum Link {
        static let description = "We will send them a link. They will confirm they are an adult and then choose what to allow."
        static let email = "Their email"
        static let emailHint = "Your parent or guardian manages your consents with this email until you turn 18."
        static let submit = "Send the link"
        static let submitting = "Sending..."
        static let back = "Back"
    }

    enum Handover {
        static let description = "Parent or guardian: enter your email or mobile number. We will send you a code to confirm it is you."
        static let contact = "Your email or mobile number"
        static let send = "Send the code"
        static let sending = "Sending..."
        static let code = "Code"
        static let verify = "Confirm and continue"
        static let verifying = "Checking..."
        static let changeContact = "Use a different email or number"
        static let resend = "Send a new code"
        static let back = "Back"
    }

    /// React's copy, except that on a phone the guardian page opens in the
    /// browser, not in a tab.
    enum HandedOver {
        static let title = "Continue in the browser"
        static let description = "Open the guardian page to verify with DigiLocker and choose what to allow. When you are done, come back to this app and hand the device back."
        static let open = "Open the guardian page"
        static let sendLink = "Send a link instead"
        static let sendingLink = "Sending..."
        static let sendLinkHint = "Your guardian can finish later on their own device."
        static let expiredTitle = "The time to finish has run out"
        static let expired = "Your guardian did not finish on this device in time. Start again to ask them once more."
        static let restart = "Start again"
        static let unavailable = "This screen stopped receiving updates. Your guardian can still finish in the browser."
        static let noPageTitle = "Your guardian’s code is confirmed"
        static let noPageLink = "The guardian page cannot be opened from here. Your guardian can have a link sent to their email instead."

        static func title(_ view: GuardianInviteView) -> String {
            switch view {
            case .waiting:
                return title
            case .granted:
                return Invited.grantedTitle
            case .expired:
                return expiredTitle
            case .unavailable:
                return Invited.unavailableTitle
            }
        }

        static func description(_ view: GuardianInviteView) -> String {
            switch view {
            case .waiting:
                return description
            case .granted:
                return Invited.granted
            case .expired:
                return expired
            case .unavailable:
                return unavailable
            }
        }
    }

    /// Copy that names someone or a time; every string of the child flow keeps one home.
    enum Templates {
        static func methodTitle(_ guardianName: String) -> String {
            "How will \(guardianName) give consent?"
        }

        static func linkTitle(_ guardianName: String) -> String {
            "Send \(guardianName) a link"
        }

        static func handoverTitle(_ guardianName: String) -> String {
            "Hand this device to \(guardianName)"
        }

        static func noPageRetry(_ when: String) -> String {
            "The guardian page cannot be opened from here. You can start again after \(when)."
        }

        static func codeSent(_ contact: String) -> String {
            "Enter the 6-digit code sent to \(contact)."
        }
    }

    enum Errors {
        static let required = "This field is required."
        static let email = "Enter a valid email address."
        static let contact = "Enter a valid email address or mobile number."
        static let dobFuture = "Date of birth cannot be in the future."
        static let dobAdult = "This date of birth is 18 or over. Go back and choose “18 or older”."
        static let start = "We could not continue. Please try again."
        static let requestOpen = "A request to your guardian is already open. If it was started on this device, you can start again 30 minutes after the code was confirmed."
        static let submit = "We could not send the link. Please try again."
        static let check = "We could not check the request. Please try again."
        static let codeSend = "We could not send the code. Please try again."
        static let codeSendLimit = "Too many codes were sent. Please wait about an hour and try again."
        static let codeCheckLimit = "Too many codes were entered. Please wait about an hour and try again."
        static let codeLength = "Enter the 6-digit code."
        static let codeWrong = "That code is not right. Please try again."
        static let codeExpired = "This code has expired or was entered wrong too many times. Send a new code."
        static let codeConfirm = "We could not check the code. Please try again."
    }

    enum Invited {
        static let title = "Link sent to your guardian"
        static let description = "Your guardian has been sent a link. You can close this window; nothing more is needed from you."
        static let expires = "The link expires"
        static let checking = "Waiting for your guardian"
        static let grantedTitle = "Your guardian has given consent"
        static let granted = "You’re all set. Until you turn 18, your guardian manages these consents for you."
        static let continueLabel = "Continue"
        static let expiredTitle = "The link has expired"
        static let expired = "Your guardian did not use the link in time. You can send them a new one."
        static let resend = "Send a new link"
        static let unavailableTitle = "We can no longer check this request"
        static let unavailable = "This window stopped receiving updates. Your guardian can still use the link they were sent."
        static let close = "Close"
        static let devLinkBadge = "Development only"
        static let devLinkHint = "Shown because guardian verification runs in stub mode. In production the guardian receives this link by email and it never appears here."
        static let devLink = "Open the guardian link"

        static func title(_ view: GuardianInviteView) -> String {
            switch view {
            case .waiting:
                return title
            case .granted:
                return grantedTitle
            case .expired:
                return expiredTitle
            case .unavailable:
                return unavailableTitle
            }
        }

        static func description(_ view: GuardianInviteView) -> String {
            switch view {
            case .waiting:
                return description
            case .granted:
                return granted
            case .expired:
                return expired
            case .unavailable:
                return unavailable
            }
        }
    }
}

/// The guardian-invite flow's timings and age boundary.
enum ChildConsentConstants {
    static let requestPollNanos: UInt64 = 10_000_000_000
    /// Poll answers that mean the request can no longer be read from this session.
    static let pollStopStatuses: Set<Int> = [401, 403, 404]
    /// The only schemes the development-only guardian link is shown and opened with.
    static let guardianLinkSchemes: Set<String> = ["http", "https"]
    static let adulthoodYears = 18
    static let guardianCodeLength = 6
    /// A mobile typed without its country code is Indian, as on the consent page.
    static let guardianMobileCountryCode = "+91"
    /// Tells the guardian page it was opened on its own, so handing the device
    /// back closes it instead of navigating.
    static let guardianTabParam = "handover"
    static let guardianTabValue = "tab"
    /// A ledger that names no methods predates the on-device one.
    static let defaultGuardianMethods: [GuardianMethod] = [.link]
    static let httpBadRequest = 400
    static let httpNotFound = 404
    static let httpConflict = 409
    static let httpGone = 410
    static let httpTooManyRequests = 429
    /// Every age boundary is the Asia/Kolkata calendar date, as the ledger judges it.
    static let istTimeZone = TimeZone(identifier: "Asia/Kolkata") ?? TimeZone(secondsFromGMT: 19_800)!
}

/// Titles of the two collapsible notice sections.
struct NoticeSectionLabels: Equatable {
    let about: String
    let dpo: String
}

enum NoticeSectionCopy {
    static let english = NoticeSectionLabels(about: "About this notice", dpo: "Grievances & your DPO")

    /// Keyed by BCP-47 code. Bodo, Kashmiri, Manipuri and Santali have none
    /// until a native speaker supplies them, and fall back to notice copy.
    private static let labels: [String: NoticeSectionLabels] = [
        "en": english,
        "as": NoticeSectionLabels(about: "এই জাননীৰ বিষয়ে", dpo: "অভিযোগ আৰু যোগাযোগ"),
        "bn": NoticeSectionLabels(about: "এই বিজ্ঞপ্তি সম্পর্কে", dpo: "অভিযোগ ও যোগাযোগ"),
        "doi": NoticeSectionLabels(about: "इस सूचना बारै", dpo: "शिकायत ते संपर्क"),
        "gom": NoticeSectionLabels(about: "ह्या सुचनेविशीं", dpo: "तक्रार आनी संपर्क"),
        "gu": NoticeSectionLabels(about: "આ સૂચના વિશે", dpo: "ફરિયાદ અને સંપર્ક"),
        "hi": NoticeSectionLabels(about: "इस सूचना के बारे में", dpo: "शिकायत और संपर्क"),
        "kn": NoticeSectionLabels(about: "ಈ ಸೂಚನೆಯ ಬಗ್ಗೆ", dpo: "ಕುಂದುಕೊರತೆ ಮತ್ತು ಸಂಪರ್ಕ"),
        "mai": NoticeSectionLabels(about: "एहि सूचनाक विषयमे", dpo: "शिकायत आ संपर्क"),
        "ml": NoticeSectionLabels(about: "ഈ അറിയിപ്പിനെക്കുറിച്ച്", dpo: "പരാതിയും ബന്ധപ്പെടലും"),
        "mr": NoticeSectionLabels(about: "या सूचनेबद्दल", dpo: "तक्रार आणि संपर्क"),
        "ne": NoticeSectionLabels(about: "यस सूचनाबारे", dpo: "गुनासो र सम्पर्क"),
        "or": NoticeSectionLabels(about: "ଏହି ବିଜ୍ଞପ୍ତି ବିଷୟରେ", dpo: "ଅଭିଯୋଗ ଏବଂ ଯୋଗାଯୋଗ"),
        "pa": NoticeSectionLabels(about: "ਇਸ ਸੂਚਨਾ ਬਾਰੇ", dpo: "ਸ਼ਿਕਾਇਤ ਅਤੇ ਸੰਪਰਕ"),
        "sa": NoticeSectionLabels(about: "अस्याः सूचनायाः विषये", dpo: "परिवादः सम्पर्कश्च"),
        "sd": NoticeSectionLabels(about: "هن نوٽيس بابت", dpo: "شڪايت ۽ رابطو"),
        "ta": NoticeSectionLabels(about: "இந்த அறிவிப்பு பற்றி", dpo: "புகார் மற்றும் தொடர்பு"),
        "te": NoticeSectionLabels(about: "ఈ నోటీసు గురించి", dpo: "ఫిర్యాదు మరియు సంప్రదింపు"),
        "ur": NoticeSectionLabels(about: "اس نوٹس کے بارے میں", dpo: "شکایت اور رابطہ"),
    ]

    /// Labels for a notice language (display name or code), or nil for one the
    /// SDK has none for. English must be asked for by name or code: any name
    /// `toBcp47Code` does not know maps to "en".
    static func labels(for language: String) -> NoticeSectionLabels? {
        let code = NoticeLanguageCodes.toBcp47Code(language)
        let lower = language.lowercased()
        let isEnglish = lower == "english" || lower == "en" || lower.hasPrefix("en-")
        if code == "en" && !isEnglish {
            return nil
        }
        if let exact = labels[code] {
            return exact
        }
        return code.split(separator: "-").first.flatMap { labels[String($0)] }
    }
}
