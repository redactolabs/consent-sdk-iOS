import Foundation

// Child consent (DPDP §9): the guardian-invite flow on the Go ledger.

/// The ledger's statuses for a child consent request.
enum ChildConsentRequestStatus: String, Sendable {
    case ageGate = "age_gate"
    case adult
    case awaitingGuardianDetails = "awaiting_guardian_details"
    case guardianInvited = "guardian_invited"
    case guardianVerifying = "guardian_verifying"
    case guardianVerified = "guardian_verified"
    case granted
    case expired
}

/// How the guardian is reached: an emailed link, or on the child's device.
enum GuardianMethod: String, Equatable, Sendable {
    case link
    case onDevice = "on_device"
}

/// A child consent request as the ledger returns it to the child's session.
struct ChildConsentRequest: Decodable, Equatable, Sendable {
    let requestUuid: String
    let noticeUuid: String
    /// One of `ChildConsentRequestStatus`, kept as sent so a status a newer
    /// ledger adds still reads (as waiting).
    let status: String
    /// `child` or `adult`.
    let declaredBand: String
    /// ISO 8601.
    let expiresAt: String
    /// Present only while DigiLocker runs in stub mode, for testing.
    let guardianLink: String?
    /// The attempt's method, as sent: `link` or `on_device`.
    let guardianMethod: String?
    /// The methods the workspace allows, while the child can still choose.
    /// A method a newer ledger adds is left out.
    let guardianMethods: [GuardianMethod]?

    enum CodingKeys: String, CodingKey {
        case requestUuid = "request_uuid"
        case noticeUuid = "notice_uuid"
        case status
        case declaredBand = "declared_band"
        case expiresAt = "expires_at"
        case guardianLink = "guardian_link"
        case guardianMethod = "guardian_method"
        case guardianMethods = "guardian_methods"
    }

    init(
        requestUuid: String,
        noticeUuid: String,
        status: String,
        declaredBand: String = "child",
        expiresAt: String = "",
        guardianLink: String? = nil,
        guardianMethod: String? = nil,
        guardianMethods: [GuardianMethod]? = nil
    ) {
        self.requestUuid = requestUuid
        self.noticeUuid = noticeUuid
        self.status = status
        self.declaredBand = declaredBand
        self.expiresAt = expiresAt
        self.guardianLink = guardianLink
        self.guardianMethod = guardianMethod
        self.guardianMethods = guardianMethods
    }

    /// The same request naming `methods` as the ones the workspace allows.
    func withGuardianMethods(_ methods: [GuardianMethod]?) -> ChildConsentRequest {
        ChildConsentRequest(
            requestUuid: requestUuid,
            noticeUuid: noticeUuid,
            status: status,
            declaredBand: declaredBand,
            expiresAt: expiresAt,
            guardianLink: guardianLink,
            guardianMethod: guardianMethod,
            guardianMethods: methods
        )
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        requestUuid = try container.decode(String.self, forKey: .requestUuid)
        noticeUuid = try container.decodeIfPresent(String.self, forKey: .noticeUuid) ?? ""
        status = try container.decodeIfPresent(String.self, forKey: .status) ?? ""
        declaredBand = try container.decodeIfPresent(String.self, forKey: .declaredBand) ?? ""
        expiresAt = try container.decodeIfPresent(String.self, forKey: .expiresAt) ?? ""
        guardianLink = try container.decodeIfPresent(String.self, forKey: .guardianLink)
        guardianMethod = try container.decodeIfPresent(String.self, forKey: .guardianMethod)
        guardianMethods = try container.decodeIfPresent([String].self, forKey: .guardianMethods)?
            .compactMap(GuardianMethod.init(rawValue:))
    }
}

/// The guardian confirmed their code: the steps that follow open in the browser.
struct GuardianHandover: Decodable, Equatable, Sendable {
    let request: ChildConsentRequest
    let guardianToken: String
    /// Absent from a ledger older than the SDK's on-device support.
    let guardianUrl: String?

    enum CodingKeys: String, CodingKey {
        case request
        case guardianToken = "guardian_token"
        case guardianUrl = "guardian_url"
    }
}

/// A contact the guardian typed, as the ledger takes it.
struct GuardianContact: Equatable, Sendable {
    let channel: PrivacyCenterSignInContact.Channel
    let contact: String
}

/// What the handed-over screen needs from a confirmed code.
struct ChildFlowHandover: Equatable, Sendable {
    let guardianUrl: String?
    let channel: PrivacyCenterSignInContact.Channel
}

/// Where the child is in the under-18 flow, after the age question.
enum ChildFlowStep: Equatable, Sendable {
    case details
    case method
    case link
    case handover
    case handedOver
    case invited
}

/// What the child enters before the guardian is reached. The date of birth
/// is `YYYY-MM-DD`, empty until one is picked.
struct ChildConsentFormData: Equatable, Sendable {
    var childName = ""
    var dateOfBirth = ""
    var guardianName = ""

    subscript(field: ChildConsentFormField) -> String {
        get {
            switch field {
            case .childName:
                return childName
            case .dateOfBirth:
                return dateOfBirth
            case .guardianName:
                return guardianName
            }
        }
        set {
            switch field {
            case .childName:
                childName = newValue
            case .dateOfBirth:
                dateOfBirth = newValue
            case .guardianName:
                guardianName = newValue
            }
        }
    }
}

/// The form's fields, in the order they are shown.
enum ChildConsentFormField: String, CaseIterable, Sendable {
    case childName
    case dateOfBirth
    case guardianName
}

/// Field errors, and the error a failed age gate leaves under the form.
struct ChildConsentFormErrors: Equatable, Sendable {
    var fields: [ChildConsentFormField: String] = [:]
    var submit: String?

    var isEmpty: Bool { fields.isEmpty && submit == nil }

    subscript(field: ChildConsentFormField) -> String? {
        fields[field]
    }
}

/// What the "link sent" screen shows for a request.
enum GuardianInviteView: Equatable, Sendable {
    case waiting
    case granted
    case expired
    case unavailable
}
