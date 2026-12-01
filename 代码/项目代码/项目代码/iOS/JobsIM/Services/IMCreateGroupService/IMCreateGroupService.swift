//
//  IMCreateGroupService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月30日，星期一.
//

import CryptoKit
import Foundation
import JobsIMCore

@MainActor
struct IMCreateGroupService {

    static let minimumInvites = 2
    static let maximumInvites = 199
    let session: IMSession

    static func eligibleContactIDs(in session: IMSession, namespace: IMNamespace) throws -> Set<String> {
        let contacts = try session.store.list("contacts", namespace: namespace)
        let relationships = try session.store.list("relationships", namespace: namespace)
        let blocked = Set(relationships.filter { $0["blockedByMe"] == .bool(true) }.map {
            $0.firstText("peerId", "id").lowercased()
        })
        return Set(contacts.compactMap { contact in
            let id = contact.firstText("peerId", "id").lowercased()
            guard !id.isEmpty, id != namespace.account.lowercased(),
                  contact["blockedByMe"] != .bool(true), session.demo || UUID(uuidString: id) != nil else {
                return nil
            }
            return id
        }).subtracting(blocked)
    }

    func create(inviting invited: Set<String>, namespace: IMNamespace, family: String?) async throws -> IMJSON {
        let isCurrent = {
            return self.session.namespace == namespace
                && self.session.currentCredentialPair?.familyID == family
                && (self.session.demo || family != nil)
        }
        guard isCurrent(), (Self.minimumInvites...Self.maximumInvites).contains(invited.count),
              try invited.isSubset(of: Self.eligibleContactIDs(in: session, namespace: namespace)) else {
            throw IMSession.SessionError.invalidInstance
        }
        let members = invited.sorted()
        if session.demo {
            let memberIDs = [namespace.account] + members
            let conversation: IMJSON = .object([
                "id": .string(UUID().uuidString.lowercased()),
                "title": .string(IMStrings.text("groupChats") + "（\(memberIDs.count)）"),
                "usesDefaultTitle": .bool(true),
                "memberCount": .number(Decimal(memberIDs.count)),
                "kind": .string("group"),
                "ownerId": session.user["id"],
                "memberIds": .array(memberIDs.map(IMJSON.string)),
            ])
            try session.store.save([conversation], collection: "conversations", namespace: namespace)
            return conversation
        }

        let collection = "conversation-open-outbox"
        let digest = SHA256.hash(data: Data(members.joined(separator: ",").utf8))
        let key = "group:" + digest.map { String(format: "%02x", $0) }.joined()
        let stored = try session.store.list(collection, namespace: namespace).first {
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
            try session.store.save([proposal], collection: collection, namespace: namespace)
        }
        let request = proposal.fields.filter { $0.key != "id" }
        let response = try await session.action("conversations", body: request)
        guard isCurrent(), response["kind"] == .string("group"),
              UUID(uuidString: response["id"].text) != nil else {
            throw IMSession.SessionError.invalidInstance
        }
        await session.synchronizeAuthoritatively()
        guard isCurrent() else {
            throw IMSession.SessionError.noInstance
        }
        try session.store.remove(key, collection: collection, namespace: namespace)
        return response
    }
}
