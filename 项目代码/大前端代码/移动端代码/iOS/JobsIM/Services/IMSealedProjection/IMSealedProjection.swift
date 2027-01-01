//
//  IMSealedProjection.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月31日，星期四.
//

import CryptoKit
import Foundation
import JobsIMCore     // 聊天消息
import JobsByUIKit    // JSON 工厂
import JobsIMStorage  // 本地命名空间

// 同步和发件箱始终保存原密文，解密结果仅供当前登录会话展示。
@MainActor
final class IMSealedProjection {

    let crypto: IMSealedChat
    let scope: IMNamespace
    let family: String?
    private weak var session: IMSession?
    private let onUpdate: () -> Void
    private var cache = [Data: IMSealedContent]()
    private var order = [Data]()
    private var pending = [Data: Task<IMSealedContent, Never>]()
    private var refresh: Task<Void, Never>?

    init(
        session: IMSession,
        onUpdate: @escaping () -> Void
    ) {
        self.session = session
        self.onUpdate = onUpdate
        let bound = session.namespace
        let login = session.currentCredentialPair?.familyID
        scope = bound
        family = login
        crypto = IMSealedChat(instance: bound.deploymentID,
                              user: bound.account) { [weak session] path, fields in
            guard let session else {
                throw IMSealFailure.noKey
            }
            return try await session.sealedRequest(path,
                                                   fields: fields,
                                                   bound: bound,
                                                   family: login)
        }
    }

    private func key(_ item: IMJSON) -> Data {
        let values = [item["conversationId"].text,
                      item["senderId"].text,
                      item["clientMsgId"].text,
                      item["text"].text]
        return Data(SHA256.hash(data: Data(values.joined(separator: "\0").utf8)))
    }

    private func projected(
        _ item: IMJSON,
        opened: IMSealedContent
    ) -> IMJSON {
        let value = opened.legacy ? IMStrings.text("sealedLegacy") + " " + opened.text : opened.text
        return item.setting("text", .string(value))
            .setting("sealedAttachment", .bool(opened.downloadable))
            .setting("sealedPresentation", .bool(true))
    }

    func present(_ item: IMJSON) -> IMJSON {
        guard item["deleted"] != .bool(true),
              item["contentUnavailable"] != .bool(true),
              item["type"].text == "text",
              item["sealedPresentation"] != .bool(true),
              !item["text"].text.isEmpty,
              IMCallMessage(item) == nil else {
            return item
        }
        guard item["text"].text.hasPrefix("JIM1.") else {
            return projected(item,
                             opened: IMSealedContent(text: item["text"].text,
                                                     legacy: true))
        }
        let token = key(item)
        if let value = cache[token] {
            return projected(item,
                             opened: value)
        }
        if pending[token] == nil {
            let channel = crypto
            pending[token] = Task { [weak self] in
                let result: IMSealedContent
                do {
                    result = try await channel.open(item["text"].text,
                                                    conversation: item["conversationId"].text,
                                                    message: item["clientMsgId"].text,
                                                    owner: item["senderId"].text)
                } catch {
                    let failure = error as? IMSealFailure ?? .invalid
                    result = IMSealedContent(text: IMStrings.text(failure.rawValue))
                }
                guard let self, self.session?.namespace == self.scope,
                      self.session?.currentCredentialPair?.familyID == self.family else {
                    return IMSealedContent(text: "")
                }
                self.pending[token] = nil
                self.cache[token] = IMSealedContent(text: result.text,
                                                   downloadable: result.downloadable)
                self.order.append(token)
                if self.order.count > 512 {
                    self.cache[self.order.removeFirst()] = nil
                }
                self.notify()
                return result
            }
        }
        return item.setting("text", .string("🔒"))
    }

    func clearDisplay() {
        cache.removeAll()
        order.removeAll()
    }

    private func notify() {
        if refresh != nil {
            return
        }
        refresh = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(80))
            guard let self else {
                return
            }
            self.refresh = nil
            self.onUpdate()
        }
    }

    func opened(_ item: IMJSON) async -> IMJSON {
        let shown = present(item)
        if let task = pending[key(item)] {
            return projected(item,
                             opened: await task.value)
        }
        return shown
    }

    func attachment(_ item: IMJSON) async throws -> Data {
        let room = item["conversationId"].text
        guard let session,
              session.permitsCachedHistory(in: scope),
              session.currentCredentialPair?.familyID == family,
              let original = try session.store.record(item["id"].text,
                                                      collection: "messages:" + room,
                                                      namespace: scope),
              original["deleted"] != .bool(true),
              original["contentUnavailable"] != .bool(true),
              original["clientMsgId"] == item["clientMsgId"],
              original["senderId"] == item["senderId"] else {
            throw IMSealFailure.unavailable
        }
        let opened = try await crypto.open(original["text"].text,
                                           conversation: room,
                                           message: item["clientMsgId"].text,
                                           owner: item["senderId"].text)
        guard session.permitsCachedHistory(in: scope),
              session.currentCredentialPair?.familyID == family,
              let bytes = opened.file?.bytes else {
            throw IMSealFailure.unavailable
        }
        return bytes
    }
}

extension IMSession {

    func sealedRequest(
        _ path: String,
        fields: [String: String]?,
        bound: IMNamespace,
        family: String?
    ) async throws -> Data {
        guard namespace == bound,
              currentCredentialPair?.familyID == family else {
            throw SessionError.noInstance
        }
        let response = try await action(path,
                                        method: fields == nil ? "GET" : "POST",
                                        body: (fields ?? [:]).mapValues(IMJSON.string),
                                        synchronizationFamily: family)
        guard namespace == bound,
              currentCredentialPair?.familyID == family else {
            throw SessionError.noInstance
        }
        return try JSONEncoder.make().encode(response)
    }

    func searchLocally(
        query: String,
        cursor: String,
        limit: Int
    ) async throws -> IMMessagePage {
        let bound = namespace
        let reader = sealedChat
        var matches: [IMJSON] = []
        let conversations = try store.list("conversations",
                                           namespace: bound)
        for conversation in conversations {
            let id = conversation["id"].text
            let rows = try store.list("messages:" + id,
                                      namespace: bound)
            for value in IMChatHistoryCutoff.removeDeleted(rows,
                                                           conversation: id,
                                                           namespace: bound) {
                try Task.checkCancellation()
                guard permitsCachedHistory(in: bound), reader === sealedChat else {
                    throw SessionError.noInstance
                }
                guard value["deleted"] != .bool(true),
                      value["contentUnavailable"] != .bool(true) else {
                    continue
                }
                let item = await reader.opened(value)
                if IMUI.match(query, in: item["text"].text) != nil {
                    matches.append(item)
                }
            }
        }
        guard reader === sealedChat, permitsCachedHistory(in: bound) else {
            throw SessionError.noInstance
        }
        matches.sort {
            ($0["createdAt"].text, $0["id"].text) > ($1["createdAt"].text, $1["id"].text)
        }
        let first = min(Int(cursor) ?? 0, matches.count)
        guard first >= 0 else {
            throw SessionError.invalidInstance
        }
        let end = min(first + limit, matches.count)
        return try IMMessagePage(.object(["items": .array(Array(matches[first..<end])),
                                          "cursor": .string(String(end)),
                                          "hasMore": .bool(end < matches.count)]))
    }
}
