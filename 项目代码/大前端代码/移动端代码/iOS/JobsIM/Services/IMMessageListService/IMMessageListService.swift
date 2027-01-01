//
//  IMMessageListService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import Foundation
import JobsIMCore  // 即时通讯基础模型与协议

extension IMJSON {

    var groupDisplayTitle: String? {
        guard self["kind"].text == "group" else {
            return nil
        }
        let title = self["title"].text
        let defaultFlag = self["usesDefaultTitle"]
        let groupName = IMStrings.text("groupChats")
        let legacyDefault = defaultFlag == .null && (title.isEmpty || title == "群聊")
        guard defaultFlag == .bool(true) || legacyDefault else {
            return title
        }
        // Older snapshots may carry active IDs instead of a total. The server total also covers paginated rosters.
        let count = Int(self["memberCount"].text) ?? Set(
            self["memberIds"].list.map(\.text).filter {
                !$0.isEmpty
            }
        ).count
        guard count > 0 else {
            return title.isEmpty ? groupName : title
        }
        return groupName + "（\(count)）"
    }
}

@MainActor
final class IMMessageListService {

    private let session: IMSession

    init(session: IMSession = .shared) {
        self.session = session
    }

    func page(
        favorites: Bool,
        query: String = "",
        cursor: String = "0",
        limit: Int = 50
    ) async throws
        -> IMMessagePage {
        guard (1...100).contains(limit) else {
            throw IMSession.SessionError.invalidInstance
        }
        let namespace = session.namespace
        if session.demo {
            let conversations = try session.store.list("conversations",
                                                       namespace: namespace)
            var values: [IMJSON] = []
            for conversation in conversations {
                let id = conversation["id"].text
                for message in session.cachedMessages(id) {
                    if message["conversationId"].text.isEmpty {
                        // Older demo fixtures reuse message IDs across their seeded conversations.
                        let original = message["id"].text
                        values.append(message.setting("conversationId",
                                                      .string(id))
                            .setting("id",
                                     .string(id + ":" + original))
                            .setting("demoMessageID",
                                     .string(original)))
                    } else {
                        values.append(message)
                    }
                }
            }
            values = values.filter { item in
                let matches =
                    favorites
                    ? item["favorite"] == .bool(true)
                    : IMUI.match(query,
                                 in: item["text"].text) != nil
                return item["deleted"] != .bool(true) && matches
            }
            values.sort {
                $0["createdAt"].text > $1["createdAt"].text
            }
            let start = cursor.hasPrefix("demo:") ? Int(cursor.dropFirst(5)) ?? 0 : 0
            guard start >= 0 else {
                throw IMSession.SessionError.invalidInstance
            }
            let end = min(values.count,
                          start + limit)
            let items = start < values.count ? Array(values[start..<end]) : []
            return try IMMessagePage(
                .object([
                    "items": .array(items), "cursor": .string("demo:" + String(end)),
                    "hasMore": .bool(end < values.count),
                ]))
        }
        if !favorites {
            return try await session.searchLocally(query: query,
                                                   cursor: cursor,
                                                   limit: limit)
        }
        var path = "favorites?"
        path += "cursor=" + Self.escape(cursor) + "&limit=" + String(limit)
        let response = try await session.action(path,
                                                method: "GET")
        guard session.namespace == namespace else {
            throw IMSession.SessionError.noInstance
        }
        let items = try await openRows(response["items"].list)
        return try IMMessagePage(response.setting("items",
                                                  .array(items)))
    }

    private func openRows(_ rows: [IMJSON]) async throws -> [IMJSON] {
        let projection = session.sealedChat
        var items: [IMJSON] = []
        for row in rows {
            items.append(await projection.opened(row))
        }
        guard projection === session.sealedChat else {
            throw IMSession.SessionError.noInstance
        }
        return items
    }

    func conversation(_ id: String) async throws -> IMJSON {
        let namespace = session.namespace
        if session.demo {
            guard
                let value = try session.store.list("conversations",
                                                   namespace: namespace).first(
                    where: {
                        $0["id"].text == id
                    })
            else {
                throw IMSession.SessionError.invalidInstance
            }
            return value
        }
        let family = session.currentCredentialPair?.familyID
        var value = try await session.action("conversations/" + Self.escape(id),
                                             method: "GET",
                                             synchronizationFamily: family)
        guard session.namespace == namespace,
              session.currentCredentialPair?.familyID == family,
              value["id"].text == id else {
            throw IMSession.SessionError.noInstance
        }
        if value["kind"].text == "direct",
           value["title"].text.isEmpty {
            let members = try await session.action("conversations/" + Self.escape(id) + "/members",
                                                   method: "GET")
            guard session.namespace == namespace,
                  session.currentCredentialPair?.familyID == family else {
                throw IMSession.SessionError.noInstance
            }
            if let peer = members["items"].list.first(where: {
                $0["id"] != session.user["id"]
            }) {
                value = value.setting("title",
                                      .string(peer.firstText("displayName",
                                                             "username",
                                                             "id")))
            }
        }
        try session.store.save([value],
                               collection: "conversations",
                               namespace: namespace)
        return value
    }

    func privateSelfHistory(conversation id: String) async throws -> [IMJSON] {
        let namespace = session.namespace
        guard let family = session.currentCredentialPair?.familyID else {
            throw IMSession.SessionError.noInstance
        }
        _ = try await session.verifyRestoreEpoch(synchronizationFamily: family)
        let value = try await session.action("conversations/" + Self.escape(id) + "/messages?tail=true",
                                             method: "GET",
                                             synchronizationFamily: family)
        guard session.namespace == namespace,
              session.currentCredentialPair?.familyID == family,
              case .array(let messages) = value["items"],
              messages.allSatisfy({
                  $0["conversationId"].text == id && $0["senderId"].text == namespace.account
              }) else {
            throw IMSession.SessionError.invalidInstance
        }
        return try await openRows(messages)
    }

    func locate(_ source: IMJSON) async throws -> (conversation: IMJSON, message: IMJSON) {
        let namespace = session.namespace
        let conversationID = source["conversationId"].text
        let messageID = session.demo ? source.firstText("demoMessageID",
                                                        "id") : source["id"].text
        guard !conversationID.isEmpty,
              !messageID.isEmpty else {
            throw IMSession.SessionError.invalidInstance
        }
        let metadata: IMJSON
        do {
            metadata = try await conversation(conversationID)
        } catch {
            if IMForwardService.isForward(source),
               session.namespace == namespace {
                try? session.store.redactForward(messageID: messageID,
                                                 conversation: conversationID,
                                                 namespace: namespace)
                IMMediaCache.purge(messageID: messageID,
                                   namespace: namespace)
            }
            throw error
        }
        let message: IMJSON
        if session.demo {
            guard
                let cached = try session.store.list("messages:" + conversationID,
                                                    namespace: namespace)
                    .first(
                        where: {
                            $0["id"].text == messageID
                        })
            else {
                throw IMSession.SessionError.invalidInstance
            }
            message = cached.setting("conversationId",
                                     .string(conversationID))
        } else {
            message =
                IMForwardService.isForward(source)
                ? try await IMForwardService(session: session).current(source)
                : try await session.action("messages/" + Self.escape(messageID),
                                           method: "GET")
        }
        guard session.namespace == namespace,
              message["id"].text == messageID,
              message["conversationId"].text == conversationID
        else {
            throw IMSession.SessionError.noInstance
        }
        if !session.demo {
            try session.store.save([message],
                                   collection: "messages:" + conversationID,
                                   namespace: namespace)
        }
        if message["deleted"] == .bool(true) || message["contentUnavailable"] == .bool(true) {
            IMMediaCache.purge(messageID: messageID,
                               namespace: namespace)
        }
        let shown = session.demo ? message : await session.sealedChat.opened(message)
        guard session.namespace == namespace else {
            throw IMSession.SessionError.noInstance
        }
        return (metadata, shown)
    }

    private static func escape(_ value: String) -> String {
        let allowed = CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&+=?#/"))
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
    }
}
