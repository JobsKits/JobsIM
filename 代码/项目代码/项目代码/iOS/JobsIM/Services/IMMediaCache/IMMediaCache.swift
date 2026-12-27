//
//  IMMediaCache.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
enum IMMediaCache {

    static func directory(_ namespace: IMNamespace) throws -> URL {
        let folder = FileManager.default.urls(for: .cachesDirectory,
                                              in: .userDomainMask)[0]
            .appendingPathComponent("Media",
                                    isDirectory: true).appendingPathComponent(namespace.key,
                                                                              isDirectory: true)
        try FileManager.default.createDirectory(at: folder,
                                                withIntermediateDirectories: true)
        return folder
    }
    static func purge(
        messageID: String,
        namespace: IMNamespace
    ) {
        guard !messageID.isEmpty,
              let folder = try? directory(namespace),
              let files = try? FileManager.default.contentsOfDirectory(at: folder,
                                                                       includingPropertiesForKeys: nil)
        else {
            return
        }
        for file in files where file.lastPathComponent.hasPrefix(messageID + "-") {
            try? FileManager.default.removeItem(at: file)
        }
    }
    static func purge(
        messageID: String,
        namespaceKeys: [String]
    ) {
        let root = FileManager.default.urls(for: .cachesDirectory,
                                            in: .userDomainMask)[0]
            .appendingPathComponent("Media",
                                    isDirectory: true)
        for key in namespaceKeys {
            let folder = root.appendingPathComponent(key,
                                                     isDirectory: true)
            guard let files = try? FileManager.default.contentsOfDirectory(at: folder,
                                                                           includingPropertiesForKeys: nil) else {
                continue
            }
            for file in files where file.lastPathComponent.hasPrefix(messageID + "-") {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }
    static func purgeForward(namespaceKeys: [String]) {
        let root = FileManager.default.urls(for: .cachesDirectory,
                                            in: .userDomainMask)[0]
            .appendingPathComponent("Media",
                                    isDirectory: true)
        for key in namespaceKeys {
            let folder = root.appendingPathComponent(key,
                                                     isDirectory: true)
            guard let files = try? FileManager.default.contentsOfDirectory(at: folder,
                                                                           includingPropertiesForKeys: nil) else {
                continue
            }
            for file in files where file.lastPathComponent.contains("-forward-") {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }
    static func permitsFallback(
        _ error: IMAPIError,
        message: IMJSON
    ) -> Bool {
        return !IMForwardService.isForward(message) && error.status == 0 && message["deleted"] != .bool(true)
            && message["contentUnavailable"] != .bool(true)
    }

    static func cachedVoiceFile(
        _ message: IMJSON,
        namespace: IMNamespace
    ) -> URL? {
        let session = IMSession.shared
        guard session.token != nil,
              !session.demo,
              message["type"].text == "audio",
              !IMForwardService.isForward(message),
              let file = try? ordinaryFileURL(message,
                                              namespace: namespace),
              FileManager.default.fileExists(atPath: file.path),
              let latest = try? session.store.record(message["id"].text,
                                                     collection: "messages:" + message["conversationId"].text,
                                                     namespace: namespace),
              matchesVersion(latest,
                             message: message),
              latest["attachmentId"] == message["attachmentId"],
              latest["deleted"] != .bool(true),
              latest["contentUnavailable"] != .bool(true) else {
            return nil
        }
        return file
    }

    private static func matchesVersion(
        _ latest: IMJSON,
        message: IMJSON
    ) -> Bool {
        let expected = message.firstText("contentVersion",
                                         "version")
        let stored = latest.firstText("contentVersion",
                                      "version")
        return expected.isEmpty || stored.isEmpty || expected == stored
    }

    static func permitsPreview(
        _ message: IMJSON,
        namespace: IMNamespace,
        session: IMSession
    ) -> Bool {
        do {
            guard let row = try session.store.record(message["id"].text,
                                                     collection: "messages:" + message["conversationId"].text,
                                                     namespace: namespace) else {
                // 对端首帧可能先于历史同步到达，此时只展示本次已鉴权的下载。
                return !IMForwardService.isForward(message)
            }
            if IMForwardService.isForward(message) {
                return IMSession.matchesForwardProjection(message,
                                                          stored: row)
            }
            return row["deleted"] != .bool(true) && row["contentUnavailable"] != .bool(true)
                && row["status"].text != "frozen" && row["attachmentId"] == message["attachmentId"]
                && matchesVersion(row,
                                  message: message)
        } catch {
            return false
        }
    }

    static func file(
        _ message: IMJSON,
        namespace: IMNamespace,
        synchronizationFamily: String? = nil,
        preview: Bool = false,
        session: IMSession = .shared
    ) async throws -> URL {
        let family = session.currentCredentialPair?.familyID
        try Task.checkCancellation()
        if IMForwardService.isForward(message) {
            return try await forwardFile(message,
                                         namespace: namespace,
                                         preview: preview,
                                         session: session)
        }
        let file = try ordinaryFileURL(message,
                                       namespace: namespace,
                                       session: session)
        let id = message["attachmentId"].text
        guard !session.demo,
              session.api != nil,
              session.token != nil else {
            throw IMSession.SessionError.noInstance
        }
        let pending = file.deletingLastPathComponent().appendingPathComponent(UUID().uuidString + ".download")
        defer {
            try? FileManager.default.removeItem(at: pending)
        }
        do {
            _ = try await session.verifyRestoreEpoch(synchronizationFamily: synchronizationFamily)
            try Task.checkCancellation()
            guard session.namespace == namespace,
                  session.currentCredentialPair?.familyID == family else {
                throw IMSession.SessionError.noInstance
            }
            _ = try await session.authorized(synchronizationFamily: synchronizationFamily) { api, token in
                if message["type"].text == "video" {
                    return try await api.downloadChatVideo(id,
                                                           to: pending,
                                                           token: token)
                }
                return try await api.download(id,
                                              to: pending,
                                              token: token)
            }
            try Task.checkCancellation()
            guard session.namespace == namespace,
                  session.currentCredentialPair?.familyID == family else {
                throw IMSession.SessionError.noInstance
            }
            let latest = try session.store.record(message["id"].text,
                                                  collection: "messages:" + message["conversationId"].text,
                                                  namespace: namespace)
            if latest?["deleted"] == .bool(true) || latest?["contentUnavailable"] == .bool(true) {
                try? FileManager.default.removeItem(at: file)
                throw IMAPIError(status: 403,
                                 code: "MEDIA_UNAVAILABLE",
                                 message: IMStrings.text("contentUnavailable"))
            }
            if let latest,
               !matchesVersion(latest,
                               message: message) || latest["attachmentId"].text != id {
                throw IMSession.SessionError.noInstance
            }
            if synchronizationFamily != nil,
               latest?["attachmentId"].text != id {
                throw IMSession.SessionError.noInstance
            }
            if FileManager.default.fileExists(atPath: file.path) {
                if preview {
                    return file
                }
                _ = try FileManager.default.replaceItemAt(file,
                                                          withItemAt: pending)
            } else {
                try FileManager.default.moveItem(at: pending,
                                                 to: file)
            }
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                                                  ofItemAtPath: file.path)
            return file
        } catch let error as IMAPIError {
            // 只对传输失败读已鉴权的普通副本；服务端401/403/404不会伪装为离线成功。
            try Task.checkCancellation()
            guard session.namespace == namespace,
                  session.token != nil,
                  session.currentCredentialPair?.familyID == family,
                  permitsFallback(error,
                                  message: message),
                  FileManager.default.fileExists(atPath: file.path)
            else {
                throw error
            }
            let latest = try session.store.record(message["id"].text,
                                                  collection: "messages:" + message["conversationId"].text,
                                                  namespace: namespace)
            if let latest,
               !matchesVersion(latest,
                               message: message) || latest["attachmentId"].text != id {
                throw IMSession.SessionError.noInstance
            }
            guard latest?["attachmentId"].text == id,
                  latest?["deleted"] != .bool(true),
                  latest?["contentUnavailable"] != .bool(true)
            else {
                throw error
            }
            return file
        }
    }

    static func keepOutgoingVideoPoster(
        _ source: URL,
        clientID: String,
        attachmentID: String,
        namespace: IMNamespace
    ) throws {
        guard UUID(uuidString: clientID) != nil,
              UUID(uuidString: attachmentID) != nil else {
            throw CocoaError(.fileWriteInvalidFileName)
        }
        let destination = try directory(namespace)
            .appendingPathComponent(clientID + "-" + attachmentID + "-outgoing-poster.jpg")
        try FileManager.default.moveItem(at: source,
                                         to: destination)
    }

    static func outgoingVideoPoster(
        _ message: IMJSON,
        namespace: IMNamespace,
        session: IMSession
    ) throws -> Data? {
        let id = message["id"].text
        let clientID = message["clientMsgId"].text
        let attachmentID = message["attachmentId"].text
        guard session.namespace == namespace,
              message["senderId"].text == namespace.account,
              message["deleted"] != .bool(true),
              message["contentUnavailable"] != .bool(true),
              UUID(uuidString: id) != nil,
              UUID(uuidString: clientID) != nil,
              UUID(uuidString: attachmentID) != nil,
              let row = try videoMessageProjection(message,
                                                   namespace: namespace,
                                                   session: session),
              row["senderId"] == message["senderId"],
              row["attachmentId"] == message["attachmentId"],
              row["deleted"] != .bool(true),
              row["contentUnavailable"] != .bool(true),
              session.permitsCachedHistory(in: namespace) ||
                id == clientID && row["status"].text == "queued" &&
                session.currentCredentialPair?.permitsCachedHistory(at: Date()) == true else {
            return nil
        }
        let folder = try directory(namespace)
        let queued = folder.appendingPathComponent(clientID + "-" + attachmentID + "-outgoing-poster.jpg")
        let accepted = folder.appendingPathComponent(id + "-" + attachmentID + "-outgoing-poster.jpg")
        if queued != accepted,
           !FileManager.default.fileExists(atPath: accepted.path),
           FileManager.default.fileExists(atPath: queued.path) {
            try FileManager.default.moveItem(at: queued,
                                             to: accepted)
        }
        return try? Data(contentsOf: accepted)
    }

    static func videoPoster(
        _ message: IMJSON,
        namespace: IMNamespace,
        session: IMSession
    ) async throws -> Data? {
        let id = message["attachmentId"].text
        guard session.namespace == namespace,
              let family = session.currentCredentialPair?.familyID,
              UUID(uuidString: id) != nil,
              UUID(uuidString: message["id"].text) != nil,
              message["deleted"] != .bool(true),
              message["contentUnavailable"] != .bool(true) else {
            return nil
        }
        let file = try directory(namespace).appendingPathComponent(message["id"].text + "-" + id + "-video-poster.jpg")
        let pending = file.deletingLastPathComponent().appendingPathComponent(UUID().uuidString + ".poster")
        defer {
            try? FileManager.default.removeItem(at: pending)
        }
        do {
            _ = try await session.authorized(synchronizationFamily: family) { api, token in
                return try await api.downloadChatVideoPoster(id,
                                                             to: pending,
                                                             token: token)
            }
            try Task.checkCancellation()
            guard session.ownsSynchronization(namespace: namespace,
                                              family: family) else {
                throw IMSession.SessionError.noInstance
            }
            let latest = try videoMessageProjection(message,
                                                    namespace: namespace,
                                                    session: session)
            if let latest,
               !matchesVersion(latest,
                               message: message) || latest["deleted"] == .bool(true) || latest["contentUnavailable"] == .bool(true) ||
                !latest["attachmentId"].text.isEmpty && latest["attachmentId"].text != id {
                throw IMAPIError(status: 403,
                                 code: "MEDIA_UNAVAILABLE",
                                 message: IMStrings.text("contentUnavailable"))
            }
            let data = try Data(contentsOf: pending)
            // HTTPS 刚完成验权，尚未同步进 SQLite 的消息也可以显示本次首帧。
            if latest?["attachmentId"].text == id,
               session.permitsCachedHistory(in: namespace) {
                try? data.write(to: file,
                                options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            }
            return data
        } catch let error as IMAPIError {
            if error.status == 404 {
                try? FileManager.default.removeItem(at: file)
                return nil
            }
            if error.status == 403 || error.status == 410 {
                try? FileManager.default.removeItem(at: file)
            }
            if session.ownsSynchronization(namespace: namespace,
                                           family: family),
               session.permitsCachedHistory(in: namespace),
               permitsFallback(error,
                               message: message),
               FileManager.default.fileExists(atPath: file.path),
               let latest = try videoMessageProjection(message,
                                                       namespace: namespace,
                                                       session: session),
               matchesVersion(latest,
                              message: message),
               latest["attachmentId"].text == id,
               latest["deleted"] != .bool(true),
               latest["contentUnavailable"] != .bool(true) {
                return try Data(contentsOf: file)
            }
            throw error
        }
    }

    private static func videoMessageProjection(
        _ message: IMJSON,
        namespace: IMNamespace,
        session: IMSession
    ) throws -> IMJSON? {
        let conversation = message["conversationId"].text
        if let row = try session.store.record(message["id"].text,
                                              collection: "messages:" + conversation,
                                              namespace: namespace) {
            return row
        }
        let clientID = message["clientMsgId"].text
        guard !clientID.isEmpty else {
            return nil
        }
        return try session.store.submittedMessages([clientID],
                                                   conversation: conversation,
                                                   namespace: namespace)
            .first {
                $0["senderId"] == message["senderId"]
            }
    }

    private static func ordinaryFileURL(
        _ message: IMJSON,
        namespace: IMNamespace,
        session: IMSession = .shared
    ) throws -> URL {
        let id = message["attachmentId"].text
        let messageID = message["id"].text
        guard session.namespace == namespace,
              message["deleted"] != .bool(true),
              message["contentUnavailable"] != .bool(true),
              messageID.range(of: "^[A-Za-z0-9_-]+$",
                              options: .regularExpression) != nil,
              id.range(of: "^[A-Za-z0-9_-]+$",
                       options: .regularExpression) != nil else {
            throw IMAPIError(status: 403,
                             code: "MEDIA_UNAVAILABLE",
                             message: IMStrings.text("contentUnavailable"))
        }
        let folder = try directory(namespace)
        let name = URL(fileURLWithPath: message["text"].text).lastPathComponent
        return folder.appendingPathComponent(messageID + "-" + id + "-" + name)
    }

    private static func forwardFile(
        _ message: IMJSON,
        namespace: IMNamespace,
        preview: Bool,
        session: IMSession
    ) async throws -> URL {
        let family = session.currentCredentialPair?.familyID
        let service = IMForwardService(session: session)
        let latest = try await service.current(message)
        try Task.checkCancellation()
        let id = latest["id"].text
        guard session.namespace == namespace,
              latest["deleted"] != .bool(true),
              latest["contentUnavailable"] != .bool(true),
              latest["forwardUnavailable"] != .bool(true),
              latest["attachmentURL"].text == "/api/messages/" + id + "/attachment",
              id.range(of: "^[A-Za-z0-9_-]+$",
                       options: .regularExpression) != nil,
              session.api != nil,
              session.token != nil
        else {
            purge(messageID: message["id"].text,
                  namespace: namespace)
            throw IMAPIError(status: 403,
                             code: "MEDIA_UNAVAILABLE",
                             message: IMStrings.text("forwardUnavailable"))
        }
        // 转发附件不使用源附件ID；每次重新鉴权，失联也不回读旧副本。
        if !preview {
            purge(messageID: id,
                  namespace: namespace)
        }
        let folder = try directory(namespace)
        let pending = folder.appendingPathComponent(UUID().uuidString + ".download")
        defer {
            try? FileManager.default.removeItem(at: pending)
        }
        do {
            _ = try await session.authorized { api, token in
                return try await api.download(id + "/attachment",
                                              to: pending,
                                              token: token,
                                              collection: "messages")
            }
            try Task.checkCancellation()
            let after = try await service.current(latest)
            try Task.checkCancellation()
            guard session.currentCredentialPair?.familyID == family else {
                throw IMSession.SessionError.noInstance
            }
            guard session.namespace == namespace,
                  after["contentVersion"] == latest["contentVersion"],
                  after["deleted"] != .bool(true),
                  after["contentUnavailable"] != .bool(true),
                  after["forwardUnavailable"] != .bool(true)
            else {
                throw IMSession.SessionError.noInstance
            }
            let name = URL(fileURLWithPath: latest["text"].text).lastPathComponent
            let file = folder.appendingPathComponent(
                id + "-forward-" + UUID().uuidString + "-" + (name.isEmpty ? "attachment" : name))
            try FileManager.default.moveItem(at: pending,
                                             to: file)
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                                                  ofItemAtPath: file.path)
            return file
        } catch {
            if !Task.isCancelled {
                purge(messageID: id,
                      namespace: namespace)
            }
            throw error
        }
    }
}
