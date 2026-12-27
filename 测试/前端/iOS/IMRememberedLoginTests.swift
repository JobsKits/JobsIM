//
//  IMRememberedLoginTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit
import XCTest
import CryptoKit
import Foundation
@testable import JobsIM  // JobsIM 应用测试入口
import JobsIMCore        // 即时通讯基础模型与协议

@MainActor
final class IMRememberedLoginTests: XCTestCase {

    func testUsernameSuggestionsHighlightAndSelectExactAccount() throws {
        let suggestions = IMAuthUsernameSuggestions()
        var selected: String?
        suggestions.onSelect = {
            selected = $0
        }
        suggestions.update(["OneJobs",
                            "JOBS2",
                            "someone_else"],
                           matching: "joBs")
        let scroll = try XCTUnwrap(suggestions.subviews.first as? UIScrollView)
        let rows = try XCTUnwrap(scroll.subviews.compactMap {
            $0 as? UIStackView
        }.first)
        let buttons = rows.arrangedSubviews.compactMap {
            $0 as? UIButton
        }
        XCTAssertEqual(buttons.map(\.accessibilityLabel),
                       ["OneJobs",
                        "JOBS2"])
        let match = try XCTUnwrap(buttons.first)
        let title = try XCTUnwrap(match.attributedTitle(for: .normal))
        XCTAssertNil(title.attribute(.backgroundColor,
                                     at: 0,
                                     effectiveRange: nil))
        XCTAssertNotNil(title.attribute(.backgroundColor,
                                        at: 3,
                                        effectiveRange: nil))
        match.sendActions(for: .touchUpInside)
        XCTAssertEqual(selected,
                       "OneJobs")
    }

    func testUsernameSuggestionsAnchorAboveKeyboardAndPassThroughInputTaps() throws {
        // 键盘通知给出屏幕坐标，测试窗口也需要属于同一个真实场景。
        let scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes
                .compactMap {
                    $0 as? UIWindowScene
                }
                .first {
                    $0.activationState == .foregroundActive
                }
        )
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0,
                              y: 0,
                              width: 320,
                              height: 640)
        let host = UIView(frame: window.bounds)
        window.addSubview(host)
        let field = UITextField(frame: CGRect(x: 40,
                                              y: 140,
                                              width: 240,
                                              height: 44))
        field.text = "OneJobs"
        field.clearButtonMode = .always
        host.addSubview(field)
        host.layoutIfNeeded()

        let suggestions = IMAuthUsernameSuggestions()
        suggestions.update(["OneJobs",
                            "JOBS2",
                            "LinJobs",
                            "XiaJobs"],
                           matching: "")
        let usableBottom: CGFloat = 310
        let keyboard = host.convert(CGRect(x: 0,
                                           y: usableBottom,
                                           width: 320,
                                           height: 330),
                                    to: window.screen.coordinateSpace)
        suggestions.show(anchoredTo: field,
                         in: host,
                         keyboardEndFrame: keyboard)
        defer {
            suggestions.dismiss()
        }
        XCTAssertNotNil(suggestions.superview)
        let visible = suggestions.convert(suggestions.bounds,
                                          to: host)
        XCTAssertEqual(visible.minX,
                       field.frame.minX,
                       accuracy: 1)
        XCTAssertEqual(visible.width,
                       field.frame.width,
                       accuracy: 1)
        XCTAssertGreaterThanOrEqual(visible.minY,
                                    field.frame.maxY)
        XCTAssertLessThanOrEqual(visible.maxY,
                                 usableBottom)
        XCTAssertGreaterThanOrEqual(visible.height,
                                    44)

        let clearPoint = CGPoint(x: field.frame.maxX - 12,
                                 y: field.frame.midY)
        let inputTarget = try XCTUnwrap(host.hitTest(clearPoint,
                                                     with: nil))
        XCTAssertTrue(inputTarget.isDescendant(of: field))

        suggestions.dismiss()
        XCTAssertNil(suggestions.window)
    }

    func testRememberIsOptInAndUsesOnlyThisProfile() async throws {
        try await withFixture { session, profile in
            let store = IMRememberedLoginStore.shared
            let other = "remember-other-" + UUID().uuidString
            XCTAssertNil(try store.restore(for: profile))
            try store.persistAfterVerifiedAuthentication(for: profile,
                                                         username: "remember_fixture",
                                                         password: "unique-fixture-secret-42",
                                                         enabled: false)
            XCTAssertNil(try store.restore(for: profile))
            try store.persistAfterVerifiedAuthentication(for: profile,
                                                         username: "remember_fixture",
                                                         password: "unique-fixture-secret-42",
                                                         enabled: true)
            XCTAssertEqual(try store.restore(for: profile)?.username,
                           "remember_fixture")
            XCTAssertEqual(try store.restore(for: profile)?.password,
                           "unique-fixture-secret-42")
            XCTAssertNil(try store.restore(for: other))
            XCTAssertNil(try store.restore(for: profile,
                                           username: "some_other_user"))
            XCTAssertNotNil(session.currentCredentialPair)
        }
    }

    func testExplicitOptOutErasesSavedPassword() async throws {
        try await withFixture { _, profile in
            let store = IMRememberedLoginStore.shared
            try store.persistAfterVerifiedAuthentication(for: profile,
                                                         username: "remember_fixture",
                                                         password: "fixture-before-opt-out",
                                                         enabled: true)
            try store.forget(for: profile,
                             username: "remember_fixture")
            XCTAssertNil(try store.restore(for: profile))
            XCTAssertEqual(try store.successfulUsernames(for: profile),
                           ["remember_fixture"])
        }
    }

    func testConfirmedUsernamesKeepCaseAndAllowRememberedAndUnrememberedAccounts() async throws {
        try await withFixture { session, profile in
            let store = IMRememberedLoginStore.shared
            try store.recordSuccessfulLogin(session.user,
                                            for: profile)
            try installVerifiedUser(session,
                                    profile: profile,
                                    userID: UUID().uuidString,
                                    username: "Remember_fixture")
            try store.persistAfterVerifiedAuthentication(for: profile,
                                                         username: "Remember_fixture",
                                                         password: "only-for-exact-account",
                                                         enabled: true)
            XCTAssertEqual(try store.successfulUsernames(for: profile),
                           ["Remember_fixture",
                            "remember_fixture"])
            XCTAssertEqual(try store.restore(for: profile,
                                             username: "Remember_fixture")?.password,
                           "only-for-exact-account")
            XCTAssertNil(try store.restore(for: profile,
                                           username: "remember_fixture"))
            session.demo = true
            XCTAssertThrowsError(try store.recordSuccessfulLogin(session.user,
                                                                 for: profile))
            XCTAssertEqual(try store.successfulUsernames(for: profile),
                           [])
        }
    }

    func testRecoveryForgetsOnlyMatchingPasswordWithoutPendingAuthentication() async throws {
        try await withFixture { session, profile in
            let store = IMRememberedLoginStore.shared
            try store.persistAfterVerifiedAuthentication(for: profile,
                                                         username: "remember_fixture",
                                                         password: "old-fixture-password",
                                                         enabled: true)
            try installVerifiedUser(session,
                                    profile: profile,
                                    userID: UUID().uuidString,
                                    username: "Remember_fixture")
            try store.persistAfterVerifiedAuthentication(for: profile,
                                                         username: "Remember_fixture",
                                                         password: "another-fixture-password",
                                                         enabled: true)
            XCTAssertNil(try session.authentication.pendingInitial("remember_fixture"))
            try session.authentication.recovered("remember_fixture")
            XCTAssertNil(try store.restore(for: profile,
                                           username: "remember_fixture"))
            XCTAssertEqual(try store.restore(for: profile,
                                             username: "Remember_fixture")?.password,
                           "another-fixture-password")
            XCTAssertTrue(try store.successfulUsernames(for: profile).contains("remember_fixture"))
        }
    }

    func testLegacyCredentialMigratesAndRemainsBoundToVerifiedServer() async throws {
        try await withFixture { session, profile in
            let store = IMRememberedLoginStore.shared
            let legacy = """
            {"selected":"remember_fixture","candidates":{
              "remember_fixture":{"username":"remember_fixture","password":"isolated-original-server"}}}
            """
            let digest = SHA256.hash(data: Data(profile.utf8)).map {
                String(format: "%02x",
                       $0)
            }.joined()
            try IMKeychain.write(legacy,
                                 key: "remembered-login-v1:" + digest)
            let originalAddress = try XCTUnwrap(URL(string: "https://first-instance.test:9443"))
            let newProfile = "remember-switch-" + UUID().uuidString
            session.baseURL = originalAddress
            session.confirmRememberedLoginServerIdentity(epoch: "1")
            try markLegacyHistoryInstalled(session,
                                           profile: profile)
            defer {
                try? store.forget(for: newProfile)
                session.profile = profile
                session.baseURL = originalAddress
            }
            XCTAssertEqual(try store.restore(for: profile)?.password,
                           "isolated-original-server")
            XCTAssertNil(try IMKeychain.readValidated("remembered-login-v1:" + digest))
            session.profile = newProfile
            XCTAssertEqual(try store.successfulUsernames(for: newProfile),
                           ["remember_fixture"])
            XCTAssertEqual(try store.restore(for: newProfile)?.password,
                           "isolated-original-server")
            XCTAssertNil(try store.restore(for: profile))
            session.baseURL = try XCTUnwrap(URL(string: "https://other-instance.test:9443"))
            XCTAssertEqual(try store.successfulUsernames(for: newProfile),
                           [])
            XCTAssertNil(try store.restore(for: newProfile))
            session.baseURL = originalAddress
            XCTAssertEqual(try store.restore(for: newProfile)?.password,
                           "isolated-original-server")
        }
    }

    func testCaseVariantsKeepSeparateCredentialsAfterRemoteSignOut() async throws {
        try await withFixture { session, profile in
            let store = IMRememberedLoginStore.shared
            try installVerifiedUser(session,
                                    profile: profile,
                                    userID: UUID().uuidString,
                                    username: "remember_case")
            try store.persistAfterVerifiedAuthentication(for: profile,
                                                         username: "remember_case",
                                                         password: "Case-sensitive second fixture",
                                                         enabled: true)
            try installVerifiedUser(session,
                                    profile: profile,
                                    userID: UUID().uuidString,
                                    username: "Remember_case")
            try store.persistAfterVerifiedAuthentication(for: profile,
                                                         username: "Remember_case",
                                                         password: "Case-sensitive first fixture",
                                                         enabled: true)
            XCTAssertEqual(try store.restore(for: profile,
                                             username: "Remember_case")?.password,
                           "Case-sensitive first fixture")
            session.invalidateAuthentication(namespace: session.namespace,
                                             token: session.token,
                                             forgetRememberedLogin: true)
            XCTAssertNil(try store.restore(for: profile,
                                           username: "Remember_case"))
            XCTAssertEqual(try store.restore(for: profile,
                                             username: "remember_case")?.password,
                           "Case-sensitive second fixture")
            XCTAssertNil(session.token)
        }
    }

    func testDemoAndUnverifiedIdentityNeverSavePassword() async throws {
        try await withFixture { session, profile in
            let store = IMRememberedLoginStore.shared
            session.demo = true
            XCTAssertThrowsError(try store.persistAfterVerifiedAuthentication(for: profile,
                                                                              username: "remember_fixture",
                                                                              password: "not-to-save",
                                                                              enabled: true))
            session.demo = false
            session.token = nil
            XCTAssertThrowsError(try store.persistAfterVerifiedAuthentication(for: profile,
                                                                              username: "remember_fixture",
                                                                              password: "not-to-save",
                                                                              enabled: true))
            XCTAssertNil(try store.restore(for: profile))
        }
    }

    func testCompletedErasureClearsRenamedAccountAndPreservesOtherAccount() async throws {
        try await withFixture { session, profile in
            let store = IMRememberedLoginStore.shared
            let deletedID = session.user["id"].text
            try store.persistAfterVerifiedAuthentication(for: profile,
                                                         username: "remember_fixture",
                                                         password: "fixture-before-rename",
                                                         enabled: true)
            session.user = session.user.setting("username",
                                                .string("remember_renamed"))
            session.credentialPair = try session.credentialPair?.replacingUsername("remember_renamed")
            try store.persistAfterVerifiedAuthentication(for: profile,
                                                         username: "remember_renamed",
                                                         password: "fixture-after-rename",
                                                         enabled: true)
            let deletedUser = session.user
            let deletedPair = session.credentialPair
            try installVerifiedUser(session,
                                    profile: profile,
                                    userID: UUID().uuidString,
                                    username: "remember_other")
            try store.persistAfterVerifiedAuthentication(for: profile,
                                                         username: "remember_other",
                                                         password: "other-account-must-survive",
                                                         enabled: true)
            session.user = deletedUser
            session.credentialPair = deletedPair
            let service = IMAccountDeletionService(session: session,
                                                   username: "remember_renamed") { path, _, _ in
                XCTAssertEqual(path,
                               "bootstrap")
                return .object([
                    "deploymentId": .string(session.deployment), "restoreEpoch": .string("1"),
                    "features": .object(["own_account_deletion": .bool(true)]),
                ])
            }
            let original = try await service.prepare()
            let completed = original.setting("state",
                                             .string("completed"))
            try session.store.save([completed],
                                   collection: "account-deletion-operations",
                                   namespace: IMAccountDeletionService.metadata(session))
            try await service.resumeLocalCleanup()
            XCTAssertNil(try store.restore(for: profile,
                                           username: "remember_fixture"))
            XCTAssertNil(try store.restore(for: profile,
                                           username: "remember_renamed"))
            XCTAssertEqual(try store.restore(for: profile,
                                             username: "remember_other")?.password,
                           "other-account-must-survive")
            XCTAssertEqual(try store.successfulUsernames(for: profile),
                           ["remember_other"])
            XCTAssertNil(session.token)
            let receipt = try service.rows().first {
                $0["userId"].text == deletedID
            }
            XCTAssertEqual(receipt?["cleanup"],
                           .bool(true))
        }
    }

    func testLegacyPasswordRecordDecodesAndErasureOnlyRemovesVerifiedUsername() async throws {
        try await withFixture { session, profile in
            let legacy = """
            {"selected":"remember_fixture","candidates":{
              "remember_fixture":{"username":"remember_fixture","password":"legacy-target"},
              "remember_other":{"username":"remember_other","password":"legacy-other"}}}
            """
            let digest = SHA256.hash(data: Data(profile.utf8)).map {
                String(format: "%02x",
                       $0)
            }.joined()
            try IMKeychain.write(legacy,
                                 key: "remembered-login-v1:" + digest)
            try markLegacyHistoryInstalled(session,
                                           profile: profile)
            let store = IMRememberedLoginStore.shared
            XCTAssertEqual(try store.restore(for: profile)?.password,
                           "legacy-target")
            XCTAssertNil(try store.restore(for: profile)?.userID)
            try store.forget(for: profile,
                             userID: session.user["id"].text,
                             legacyUsername: "remember_fixture")
            XCTAssertNil(try store.restore(for: profile,
                                           username: "remember_fixture"))
            XCTAssertEqual(try store.restore(for: profile)?.username,
                           "remember_other")
            XCTAssertEqual(try store.restore(for: profile)?.password,
                           "legacy-other")
        }
    }

    func testVerifiedHistoryIsScopedToInstallAndRestoreEpoch() async throws {
        try await withFixture { session, profile in
            let store = IMRememberedLoginStore.shared
            let defaults = UserDefaults.standard
            try store.persistAfterVerifiedAuthentication(for: profile,
                                                         username: "remember_fixture",
                                                         password: "isolated-history-fixture",
                                                         enabled: true)
            XCTAssertEqual(try store.successfulUsernames(for: profile),
                           ["remember_fixture"])
            let installation = try XCTUnwrap(defaults.string(forKey: IMRememberedLoginStore.installationKey))
            defer {
                defaults.set(installation,
                             forKey: IMRememberedLoginStore.installationKey)
                session.confirmRememberedLoginServerIdentity(epoch: "1")
            }
            defaults.removeObject(forKey: IMRememberedLoginStore.installationKey)
            XCTAssertEqual(try store.successfulUsernames(for: profile),
                           [])
            XCTAssertNil(try store.restore(for: profile))
            defaults.set(installation,
                         forKey: IMRememberedLoginStore.installationKey)
            XCTAssertNotNil(try store.restore(for: profile))
            session.confirmRememberedLoginServerIdentity(epoch: "2")
            XCTAssertEqual(try store.successfulUsernames(for: profile),
                           [])
            XCTAssertNil(try store.restore(for: profile))
        }
    }

    func testFreshPreferencesDoNotMigrateOrDisplaySurvivingLegacyKeychainRecord() async throws {
        try await withFixture { session, profile in
            let key = try previousInstanceKey(session)
            let legacy = """
            {"selected":"remember_fixture","candidates":{
              "remember_fixture":{"username":"remember_fixture","password":"isolated-old-install-fixture"}}}
            """
            try IMKeychain.write(legacy,
                                 key: key)
            defer {
                try? IMKeychain.write(nil,
                                      key: key)
            }
            let store = IMRememberedLoginStore.shared
            XCTAssertEqual(try store.successfulUsernames(for: profile),
                           [])
            XCTAssertNil(try store.restore(for: profile))
            try markLegacyHistoryInstalled(session,
                                           profile: profile)
            XCTAssertEqual(try store.restore(for: profile)?.username,
                           "remember_fixture")
        }
    }

    private func previousInstanceKey(_ session: IMSession) throws -> String {
        let address = try XCTUnwrap(session.baseURL)
        let host = try XCTUnwrap(address.host)
        let fingerprint = UserDefaults.standard.string(forKey: "instanceTrustFingerprint") ?? "system"
        let identity = ["https",
                        host.lowercased(),
                        String(address.port ?? 443),
                        session.deployment.lowercased(),
                        fingerprint].joined(separator: "\u{0}")
        let digest = SHA256.hash(data: Data(identity.utf8)).map {
            String(format: "%02x",
                   $0)
        }.joined()
        return "remembered-login-v2:" + digest
    }

    private func markLegacyHistoryInstalled(
        _ session: IMSession,
        profile: String
    ) throws {
        let digest = SHA256.hash(data: Data(profile.utf8)).map {
            String(format: "%02x",
                   $0)
        }.joined()
        try UserDefaults.standard.set(previousInstanceKey(session),
                                      forKey: "remembered-login-instance:" + digest)
    }

    private func withFixture(_ body: (IMSession, String) async throws -> Void) async throws {
        guard ProcessInfo.processInfo.environment["JOBS_IM_SYNC_INJECTED_TESTS"] == "1" else {
            throw XCTSkip("Requires the isolated in-memory test host")
        }
        let session = IMSession.shared
        let previous = (session.profile, session.deployment, session.restoreEpoch,
                        session.user, session.demo, session.token, session.credentialPair, session.baseURL)
        let profile = "remember-test-" + UUID().uuidString
        defer {
            try? IMRememberedLoginStore.shared.forget(for: profile)
            UserDefaults.standard.removeObject(forKey: "epoch:" + profile)
            session.profile = previous.0
            session.deployment = previous.1
            session.restoreEpoch = previous.2
            session.user = previous.3
            session.demo = previous.4
            session.token = previous.5
            session.credentialPair = previous.6
            session.baseURL = previous.7
        }
        session.profile = profile
        session.deployment = UUID().uuidString
        session.restoreEpoch = "1"
        session.demo = false
        // 保持测试实例的地址，避免宿主启动时自动切换到打包的实例。
        session.baseURL = try XCTUnwrap(URL(string: "https://" + profile.lowercased() + ".test"))
        UserDefaults.standard.set("1",
                                  forKey: "epoch:" + profile)
        session.confirmRememberedLoginServerIdentity(epoch: "1")
        try installVerifiedUser(session,
                                profile: profile,
                                userID: UUID().uuidString,
                                username: "remember_fixture")
        try await body(session,
                       profile)
    }

    private func installVerifiedUser(
        _ session: IMSession,
        profile: String,
        userID: String,
        username: String
    ) throws {
        let user = IMJSON.object(["id": .string(userID), "username": .string(username)])
        let response = IMJSON.object([
            "user": user, "token": .string("remember-fixture-access"),
            "refreshToken": .string("remember-fixture-refresh"),
            "familyId": .string(UUID().uuidString), "deviceId": .string(UUID().uuidString),
            "restoreEpoch": .string("1"), "sourceContextId": .string("personal"),
            "refreshGeneration": .string("1"), "accessExpiresAt": .string("2027-01-01T00:00:00Z"),
            "idleExpiresAt": .string("2027-02-01T00:00:00Z"),
            "absoluteExpiresAt": .string("2027-03-01T00:00:00Z"),
        ])
        session.user = user
        session.credentialPair = try IMCredentialPair(response: response,
                                                      profile: profile,
                                                      deploymentID: session.deployment,
                                                      requestID: UUID().uuidString)
        session.token = "remember-fixture-access"
    }
}
