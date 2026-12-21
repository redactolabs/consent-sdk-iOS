import Foundation

/// How a profile in the identity list relates to the signed-in visitor.
public enum ProfileRelationship: String, Codable, Sendable, Equatable {
    /// One of the visitor's own profiles.
    case ownProfile = "self"
    /// A child the visitor manages as their guardian.
    case child
}

public struct IdentityCandidate: Codable, Sendable, Equatable, Identifiable {
    public let uuid: String
    public let orgUserId: String?
    public let primaryEmail: String?
    public let primaryMobile: String?
    /// Sent by a server that knows about guardians; nil from an older one,
    /// and for a value this SDK does not know.
    public let relationship: ProfileRelationship?
    /// On a child row: the visitor's own profile that is the child's guardian.
    public let guardianPrincipalUuid: String?
    /// The child's 18th birthday (`YYYY-MM-DD`), when the guardianship ends.
    public let adulthoodAt: String?
    /// One of the visitor's own profiles whose consents a guardian manages.
    /// Shown in the picker, never selectable.
    public let underGuardianship: Bool

    public var id: String { uuid }

    public init(
        uuid: String,
        orgUserId: String? = nil,
        primaryEmail: String? = nil,
        primaryMobile: String? = nil,
        relationship: ProfileRelationship? = nil,
        guardianPrincipalUuid: String? = nil,
        adulthoodAt: String? = nil,
        underGuardianship: Bool = false
    ) {
        self.uuid = uuid
        self.orgUserId = orgUserId
        self.primaryEmail = primaryEmail
        self.primaryMobile = primaryMobile
        self.relationship = relationship
        self.guardianPrincipalUuid = guardianPrincipalUuid
        self.adulthoodAt = adulthoodAt
        self.underGuardianship = underGuardianship
    }

    enum CodingKeys: String, CodingKey {
        case uuid
        case orgUserId = "org_user_id"
        case primaryEmail = "primary_email"
        case primaryMobile = "primary_mobile"
        case relationship
        case guardianPrincipalUuid = "guardian_principal_uuid"
        case adulthoodAt = "adulthood_at"
        case underGuardianship = "under_guardianship"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        uuid = try container.decodeIfPresent(String.self, forKey: .uuid) ?? ""
        orgUserId = try container.decodeIfPresent(String.self, forKey: .orgUserId)
        primaryEmail = try container.decodeIfPresent(String.self, forKey: .primaryEmail)
        primaryMobile = try container.decodeIfPresent(String.self, forKey: .primaryMobile)
        relationship = (try? container.decodeIfPresent(String.self, forKey: .relationship)).flatMap {
            $0.flatMap(ProfileRelationship.init(rawValue:))
        }
        guardianPrincipalUuid = try? container.decodeIfPresent(String.self, forKey: .guardianPrincipalUuid)
        adulthoodAt = try? container.decodeIfPresent(String.self, forKey: .adulthoodAt)
        underGuardianship = (try? container.decodeIfPresent(Bool.self, forKey: .underGuardianship)) ?? false
    }
}

public struct IdentityListResponse: Codable, Sendable, Equatable {
    public let identities: [IdentityCandidate]
}

public struct SelectPrincipalResponse: Codable, Sendable, Equatable {
    public let token: String
    public let refreshToken: String

    enum CodingKeys: String, CodingKey {
        case token
        case refreshToken = "refresh_token"
    }
}

public enum ProfileGatePhase: Sendable, Equatable {
    case checking
    case picking
    case resolved
    /// A child whose guardian manages their consents: the Privacy Center is
    /// replaced by a screen that says so.
    case guardianManaged
}

/// One of the visitor's own profiles, with the children it is guardian of.
struct ProfileGroup: Equatable, Sendable {
    let profile: IdentityCandidate
    let children: [IdentityCandidate]
}

/// The picker's rows as a tree. A child whose guardian profile is not among
/// the rows is kept in `orphans` rather than dropped.
struct ProfileTree: Equatable, Sendable {
    let groups: [ProfileGroup]
    let orphans: [IdentityCandidate]
}

/// The `acting_guardian` claim of a token a guardian holds in a child's account.
struct ActingGuardian: Equatable, Sendable {
    let guardianPrincipalUuid: String
    let childPrincipalUuid: String
    let contact: String
    let channel: String
}

public struct ProfileRowLabels: Sendable, Equatable {
    public let primary: String
    public let secondary: [String]
}
