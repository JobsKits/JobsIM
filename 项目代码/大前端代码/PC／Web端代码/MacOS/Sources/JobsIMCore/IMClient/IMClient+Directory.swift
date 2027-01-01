//
//  IMClient+Directory.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation

extension IMClient {

    struct ContactRelationship: Decodable,
                                Sendable {

        let peerId: String
        let friend: Bool
        let blockedByMe: Bool
    }

    func relationship(userID: String) async throws -> ContactRelationship {
        let data = try await request("contacts/\(userID)/relationship")
        let result: ContactRelationship = try decode(data)
        guard result.peerId == userID else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return result
    }

    func setBlocked(
        _ blocked: Bool,
        userID: String
    ) async throws {
        let data = try await request("blocks/\(userID)",
                                     method: blocked ? "PUT" : "DELETE")
        let result: [String: Bool] = try decode(data)
        guard result["blocked"] == blocked else {
            throw IMClientError("INVALID_RESPONSE")
        }
    }

    func removeContact(userID: String) async throws {
        let data = try await request("contacts/\(userID)",
                                     method: "DELETE")
        let result: [String: String] = try decode(data)
        guard result["status"] == "removed" else {
            throw IMClientError("INVALID_RESPONSE")
        }
    }

    private struct Directory: Decodable {

        struct Invitation: Decodable {

            let id: String
            let requesterId: String
            let recipientId: String
            let state: String
            let requester: IMUser?
        }

        let items: [IMUser]?
        let requests: [Invitation]?
    }

    private struct Creation: Encodable {

        let kind: String
        let memberIds: [String]
        let title: String
        let viaUsername: Bool
        let contactSelection: Bool
        let requestId: String
    }

    func contacts() async throws -> [IMUser] {
        let data = try await request("contacts")
        let directory: Directory = try decode(data)
        let users = directory.items ?? []
        for user in users {
            names[user.id] = user
        }
        return users
    }

    func pendingContacts() async throws -> [IMContactRequest] {
        let data = try await request("contacts")
        let directory: Directory = try decode(data)
        let me = try session().user.id
        return (directory.requests ?? []).compactMap { invitation in
            guard invitation.state == "pending",
                  invitation.recipientId == me,
                  let user = invitation.requester,
                  user.id == invitation.requesterId else {
                return nil
            }
            names[user.id] = user
            return IMContactRequest(id: invitation.id,
                                    user: user)
        }
    }

    func requestContact(userID: String) async throws {
        let body = ["userId": userID,
                    "requestId": Self.nonce()]
        _ = try await request("contacts/requests",
                              body: try JSONEncoder.make().encode(body))
    }

    func respond(
        requestID: String,
        accept: Bool
    ) async throws {
        let action = accept ? "accept" : "reject"
        _ = try await request("contacts/requests/\(requestID)/\(action)",
                              body: Data("{}".utf8))
    }

    func users(query: String) async throws -> [IMUser] {
        let value = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty {
            return []
        }
        let filter = URLQueryItem(name: "q",
                                  value: value)
        let data = try await request("users",
                                     query: [filter])
        let found: List<IMUser> = try decode(data)
        for user in found.items {
            names[user.id] = user
        }
        return found.items
    }

    func direct(username: String) async throws -> IMConversation {
        let me = try session().user
        if me.username == username {
            return try await direct(userID: me.id)
        }
        let found = try await users(query: username)
        guard let user = found.first(where: {
            return $0.username == username
        }) else {
            throw IMClientError("USERNAME_NOT_FOUND")
        }
        return try await create(kind: "direct",
                                ids: [user.id],
                                viaUsername: true)
    }

    func direct(userID: String) async throws -> IMConversation {
        let mine = try session().user.id == userID
        return try await create(kind: mine ? "self" : "direct",
                                ids: mine ? [] : [userID])
    }

    func group(
        title: String,
        memberIDs: [String],
        requestID: String = IMClient.nonce()
    ) async throws -> IMConversation {
        let me = try session().user.id
        let others = Set(memberIDs).subtracting([me]).sorted()
        guard others.count >= 2 else {
            throw IMClientError("INVALID_PARTICIPANTS")
        }
        return try await create(kind: "group",
                                ids: others,
                                title: title,
                                requestID: requestID)
    }

    private func create(
        kind: String,
        ids: [String],
        title: String = "",
        viaUsername: Bool = false,
        requestID: String = IMClient.nonce()
    ) async throws -> IMConversation {
        let body = Creation(kind: kind,
                            memberIds: ids,
                            title: title,
                            viaUsername: viaUsername,
                            contactSelection: kind == "group",
                            requestId: requestID)
        let data = try await request("conversations",
                                     body: try JSONEncoder.make().encode(body))
        let result: IMConversation = try decode(data)
        guard result.kind == kind, !result.id.isEmpty else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return remember(result)
    }

    func conversations() async throws -> [IMConversation] {
        let data = try await request("conversations")
        let found: List<IMConversation> = try decode(data)
        return found.items.map { conversation in
            return remember(conversation)
        }
    }

    func conversation(_ id: String) async throws -> IMConversation {
        let data = try await request("conversations/\(id)")
        let result: IMConversation = try decode(data)
        guard result.id == id else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return remember(result)
    }

    private func remember(_ room: IMConversation) -> IMConversation {
        if rooms[room.id]?.membershipGeneration != room.membershipGeneration {
            previews[room.id] = nil
            anchors[room.id] = nil
            windows[room.id] = nil
        }
        rooms[room.id] = room
        var displayed = room
        if room.kind == "direct",
           let peer = room.memberIDs.first(where: {
               return $0 != credentials?.user.id
           }),
           let user = names[peer] {
            displayed.title = user.name
        } else if room.kind == "self" {
            displayed.title = "我的收藏夹"
        }
        if let last = previews[room.id] {
            if last.recalled {
                displayed.lastMessage = "消息已撤回"
            } else if last.contentUnavailable {
                displayed.lastMessage = "内容暂不可用"
            } else {
                displayed.lastMessage = last.text.isEmpty ? "[附件]" : last.text
            }
            displayed.updatedAt = last.createdAt
        }
        return displayed
    }
}
