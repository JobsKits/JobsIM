//
//  IMAvatarService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import Foundation
import UniformTypeIdentifiers
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
final class IMAvatarService {

    enum VideoUploadState: Equatable,
                           Sendable {

        case preparing
        case uploading(Double)
        case finished
    }

    @MainActor
    final class Transfer {

        private(set) var cancelled = false
        var fileLoad: Progress?
        var encoding: Task<Void, Never>?
        var upload: Task<Void, Never>?
        var discardStaged: (() -> Void)?

        func cancel() {
            guard !cancelled else {
                return
            }
            cancelled = true
            fileLoad?.cancel()
            encoding?.cancel()
            upload?.cancel()
            discardStaged?()
            discardStaged = nil
        }
    }

    private let session = IMSession.shared
    private static var activeUploads = Set<String>()

    func presentChooser(
        from presenter: IMBaseVC,
        transfer: Transfer = Transfer(),
        videoUpload: (@MainActor @Sendable (VideoUploadState) -> Void)? = nil,
        didPublish: (@MainActor @Sendable () -> Void)? = nil
    ) {
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        IMAvatarSourceChooser.present(from: presenter,
                                      transfer: transfer,
                                      videoPreparation: { [self] in
                                          guard session.namespace == namespace,
                                                session.currentCredentialPair?.familyID == family else {
                                              return
                                          }
                                          videoUpload?(.preparing)
                                      },
                                      videoPreparationFailed: {
                                          videoUpload?(.finished)
                                      }) { @MainActor [self, weak presenter] bytes, type, originalMovie in
            let isVideo = type == .mpeg4Movie
            guard !transfer.cancelled,
                  let presenter,
                  session.namespace == namespace,
                  session.currentCredentialPair?.familyID == family else {
                if let originalMovie {
                    try? FileManager.default.removeItem(at: originalMovie)
                }
                if isVideo {
                    videoUpload?(.finished)
                }
                return
            }
            transfer.upload = Task { [weak presenter] in
                defer {
                    transfer.upload = nil
                    if let originalMovie {
                        try? FileManager.default.removeItem(at: originalMovie)
                    }
                    if isVideo {
                        videoUpload?(.finished)
                    }
                }
                guard self.session.namespace == namespace,
                      self.session.currentCredentialPair?.familyID == family else {
                    return
                }
                let progress: (@MainActor @Sendable (Double) -> Void)?
                if isVideo,
                   let videoUpload {
                    progress = { [self] fraction in
                        guard self.session.namespace == namespace,
                              self.session.currentCredentialPair?.familyID == family else {
                            return
                        }
                        videoUpload(.uploading(fraction))
                    }
                } else {
                    progress = nil
                }
                do {
                    try await self.prepare(bytes,
                                           type: type,
                                           originalMovie: originalMovie,
                                           progress: progress,
                                           transfer: transfer)
                } catch {
                    if !transfer.cancelled,
                       let presenter {
                        IMUI.presentFailure(error,
                                            on: presenter)
                    }
                    return
                }
                guard !transfer.cancelled else {
                    return
                }
                guard self.session.namespace == namespace,
                      self.session.currentCredentialPair?.familyID == family else {
                    return
                }
                didPublish?()
            }
        }
    }

    func history() async throws -> [IMJSON] {
        guard !session.demo else {
            return []
        }
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let result = try await session.action("me/avatar/history",
                                              method: "GET")
        guard !Task.isCancelled,
              session.namespace == namespace,
              session.currentCredentialPair?.familyID == family else {
            throw CancellationError()
        }
        guard case .array(let items) = result["items"],
              items.allSatisfy({
                  UUID(uuidString: $0["id"].text) != nil && $0["avatarURL"].text == "/api/avatars/" + $0["id"].text
              })
        else {
            throw IMSession.SessionError.invalidInstance
        }
        session.ownProfilePresentation.storeHistory(items)
        return items
    }

    func deleteHistoryEntry(_ id: String) async throws {
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        try await mutateHistoryEntry(id,
                                     method: "DELETE",
                                     resultKey: "deleted")
        IMAvatarLocalMedia.remove(id,
                                  namespace: namespace,
                                  family: family)
    }

    func selectHistoryEntry(_ avatar: IMJSON) async throws {
        let id = avatar["id"].text
        guard UUID(uuidString: id) != nil,
              avatar["avatarURL"].text == "/api/avatars/" + id,
              !session.demo,
              session.token != nil else {
            throw IMSession.SessionError.invalidInstance
        }
        session.ownProfilePresentation.queueSelection(avatar)
        try await submitSelectedHistoryEntry()
    }

    func submitSelectedHistoryEntry() async throws {
        let presentation = session.ownProfilePresentation
        guard let selected = presentation.beginSubmission() else {
            return
        }
        var discard = true
        defer {
            presentation.endSubmission(selected,
                                       discard: discard)
        }
        do {
            let id = selected.avatar["id"].text
            let selectedURL = selected.avatar["avatarURL"]
            var previousURL = selected.expectedAvatarURL
            var version = Self.profileVersion(selected.expectedVersion)
            if version == nil {
                let current = try await refreshAvatarProfile(namespace: selected.namespace,
                                                             family: selected.family)
                guard presentation.currentSelection?.operation == selected.operation else {
                    throw CancellationError()
                }
                if !selectedURL.text.isEmpty,
                   current["avatarURL"] == selectedURL {
                    return
                }
                previousURL = current["avatarURL"]
                version = Self.profileVersion(current["profileVersion"])
            }
            guard let version else {
                throw IMSession.SessionError.invalidInstance
            }
            let path = "me/avatar/history/" + id
            let response: IMJSON
            do {
                response = try await session.action(path,
                                                    method: "PUT",
                                                    body: ["expectedVersion": version],
                                                    synchronizationFamily: selected.family)
            } catch let conflict as IMAPIError where conflict.code == "VERSION_CONFLICT" {
                let current = try await refreshAvatarProfile(namespace: selected.namespace,
                                                             family: selected.family)
                guard presentation.currentSelection?.operation == selected.operation else {
                    throw CancellationError()
                }
                if !selectedURL.text.isEmpty,
                   current["avatarURL"] == selectedURL {
                    return
                }
                // A nickname or signature change can advance the version without changing the avatar.
                guard current["avatarURL"] == previousURL,
                      let updatedVersion = Self.profileVersion(current["profileVersion"]),
                      updatedVersion != version else {
                    throw conflict
                }
                response = try await session.action(path,
                                                    method: "PUT",
                                                    body: ["expectedVersion": updatedVersion],
                                                    synchronizationFamily: selected.family)
            }
            guard response["selected"] == .bool(true) else {
                throw IMSession.SessionError.invalidInstance
            }
            try await refreshAvatarProfile(namespace: selected.namespace,
                                           family: selected.family)
        } catch let failure as IMAPIError where failure.status == 0 || failure.status == 408
            || failure.status == 429 || (500...599).contains(failure.status) {
            discard = false
        } catch let failure as IMAPIError where failure.code == "VERSION_CONFLICT" {
            _ = try? await refreshAvatarProfile(namespace: selected.namespace,
                                                family: selected.family)
            throw failure
        }
    }

    private static func profileVersion(_ value: IMJSON) -> IMJSON? {
        guard let version = UInt64(value.text),
              version > 0 else {
            return nil
        }
        return .string(String(version))
    }

    private func mutateHistoryEntry(
        _ id: String,
        method: String,
        resultKey: String
    ) async throws {
        guard UUID(uuidString: id) != nil,
              !session.demo else {
            throw IMSession.SessionError.invalidInstance
        }
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let body: [String: IMJSON] = method == "PUT" ? ["expectedVersion": session.user["profileVersion"]] : [:]
        let result = try await session.action("me/avatar/history/" + id,
                                              method: method,
                                              body: body,
                                              synchronizationFamily: family)
        guard result[resultKey] == .bool(true) else {
            throw IMSession.SessionError.invalidInstance
        }
        guard session.namespace == namespace,
              session.currentCredentialPair?.familyID == family else {
            throw CancellationError()
        }
        try await refreshAvatarProfile(namespace: namespace,
                                       family: family)
    }

    @discardableResult
    func refreshAvatarProfile(
        namespace: IMNamespace,
        family: String?
    ) async throws -> IMJSON {
        let originalUsername = session.user["username"]
        let user = try await session.action("me",
                                            method: "GET",
                                            synchronizationFamily: family)
        try updateAvatarProfile(currentProfile(from: user,
                                               originalUsername: originalUsername,
                                               namespace: namespace,
                                               family: family))
        profileDidChange()
        return session.user
    }

    private func currentProfile(
        from user: IMJSON,
        originalUsername: IMJSON,
        namespace: IMNamespace,
        family: String?
    ) throws -> IMJSON {
        guard !Task.isCancelled,
              session.namespace == namespace,
              session.currentCredentialPair?.familyID == family,
              user["id"] == session.user["id"] else {
            throw CancellationError()
        }
        // Username and directory rows have distinct versions. A slower avatar read may predate a completed rename.
        let currentUsername = session.user["username"]
        return currentUsername == originalUsername ? user : user.setting("username",
                                                                         currentUsername)
    }

    private func profileDidChange() {
        // The profile observer refreshes avatar views without dismissing an active editor.
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        Task { [session] in
            guard session.namespace == namespace,
                  session.currentCredentialPair?.familyID == family else {
                return
            }
            await session.synchronizeAuthoritatively()
        }
    }

    private func updateAvatarProfile(_ user: IMJSON) throws {
        if session.currentCredentialPair != nil {
            try session.authentication.updateCurrentUser(user)
            return
        }
        guard !user["id"].text.isEmpty,
              user["id"] == session.user["id"] else {
            throw IMSession.SessionError.invalidInstance
        }
        guard session.ownProfileVersionAccepts(user) else {
            return
        }
        let data = try JSONEncoder.make()
            .encode(user)
        UserDefaults.standard.set(data,
                                  forKey: "user:" + session.profile)
        session.user = user
    }

    private var directory: URL {
        let folder = IMAvatarLocalMedia.directory
        try? FileManager.default.createDirectory(at: folder,
                                                 withIntermediateDirectories: true)
        return folder
    }
    func prepare(
        _ bytes: Data,
        type: UTType,
        originalMovie: URL? = nil,
        progress: (@MainActor @Sendable (Double) -> Void)? = nil,
        transfer: Transfer? = nil
    ) async throws {
        guard !session.demo else {
            return
        }
        let sizeLimit = (type == .mpeg4Movie ? 64 : 2) * 1024 * 1024
        guard !bytes.isEmpty,
              bytes.count <= sizeLimit else {
            throw IMAPIError(status: 413,
                             code: "AVATAR_LIMIT",
                             message: IMStrings.text("avatarFormats"))
        }
        guard [.jpeg,
               .png,
               .gif,
               .mpeg4Movie].contains(type),
              let fileExtension = type.preferredFilenameExtension else {
            throw IMAPIError(status: 400,
                             code: "AVATAR_FORMAT_REQUIRED",
                             message: IMStrings.text("avatarFormats"))
        }
        let ns = session.namespace
        let family = session.currentCredentialPair?.familyID
        guard Self.activeUploads.insert(ns.key).inserted else {
            throw pendingUpload()
        }
        defer {
            Self.activeUploads.remove(ns.key)
        }
        if !(try session.store.list("avatar-operations",
                                    namespace: ns)).isEmpty {
            try await retry(operationID: nil,
                            progress: nil)
            guard ns == session.namespace,
                  session.currentCredentialPair?.familyID == family else {
                return
            }
            guard (try session.store.list("avatar-operations",
                                          namespace: ns)).isEmpty else {
                throw pendingUpload()
            }
        }
        let id = UUID().uuidString
        let fileName = ns.key + "-" + id + "." + fileExtension
        let target = IMAvatarLocalMedia.directory.appendingPathComponent(fileName)
        let ownOriginal = originalMovie.map { _ in
            ns.key + "-" + id + "-original.mov"
        }
        let originalTarget = ownOriginal.map {
            IMAvatarLocalMedia.directory.appendingPathComponent($0)
        }
        try await IMAvatarVideoWorker.shared.stageUpload(bytes,
                                                         to: target,
                                                         originalMovie: originalMovie,
                                                         originalTarget: originalTarget)
        do {
            guard !Task.isCancelled,
                  ns == session.namespace,
                  session.currentCredentialPair?.familyID == family else {
                throw CancellationError()
            }
            let user = try await session.action("me",
                                                method: "GET",
                                                synchronizationFamily: family)
            guard !Task.isCancelled,
                  ns == session.namespace,
                  session.currentCredentialPair?.familyID == family else {
                throw CancellationError()
            }
            let operation = IMJSON.object([
                "id": .string(id), "fileName": .string(fileName), "expectedVersion": user["profileVersion"],
                "expectedAvatarURL": .string(user["avatarURL"].text),
                "mime": .string(type.preferredMIMEType ?? "application/octet-stream"),
                "originalMovie": ownOriginal.map(IMJSON.string) ?? .null,
            ])
            try session.store.save([operation],
                                   collection: "avatar-operations",
                                   namespace: ns)
        } catch {
            try? FileManager.default.removeItem(at: target)
            if let originalTarget {
                try? FileManager.default.removeItem(at: originalTarget)
            }
            throw error
        }
        transfer?.discardStaged = { [self] in
            // Keep only the operation ID so recovery can retry cancellation without resending the file.
            let intent: IMJSON = .object(["id": .string(id), "cancelRequested": .bool(true)])
            try? session.store.save([intent],
                                    collection: "avatar-operations",
                                    namespace: ns)
            try? FileManager.default.removeItem(at: target)
            if let originalTarget {
                try? FileManager.default.removeItem(at: originalTarget)
            }
            Task {
                try? await finishCancellation(id,
                                              namespace: ns,
                                              family: family)
            }
        }
        defer {
            transfer?.discardStaged = nil
        }
        try await retry(operationID: id,
                        progress: progress)
    }

    func retry() async throws {
        let ns = session.namespace
        guard Self.activeUploads.insert(ns.key).inserted else {
            throw pendingUpload()
        }
        defer {
            Self.activeUploads.remove(ns.key)
        }
        try await retry(operationID: nil,
                        progress: nil)
    }

    private func finishCancellation(
        _ id: String,
        namespace: IMNamespace,
        family: String?
    ) async throws {
        guard session.namespace == namespace,
              session.currentCredentialPair?.familyID == family else {
            return
        }
        let path = "me/avatar/operations/" + id
        var result: IMJSON?
        do {
            result = try await session.action(path,
                                              method: "DELETE",
                                              synchronizationFamily: family)
        } catch let error as IMAPIError where [404,
                                               405].contains(error.status) {
            // Older instances support querying a completed upload with its original ID.
            do {
                result = try await session.action(path,
                                                  method: "GET",
                                                  synchronizationFamily: family)
            } catch let missing as IMAPIError where missing.status == 404 {
            }
        }
        guard session.namespace == namespace,
              session.currentCredentialPair?.familyID == family else {
            return
        }
        if result?["status"].text == "applied" {
            try await refreshAvatarProfile(namespace: namespace,
                                           family: family)
        }
        try session.store.remove(id,
                                 collection: "avatar-operations",
                                 namespace: namespace)
    }

    private func pendingUpload() -> IMAPIError {
        return IMAPIError(status: 409,
                          code: "AVATAR_OPERATION_PENDING",
                          message: IMStrings.text("retryAvatar"))
    }

    private func retry(
        operationID: String?,
        progress: (@MainActor @Sendable (Double) -> Void)?
    ) async throws {
        let ns = session.namespace
        let family = session.currentCredentialPair?.familyID
        try await session.verifyRestoreEpoch(synchronizationFamily: family)
        guard !session.demo,
              session.api != nil,
              session.token != nil,
              session.namespace == ns,
              session.currentCredentialPair?.familyID == family,
              var operation = try session.store.list("avatar-operations",
                                                     namespace: ns).first(where: {
                                                         operationID == nil || $0["id"].text == operationID
                                                     })
        else {
            return
        }
        let id = operation["id"].text
        if operation["cancelRequested"] == .bool(true) {
            try await finishCancellation(id,
                                         namespace: ns,
                                         family: family)
            return
        }
        let stagedUpload = directory.appendingPathComponent(operation["fileName"].text)
        var result: IMJSON?
        do {
            result = try await session.action("me/avatar/operations/" + id,
                                              method: "GET",
                                              synchronizationFamily: family)
        } catch let error as IMAPIError where error.status == 404 {
        }
        try Task.checkCancellation()
        if result == nil || result?["status"].text == "prepared" {
            do {
                let hadReservation = result != nil
                do {
                    result = try await upload(operation,
                                              file: stagedUpload,
                                              family: family,
                                              progress: progress)
                } catch let failure as IMAPIError where failure.code == "VERSION_CONFLICT" && !hadReservation {
                    let latest = try await session.action("me",
                                                          method: "GET",
                                                          synchronizationFamily: family)
                    guard !Task.isCancelled,
                          session.namespace == ns,
                          session.currentCredentialPair?.familyID == family else {
                        throw CancellationError()
                    }
                    guard let rebased = Self.rebaseUnreservedUpload(operation,
                                                                    onto: latest) else {
                        throw failure
                    }
                    // 服务器只在创建操作前返回版本冲突。保留请求 ID，先持久化新前提再重传。
                    try session.store.save([rebased],
                                           collection: "avatar-operations",
                                           namespace: ns)
                    operation = rebased
                    result = try await upload(operation,
                                              file: stagedUpload,
                                              family: family,
                                              progress: progress)
                }
            } catch let failure as IMAPIError {
                try Task.checkCancellation()
                if session.namespace == ns,
                   session.currentCredentialPair?.familyID == family,
                   [400,
                    413].contains(failure.status) || failure.code == "VERSION_CONFLICT" {
                    removeStagedOriginal(operation,
                                         namespace: ns)
                    try session.store.save([operation.setting("failureCode",
                                                              .string(failure.code))],
                                           collection: "avatar-history",
                                           namespace: ns)
                    try session.store.remove(id,
                                             collection: "avatar-operations",
                                             namespace: ns)
                    try? FileManager.default.removeItem(at: stagedUpload)
                }
                throw failure
            }
        }
        guard session.namespace == ns,
              session.currentCredentialPair?.familyID == family else {
            return
        }
        try Task.checkCancellation()
        if ["applied",
            "cancelled",
            "superseded"].contains(result?["status"].text ?? "") {
            // 原操作结果只作对账；即使current=false，也只用GET me更新当前头像。
            let originalUsername = session.user["username"]
            let response = try await session.action("me",
                                                    method: "GET",
                                                    synchronizationFamily: family)
            let user = try currentProfile(from: response,
                                          originalUsername: originalUsername,
                                          namespace: ns,
                                          family: family)
            if result?["status"].text == "applied" {
                let avatarID = result?["result"]["avatarId"].text ?? ""
                if result?["operationId"].text == id,
                   UUID(uuidString: avatarID) != nil,
                   user["avatarURL"].text == "/api/avatars/" + avatarID {
                    IMAvatarLoader.cacheConfirmedUpload(at: stagedUpload,
                                                        mimeType: operation["mime"].text,
                                                        profile: user,
                                                        namespace: ns)
                }
                if let staged = stagedOriginal(operation,
                                               namespace: ns),
                   FileManager.default.fileExists(atPath: staged.path),
                   let file = IMAvatarLocalMedia.movie(avatarID,
                                                       namespace: ns,
                                                       family: family),
                   !FileManager.default.fileExists(atPath: file.path) {
                    try FileManager.default.moveItem(at: staged,
                                                     to: file)
                }
            }
            removeStagedOriginal(operation,
                                 namespace: ns)
            try updateAvatarProfile(user)
            try session.store.remove(id,
                                     collection: "avatar-operations",
                                     namespace: ns)
            try? FileManager.default.removeItem(at: stagedUpload)
            profileDidChange()
        }
    }

    static func rebaseUnreservedUpload(
        _ operation: IMJSON,
        onto profile: IMJSON
    ) -> IMJSON? {
        guard case .string(let avatar) = operation["expectedAvatarURL"],
              avatar == profile["avatarURL"].text,
              let expected = UInt64(operation["expectedVersion"].text),
              let current = UInt64(profile["profileVersion"].text),
              current > expected else {
            return nil
        }
        return operation.setting("expectedVersion",
                                 .string(String(current)))
    }

    private func upload(
        _ operation: IMJSON,
        file: URL,
        family: String?,
        progress: (@MainActor @Sendable (Double) -> Void)?
    ) async throws -> IMJSON {
        return try await session.authorized(synchronizationFamily: family) { api, token in
            try await api.upload(file,
                                 mimeType: operation["mime"].text,
                                 token: token,
                                 path: "me/avatar",
                                 form: [
                                     "requestId": operation["id"].text,
                                     "expectedVersion": operation["expectedVersion"].text.isEmpty
                                         ? "1" : operation["expectedVersion"].text,
                                 ],
                                 progress: progress)
        }
    }

    private func stagedOriginal(
        _ operation: IMJSON,
        namespace: IMNamespace
    ) -> URL? {
        let name = operation["originalMovie"].text
        let expected = namespace.key + "-" + operation["id"].text + "-original.mov"
        guard !name.isEmpty,
              name == expected else {
            return nil
        }
        return directory.appendingPathComponent(name)
    }

    private func removeStagedOriginal(
        _ operation: IMJSON,
        namespace: IMNamespace
    ) {
        if let staged = stagedOriginal(operation,
                                       namespace: namespace) {
            try? FileManager.default.removeItem(at: staged)
        }
    }
}
