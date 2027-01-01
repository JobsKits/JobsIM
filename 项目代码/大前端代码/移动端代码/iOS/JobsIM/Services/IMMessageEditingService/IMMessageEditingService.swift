//
//  IMMessageEditingService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

enum IMDraftReplacementPolicy: Equatable {

    case overwrite
    case saveCurrent
}

enum IMMessageRecallWindow {

    static let duration: TimeInterval = 5 * 60

    static func remainingSeconds(
        for message: IMJSON,
        at now: Date = Date()
    ) -> Int? {
        guard let sentAt = IMSyncProtocol.date(message["createdAt"].text) else {
            return nil
        }
        let remaining = sentAt.addingTimeInterval(duration).timeIntervalSince(now)
        guard remaining > 0 else {
            return nil
        }
        return Int(ceil(min(remaining,
                            duration)))
    }

    static func expiredError() -> IMAPIError {
        return IMAPIError(status: 409,
                          code: "RECALL_WINDOW_EXPIRED",
                          message: IMStrings.text("recallWindowExpired"))
    }
}

extension IMSession {

    func recallMessage(
        _ message: IMJSON,
        conversationID: String
    ) async throws {
        let ns = namespace
        let id = message["id"].text
        guard !id.isEmpty,
              message["senderId"] == user["id"],
              message["deleted"] != .bool(true),
              message["contentUnavailable"] != .bool(true),
              message["conversationId"].text.isEmpty || message["conversationId"].text == conversationID
        else {
            throw SessionError.invalidInstance
        }
        if demo {
            guard IMMessageRecallWindow.remainingSeconds(for: message) != nil else {
                throw IMMessageRecallWindow.expiredError()
            }
            let removed = message.setting("deleted",
                                          .bool(true)).setting("text",
                                                               .string(""))
                .setting("conversationId",
                         .string(conversationID))
            try store.save([removed],
                           collection: "messages:" + conversationID,
                           namespace: ns)
            try store.remove(id,
                             collection: "saved",
                             namespace: ns)
            return
        }
        guard UUID(uuidString: id) != nil,
              UUID(uuidString: conversationID) != nil,
              UInt64(message["version"].text) != nil
        else {
            throw SessionError.invalidInstance
        }
        let collection = "message-retraction-outbox"
        let previous = try store.list(collection,
                                      namespace: ns).first {
                                          $0["id"].text == id
                                      }
        if let previous,
           previous["expectedVersion"] != message["version"] {
            throw IMAPIError(status: 409,
                             code: "VERSION_CONFLICT",
                             message: IMStrings.text("messageChanged"))
        }
        let intent =
            previous
            ?? .object([
                "id": .string(id), "conversationId": .string(conversationID), "senderId": user["id"],
                "requestId": .string(UUID().uuidString), "expectedVersion": message["version"],
            ])
        try store.save([intent],
                       collection: collection,
                       namespace: ns)
        let result: IMJSON
        do {
            result = try await action("messages/" + id,
                                      method: "DELETE",
                                      body: [
                                          "requestId": intent["requestId"], "expectedVersion": intent["expectedVersion"],
                                      ])
        } catch let rejection as IMAPIError where rejection.status == 409 && rejection.code == "RECALL_WINDOW_EXPIRED" {
            if namespace == ns {
                try? store.remove(id,
                                  collection: collection,
                                  namespace: ns)
            }
            throw IMMessageRecallWindow.expiredError()
        }
        guard namespace == ns,
              result["id"].text == id,
              result["conversationId"].text == conversationID,
              result["senderId"] == user["id"],
              result["deleted"] == .bool(true)
        else {
            throw SessionError.invalidInstance
        }
        try store.remove(id,
                         collection: collection,
                         namespace: ns)
        await synchronizeAuthoritatively()
        guard namespace == ns else {
            throw SessionError.noInstance
        }
    }

    func preserveEditingDraft(
        _ draft: String,
        conversationID: String,
        sourceMessageID: String
    ) throws {
        guard !draft.isEmpty else {
            return
        }
        // Only a previous composer draft is saved here. The withdrawn text remains in memory until chosen.
        try store.save([
            .object([
                "id": .string(UUID().uuidString), "text": .string(draft),
                "conversationId": .string(conversationID), "sourceMessageId": .string(sourceMessageID),
                "savedAt": .string(ISO8601DateFormatter.make()
                    .string(from: Date())),
            ])
        ],
                       collection: "saved-editing-drafts",
                       namespace: namespace)
    }

    func savedEditingDrafts(conversationID: String) -> [IMJSON] {
        return ((try? store.list("saved-editing-drafts",
                                 namespace: namespace)) ?? [])
            .filter {
                $0["conversationId"].text == conversationID
            }
            .sorted {
                $0["savedAt"].text > $1["savedAt"].text
            }
    }

    func restoreEditingDraft(
        id: String,
        conversationID: String
    ) throws -> String {
        guard
            let draft = try store.list("saved-editing-drafts",
                                       namespace: namespace).first(where: {
                                           $0["id"].text == id && $0["conversationId"].text == conversationID
                                       })
        else {
            throw SessionError.invalidInstance
        }
        return draft["text"].text
    }
}
