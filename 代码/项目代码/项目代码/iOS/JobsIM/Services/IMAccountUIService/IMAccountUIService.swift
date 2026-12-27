//
//  IMAccountUIService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

extension IMSession {

    private static let accountAvatarCollection = "account-switch-avatar"

    var savedAccountChoices: [IMJSON] {
        let bindings = (try? authentication.savedAccountBindings()) ?? []
        var choices = bindings.compactMap { binding -> IMJSON? in
            let userID = binding["userId"].text
            guard !userID.isEmpty else {
                return nil
            }
            let value = !demo && user["id"].text == userID ? user : binding["user"]
            let namespace = IMNamespace(profile: binding["profile"].text,
                                        account: userID,
                                        demo: false,
                                        restoreEpoch: binding["restoreEpoch"].text,
                                        deploymentID: binding["deploymentId"].text,
                                        sourceContextID: binding["sourceContextId"].text,
                                        deviceID: binding["deviceId"].text)
            let cache = binding["restoreEpoch"].text == restoreEpoch
                ? (try? store.list(Self.accountAvatarCollection,
                                   namespace: namespace))?.first : nil
            let path = value.firstText("avatarThumbnailURL",
                                       "avatarURL")
            let thumbnail = !path.isEmpty && cache?["path"].text == path ? cache?["image"] : nil
            return value.setting("userId",
                                 .string(userID))
                .setting("id",
                         .string(profile + ":" + userID))
                .setting("localAccountAvatar",
                         thumbnail ?? .null)
        }
        let currentUserID = user["id"].text
        if !demo,
           token != nil,
           !currentUserID.isEmpty,
           !choices.contains(where: {
               $0["userId"].text == currentUserID
           }) {
            choices.append(user.setting("userId",
                                        .string(currentUserID))
                .setting("id",
                         .string(profile + ":" + currentUserID)))
        }
        return choices.sorted {
            $0.firstText("displayName",
                         "username") < $1.firstText("displayName",
                                                    "username")
        }
    }

    func rememberAccountAvatar(
        _ image: Data,
        path: String,
        namespace: IMNamespace
    ) {
        guard currentCredentialPair?.namespace == namespace,
              user.firstText("avatarThumbnailURL",
                             "avatarURL") == path,
              image.count <= 160_000
        else {
            return
        }
        // Retain only the authenticated owner's recent thumbnail in that account's ordinary local store.
        try? store.save([
            .object(["id": .string("own"), "path": .string(path), "image": .string(image.base64EncodedString())])
        ],
                        collection: Self.accountAvatarCollection,
                        namespace: namespace)
    }

    func beginAccountSwitch() {
        guard !authentication.loggingOut,
              !profileMutationInProgress else {
            lastError = IMStrings.text("accountOperationBusy")
            changed?()
            return
        }
        do {
            try authentication.suspendForAccountSwitch()
        } catch {
            lastError = error.localizedDescription
            changed?()
            return
        }
        UserDefaults.standard.set(true,
                                  forKey: "accountSelectionRequired:" + profile)
        let previousPresence = IMPresence.Binding(session: self)
        accountSelectionID = UUID()
        IMSyncCoordinator.shared.stop()
        stopAuthoritativeSync()
        IMNotifications.shared.clearAll(namespace: namespace)
        activeConversation = nil
        token = nil
        credentialPair = nil
        user = .null
        #if DEBUG
            formalUser = .null
            formalToken = nil
            demo = false
        #endif
        if self === IMSession.shared {
            IMPresence.shared.sessionChanged(releasing: previousPresence)
        }
        changed?()
    }

    @discardableResult
    func activateSavedAccount(id: String) async throws -> Bool {
        guard !demo,
              !authentication.loggingOut,
              !profileMutationInProgress,
              let api,
              token != nil,
              let choice = savedAccountChoices.first(where: {
                  $0["id"].text == id
              }) else {
            throw SessionError.noInstance
        }
        let source = namespace
        let sourceFamily = currentCredentialPair?.familyID
        let selection = UUID()
        accountSelectionID = selection
        let targetID = choice["userId"].text
        guard targetID != source.account else {
            return false
        }

        func stillOwnsSelection() -> Bool {
            return !Task.isCancelled && accountSelectionID == selection
                && namespace == source && currentCredentialPair?.familyID == sourceFamily
                && self.api === api && token != nil
                && !authentication.loggingOut && !profileMutationInProgress
        }

        // Keep the current UI and session bound to their original account while we validate the target.
        let descriptor = try await verifyRestoreEpoch()
        guard stillOwnsSelection() else {
            return false
        }
        do {
            let prepared = try await authentication.prepareSavedAccount(userID: targetID,
                                                                        allowsRefresh: descriptor["features"]["auth_refresh"] == .bool(true)) { accessToken in
                guard stillOwnsSelection() else {
                    throw CancellationError()
                }
                return try await api.request("me",
                                             token: accessToken)
            }
            guard stillOwnsSelection() else {
                return false
            }
            guard prepared.user["id"].text == targetID else {
                throw SessionError.invalidInstance
            }
            let previousPresence = IMPresence.Binding(session: self)
            try authentication.activatePreparedAccount(prepared.pair,
                                                       user: prepared.user)
            IMSyncCoordinator.shared.stop()
            stopAuthoritativeSync()
            IMNotifications.shared.clearAll(namespace: source)
            activeConversation = nil
            #if DEBUG
                formalUser = .null
                formalToken = nil
            #endif
            UserDefaults.standard.set(false,
                                      forKey: "accountSelectionRequired:" + profile)
            lastError = nil
            if self === IMSession.shared {
                IMPresence.shared.sessionChanged(releasing: previousPresence)
            }
            changed?()
            return true
        } catch is CancellationError {
            return false
        } catch let error as IMAPIError where error.status == 401 {
            guard stillOwnsSelection() else {
                return false
            }
            throw IMAPIError(status: error.status,
                             code: error.code,
                             message: IMStrings.text("savedAccountReauthenticationRequired"))
        } catch {
            guard stillOwnsSelection() else {
                return false
            }
            throw error
        }
    }

    func fetchUserProfile(_ userID: String) async throws -> IMJSON {
        if userID == user["id"].text {
            if demo {
                return user
            }
            let expected = namespace
            let family = currentCredentialPair?.familyID
            let value = try await action("me",
                                         method: "GET")
            guard namespace == expected,
                  currentCredentialPair?.familyID == family,
                  value["id"].text == userID
            else {
                throw SessionError.noInstance
            }
            if currentCredentialPair != nil {
                try authentication.updateCurrentUser(value)
                changed?()
                return displayedUser
            }
            return value
        }
        if demo {
            if let person = try store.list("contacts",
                                           namespace: namespace).first(where: {
                                               $0["id"].text == userID
                                           }) {
                return person
            }
            return .object([
                "id": .string(userID), "username": .string(userID), "displayName": .string(userID),
            ])
        }
        guard UUID(uuidString: userID) != nil else {
            throw SessionError.invalidInstance
        }
        return try await action("users/" + userID + "/profile",
                                method: "GET")
    }

    func contactSnapshot() async -> [IMJSON] {
        return await contactsSnapshot()
    }

    func contactRelationship(userID: String) async throws -> IMJSON {
        if demo {
            let person = try store.list("contacts",
                                        namespace: namespace).first {
                                            $0["id"].text == userID
                                        }
            return .object([
                "peerId": .string(userID), "friend": .bool(person != nil),
                "blockedByMe": person?["blockedByMe"] ?? .bool(false),
            ])
        }
        guard UUID(uuidString: userID) != nil else {
            throw SessionError.invalidInstance
        }
        return try await action("contacts/" + userID + "/relationship",
                                method: "GET")
    }

    func directConversation(
        user person: IMJSON,
        viaUsername: Bool = false
    ) async throws -> IMJSON {
        let ns = namespace
        let family = currentCredentialPair?.familyID
        let userID = person["id"].text
        let ownConversation = userID == user["id"].text
        guard !userID.isEmpty else {
            throw SessionError.invalidInstance
        }
        if demo {
            let id = ownConversation ? "notes" : userID
            if let existing = try store.list("conversations",
                                             namespace: ns).first(where: {
                                                 $0["id"].text == id
                                             }) {
                return existing.setting("peer",
                                        person)
            }
            let value = IMJSON.object([
                "id": .string(id), "kind": .string(ownConversation ? "self" : "direct"),
                "title": .string(person.firstText("displayName",
                                                  "username")), "peer": person,
                "members": .array(ownConversation ? [user] : [user,
                                                              person]),
            ])
            try store.save([value],
                           collection: "conversations",
                           namespace: ns)
            return value
        }
        guard UUID(uuidString: userID) != nil else {
            throw SessionError.invalidInstance
        }
        if !viaUsername,
           let existing = try store.list("conversations",
                                         namespace: ns).first(where: {
                                             if ownConversation {
                                                 return $0["kind"].text == "self"
                                             }
                                             return $0["kind"].text == "direct"
                && ($0["peer"]["id"].text == userID || $0["peerId"].text == userID
                    || $0["members"].list.contains {
                        $0["id"].text == userID || $0["userId"].text == userID
                    })
                                         }) {
            if ownConversation,
               existing["sendAdmission"].text.isEmpty,
               family != nil {
                let refreshed = try await IMMessageListService(session: self).conversation(existing["id"].text)
                return refreshed.setting("peer",
                                         person)
            }
            return existing.setting("peer",
                                    person)
        }
        // Older pending self-chat operations were stored under this key.
        let key = (viaUsername ? "direct-username:" : "direct:") + userID
        let pending = try store.list("conversation-open-outbox",
                                     namespace: ns).first {
                                         $0["id"].text == key
                                     }
        let operation =
            pending
            ?? .object([
                "id": .string(key), "requestId": .string(UUID().uuidString),
                "kind": .string(ownConversation ? "self" : "direct"),
                "memberIds": .array(ownConversation ? [] : [.string(userID)]),
            ])
        try store.save([operation],
                       collection: "conversation-open-outbox",
                       namespace: ns)
        var request = operation.fields.filter {
            $0.key != "id"
        }
        if viaUsername {
            request["viaUsername"] = .bool(true)
        }
        let value = try await action("conversations",
                                     body: request,
                                     synchronizationFamily: family)
        guard namespace == ns,
              currentCredentialPair?.familyID == family,
              UUID(uuidString: value["id"].text) != nil,
              value["kind"] == operation["kind"] else {
            throw SessionError.noInstance
        }
        // The authorized creation response already includes current membership and send admission.
        try store.save([value],
                       collection: "conversations",
                       namespace: ns)
        try store.remove(key,
                         collection: "conversation-open-outbox",
                         namespace: ns)
        await synchronizeAuthoritatively()
        guard namespace == ns,
              currentCredentialPair?.familyID == family else {
            throw SessionError.noInstance
        }
        return value.setting("peer",
                             person)
    }
}
