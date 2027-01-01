//
//  IMCreateGroupService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月30日，星期一.
//

import CryptoKit
import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
struct IMCreateGroupService {

    static let minimumInvites = 2
    static let maximumInvites = 199
    let session: IMSession

    static func eligibleContacts(
        _ contacts: [IMJSON],
        in session: IMSession,
        namespace: IMNamespace
    ) -> [IMJSON] {
        let relationships = (try? session.store.list("relationships",
                                                     namespace: namespace)) ?? []
        let blocked = Set(relationships.filter {
            $0["blockedByMe"] == .bool(true)
        }.map {
            $0.firstText("peerId",
                         "id").lowercased()
        })
        var seen = Set<String>()
        return contacts.filter { contact in
            let id = contact["id"].text.lowercased()
            return !id.isEmpty && id != namespace.account.lowercased()
                && contact["blockedByMe"] != .bool(true) && !blocked.contains(id)
                && (session.demo || UUID(uuidString: id) != nil) && seen.insert(id).inserted
        }
    }

    func create(
        inviting invited: Set<String>,
        contacts: [IMJSON],
        namespace: IMNamespace,
        family: String?
    ) async throws -> IMJSON {
        let isCurrent = {
            return self.session.namespace == namespace
                && self.session.currentCredentialPair?.familyID == family
                && (self.session.demo || family != nil)
        }
        guard isCurrent() else {
            throw CancellationError()
        }
        guard (Self.minimumInvites...Self.maximumInvites).contains(invited.count) else {
            throw IMAPIError(status: 400,
                             code: "GROUP_SIZE_INVALID",
                             message: "Select at least two contacts")
        }
        let eligible = Set(Self.eligibleContacts(contacts,
                                                 in: session,
                                                 namespace: namespace).map {
                                                     $0["id"].text.lowercased()
                                                 })
        guard invited.isSubset(of: eligible) else {
            throw IMAPIError(status: 403,
                             code: "FRIENDSHIP_REQUIRED",
                             message: "Contact eligibility changed")
        }
        let members = invited.sorted()
        if session.demo {
            let memberIDs = [session.user["id"].text] + members
            let conversation: IMJSON = .object([
                "id": .string(UUID().uuidString.lowercased()),
                "title": .string(IMStrings.text("groupChats") + "（\(memberIDs.count)）"),
                "usesDefaultTitle": .bool(true),
                "memberCount": .number(Decimal(memberIDs.count)),
                "kind": .string("group"),
                "ownerId": session.user["id"],
                "memberIds": .array(memberIDs.map(IMJSON.string)),
            ])
            try session.store.save([conversation],
                                   collection: "conversations",
                                   namespace: namespace)
            return conversation
        }

        let collection = "conversation-open-outbox"
        let digest = SHA256.hash(data: Data(members.joined(separator: ",").utf8))
        let key = "group:" + digest.map {
            String(format: "%02x",
                   $0)
        }.joined()
        let stored = try session.store.list(collection,
                                            namespace: namespace).first {
                                                $0["id"] == .string(key)
                                            }
        let proposal: IMJSON = stored ?? .object([
            "id": .string(key),
            "kind": .string("group"),
            "contactSelection": .bool(true),
            "requestId": .string(UUID().uuidString.lowercased()),
            "title": .string(""),
            "memberIds": .array(members.map(IMJSON.string)),
        ])
        if stored == nil {
            try session.store.save([proposal],
                                   collection: collection,
                                   namespace: namespace)
        }
        let request = proposal.fields.filter {
            $0.key != "id"
        }
        let response = try await session.authorized(synchronizationFamily: family) { api, token in
            return try await api.request("conversations",
                                         method: "POST",
                                         body: request,
                                         token: token,
                                         timeout: 15)
        }
        guard isCurrent(),
              let family else {
            throw IMSession.SessionError.invalidInstance
        }
        try session.installCreatedGroup(response,
                                        namespace: namespace,
                                        family: family)
        // 建群会更新权限。先等新快照落库，再让聊天页提交首条消息。
        // 未确认时保留原请求号，重试沿用同一建群请求。
        let synchronized = await session.synchronizeAuthoritatively()
        guard isCurrent(), !Task.isCancelled else {
            throw CancellationError()
        }
        guard synchronized,
              let current = try session.store.record(response["id"].text,
                                                     collection: "conversations",
                                                     namespace: namespace),
              current["kind"] == .string("group"),
              current["state"] == .string("active"),
              current["membershipGeneration"] == response["membershipGeneration"] else {
            try IMSyncProtocol.refuse("SYNC_CONTEXT_CHANGED")
        }
        try session.store.remove(key,
                                 collection: collection,
                                 namespace: namespace)
        return response
    }
}
