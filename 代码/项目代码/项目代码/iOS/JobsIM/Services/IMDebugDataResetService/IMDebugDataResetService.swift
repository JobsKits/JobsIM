//
//  IMDebugDataResetService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月29日，星期日.
//

import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

#if DEBUG
@MainActor
enum IMDebugDataResetService {

    private struct Cleanup: Codable {

        let deployment: String
        let profile: String
        let user: String
        let namespaceKey: String
        let previousEpoch: String
        let nextEpoch: String
    }

    private struct Attempt {

        let requestID: UUID
        let api: IMAPIClient
        let namespace: IMNamespace
        let family: String
        let token: String

        func belongs(
            to pair: IMCredentialPair,
            api: IMAPIClient
        ) -> Bool {
            return self.api === api && namespace == pair.namespace && family == pair.familyID
        }
    }

    private static let path = "debug/data-reset"
    private static var recovering = Set<String>()
    private static var attempts: [String: Attempt] = [:]

    static func available(in session: IMSession) async -> Bool {
        guard let pair = session.currentCredentialPair,
              !session.demo else {
            return false
        }
        if let api = session.api,
           attempts[pair.deploymentID]?.belongs(to: pair,
                                                api: api) == true {
            return true
        }
        let result = try? await session.authorized(synchronizationFamily: pair.familyID) { api, token in
            try await api.request(path,
                                  token: token)
        }
        return result?["available"] == .bool(true)
    }

    static func execute(
        confirmation: String,
        code: String,
        in session: IMSession
    ) async throws {
        guard confirmation == "YES",
              !code.isEmpty else {
            throw failure("debugDataResetInputRequired")
        }
        guard !session.profileMutationInProgress else {
            throw failure("accountOperationBusy")
        }
        guard let pair = session.currentCredentialPair,
              let api = session.api,
              !session.demo else {
            throw IMSession.SessionError.noInstance
        }
        session.profileMutationInProgress = true
        defer {
            session.profileMutationInProgress = false
        }
        let attempt: Attempt
        if let pending = attempts[pair.deploymentID],
           pending.belongs(to: pair,
                           api: api) {
            attempt = pending
        } else {
            let descriptor = try await session.verifyRestoreEpoch(synchronizationFamily: pair.familyID)
            try await session.authentication.preflight(descriptor,
                                                       synchronizationFamily: pair.familyID)
            guard session.ownsSynchronization(namespace: pair.namespace,
                                              family: pair.familyID),
                  let token = session.token else {
                throw IMSession.SessionError.noInstance
            }
            attempt = Attempt(requestID: UUID(),
                              api: api,
                              namespace: pair.namespace,
                              family: pair.familyID,
                              token: token)
            attempts[pair.deploymentID] = attempt
        }
        session.authentication.loggingOut = true
        IMSyncCoordinator.shared.stop()
        defer {
            session.authentication.loggingOut = false
            IMSyncCoordinator.shared.start()
        }
        let body: [String: IMJSON] = [
            "requestId": .string(attempt.requestID.uuidString.lowercased()),
            "confirmation": .string(confirmation),
            "authorizationCode": .string(code),
        ]
        let value: IMJSON
        do {
            value = try await api.resetDebugData(body: body,
                                                 token: attempt.token)
        } catch let error as IMAPIError where error.status == 403 {
            throw failure("debugDataResetCodeRejected")
        } catch let error as IMAPIError where (400..<500).contains(error.status) {
            attempts.removeValue(forKey: pair.deploymentID)
            throw error
        } catch {
            // Only the original request ID and bearer may recover a lost success response.
            guard let receipt = try? await api.resetDebugData(body: body,
                                                              token: attempt.token) else {
                throw failure("debugDataResetUnconfirmed")
            }
            value = receipt
        }
        let nextEpoch = value["restoreEpoch"].text
        guard value["reset"] == .bool(true),
              value["deploymentId"].text == pair.deploymentID,
              UUID(uuidString: value["requestId"].text) == attempt.requestID,
              let before = UInt64(pair.restoreEpoch),
              let after = UInt64(nextEpoch),
              after > before,
              String(after) == nextEpoch else {
            throw failure("debugDataResetUnconfirmed")
        }
        let cleanup = Cleanup(deployment: pair.deploymentID,
                              profile: pair.profile,
                              user: pair.userID,
                              namespaceKey: pair.namespace.key,
                              previousEpoch: pair.restoreEpoch,
                              nextEpoch: nextEpoch)
        UserDefaults.standard.set(try JSONEncoder.make()
            .encode(cleanup),
                                  forKey: cleanupKey(cleanup.deployment))
        attempts.removeValue(forKey: pair.deploymentID)
        recovering.insert(cleanup.deployment)
        defer {
            recovering.remove(cleanup.deployment)
        }
        try await finish(cleanup,
                         in: session)
    }

    static func hasPendingCleanup(for deployment: String) -> Bool {
        return UserDefaults.standard.data(forKey: cleanupKey(deployment)) != nil
    }

    static func resumeCleanup(in session: IMSession) {
        let deployment = session.deployment
        guard !recovering.contains(deployment),
              let bytes = UserDefaults.standard.data(forKey: cleanupKey(deployment)),
              let cleanup = try? JSONDecoder.make()
                  .decode(Cleanup.self,
                          from: bytes),
              cleanup.deployment == deployment else {
            return
        }
        recovering.insert(deployment)
        Task {
            defer {
                recovering.remove(deployment)
            }
            try? await finish(cleanup,
                              in: session)
        }
    }

    private static func finish(
        _ cleanup: Cleanup,
        in session: IMSession
    ) async throws {
        do {
            let store = session.store
            var accounts = try store.debugResetAccounts(deployment: cleanup.deployment)
            accounts[cleanup.profile,
                     default: []].insert(cleanup.user)
            let defaults = UserDefaults.standard
            var epochs: Set<String> = [cleanup.previousEpoch]
            var keys = Set<String>()
            var files: [IMJSON] = []
            for (profile, users) in accounts {
                defaults.set(true,
                             forKey: "accountSelectionRequired:" + profile)
                defaults.removeObject(forKey: "user:" + profile)
                try IMRememberedLoginStore.shared.forget(for: profile)
                if let epoch = defaults.string(forKey: "epoch:" + profile) {
                    epochs.insert(epoch)
                }
                for user in users {
                    let fallback = user == cleanup.user && profile == cleanup.profile ? cleanup.namespaceKey : ""
                    keys.formUnion(try store.beginAccountDeletionCleanup(profile: profile,
                                                                         deployment: cleanup.deployment,
                                                                         user: user,
                                                                         originalNamespace: fallback))
                    files += try store.accountDeletionFiles(profile: profile,
                                                            deployment: cleanup.deployment,
                                                            user: user)
                    try IMKeychain.write(nil,
                                         key: profile + ":" + user)
                    defaults.removeObject(forKey: "loggedOut:" + profile + ":" + user)
                    defaults.removeObject(forKey: "archivedEpoch:" + profile + ":" + user)
                }
            }
            IMNotifications.shared.clearAll(namespaceKeys: Array(keys))
            for key in keys {
                for prefix in ["notifications:",
                               "notificationPreview:"] {
                    defaults.removeObject(forKey: prefix + key)
                }
            }
            if session.deployment == cleanup.deployment {
                session.token = nil
                session.credentialPair = nil
            }
            try await IMAccountDeletionFiles.clear(namespaceKeys: Array(keys),
                                                   files: files)
            try await IMProfileQRCodeCache.shared.clearForDebugReset(deployment: cleanup.deployment)
            let profiles = Set(accounts.keys)
            let retiredEpochs = epochs
            let retiredAccounts = accounts
            try await Task.detached(priority: .utility) {
                try store.finishDebugResetMetadata(deployment: cleanup.deployment,
                                                   profiles: profiles,
                                                   epochs: retiredEpochs)
                for (profile, users) in retiredAccounts {
                    for user in users {
                        try store.finishAccountDeletionCleanup(profile: profile,
                                                               deployment: cleanup.deployment,
                                                               user: user)
                    }
                }
            }.value
            defaults.removeObject(forKey: cleanupKey(cleanup.deployment))
        } catch {
            // The server has already revoked every session. Keep the receipt for local cleanup on next launch.
            session.completeDebugDataReset(deployment: cleanup.deployment,
                                           epoch: cleanup.nextEpoch,
                                           localError: IMStrings.text("debugDataResetCleanupPending"))
            throw failure("debugDataResetCleanupPending")
        }
        session.completeDebugDataReset(deployment: cleanup.deployment,
                                       epoch: cleanup.nextEpoch,
                                       localError: nil)
    }

    private static func cleanupKey(_ deployment: String) -> String {
        return "debugDataResetCleanup:" + deployment
    }

    private static func failure(_ key: String) -> IMAPIError {
        return IMAPIError(status: 0,
                          code: key,
                          message: IMStrings.text(key))
    }
}
#endif
