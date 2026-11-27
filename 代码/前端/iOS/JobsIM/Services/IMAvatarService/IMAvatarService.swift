//
//  IMAvatarService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import Foundation
import JobsIMCore
import JobsIMTransport
import UniformTypeIdentifiers

@MainActor
final class IMAvatarService {
    private let session = IMSession.shared

    func presentChooser(from presenter: IMBaseVC, didPublish: (@MainActor @Sendable () -> Void)? = nil) {
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        IMAvatarSourceChooser.present(from: presenter) { @MainActor [self, weak presenter] bytes, type in
            guard let presenter, session.namespace == namespace, session.currentCredentialPair?.familyID == family else {
                return
            }
            presenter.perform {
                try await self.prepare(bytes, type: type)
                guard self.session.namespace == namespace, self.session.currentCredentialPair?.familyID == family else {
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
        let result = try await session.action("me/avatar/history", method: "GET")
        guard !Task.isCancelled, session.namespace == namespace, session.currentCredentialPair?.familyID == family else {
            throw CancellationError()
        }
        guard case .array(let items) = result["items"],
            items.allSatisfy({ UUID(uuidString: $0["id"].text) != nil && $0["avatarURL"].text == "/api/avatars/" + $0["id"].text })
        else {
            throw IMSession.SessionError.invalidInstance
        }
        session.ownProfilePresentation.storeHistory(items)
        return items
    }

    func deleteHistoryEntry(_ id: String) async throws {
        try await mutateHistoryEntry(id, method: "DELETE", resultKey: "deleted")
    }

    func selectHistoryEntry(_ avatar: IMJSON) async throws {
        let id = avatar["id"].text
        guard UUID(uuidString: id) != nil, avatar["avatarURL"].text == "/api/avatars/" + id,
              !session.demo, session.token != nil else {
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
            presentation.endSubmission(selected, discard: discard)
        }
        do {
            let id = selected.avatar["id"].text
            let selectedURL = selected.avatar["avatarURL"]
            var previousURL = selected.expectedAvatarURL
            var version = Self.profileVersion(selected.expectedVersion)
            if version == nil {
                let current = try await refreshAvatarProfile(namespace: selected.namespace, family: selected.family)
                guard presentation.currentSelection?.operation == selected.operation else {
                    throw CancellationError()
                }
                if !selectedURL.text.isEmpty, current["avatarURL"] == selectedURL {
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
                response = try await session.action(path, method: "PUT", body: ["expectedVersion": version],
                                                    synchronizationFamily: selected.family)
            } catch let conflict as IMAPIError where conflict.code == "VERSION_CONFLICT" {
                let current = try await refreshAvatarProfile(namespace: selected.namespace, family: selected.family)
                guard presentation.currentSelection?.operation == selected.operation else {
                    throw CancellationError()
                }
                if !selectedURL.text.isEmpty, current["avatarURL"] == selectedURL {
                    return
                }
                // A nickname or signature change can advance the version without changing the avatar.
                guard current["avatarURL"] == previousURL,
                      let updatedVersion = Self.profileVersion(current["profileVersion"]), updatedVersion != version else {
                    throw conflict
                }
                response = try await session.action(path, method: "PUT", body: ["expectedVersion": updatedVersion],
                                                    synchronizationFamily: selected.family)
            }
            guard response["selected"] == .bool(true) else {
                throw IMSession.SessionError.invalidInstance
            }
            try await refreshAvatarProfile(namespace: selected.namespace, family: selected.family)
        } catch let failure as IMAPIError where failure.status == 0 || failure.status == 408
            || failure.status == 429 || (500...599).contains(failure.status) {
            discard = false
        } catch let failure as IMAPIError where failure.code == "VERSION_CONFLICT" {
            _ = try? await refreshAvatarProfile(namespace: selected.namespace, family: selected.family)
            throw failure
        }
    }

    private static func profileVersion(_ value: IMJSON) -> IMJSON? {
        guard let version = UInt64(value.text), version > 0 else {
            return nil
        }
        return .string(String(version))
    }

    private func mutateHistoryEntry(_ id: String, method: String, resultKey: String) async throws {
        guard UUID(uuidString: id) != nil, !session.demo else {
            throw IMSession.SessionError.invalidInstance
        }
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let body: [String: IMJSON] = method == "PUT" ? ["expectedVersion": session.user["profileVersion"]] : [:]
        let result = try await session.action("me/avatar/history/" + id, method: method, body: body,
                                              synchronizationFamily: family)
        guard result[resultKey] == .bool(true) else {
            throw IMSession.SessionError.invalidInstance
        }
        guard session.namespace == namespace, session.currentCredentialPair?.familyID == family else {
            throw CancellationError()
        }
        try await refreshAvatarProfile(namespace: namespace, family: family)
    }

    @discardableResult
    func refreshAvatarProfile(namespace: IMNamespace, family: String?) async throws -> IMJSON {
        let user = try await session.action("me", method: "GET", synchronizationFamily: family)
        guard session.namespace == namespace, session.currentCredentialPair?.familyID == family else {
            throw CancellationError()
        }
        try updateAvatarProfile(user)
        profileDidChange()
        return session.user
    }

    private func profileDidChange() {
        session.changed?()
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        Task { [session] in
            guard session.namespace == namespace, session.currentCredentialPair?.familyID == family else {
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
        guard !user["id"].text.isEmpty, user["id"] == session.user["id"] else {
            throw IMSession.SessionError.invalidInstance
        }
        guard session.ownProfileVersionAccepts(user) else {
            return
        }
        let data = try JSONEncoder.make().encode(user)
        UserDefaults.standard.set(data, forKey: "user:" + session.profile)
        session.user = user
    }

    private var directory: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AvatarOperations", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
    func prepare(_ bytes: Data, type: UTType) async throws {
        guard !session.demo else {
            return
        }
        guard bytes.count <= 2 * 1024 * 1024, bytes.count > 0 else {
            throw IMAPIError(status: 413, code: "AVATAR_LIMIT", message: IMStrings.text("avatarFormats"))
        }
        guard [.jpeg, .png, .gif, .mpeg4Movie].contains(type), let fileExtension = type.preferredFilenameExtension else {
            throw IMAPIError(
                status: 400, code: "AVATAR_FORMAT_REQUIRED", message: IMStrings.text("avatarFormats"))
        }
        let ns = session.namespace
        if !(try session.store.list("avatar-operations", namespace: ns)).isEmpty {
            try await retry()
            guard (try session.store.list("avatar-operations", namespace: ns)).isEmpty else {
                throw IMAPIError(
                    status: 409, code: "AVATAR_OPERATION_PENDING", message: IMStrings.text("retryAvatar"))
            }
        }
        let user = try await session.action("me", method: "GET")
        guard ns == session.namespace else {
            return
        }
        let id = UUID().uuidString
        let fileName = ns.key + "-" + id + "." + fileExtension
        try bytes.write(to: directory.appendingPathComponent(fileName), options: .atomic)
        let operation = IMJSON.object([
            "id": .string(id), "fileName": .string(fileName), "expectedVersion": user["profileVersion"],
            "mime": .string(type.preferredMIMEType ?? "application/octet-stream"),
        ])
        do {
            try session.store.save([operation], collection: "avatar-operations", namespace: ns)
        } catch {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(fileName))
            throw error
        }
        try await retry()
    }
    func retry() async throws {
        try await session.verifyRestoreEpoch()
        let ns = session.namespace
        let family = session.currentCredentialPair?.familyID
        guard !session.demo, session.api != nil, session.token != nil,
            let operation = try session.store.list("avatar-operations", namespace: ns).first
        else {
            return
        }
        let id = operation["id"].text
        var result: IMJSON?
        do { result = try await session.action("me/avatar/operations/" + id, method: "GET") } catch let error
            as IMAPIError where error.status == 404
        {}
        if result == nil || result?["status"].text == "prepared" {
            do {
                result = try await session.authorized { api, token in
                    return try await api.upload(
                        self.directory.appendingPathComponent(operation["fileName"].text),
                        mimeType: operation["mime"].text, token: token, path: "me/avatar",
                        form: [
                            "requestId": id,
                            "expectedVersion": operation["expectedVersion"].text.isEmpty
                                ? "1" : operation["expectedVersion"].text,
                        ])
                }
            } catch let failure as IMAPIError {
                if [400, 413].contains(failure.status) || failure.code == "VERSION_CONFLICT" {
                    try session.store.save(
                        [operation.setting("failureCode", .string(failure.code))],
                        collection: "avatar-history", namespace: ns)
                    try session.store.remove(id, collection: "avatar-operations", namespace: ns)
                }
                throw failure
            }
        }
        guard session.namespace == ns, session.currentCredentialPair?.familyID == family else {
            return
        }
        if ["applied", "cancelled", "superseded"].contains(result?["status"].text ?? "") {
            // 原操作结果只作对账；即使current=false，也只用GET me更新当前头像。
            let user = try await session.action("me", method: "GET")
            guard session.namespace == ns, session.currentCredentialPair?.familyID == family else {
                return
            }
            try updateAvatarProfile(user)
            try session.store.remove(id, collection: "avatar-operations", namespace: ns)
            try? FileManager.default.removeItem(
                at: directory.appendingPathComponent(operation["fileName"].text))
            profileDidChange()
        }
    }
}
