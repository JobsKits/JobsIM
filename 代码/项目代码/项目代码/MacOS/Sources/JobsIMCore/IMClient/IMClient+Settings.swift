//
//  IMClient+Settings.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import Foundation

extension IMClient {

    struct Profile: Decodable,
                    Sendable {

        let id: String
        let username: String
        let displayName: String
        let signature: String
        let birthday: String?
        let address: String?
        let createdAt: Date?

        var fields: [String: String] {
            return ["displayName": displayName, "signature": signature,
                    "birthday": birthday ?? "", "address": address ?? ""]
        }
    }

    func profile(changes: [String: String] = [:]) async throws -> Profile {
        let data = try await request("me",
                                     body: changes.isEmpty ? nil : try JSONEncoder.make().encode(changes),
                                     method: changes.isEmpty ? "GET" : "PATCH")
        let result: Profile = try decode(data)
        let me = try session().user
        guard result.id == me.id, result.username == me.username,
              changes.allSatisfy({ result.fields[$0.key] == $0.value }) else {
            throw IMClientError("PROFILE_CONFLICT")
        }
        return result
    }

    struct ContactDetails: Decodable,
                           Sendable {

        let emails: [String]
        let phones: [String]
    }

    struct ContactBindings: Decodable,
                            Sendable {
        struct Item: Decodable,
                     Sendable {
            let value: String
        }

        let email: [Item]
        let phone: [Item]
        let delivery: [String: Bool]
        let simulated: Bool?
    }

    func contactBindings() async throws -> ContactBindings {
        return try decode(await request("me/contact-bindings"))
    }

    func bindContact(
        kind: String,
        value: String
    ) async throws -> String {
        return try await issueContact(kind: kind, value: value).challengeId
    }

    func issueContact(
        kind: String,
        value: String
    ) async throws -> ContactChallenge {
        let body = ["kind": kind, "value": value]
        let result: ContactChallenge = try decode(await request("me/contact-bindings/challenges",
                                                                body: JSONEncoder.make().encode(body)))
        return result
    }

    func confirmContact(
        challenge: String,
        code: String
    ) async throws -> ContactBindings {
        let body = ["challengeId": challenge, "code": code]
        return try decode(await request("me/contact-bindings/verify",
                                        body: JSONEncoder.make().encode(body)))
    }

    func contactDetails(
        kind: String = "",
        value: String = "",
        removing: Bool = false,
        previous: String? = nil
    ) async throws -> ContactDetails {
        var change = ["kind": kind, "value": value, "operation": removing ? "remove" : "add"]
        if let previous {
            change["operation"] = "replace"
            change["previousValue"] = previous
        }
        let data = try await request("me/profile-contact-details",
                                     body: kind.isEmpty ? nil : try JSONEncoder.make().encode(change),
                                     method: kind.isEmpty ? "GET" : "PUT")
        return try decode(data)
    }

    enum Privacy: CaseIterable,
                  Sendable {

        case discovery
        case invitations

        var path: String {
            return self == .discovery ? "me/profile-discovery" : "conversations/invitation-confirmation"
        }

        var key: String {
            return self == .discovery ? "allowed" : "enabled"
        }
    }

    func privacy(
        _ option: Privacy,
        value: Bool? = nil
    ) async throws -> Bool {
        let body = try value.map {
            return try JSONEncoder.make().encode([option.key: $0])
        }
        let data = try await request(option.path,
                                     body: body,
                                     method: value == nil ? "GET" : "PUT")
        let result: [String: Bool] = try decode(data)
        guard let actual = result[option.key], value == nil || actual == value else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return actual
    }

    struct Region: Decodable,
                   Sendable {

        let enabled: Bool
        let region: String?
    }

    struct Approximation: Encodable,
                          Sendable {

        let region: String
        let latitudeTenths: Int
        let longitudeTenths: Int
    }

    func location(
        sharing: Approximation? = nil,
        revoke: Bool = false
    ) async throws -> Region {
        let data = try await request("me/location",
                                     body: try sharing.map { try JSONEncoder.make().encode($0) },
                                     method: revoke ? "DELETE" : sharing == nil ? "GET" : "PUT")
        let result: Region = try decode(data)
        guard !result.enabled || result.region?.isEmpty == false,
              !revoke || !result.enabled,
              sharing == nil || (result.enabled && sharing?.region == result.region) else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return result
    }

    struct Devices: Decodable,
                    Sendable {

        struct Item: Decodable,
                     Sendable {

            let name: String
            let deviceId: String
            let createdAt: Date
            let expiresAt: Date
        }

        let currentDeviceId: String
        let items: [Item]
    }

    func devices() async throws -> Devices {
        let data = try await request("auth/sessions")
        let result: Devices = try decode(data)
        guard result.currentDeviceId == (try session().deviceId),
              result.items.contains(where: { $0.deviceId == result.currentDeviceId }) else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return result
    }

    func revokeDevice(_ id: String) async throws {
        guard UUID(uuidString: id) != nil, id != (try session().deviceId) else {
            throw IMClientError("INVALID_REQUEST")
        }
        let data = try await request("auth/sessions/\(id)",
                                     method: "DELETE")
        let result: [String: String] = try decode(data)
        guard result["status"] == "revoked" else {
            throw IMClientError("INVALID_RESPONSE")
        }
    }

    struct Report: Decodable,
                   Sendable,
                   Identifiable {

        let id: String
        let targetType: String
        let targetId: String
        let reason: String
        let state: String
        let createdAt: Date
    }

    func reports() async throws -> [Report] {
        let data = try await request("reports")
        let response: List<Report> = try decode(data)
        return response.items
    }

    func report(
        contact: String,
        reason: String,
        requestID: String
    ) async throws -> Report {
        let body = ["targetType": "user", "targetId": contact,
                    "reason": reason, "requestId": requestID]
        let data = try await request("reports",
                                     body: try JSONEncoder.make().encode(body))
        let result: Report = try decode(data)
        guard result.targetType == "user", result.targetId == contact else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return result
    }

    func exportAccount() async throws -> Data {
        struct Manifest: Decodable {

            let deploymentId: String
            let user: IMUser
            let includesChatBodies: Bool
            let includesCredentials: Bool
        }

        let data = try await request("me/export")
        let result: Manifest = try decode(data)
        guard result.user.id == (try session().user.id),
              result.deploymentId == instance?.deploymentID,
              !result.includesCredentials, !result.includesChatBodies else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return data
    }
}
