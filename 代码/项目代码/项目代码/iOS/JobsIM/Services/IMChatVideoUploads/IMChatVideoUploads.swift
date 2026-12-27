//
//  IMChatVideoUploads.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月12日，星期六.
//

import UIKit
import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
final class IMChatVideoUploads {

    enum Presentation {

        case uploading(Double)
        case paused(Double)
        case interrupted
    }

    private struct Transfer {

        let source: URL
        let size: Int64
        let mentions: [String]
        let mentionAll: Bool
        var admission: String?
        var progress = 0.0
        var attempt: UUID?
        var task: Task<Void, Never>?
    }

    private struct Handoff {

        let namespace: IMNamespace
        let family: String?
        let conversation: String
        let transfer: Transfer
    }

    // 临时原片仅在同进程和原身份下可恢复。进程结束后只依赖持久首帧。
    private static var handoffs = [String: Handoff]()
    private static let owners = NSHashTable<IMChatVideoUploads>.weakObjects()
    private var isBackgrounded = false
    private var leftConversation = false
    private var backgroundPaused = Set<String>()

    static func revoke(family: String) {
        for owner in owners.allObjects where owner.family == family {
            owner.interrupt()
        }
        for (id, entry) in handoffs where entry.family == family {
            handoffs.removeValue(forKey: id)
            removeStagedSource(id)
        }
    }

    private static let chunkSize = 2 * 1024 * 1024
    private static let endpoint = "media/video-uploads"
    private let session: IMSession
    private let namespace: IMNamespace
    private let family: String?
    private let conversation: String
    private let canSend: () -> Bool
    private let projectionChanged: () -> Void
    private let progressChanged: (String) -> Void
    private var transfers: [String: Transfer] = [:]
    private var pending: [IMJSON] = []

    init(
        namespace: IMNamespace,
        family: String?,
        conversation: String,
        session: IMSession = .shared,
        canSend: @escaping () -> Bool,
        projectionChanged: @escaping () -> Void,
        progressChanged: @escaping (String) -> Void
    ) {
        self.namespace = namespace
        self.family = family
        self.conversation = conversation
        self.session = session
        self.canSend = canSend
        self.projectionChanged = projectionChanged
        self.progressChanged = progressChanged
        let previous = (try? session.store.list(collection,
                                                namespace: namespace)) ?? []
        for row in previous {
            let id = row["id"].text
            // 另一聊天页可能仍在上传同一片源，只有明确交接后才能接管。
            if Self.owners.allObjects.contains(where: {
                $0.transfers[id] != nil
            }) {
                continue
            }
            let saved = Self.handoffs.removeValue(forKey: id)
            guard row["originFamilyId"].text.isEmpty || row["originFamilyId"].text == family else {
                Self.removeStagedSource(id)
                continue
            }
            pending.append(row)
            if let saved,
               saved.namespace == namespace,
               saved.family == family,
               saved.conversation == conversation,
               FileManager.default.fileExists(atPath: saved.transfer.source.path) {
                transfers[id] = saved.transfer
            } else {
                Self.removeStagedSource(id)
            }
        }
        Self.owners.add(self)
    }

    private var collection: String {
        return "local-video-uploads:" + conversation
    }

    func rows(merging history: [IMJSON]) -> [IMJSON] {
        guard !leftConversation,
              session.namespace == namespace,
              session.currentCredentialPair?.familyID == family else {
            return history
        }
        let delivered = Set(history.filter {
            $0["senderId"].text == namespace.account
        }.map {
            $0.firstText("clientMsgId",
                         "id").lowercased()
        })
        for row in pending where delivered.contains(row["id"].text.lowercased()) {
            finish(row["id"].text,
                   sent: true)
        }
        return history + pending
    }

    func poster(_ id: String) throws -> URL {
        guard UUID(uuidString: id) != nil else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        return try IMMediaCache.directory(namespace).appendingPathComponent(id + "-pending-poster.jpg")
    }

    func state(_ id: String) -> Presentation {
        guard let transfer = transfers[id] else {
            return .interrupted
        }
        if transfer.attempt == nil {
            return .paused(transfer.progress)
        }
        return .uploading(transfer.progress)
    }

    func start(
        _ video: IMChatPhotoSelection,
        mentions: [String],
        mentionAll: Bool
    ) async throws {
        let id = video.directory.lastPathComponent
        var handedOff = false
        defer {
            if !handedOff {
                Self.removeStagedSource(id)
            }
        }
        guard canSend(),
              session.namespace == namespace,
              let size = try video.file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size > 0 else {
            throw IMSession.SessionError.noInstance
        }
        guard let frame = await IMMediaLoader.videoPoster(video.file,
                                                          maximumSide: 480),
              let jpeg = frame.jpegData(compressionQuality: 0.8),
              jpeg.count <= 512 * 1024 else {
            throw IMAPIError(status: 400,
                             code: "INVALID_VIDEO",
                             message: IMStrings.text("contentUnavailable"))
        }
        guard !leftConversation,
              canSend(),
              session.namespace == namespace,
              session.currentCredentialPair?.familyID == family,
              UIApplication.shared.applicationState == .active else {
            throw IMSession.SessionError.noInstance
        }
        let admission = try? session.admissionSnapshot(conversation)
        let thumbnail = try poster(id)
        try jpeg.write(to: thumbnail,
                       options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        let row: IMJSON = .object([
            "id": .string(id), "clientMsgId": .string(id), "attachmentId": .string(id),
            "type": .string("video"), "createdAt": .string(ISO8601DateFormatter().string(from: Date())),
            "senderId": .string(namespace.account), "conversationId": .string(conversation),
            "originFamilyId": .string(family ?? ""),
            "text": .string(video.file.lastPathComponent), "localVideoUpload": .bool(true),
        ])
        do {
            try session.store.save([row],
                                   collection: collection,
                                   namespace: namespace)
        } catch {
            try? FileManager.default.removeItem(at: thumbnail)
            throw error
        }
        pending.append(row)
        transfers[id] = Transfer(source: video.file,
                                 size: Int64(size),
                                 mentions: mentions,
                                 mentionAll: mentionAll,
                                 admission: admission)
        handedOff = true
        launch(id)
        projectionChanged()
    }

    func toggle(_ id: String) {
        guard canSend(),
              let transfer = transfers[id] else {
            return
        }
        if backgroundPaused.remove(id) != nil {
            progressChanged(id)
            return
        }
        if transfer.attempt == nil {
            launch(id)
        } else if transfer.progress < 1 {
            pause(id)
        }
    }

    private func pause(_ id: String) {
        let task = transfers[id]?.task
        transfers[id]?.attempt = nil
        transfers[id]?.task = nil
        task?.cancel()
        progressChanged(id)
    }

    func enterBackground() {
        isBackgrounded = true
        for (id, transfer) in transfers where transfer.attempt != nil {
            backgroundPaused.insert(id)
            pause(id)
        }
    }

    func enterForeground() {
        isBackgrounded = false
        resumeAfterSync()
    }

    func resumeAfterSync() {
        guard !backgroundPaused.isEmpty,
              !leftConversation,
              !isBackgrounded,
              canSend(),
              session.maySubmitAfterSync,
              session.namespace == namespace,
              session.currentCredentialPair?.familyID == family else {
            return
        }
        let waiting = backgroundPaused
        backgroundPaused.removeAll()
        for id in waiting where transfers[id]?.attempt == nil {
            launch(id)
        }
    }

    func leaveConversation() {
        leftConversation = true
        guard session.namespace == namespace,
              session.currentCredentialPair?.familyID == family,
              canSend() else {
            interrupt()
            return
        }
        backgroundPaused.removeAll()
        for id in Array(transfers.keys) {
            pause(id)
            if let transfer = transfers.removeValue(forKey: id) {
                Self.handoffs[id] = Handoff(namespace: namespace,
                                            family: family,
                                            conversation: conversation,
                                            transfer: transfer)
            }
        }
    }

    func interrupt() {
        for id in Array(transfers.keys) {
            finish(id,
                   sent: false,
                   cancel: true)
        }
    }

    func remove(_ id: String) {
        finish(id,
               sent: true,
               cancel: true)
        projectionChanged()
    }

    func clear() {
        for row in pending {
            finish(row["id"].text,
                   sent: true,
                   cancel: true)
        }
    }

    private func launch(_ id: String) {
        guard transfers[id] != nil,
              !leftConversation else {
            return
        }
        guard !isBackgrounded,
              session.maySubmitAfterSync else {
            backgroundPaused.insert(id)
            progressChanged(id)
            return
        }
        let attempt = UUID()
        transfers[id]?.attempt = attempt
        transfers[id]?.task = Task { [weak self] in
            await self?.send(id,
                             attempt: attempt)
        }
        progressChanged(id)
    }

    private func check(
        _ id: String,
        attempt: UUID
    ) throws {
        try Task.checkCancellation()
        guard session.namespace == namespace,
              session.currentCredentialPair?.familyID == family,
              canSend(),
              session.maySubmitAfterSync,
              transfers[id]?.attempt == attempt else {
            throw IMSession.SessionError.noInstance
        }
        if let admission = transfers[id]?.admission,
           try session.admissionSnapshot(conversation) != admission {
            throw IMSession.SessionError.invalidInstance
        }
    }

    private func send(
        _ id: String,
        attempt: UUID
    ) async {
        guard let transfer = transfers[id] else {
            return
        }
        do {
            let admission: String
            if let original = transfer.admission {
                admission = original
            } else {
                admission = try await session.resolveSendAdmission(conversation)
                try check(id,
                          attempt: attempt)
                transfers[id]?.admission = admission
            }
            let attachment: String
            if session.demo {
                let source = transfer.source
                let destination = try Self.demoDestination(source,
                                                           id: id,
                                                           namespace: namespace)
                try await Task.detached(priority: .utility) {
                    try FileManager.default.copyItem(at: source,
                                                     to: destination)
                }.value
                attachment = id
            } else {
                guard let family else {
                    throw IMSession.SessionError.noInstance
                }
                attachment = try await upload(id,
                                              attempt: attempt,
                                              transfer: transfer,
                                              family: family)
            }
            try check(id,
                      attempt: attempt)
            transfers[id]?.progress = 1
            progressChanged(id)
            try await session.send(transfer.source.lastPathComponent,
                                   conversation: conversation,
                                   type: "video",
                                   attachment: attachment,
                                   admission: admission,
                                   clientID: id,
                                   mentionedUserIDs: transfer.mentions,
                                   mentionAll: transfer.mentionAll,
                                   didEnqueue: { [weak self] in
                                       guard let self else {
                                           return
                                       }
                                       if let thumbnail = try? self.poster(id) {
                                           try? IMMediaCache.keepOutgoingVideoPoster(thumbnail,
                                                                                     clientID: id,
                                                                                     attachmentID: attachment,
                                                                                     namespace: self.namespace)
                                       }
                                       self.finish(id,
                                                   sent: true)
                                       self.projectionChanged()
                                   })
            if session.namespace == namespace {
                projectionChanged()
            }
        } catch {
            guard transfers[id]?.attempt == attempt else {
                if transfers[id] == nil,
                   session.namespace == namespace {
                    projectionChanged()
                }
                return
            }
            if session.namespace == namespace,
               session.currentCredentialPair?.familyID == family,
               !session.maySubmitAfterSync || (error as? IMAPIError).map(Self.canRetry) == true
                || (error as? IMAPIError)?.code == "LOCAL_QUEUE_FULL" {
                if !session.maySubmitAfterSync {
                    backgroundPaused.insert(id)
                }
                pause(id)
                return
            }
            finish(id,
                   sent: false)
        }
    }

    private func upload(
        _ id: String,
        attempt: UUID,
        transfer: Transfer,
        family: String
    ) async throws -> String {
        let begin = try JSONEncoder().encode(IMJSON.object([
            "requestId": .string(id), "conversationId": .string(conversation),
            "size": .string(String(transfer.size)), "name": .string(transfer.source.lastPathComponent),
        ]))
        let jpeg = try Data(contentsOf: poster(id))
        let path = Self.endpoint + "/" + id
        for retry in 0...3 {
            do {
                return try await session.authorized(synchronizationFamily: family) { [self] api, token in
                    try check(id,
                              attempt: attempt)
                    var reply = try await api.chatVideoRequest(Self.endpoint,
                                                               method: "POST",
                                                               bytes: begin,
                                                               token: token,
                                                               family: family)
                    var offset = try received(reply,
                                              id: id,
                                              size: transfer.size)
                    try check(id,
                              attempt: attempt)
                    transfers[id]?.progress = Double(offset) / Double(transfer.size)
                    progressChanged(id)
                    if reply["state"].text != "committed" {
                        _ = try await api.chatVideoRequest(path + "/poster",
                                                           method: "POST",
                                                           bytes: jpeg,
                                                           contentType: "image/jpeg",
                                                           token: token,
                                                           family: family)
                        while offset < transfer.size {
                            try check(id,
                                      attempt: attempt)
                            let length = Int(min(Int64(Self.chunkSize),
                                                 transfer.size - offset))
                            let data = try await Self.readChunk(transfer.source,
                                                                offset: offset,
                                                                count: length)
                            try check(id,
                                      attempt: attempt)
                            reply = try await api.chatVideoRequest(path + "?offset=" + String(offset),
                                                                   method: "PUT",
                                                                   bytes: data,
                                                                   contentType: "application/octet-stream",
                                                                   token: token,
                                                                   family: family)
                            let next = try received(reply,
                                                    id: id,
                                                    size: transfer.size)
                            guard next >= offset + Int64(data.count) else {
                                throw IMSession.SessionError.invalidInstance
                            }
                            offset = next
                            try check(id,
                                      attempt: attempt)
                            transfers[id]?.progress = Double(offset) / Double(transfer.size)
                            progressChanged(id)
                        }
                        try check(id,
                                  attempt: attempt)
                        reply = try await api.chatVideoRequest(path + "/finish",
                                                               method: "POST",
                                                               token: token,
                                                               family: family)
                    }
                    guard try received(reply,
                                       id: id,
                                       size: transfer.size) == transfer.size,
                          reply["state"].text == "committed",
                          UUID(uuidString: reply["id"].text) != nil else {
                        throw IMSession.SessionError.invalidInstance
                    }
                    return reply["id"].text
                }
            } catch let error as IMAPIError where retry < 3 && Self.canRetry(error) {
                try await Task.sleep(for: .seconds(retry + 1))
                try check(id,
                          attempt: attempt)
            }
        }
        throw IMSession.SessionError.invalidInstance
    }

    private func received(
        _ reply: IMJSON,
        id: String,
        size: Int64
    ) throws -> Int64 {
        guard reply["requestId"].text.lowercased() == id.lowercased(),
              reply["size"].text == String(size),
              let offset = Int64(reply["received"].text),
              (0...size).contains(offset) else {
            throw IMSession.SessionError.invalidInstance
        }
        return offset
    }

    private static func canRetry(_ error: IMAPIError) -> Bool {
        return (error.status == 0 && error.transportFailure != .certificate)
            || [408,
                429,
                502,
                503,
                504].contains(error.status)
    }

    private nonisolated static func readChunk(
        _ file: URL,
        offset: Int64,
        count: Int
    ) async throws -> Data {
        return try await Task.detached(priority: .utility) {
            let handle = try FileHandle(forReadingFrom: file)
            defer {
                try? handle.close()
            }
            try handle.seek(toOffset: UInt64(offset))
            guard let data = try handle.read(upToCount: count),
                  data.count == count else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return data
        }.value
    }

    private func finish(
        _ id: String,
        sent: Bool,
        cancel: Bool = false
    ) {
        backgroundPaused.remove(id)
        Self.handoffs.removeValue(forKey: id)
        let task = transfers.removeValue(forKey: id)?.task
        if cancel {
            task?.cancel()
        }
        Self.removeStagedSource(id)
        if sent {
            pending.removeAll {
                $0["id"].text == id
            }
            try? session.store.remove(id,
                                      collection: collection,
                                      namespace: namespace)
            if let thumbnail = try? poster(id) {
                try? FileManager.default.removeItem(at: thumbnail)
            }
        } else {
            progressChanged(id)
        }
    }

    private static func removeStagedSource(_ id: String) {
        guard UUID(uuidString: id) != nil else {
            return
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(id,
                                                                                   isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
    }

    private static func demoDestination(
        _ source: URL,
        id: String,
        namespace: IMNamespace
    ) throws -> URL {
        let folder = FileManager.default.urls(for: .cachesDirectory,
                                              in: .userDomainMask)[0]
            .appendingPathComponent(namespace.key)
        try FileManager.default.createDirectory(at: folder,
                                                withIntermediateDirectories: true)
        return folder.appendingPathComponent(id + "-" + source.lastPathComponent)
    }
}
