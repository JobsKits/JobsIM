//
//  IMForwardService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
final class IMForwardService {

    static let maximumBundleSize = 20

    private let session: IMSession
    private let sendRequest: ((String, [String: IMJSON]) async throws -> IMJSON)?
    private let readRequest: ((String) async throws -> IMJSON)?

    init(
        session: IMSession = .shared,
        sendRequest: ((String, [String: IMJSON]) async throws -> IMJSON)? = nil,
        readRequest: ((String) async throws -> IMJSON)? = nil
    ) {
        self.session = session
        self.sendRequest = sendRequest
        self.readRequest = readRequest
    }

    static func isForward(_ message: IMJSON) -> Bool {
        return message["forwarded"] == .bool(true) || message["type"].text == "forward"
    }

    func requireProtocol(bundle: Bool = false) async throws {
        guard session.demo || sendRequest != nil else {
            throw IMSealFailure.unavailable
        }
        let descriptor = try await session.verifyRestoreEpoch()
        guard descriptor["features"]["send_admission"] == .bool(true),
              descriptor["features"]["forwarding"] == .bool(true),
              !bundle || descriptor["features"]["forward_bundles"] == .bool(true)
        else {
            throw failure("FORWARD_PROTOCOL_UNSUPPORTED",
                          key: "forwardUnavailable")
        }
    }

    func current(_ message: IMJSON) async throws -> IMJSON {
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let id = message["id"].text
        let conversation = message["conversationId"].text
        guard id.range(of: "^[A-Za-z0-9_-]+$",
                       options: .regularExpression) != nil,
              !conversation.isEmpty
        else {
            throw IMSession.SessionError.invalidInstance
        }
        let generation = try session.store.forwardProjectionGeneration(messageID: id,
                                                                       conversation: conversation,
                                                                       namespace: namespace)
        let priorVerification = session.forwardVerificationTime(id,
                                                                namespace: namespace)
        do {
            let latest: IMJSON
            if let readRequest {
                latest = try await readRequest("messages/" + id)
            } else {
                latest = try await session.action("messages/" + id,
                                                  method: "GET")
            }
            guard !Task.isCancelled,
                  session.namespace == namespace,
                  session.currentCredentialPair?.familyID == family,
                  latest["id"].text == id,
                  latest["conversationId"].text == conversation
            else {
                throw IMSession.SessionError.noInstance
            }
            let unavailable = latest["deleted"] == .bool(true) || latest["contentUnavailable"] == .bool(true)
                || latest["forwardUnavailable"] == .bool(true)
            if Self.isForward(latest) || Self.isForward(message) {
                guard try session.store.forwardProjectionGeneration(messageID: id,
                                                                    conversation: conversation,
                                                                    namespace: namespace) == generation,
                      !unavailable || session.forwardVerificationTime(id,
                                                                      namespace: namespace) == priorVerification
                else {
                    throw IMSession.SessionError.noInstance
                }
                try session.store.applyForwardProjection(latest,
                                                         conversation: conversation,
                                                         namespace: namespace,
                                                         expectedGeneration: generation)
            } else {
                try session.store.save([latest],
                                       collection: "messages:" + conversation,
                                       namespace: namespace)
            }
            if unavailable {
                IMMediaCache.purge(messageID: id,
                                   namespace: namespace)
                session.removeForwardView(id,
                                          namespace: namespace)
            }
            if Self.isForward(latest),
               !unavailable {
                let view = latest.setting("forwardProjectionGeneration",
                                          .string(generation))
                return try session.acceptForwardView(view,
                                                     namespace: namespace,
                                                     generation: generation)
            }
            let stored = try session.store.record(id,
                                                  collection: "messages:" + conversation,
                                                  namespace: namespace)
            if !Self.isForward(latest),
               latest["deleted"] != .bool(true),
               let stored,
               stored["deleted"] != .bool(true),
               stored["version"] == latest["version"] {
                // 源转发许可只交给本次显式操作，不从持久历史回读临时 proof。
                return latest
            }
            return stored ?? latest
        } catch {
            if Self.isForward(message),
               !Task.isCancelled,
               session.namespace == namespace,
               session.currentCredentialPair?.familyID == family,
               session.forwardVerificationTime(id,
                                               namespace: namespace) == priorVerification,
               (try? session.store.forwardProjectionGeneration(messageID: id,
                                                               conversation: conversation,
                                                               namespace: namespace)) == generation {
                session.removeForwardView(id,
                                          namespace: namespace)
                try? session.store.redactForward(messageID: id,
                                                 conversation: conversation,
                                                 namespace: namespace)
                IMMediaCache.purge(messageID: id,
                                   namespace: namespace)
            }
            throw error
        }
    }

    func prepare(_ displayed: IMJSON) async throws -> IMJSON {
        try await requireProtocol()
        return try await prepareCurrentSource(displayed)
    }

    private func prepareCurrentSource(_ displayed: IMJSON) async throws -> IMJSON {
        let latest = try await current(displayed)
        guard latest["deleted"] != .bool(true),
              latest["contentUnavailable"] != .bool(true),
              latest["forwardUnavailable"] != .bool(true),
              !latest["forwardAdmission"].text.isEmpty,
              latest["forwardBundleCount"] == .null
        else {
            throw failure("FORWARD_SOURCE_UNAVAILABLE",
                          key: "forwardUnavailable")
        }
        guard !displayed["contentVersion"].text.isEmpty,
              latest["contentVersion"] == displayed["contentVersion"]
        else {
            throw failure("FORWARD_SOURCE_RESELECT",
                          key: "forwardChanged")
        }
        return latest
    }

    func send(
        _ source: IMJSON,
        to target: String,
        clientID: String = UUID().uuidString
    ) async throws {
        guard !source["forwardAdmission"].text.isEmpty,
              !source["contentVersion"].text.isEmpty else {
            throw failure("FORWARD_SOURCE_UNAVAILABLE",
                          key: "forwardUnavailable")
        }
        try await sendReferences([
            "forwardOfId": source["id"],
            "forwardSourceVersion": source["contentVersion"],
            "forwardAdmission": source["forwardAdmission"],
        ],
                                 to: target,
                                 clientID: clientID)
    }

    func sendBundle(
        _ displayed: [IMJSON],
        to target: String
    ) async throws {
        let ids = displayed.map {
            $0["id"].text
        }
        guard !ids.isEmpty,
              ids.count <= Self.maximumBundleSize,
              Set(ids).count == ids.count else {
            throw failure("INVALID_FORWARD",
                          key: "forwardUnavailable")
        }
        if session.demo {
            try sendDemoBundle(displayed,
                               to: target)
            return
        }
        let namespace = session.namespace
        try await requireProtocol(bundle: true)
        var sources: [IMJSON] = []
        for message in displayed {
            guard session.namespace == namespace else {
                throw IMSession.SessionError.noInstance
            }
            let source = try await prepareCurrentSource(message)
            sources.append(.object([
                "forwardOfId": source["id"],
                "forwardSourceVersion": source["contentVersion"],
                "forwardAdmission": source["forwardAdmission"],
            ]))
        }
        guard session.namespace == namespace else {
            throw IMSession.SessionError.noInstance
        }
        try await sendReferences([
            "forwardSources": .array(sources), "forwardBundleCount": .number(Decimal(sources.count)),
        ],
                                 to: target,
                                 clientID: UUID().uuidString)
    }

    private func sendReferences(
        _ references: [String: IMJSON],
        to target: String,
        clientID: String
    ) async throws {
        let namespace = session.namespace
        try await requireProtocol(bundle: references["forwardSources"] != nil)
        let destination = try await IMMessageListService(session: session).conversation(target)
        guard session.namespace == namespace else {
            throw IMSession.SessionError.noInstance
        }
        let admission = try session.admissionSnapshot(target,
                                                      supplied: destination["sendAdmission"].text)
        // 原引用与两个资格快照先持久化；待发记录不包含投影正文或附件。
        var fields = references
        fields.merge([
            "id": .string(clientID), "clientMsgId": .string(clientID),
            "conversationId": .string(target), "senderId": session.user["id"],
            "type": .string("forward"),
            "restoreEpoch": .string(session.restoreEpoch), "sendAdmission": .string(admission),
            "createdAt": .string(ISO8601DateFormatter.make()
                .string(from: Date())),
            "status": .string("queued"),
        ],
                     uniquingKeysWith: { _, field in
                         field
                     })
        let body = IMJSON.object(fields)
        try session.store.enqueue(body,
                                  conversation: target,
                                  namespace: namespace)
        try await submit(body,
                         namespace: namespace)
    }

    func cachedBundleEntries(_ displayed: IMJSON) throws -> [IMJSON]? {
        if session.demo {
            return try demoBundleEntries(displayed)
        }
        return try session.cachedForwardBundle(displayed,
                                               namespace: session.namespace)
    }

    private func demoBundleEntries(_ displayed: IMJSON) throws -> [IMJSON]? {
        return try session.store.list("demo-forward-bundles",
                                      namespace: session.namespace).first {
                                          $0["id"] == displayed["id"] && $0["conversationId"] == displayed["conversationId"]
                                      }?["items"].list
    }

    func bundleEntries(_ displayed: IMJSON) async throws -> [IMJSON] {
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let id = displayed["id"].text
        let conversation = displayed["conversationId"].text
        guard id.range(of: "^[A-Za-z0-9_-]+$",
                       options: .regularExpression) != nil,
              !conversation.isEmpty,
              displayed["deleted"] != .bool(true),
              displayed["forwardUnavailable"] != .bool(true)
        else {
            throw failure("FORWARD_BUNDLE_UNAVAILABLE",
                          key: "forwardUnavailable")
        }
        if session.demo {
            guard let entries = try demoBundleEntries(displayed) else {
                throw failure("FORWARD_BUNDLE_UNAVAILABLE",
                              key: "forwardUnavailable")
            }
            return entries
        }
        let generation = try session.store.forwardProjectionGeneration(messageID: id,
                                                                       conversation: conversation,
                                                                       namespace: namespace)
        let path = "messages/" + id + "/forward-bundle"
        let result: IMJSON
        if let readRequest {
            result = try await readRequest(path)
        } else {
            result = try await session.action(path,
                                              method: "GET")
        }
        guard !Task.isCancelled,
              session.namespace == namespace,
              session.currentCredentialPair?.familyID == family,
              result["id"].text == id,
              result["conversationId"].text == conversation,
              result["contentVersion"] == displayed["contentVersion"],
              generation == (try session.store.forwardProjectionGeneration(messageID: id,
                                                                           conversation: conversation,
                                                                           namespace: namespace))
        else {
            throw failure("FORWARD_BUNDLE_UNAVAILABLE",
                          key: "forwardUnavailable")
        }
        let context = ["sourceConversationKind",
                       "sourceConversationTitle"]
        let entries = result["items"].list.map { entry in
            context.reduce(entry) { value, key in
                result[key] == .null ? value : value.setting(key,
                                                             result[key])
            }
        }
        try session.cacheForwardBundle(entries,
                                       messageID: id,
                                       conversation: conversation,
                                       version: result["contentVersion"],
                                       generation: generation,
                                       namespace: namespace)
        return entries
    }

    func bundleAttachment(
        _ entry: IMJSON,
        from displayed: IMJSON
    ) async throws -> URL {
        let id = displayed["id"].text
        let path = entry["attachmentURL"].text
        let prefix = "/api/messages/" + id + "/forward-bundle/"
        guard path.hasPrefix(prefix),
              let position = Int(path.dropFirst(prefix.count)),
              (1...Self.maximumBundleSize).contains(position),
              path == prefix + String(position)
        else {
            throw failure("FORWARD_ATTACHMENT_UNAVAILABLE",
                          key: "forwardUnavailable")
        }
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let entries: [IMJSON]
        if let cached = try cachedBundleEntries(displayed) {
            entries = cached
        } else {
            entries = try await bundleEntries(displayed)
        }
        guard session.namespace == namespace,
              session.currentCredentialPair?.familyID == family,
              let authorized = entries.first(where: {
                  $0["attachmentURL"].text == path
              })
        else {
            throw failure("FORWARD_ATTACHMENT_UNAVAILABLE",
                          key: "forwardUnavailable")
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,
                                                                                   isDirectory: true)
        try FileManager.default.createDirectory(at: folder,
                                                withIntermediateDirectories: false)
        let filename = URL(fileURLWithPath: entry["text"].text).lastPathComponent
        let file = folder.appendingPathComponent(filename.isEmpty || filename == "." || filename == ".." ? "attachment" : filename)
        do {
            if session.demo {
                try copyDemoAttachment(authorized,
                                       to: file,
                                       namespace: namespace)
            } else {
                let relative = id + "/forward-bundle/" + String(position)
                _ = try await session.authorized { api, token in
                    return try await api.download(relative,
                                                  to: file,
                                                  token: token,
                                                  collection: "messages")
                }
            }
            guard !Task.isCancelled,
                  session.namespace == namespace,
                  session.currentCredentialPair?.familyID == family,
                  try await bundleEntries(displayed).contains(where: {
                      $0["attachmentURL"].text == path
                  })
            else {
                throw failure("FORWARD_ATTACHMENT_UNAVAILABLE",
                              key: "forwardUnavailable")
            }
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                                                  ofItemAtPath: file.path)
            return file
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    private func copyDemoAttachment(
        _ entry: IMJSON,
        to file: URL,
        namespace: IMNamespace
    ) throws {
        let id = entry["attachmentId"].text
        let filename = URL(fileURLWithPath: entry["text"].text).lastPathComponent
        guard id.range(of: "^[A-Za-z0-9_-]+$",
                       options: .regularExpression) != nil,
              !filename.isEmpty,
              let root = FileManager.default.urls(for: .cachesDirectory,
                                                  in: .userDomainMask).first
        else {
            throw failure("FORWARD_ATTACHMENT_UNAVAILABLE",
                          key: "forwardUnavailable")
        }
        let source = root.appendingPathComponent(namespace.key,
                                                 isDirectory: true)
            .appendingPathComponent(id + "-" + filename)
        try FileManager.default.copyItem(at: source,
                                         to: file)
    }

    private func sendDemoBundle(
        _ messages: [IMJSON],
        to target: String
    ) throws {
        let namespace = session.namespace
        let id = UUID().uuidString
        let contacts = try session.store.list("contacts",
                                              namespace: namespace)
        let sourceConversation = try session.store.list("conversations",
                                                        namespace: namespace).first {
                                                            $0["id"] == messages.first?["conversationId"]
                                                        }
        let isOwnConversation = sourceConversation?["kind"].text == "self"
            || sourceConversation?["peer"]["id"] == session.user["id"]
        let sourceTitle = isOwnConversation ? session.user.firstText("displayName",
                                                                     "username")
            : sourceConversation?.firstText("title") ?? ""
        let entries: [IMJSON] = messages.sorted {
            $0["createdAt"].text < $1["createdAt"].text
        }
            .enumerated().map { index, message in
                let sender = message["senderId"]
                let profile = sender == session.user["id"]
                ? session.user
                : contacts.first(where: {
                    $0["id"] == sender
                }) ?? .null
                let hasAttachment = !message["attachmentId"].text.isEmpty
                return .object([
                "senderId": sender, "senderName": .string(profile.firstText("displayName",
                                                                            "username")),
                "avatarURL": profile["avatarURL"], "avatarThumbnailURL": profile["avatarThumbnailURL"],
                "createdAt": message["createdAt"], "type": message["type"], "text": message["text"],
                "attachmentId": message["attachmentId"], "durationMs": message["durationMs"],
                "sourceConversationKind": sourceConversation?["kind"] ?? .null,
                "sourceConversationTitle": sourceTitle.isEmpty ? .null : .string(sourceTitle),
                "attachmentURL": hasAttachment
                    ? .string("/api/messages/" + id + "/forward-bundle/" + String(index + 1)) : .null,
            ])
            }
        try session.store.save([.object([
            "id": .string(id), "conversationId": .string(target), "items": .array(entries),
        ])],
                               collection: "demo-forward-bundles",
                               namespace: namespace)
        try session.store.save([.object([
            "id": .string(id), "clientMsgId": .string(id), "conversationId": .string(target),
            "senderId": session.user["id"], "type": .string("forward"), "forwarded": .bool(true),
            "status": .string("demo"), "forwardBundleCount": .number(Decimal(entries.count)),
            "createdAt": .string(ISO8601DateFormatter.make()
                .string(from: Date())),
        ])],
                               collection: "messages:" + target,
                               namespace: namespace)
    }

    func retryOriginal(_ clientID: String) async throws {
        let namespace = session.namespace
        guard let original = try session.store.originalOutbox(clientID: clientID,
                                                              namespace: namespace),
              original["type"].text == "forward",
              let visible = try session.store.list("messages:" + original["conversationId"].text,
                                                   namespace: namespace)
            .first(where: {
                $0["clientMsgId"].text == clientID
            }),
              visible["status"].text == "frozen",
              visible["freezeReason"].text == "forward_unknown"
        else {
            throw failure("FORWARD_RETRY_FORBIDDEN",
                          key: "forwardUnavailable")
        }
        do {
            let acknowledged = try await session.reconcileOriginalMessage(clientID)
            cacheAcknowledgedProjection(acknowledged,
                                        namespace: namespace)
            return
        } catch let error as IMAPIError where error.status == 404 && error.code == "MESSAGE_RESULT_NOT_FOUND"
        {
            // 仅用户明确选择重试后，原查询无事实才提交完全相同的原引用。
        }
        try await requireProtocol(bundle: original["forwardSources"] != .null)
        guard session.namespace == namespace else {
            throw IMSession.SessionError.noInstance
        }
        try await submit(original,
                         namespace: namespace)
    }

    private func submit(
        _ original: IMJSON,
        namespace: IMNamespace
    ) async throws {
        let clientID = original["clientMsgId"].text
        let conversation = original["conversationId"].text
        do {
            guard session.namespace == namespace else {
                throw IMSession.SessionError.noInstance
            }
            let path = "conversations/" + conversation + "/messages"
            let payload = IMSession.wireFields(original.fields)
            let result: IMJSON
            if let sendRequest {
                result = try await sendRequest(path,
                                               payload)
            } else {
                result = try await session.action(path,
                                                  body: payload)
            }
            guard session.namespace == namespace,
                  result["clientMsgId"].text == clientID,
                  result["conversationId"].text == conversation,
                  result["senderId"] == session.user["id"]
            else {
                throw IMSession.SessionError.invalidInstance
            }
            let acknowledged = try await session.reconcileOriginalMessage(clientID)
            cacheAcknowledgedProjection(acknowledged,
                                        namespace: namespace)
        } catch {
            let apiError = error as? IMAPIError
            let unknown =
                apiError == nil || [0,
                                    401,
                                    408,
                                    425,
                                    429].contains(apiError?.status ?? 0)
                || (apiError?.status ?? 0) >= 500
            try session.store.freezeOutbox(clientID: clientID,
                                           conversation: conversation,
                                           namespace: namespace,
                                           reason: unknown ? "forward_unknown" : "forward_invalid")
            throw error
        }
    }

    private func cacheAcknowledgedProjection(
        _ message: IMJSON,
        namespace: IMNamespace
    ) {
        let id = message["id"].text
        let conversation = message["conversationId"].text
        guard session.namespace == namespace,
              Self.isForward(message),
              message["contentUnavailable"] != .bool(true),
              !IMSession.invalidatesCachedForward(message),
              let generation = try? session.store.forwardProjectionGeneration(messageID: id,
                                                                              conversation: conversation,
                                                                              namespace: namespace)
        else {
            return
        }
        let view = message.setting("forwardProjectionGeneration",
                                   .string(generation))
        _ = try? session.acceptForwardView(view,
                                           namespace: namespace,
                                           generation: generation)
    }

    func refreshCached(
        _ conversation: String,
        reusesVerifiedViews: Bool = false,
        limit: Int? = nil,
        preservingID: String? = nil
    ) async {
        guard !session.demo else {
            return
        }
        let namespace = session.namespace
        let values: [IMJSON]
        if let limit {
            values = (try? session.store.messageWindow(conversation: conversation,
                                                       namespace: namespace,
                                                       limit: limit,
                                                       preservingID: preservingID)) ?? []
        } else {
            values = (try? session.store.list("messages:" + conversation,
                                              namespace: namespace)) ?? []
        }
        for value in values where Self.isForward(value) && value["status"].text.isEmpty {
            guard session.namespace == namespace else {
                return
            }
            if reusesVerifiedViews,
               session.hasRecentlyVerifiedForward(value,
                                                  namespace: namespace) {
                continue
            }
            _ = try? await current(value)
        }
    }

    private func failure(
        _ code: String,
        key: String
    ) -> IMAPIError {
        return IMAPIError(status: 409,
                          code: code,
                          message: IMStrings.text(key))
    }
}
