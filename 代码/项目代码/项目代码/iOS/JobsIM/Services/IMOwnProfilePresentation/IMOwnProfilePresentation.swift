//
//  IMOwnProfilePresentation.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import Foundation
import JobsIMCore   // 即时通讯基础模型与协议
import JobsByUIKit  // UIKit 控件与配置封装

@MainActor
final class IMOwnProfilePresentation {

    static let didChange = "JobsIM.ownProfilePresentationDidChange"
    private static let historyCollection = "own-avatar-gallery"
    private static let avatarFields = ["avatarURL",
                                       "avatarThumbnailURL",
                                       "contentType"]

    struct Selection {

        let operation = UUID()
        let namespace: IMNamespace
        let family: String?
        let avatar: IMJSON
        let expectedVersion: IMJSON
        let expectedAvatarURL: IMJSON
    }

    private unowned let session: IMSession
    private var selection: Selection?
    private var submitting: UUID?
    private var initialLoad: Task<Void, Never>?
    private var initialLoadFamily: String?

    init(session: IMSession) {
        self.session = session
    }

    var displayedUser: IMJSON {
        guard let selection = currentSelection else {
            return session.user
        }
        return Self.avatarFields.reduce(session.user) { user, field in
            return user.setting(field,
                                selection.avatar[field])
        }
    }

    func loadAfterAuthentication() {
        let namespace = session.namespace
        let family = session.demo ? nil : session.currentCredentialPair?.familyID
        guard initialLoadFamily != family else {
            return
        }
        initialLoad?.cancel()
        initialLoad = nil
        initialLoadFamily = family
        guard let family else {
            return
        }
        initialLoad = Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                if !Task.isCancelled,
                   initialLoadFamily == family {
                    initialLoad = nil
                }
            }
            do {
                let profile = try await session.action("me",
                                                       method: "GET",
                                                       synchronizationFamily: family)
                guard !Task.isCancelled,
                      session.namespace == namespace,
                      session.currentCredentialPair?.familyID == family,
                      !session.demo else {
                    return
                }
                try session.authentication.updateCurrentUser(profile)
            } catch {
                if !Task.isCancelled,
                   initialLoadFamily == family {
                    initialLoad = nil
                    initialLoadFamily = nil
                }
            }
        }
    }

    var currentSelection: Selection? {
        guard let selection,
              selection.namespace == session.namespace,
              selection.family == session.currentCredentialPair?.familyID,
              session.token != nil else {
            return nil
        }
        return selection
    }

    func history() -> [IMJSON] {
        guard let family = cacheFamily(in: session.namespace),
              let record = try? session.store.list(Self.historyCollection,
                                                   namespace: session.namespace).first,
              record["family"].text == family else {
            return []
        }
        return record["items"].list
    }

    func storeHistory(_ records: [IMJSON]) {
        let namespace = session.namespace
        guard let family = cacheFamily(in: namespace) else {
            return
        }
        let envelope = IMJSON.object([
            "id": .string("gallery"), "family": .string(family), "items": .array(records),
        ])
        try? session.store.replace([envelope],
                                   collection: Self.historyCollection,
                                   namespace: namespace)
        var paths = records.flatMap(Self.avatarPaths)
        paths.append(contentsOf: Self.avatarPaths(session.user))
        paths.append(contentsOf: Self.avatarPaths(displayedUser))
        IMAvatarLoader.pruneOwnFiles(namespace: namespace,
                                     family: family,
                                     keeping: Set(paths))
    }

    func cacheFamily(in namespace: IMNamespace) -> String? {
        guard namespace == session.namespace,
              let pair = session.currentCredentialPair,
              pair.permitsCachedHistory(at: Date()),
              UUID(uuidString: pair.familyID) != nil else {
            return nil
        }
        return pair.familyID
    }

    func mayCache(
        _ path: String,
        in namespace: IMNamespace
    ) -> Bool {
        guard cacheFamily(in: namespace) != nil else {
            return false
        }
        return Self.avatarPaths(session.user).contains(path)
            || Self.avatarPaths(displayedUser).contains(path)
            || history().contains {
                Self.avatarPaths($0).contains(path)
            }
    }

    private static func avatarPaths(_ profile: IMJSON) -> [String] {
        return [profile["avatarURL"].text,
                profile["avatarThumbnailURL"].text].filter {
                    !$0.isEmpty
                }
    }

    func queueSelection(_ profile: IMJSON) {
        selection = Selection(namespace: session.namespace,
                              family: session.currentCredentialPair?.familyID,
                              avatar: profile,
                              expectedVersion: session.user["profileVersion"],
                              expectedAvatarURL: session.user["avatarURL"])
        notify()
    }

    func beginSubmission() -> Selection? {
        guard submitting == nil,
              let selection = currentSelection else {
            return nil
        }
        submitting = selection.operation
        return selection
    }

    func endSubmission(
        _ completed: Selection,
        discard: Bool
    ) {
        if submitting == completed.operation {
            submitting = nil
        }
        guard discard,
              currentSelection?.operation == completed.operation else {
            return
        }
        selection = nil
        notify()
    }

    func confirmedUserChanged(from previous: IMJSON) {
        guard previous != session.user else {
            return
        }
        if previous["id"] != session.user["id"] || session.user["id"].text.isEmpty {
            selection = nil
            submitting = nil
        }
        notify()
    }

    private func notify() {
        NSObject.post(Self.didChange)
    }
}
