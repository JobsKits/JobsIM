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
        guard session.demo else {
            throw IMSealFailure.unavailable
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
            guard session.demo else {
                throw IMSealFailure.unavailable
            }
            let source = transfer.source
            let destination = try Self.demoDestination(source,
                                                       id: id,
                                                       namespace: namespace)
            try await Task.detached(priority: .utility) {
                try FileManager.default.copyItem(at: source,
                                                 to: destination)
            }.value
            let attachment = id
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
               !session.maySubmitAfterSync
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
