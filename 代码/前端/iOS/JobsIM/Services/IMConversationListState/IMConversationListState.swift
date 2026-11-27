//
//  IMConversationListState.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import Foundation
import JobsIMCore

@MainActor
enum IMConversationListState {
    private static let collection = "conversation-list-view"

    static func states(in namespace: IMNamespace) -> [String: IMJSON] {
        let entries = (try? IMSession.shared.store.list(collection, namespace: namespace)) ?? []
        return Dictionary(entries.map { ($0["id"].text, $0) }, uniquingKeysWith: { first, _ in first })
    }

    static func save(_ changes: [String: IMJSON], conversation: String, in namespace: IMNamespace) throws {
        let session = IMSession.shared
        guard session.namespace == namespace else {
            throw IMSession.SessionError.noInstance
        }
        var state = states(in: namespace)[conversation]?.fields ?? ["id": .string(conversation)]
        state.merge(changes) { _, latest in latest }
        try session.store.save([.object(state)], collection: collection, namespace: namespace)
    }

    static func acceptedMessages(_ conversation: String, in namespace: IMNamespace) -> [IMJSON] {
        let session = IMSession.shared
        guard session.namespace == namespace else {
            return []
        }
        let cutoff = IMChatHistoryCutoff.load(conversation, namespace: namespace)
        return session.cachedMessages(conversation).filter { message in
            let status = message["status"].text
            return (status.isEmpty || status == "accepted" || status == "demo")
                && message["deleted"] != .bool(true) && message["contentUnavailable"] != .bool(true)
                && cutoff.map { IMChatHistoryCutoff.includes(message, after: $0) } != false
        }
    }

    static func pendingIncomingCount(in namespace: IMNamespace) -> Int {
        let session = IMSession.shared
        guard session.namespace == namespace, !namespace.account.isEmpty,
            session.demo || session.currentCredentialPair != nil
        else {
            return 0
        }
        let store = session.store
        let conversations = (try? store.list("conversations", namespace: namespace)) ?? []
        let local = states(in: namespace)
        let cutoffs = IMChatHistoryCutoff.forAccount(namespace)
        let authoritative = session.personalStatesEnabled
        let views = authoritative ? (try? store.list("self:conversation_view", namespace: namespace)) ?? [] : []
        let reads = authoritative ? (try? store.list("self:read_state", namespace: namespace)) ?? [] : []
        let observations = authoritative ? (try? store.list("self:read_observation", namespace: namespace)) ?? [] : []
        let viewsByConversation = Dictionary(views.map { ($0["conversationId"].text, $0) }, uniquingKeysWith: { first, _ in first })
        let readsByConversation = Dictionary(reads.map { ($0["conversationId"].text, $0) }, uniquingKeysWith: { first, _ in first })
        let observationsByConversation = Dictionary(grouping: observations) { $0["conversationId"].text }
        return conversations.reduce(into: 0) { total, conversation in
            let id = conversation["id"].text
            let state = local[id] ?? .null
            let view = authoritative ? viewsByConversation[id] ?? .null : state["fallbackView"]
            guard !id.isEmpty, conversation["kind"].text != "self", conversation["readOnly"] != .bool(true),
                view["hidden"] != .bool(true)
            else {
                return
            }
            let messages = (try? store.list("messages:" + id, namespace: namespace)) ?? []
            let unread = authoritative ? [] : ((try? store.list("unread:" + id, namespace: namespace)) ?? [])
            let read = readsByConversation[id] ?? .null
            let observed = observationsByConversation[id] ?? []
            total += countPendingIncoming(messages, unread: unread, conversation: conversation, account: namespace.account,
                                          authoritative: authoritative, read: read, observations: observed,
                                          cutoff: cutoffs[id], explicitRead: state["readMarker"])
        }
    }

    static func countPendingIncoming(_ messages: [IMJSON], unread: [IMJSON], conversation: IMJSON, account: String,
                                     authoritative: Bool, read: IMJSON, observations: [IMJSON],
                                     cutoff: IMJSON?, explicitRead: IMJSON) -> Int {
        let generation = conversation["membershipGeneration"]
        let point = read["membershipGeneration"] == generation && read["writable"] == .bool(true)
            ? read["readPoint"] : .null
        let observed = Set(observations.filter {
            $0["membershipGeneration"] == generation && $0["currentlyApplicable"] == .bool(true)
                && $0["eligibleAtObservation"] == .bool(true)
        }.map { $0["messageId"].text })
        let unreadIDs = Set(unread.map { $0["id"].text })
        return messages.reduce(into: 0) { total, message in
            let id = message["id"].text
            let sender = message["senderId"].text
            let status = message["status"].text
            guard !id.isEmpty, !sender.isEmpty, sender != account,
                status.isEmpty || status == "accepted" || status == "demo",
                message["deleted"] != .bool(true), message["contentUnavailable"] != .bool(true),
                cutoff.map({ IMChatHistoryCutoff.includes(message, after: $0) }) != false,
                explicitRead == .null || IMChatHistoryCutoff.includes(message, after: explicitRead)
            else {
                return
            }
            if authoritative {
                guard !observed.contains(id),
                    let epoch = UInt64(message["creationEpoch"].text), epoch > 0,
                    let sequence = UInt64(message["creationSequence"].text), sequence > 0
                else {
                    return
                }
                let readEpoch = UInt64(point["epoch"].text) ?? 0
                let readSequence = UInt64(point["sequence"].text) ?? 0
                if epoch > readEpoch || epoch == readEpoch && sequence > readSequence {
                    total += 1
                }
            } else if unreadIDs.contains(id) {
                total += 1
            }
        }
    }

    static func countAfterExplicitRead(_ item: IMJSON, state: IMJSON, in namespace: IMNamespace) -> IMJSON {
        guard state["readMarker"] != .null else {
            return item["unreadCount"]
        }
        let count = IMConversationCell.unreadCount(item.setting("personalView", .null))
        let known = acceptedMessages(item["id"].text, in: namespace).filter {
            $0["senderId"].text != namespace.account
                && IMChatHistoryCutoff.includes($0, after: state["readMarker"])
        }.count
        let afterCount = max(0, count - (Int(state["readCount"].text) ?? 0))
        return .number(Decimal(min(count, max(known, afterCount))))
    }

    static func readChanges(for item: IMJSON, in namespace: IMNamespace) -> [String: IMJSON] {
        let messages = acceptedMessages(item["id"].text, in: namespace)
        let newest = messages.last ?? .null
        let marker = IMJSON.object([
            "creationEpoch": newest["creationEpoch"],
            "creationSequence": newest["creationSequence"],
            "createdAt": newest["createdAt"].text.isEmpty
                ? .string(ISO8601DateFormatter().string(from: Date())) : newest["createdAt"],
        ])
        return [
            "readMarker": marker,
            "readCount": .number(Decimal(IMConversationCell.unreadCount(item.setting("personalView", .null)))),
        ]
    }
}
