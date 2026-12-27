//
//  IMGroupInviteConfirmation.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import Foundation
import JobsIMCore  // 即时通讯基础模型与协议

@MainActor
enum IMGroupInviteConfirmation {

    static func get() async throws -> Bool {
        let current = try await request("conversations/invitation-confirmation")
        return try enabled(current)
    }

    static func set(_ value: Bool) async throws -> Bool {
        let result = try await request("conversations/invitation-confirmation",
                                       method: "PUT",
                                       body: ["enabled": .bool(value)])
        return try enabled(result)
    }

    static func inbox() async throws -> [IMJSON] {
        let value = try await request("conversations/member-invitations")
        return value["items"].list.filter { item in
            guard let url = URL(string: item["link"].text) else {
                return false
            }
            return inviteID(in: url)?.caseInsensitiveCompare(item["id"].text) == .orderedSame
        }
    }

    static func notices(in conversation: String) async throws -> [IMJSON] {
        guard UUID(uuidString: conversation) != nil else {
            throw IMSession.SessionError.invalidInstance
        }
        return try await request("conversations/" + conversation + "/member-invitations")["items"].list
    }

    static func accept(_ url: URL) async throws -> IMJSON {
        guard let id = inviteID(in: url) else {
            throw IMSession.SessionError.invalidInstance
        }
        let result = try await request("conversations/member-invitations/accept",
                                       method: "POST",
                                       body: ["inviteId": .string(id)])
        let chat = result["conversation"]
        guard result["status"] == .string("joined"),
              chat["kind"] == .string("group"),
              UUID(uuidString: chat["id"].text) != nil
        else {
            throw IMSession.SessionError.invalidInstance
        }
        return chat
    }

    static func inviteID(in url: URL) -> String? {
        guard url.scheme?.lowercased() == "jobsim",
              url.host?.lowercased() == "group-invitation",
              url.query == nil,
              url.fragment == nil,
              url.port == nil,
              url.user == nil,
              url.pathComponents.count == 2,
              let id = UUID(uuidString: url.lastPathComponent)
        else {
            return nil
        }
        return id.uuidString.lowercased()
    }

    private static func enabled(_ value: IMJSON) throws -> Bool {
        guard case .bool(let enabled) = value["enabled"] else {
            throw IMSession.SessionError.invalidInstance
        }
        return enabled
    }

    private static func request(
        _ path: String,
        method: String = "GET",
        body: [String: IMJSON] = [:]
    ) async throws -> IMJSON {
        let session = IMSession.shared
        guard let pair = session.currentCredentialPair,
              !session.demo else {
            throw IMSession.SessionError.noInstance
        }
        let value = try await session.action(path,
                                             method: method,
                                             body: body)
        guard session.namespace == pair.namespace,
              session.currentCredentialPair?.familyID == pair.familyID,
              !Task.isCancelled
        else {
            throw IMSession.SessionError.noInstance
        }
        return value
    }
}
