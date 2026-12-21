import Foundation

// Child consent (DPDP §9): the guardian-invite flow on the Go ledger. The
// child's own session reaches these routes with its JWT. The ledger wraps
// every answer in {code, status, detail}; the payload is `detail`.
extension ConsentAPI {
    private static func childConsentUrl(accessToken: String, ledgerBaseUrl: String, path: String) throws -> URL {
        guard let decodedToken = JWTDecoder.decode(accessToken) else {
            throw RedactoAPIError.invalidToken
        }
        let org = decodedToken.organisationUuid
        let ws = decodedToken.workspaceUuid
        guard !org.isEmpty, !ws.isEmpty else {
            throw RedactoAPIError.invalidRequest("Invalid token: missing organization or workspace UUID")
        }
        return try NoticeBaseUrl.url(
            NoticeBaseUrl.publicUrl(host: ledgerBaseUrl, organisationUuid: org, workspaceUuid: ws, path: path)
        )
    }

    /// The request in `detail`, else the body itself.
    private static func childConsentRequest(from data: Data) throws -> ChildConsentRequest {
        let payload = responseDetail(data)
        do {
            let json = try JSONSerialization.data(withJSONObject: payload)
            return try JSONDecoder().decode(ChildConsentRequest.self, from: json)
        } catch {
            throw RedactoAPIError.decodingError(error)
        }
    }

    /// The guardian handover in `detail`, else the body itself.
    private static func guardianHandover(from data: Data) throws -> GuardianHandover {
        let payload = responseDetail(data)
        do {
            let json = try JSONSerialization.data(withJSONObject: payload)
            return try JSONDecoder().decode(GuardianHandover.self, from: json)
        } catch {
            throw RedactoAPIError.decodingError(error)
        }
    }

    /// Records that the visitor is under 18 and opens a child consent request.
    /// POST /public/.../notices/{notice}/age-gate
    static func submitChildAgeGate(
        accessToken: String,
        ledgerBaseUrl: String,
        noticeUuid: String,
        childName: String,
        dateOfBirth: String
    ) async throws -> ChildConsentRequest {
        let url = try childConsentUrl(accessToken: accessToken, ledgerBaseUrl: ledgerBaseUrl, path: "/notices/\(noticeUuid)/age-gate")
        let body: [String: String] = [
            "declared_band": "child",
            "child_name": childName,
            "date_of_birth": dateOfBirth,
        ]
        let data = try await APIClient.postData(
            url: url,
            headers: ["Authorization": "Bearer \(accessToken)"],
            body: try APIClient.encode(body),
            fallbackMessage: ChildConsentCopy.Errors.submit
        )
        return try childConsentRequest(from: data)
    }

    /// Names the guardian and sends them the consent link.
    /// POST /public/.../child-consent-requests/{request}/guardian
    static func inviteChildGuardian(
        accessToken: String,
        ledgerBaseUrl: String,
        requestUuid: String,
        guardianName: String,
        guardianEmail: String
    ) async throws -> ChildConsentRequest {
        let url = try childConsentUrl(
            accessToken: accessToken,
            ledgerBaseUrl: ledgerBaseUrl,
            path: "/child-consent-requests/\(requestUuid)/guardian"
        )
        let body: [String: String] = [
            "guardian_name": guardianName,
            "guardian_email": guardianEmail,
        ]
        let data = try await APIClient.postData(
            url: url,
            headers: ["Authorization": "Bearer \(accessToken)"],
            body: try APIClient.encode(body),
            fallbackMessage: ChildConsentCopy.Errors.submit
        )
        return try childConsentRequest(from: data)
    }

    /// Reads the child's own request, to learn when the guardian has answered.
    /// GET /public/.../child-consent-requests/{request}
    static func fetchChildConsentRequest(
        accessToken: String,
        ledgerBaseUrl: String,
        requestUuid: String
    ) async throws -> ChildConsentRequest {
        let url = try childConsentUrl(
            accessToken: accessToken,
            ledgerBaseUrl: ledgerBaseUrl,
            path: "/child-consent-requests/\(requestUuid)"
        )
        let data = try await APIClient.getRawData(
            url: url,
            headers: ["Authorization": "Bearer \(accessToken)"],
            fallbackMessage: ChildConsentCopy.Errors.check
        )
        return try childConsentRequest(from: data)
    }

    /// Sends the guardian, now holding the child's device, a code on the
    /// contact they typed. Sending again replaces the earlier code.
    /// POST /public/.../child-consent-requests/{request}/guardian/otp
    static func sendGuardianCode(
        accessToken: String,
        ledgerBaseUrl: String,
        requestUuid: String,
        guardianName: String,
        contact: GuardianContact
    ) async throws {
        let url = try childConsentUrl(
            accessToken: accessToken,
            ledgerBaseUrl: ledgerBaseUrl,
            path: "/child-consent-requests/\(requestUuid)/guardian/otp"
        )
        let body: [String: String] = [
            "guardian_name": guardianName,
            "channel": contact.channel.rawValue,
            "contact": contact.contact,
        ]
        _ = try await APIClient.postData(
            url: url,
            headers: ["Authorization": "Bearer \(accessToken)"],
            body: try APIClient.encode(body),
            fallbackMessage: ChildConsentCopy.Errors.codeSend
        )
    }

    /// Confirms the guardian's code and hands over the guardian page for them.
    /// POST /public/.../child-consent-requests/{request}/guardian/otp/verify
    static func verifyGuardianCode(
        accessToken: String,
        ledgerBaseUrl: String,
        requestUuid: String,
        code: String
    ) async throws -> GuardianHandover {
        let url = try childConsentUrl(
            accessToken: accessToken,
            ledgerBaseUrl: ledgerBaseUrl,
            path: "/child-consent-requests/\(requestUuid)/guardian/otp/verify"
        )
        let data = try await APIClient.postData(
            url: url,
            headers: ["Authorization": "Bearer \(accessToken)"],
            body: try APIClient.encode(["code": code]),
            fallbackMessage: ChildConsentCopy.Errors.codeConfirm
        )
        return try guardianHandover(from: data)
    }

    /// Ends an on-device attempt by emailing the guardian a link instead.
    /// POST /public/.../child-consent-requests/{request}/guardian/link
    static func sendGuardianLinkInstead(
        accessToken: String,
        ledgerBaseUrl: String,
        requestUuid: String
    ) async throws -> ChildConsentRequest {
        let url = try childConsentUrl(
            accessToken: accessToken,
            ledgerBaseUrl: ledgerBaseUrl,
            path: "/child-consent-requests/\(requestUuid)/guardian/link"
        )
        let data = try await APIClient.postData(
            url: url,
            headers: ["Authorization": "Bearer \(accessToken)"],
            body: Data(),
            fallbackMessage: ChildConsentCopy.Errors.submit
        )
        return try childConsentRequest(from: data)
    }
}
