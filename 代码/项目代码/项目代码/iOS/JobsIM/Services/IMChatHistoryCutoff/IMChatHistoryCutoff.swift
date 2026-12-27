//
//  IMChatHistoryCutoff.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import Foundation
import JobsIMCore  // 即时通讯基础模型与协议

@MainActor
enum IMChatHistoryCutoff {

    private static let collection = "chat-history-cutoff"

    private static func deletionCollection(_ conversation: String) -> String {
        return "chat-deleted:" + conversation
    }

    private static func deletionKeys(_ message: IMJSON) -> [String] {
        let id = message["id"].text
        let client = message["clientMsgId"].text
        let sender = message["senderId"].text
        var keys = id.isEmpty ? [] : ["server:" + id]
        // The same local message can acquire a different ID after server acknowledgement.
        if !client.isEmpty,
           !sender.isEmpty {
            keys.append("client:" + sender + ":" + client)
        }
        return keys
    }

    static func removeDeleted(
        _ messages: [IMJSON],
        conversation: String,
        namespace: IMNamespace
    ) -> [IMJSON] {
        let markers = (try? IMSession.shared.store.list(deletionCollection(conversation),
                                                        namespace: namespace)) ?? []
        guard !markers.isEmpty else {
            return messages
        }
        let deleted = Set(markers.map {
            $0["id"].text
        })
        return messages.filter {
            deleted.isDisjoint(with: deletionKeys($0))
        }
    }

    static func deleteForSelf(
        _ message: IMJSON,
        conversation: String,
        namespace: IMNamespace
    ) throws {
        let session = IMSession.shared
        let keys = deletionKeys(message)
        guard session.namespace == namespace,
              !conversation.isEmpty,
              !keys.isEmpty else {
            throw IMSession.SessionError.noInstance
        }
        try session.store.save(keys.map {
            .object(["id": .string($0)])
        },
                               collection: deletionCollection(conversation),
                               namespace: namespace)
    }

    private static func order(_ row: IMJSON) -> (UInt64, UInt64)? {
        guard let epoch = UInt64(row["creationEpoch"].text),
              epoch > 0,
              let sequence = UInt64(row["creationSequence"].text),
              sequence > 0
        else {
            return nil
        }
        return (epoch, sequence)
    }

    static func load(
        _ conversation: String,
        namespace: IMNamespace
    ) -> IMJSON? {
        let markers = try? IMSession.shared.store.list(collection,
                                                       namespace: namespace)
        return markers?.first {
            $0["id"].text == conversation
        }
    }

    static func forAccount(_ namespace: IMNamespace) -> [String: IMJSON] {
        let markers = (try? IMSession.shared.store.list(collection,
                                                        namespace: namespace)) ?? []
        return Dictionary(markers.map {
            ($0["id"].text, $0)
        },
                          uniquingKeysWith: { first, _ in
                              first
                          })
    }

    static func includes(
        _ message: IMJSON,
        after cutoff: IMJSON
    ) -> Bool {
        // Unsent messages can acquire a server ID later. Their original client ID remains stable.
        let clientID = message["clientMsgId"].text
        if !clientID.isEmpty && cutoff["clientIDs"].list.contains(.string(clientID)) {
            return false
        }
        if let known = order(message),
           let boundary = order(cutoff) {
            return known > boundary
        }
        let date = message["createdAt"].text
        return !date.isEmpty && date > cutoff["createdAt"].text
    }

    static func latestAfterDeletion(
        _ conversation: String,
        cutoff: IMJSON
    ) -> IMJSON? {
        return IMSession.shared.cachedMessages(conversation).last {
            $0["deleted"] != .bool(true) && includes($0,
                                                     after: cutoff)
        }
    }

    // Deletion changes the local list, not membership. Both directories reopen
    // a row only when the message list has a new preview past the same boundary.
    static func listedGroups(_ groups: [IMJSON]) -> [IMJSON] {
        let namespace = IMSession.shared.namespace
        let markers = forAccount(namespace)
        let states = IMConversationListState.states(in: namespace)
        return groups.filter { group in
            let id = group["id"].text
            guard group["kind"].text == "group",
                  group["state"].text != "dissolved" else {
                return false
            }
            guard let cutoff = markers[id],
                  states[id]?["deletedFromList"] == .bool(true) else {
                return true
            }
            return latestAfterDeletion(id,
                                       cutoff: cutoff) != nil
        }
    }

    static func clear(
        _ messages: [IMJSON],
        conversation: String,
        namespace: IMNamespace
    ) throws {
        let session = IMSession.shared
        guard session.namespace == namespace,
              !conversation.isEmpty else {
            throw IMSession.SessionError.noInstance
        }
        let old = load(conversation,
                       namespace: namespace) ?? .null
        let boundary = (messages + [old]).compactMap(order).max {
            $0 < $1
        }
        let date = (messages + [old]).map {
            $0["createdAt"].text
        }.max() ?? ""
        let clientIDs = Set(old["clientIDs"].list.map {
            $0.text
        }).union(
            messages.filter {
                order($0) == nil
            }.map {
                $0["clientMsgId"].text
            }.filter {
                !$0.isEmpty
            }
        )
        let marker = IMJSON.object([
            "id": .string(conversation),
            "creationEpoch": boundary.map {
                .string(String($0.0))
            } ?? .null,
            "creationSequence": boundary.map {
                .string(String($0.1))
            } ?? .null,
            "createdAt": .string(date),
            "clientIDs": .array(clientIDs.sorted().map(IMJSON.string)),
        ])
        try session.store.save([marker],
                               collection: collection,
                               namespace: namespace)
    }
}
