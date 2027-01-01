//
//  IMCompletionTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import UIKit
import XCTest
import CryptoKit
import AVFoundation
@testable import JobsIM    // JobsIM 应用测试入口
import JobsIMCore          // 即时通讯基础模型与协议
import JobsIMStorage       // 即时通讯本地存储
import JobsIMTransport     // 即时通讯请求与实例信任
import JobsAvatarInitials  // 头像缩写与配色

@MainActor
final class IMCompletionTests: XCTestCase {

    func testPeerProfileSkipsEmptySignatureAndKeepsCollapsibleDetailsWithClock() throws {
        for signature in ["",
                          "  \n\t",
                          "See you tomorrow"] {
            let person = IMJSON.object([
                "id": .string(UUID().uuidString),
                "username": .string("peer"),
                "signature": .string(signature),
                "createdAt": .string("2026-11-14T08:21:00Z"),
            ])
            let page = IMUserProfileVC(user: person)
            page.loadViewIfNeeded()
            let table = try XCTUnwrap(page.content.subviews.compactMap {
                $0 as? UITableView
            }.first)
            let hasSignature = signature == "See you tomorrow"
            let detailsIndex = hasSignature ? 2 : 1
            XCTAssertEqual(page.numberOfSections(in: table),
                           detailsIndex + 1)
            if hasSignature {
                let header = page.tableView(table,
                                            viewForHeaderInSection: 1)
                XCTAssertEqual(header?.accessibilityIdentifier,
                               "profile.section.profileIntroductionSection")
            }
            let header = try XCTUnwrap(page.tableView(table,
                                                      viewForHeaderInSection: detailsIndex) as? UIButton)
            XCTAssertEqual(header.accessibilityIdentifier,
                           "profile.section.profileDetailsSection")
            let path = IndexPath(row: 1,
                                 section: detailsIndex)
            let registered = page.tableView(table,
                                            cellForRowAt: path)
            XCTAssertEqual(registered.accessibilityIdentifier,
                           "profile.profileRegisteredAt")
            let stack = try XCTUnwrap(registered.contentView.subviews.compactMap {
                $0 as? UIStackView
            }.first)
            XCTAssertTrue(stack.arrangedSubviews.first is IMProfileClockView)
            header.sendActions(for: .touchUpInside)
            XCTAssertEqual(page.tableView(table,
                                          numberOfRowsInSection: detailsIndex),
                           0)
            header.sendActions(for: .touchUpInside)
            XCTAssertEqual(page.tableView(table,
                                          numberOfRowsInSection: detailsIndex),
                           2)
        }
    }

    func testFriendSearchProfileKeepsCustomLabelsInDarkMode() throws {
        let person = IMJSON.object([
            "id": .string(UUID().uuidString),
            "username": .string("jobsgo"),
            "displayName": .string("JobsGO"),
        ])
        let controller = IMFriendSearchVC(scope: .contacts,
                                          people: [person])
        controller.overrideUserInterfaceStyle = .dark
        controller.loadViewIfNeeded()
        let table = try XCTUnwrap(controller.content.subviews.compactMap {
            $0 as? UITableView
        }.first)
        let cell = controller.tableView(table,
                                        cellForRowAt: IndexPath(row: 0,
                                                                section: 0))
        XCTAssertNil(cell.contentConfiguration)
        let labels = cell.contentView.subviews.compactMap {
            $0 as? UILabel
        }
        XCTAssertTrue(labels.contains {
            $0.text == "JobsGO" && !$0.isHidden
        })
        XCTAssertTrue(labels.contains {
            $0.text == "@jobsgo" && !$0.isHidden
        })
    }

    func testRecoveryAndRegistrationStayInOwnerWindow() async throws {
        let session = IMSession.shared
        guard session.token == nil, session.user["id"].text.isEmpty, session.api == nil else {
            throw XCTSkip("Requires a dedicated simulator without an existing deployment or account")
        }
        guard ProcessInfo.processInfo.environment["JOBS_IM_SYNC_INJECTED_TESTS"] != "1" else {
            throw XCTSkip("This case uses the offline demo bootstrap on a clean simulator")
        }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap {
            return $0 as? UIWindowScene
        }.first)
        let window = UIWindow(windowScene: scene)
        let previous = (session.baseURL, session.user, session.demo)
        defer {
            window.isHidden = true
            window.rootViewController = nil
            session.api = nil
            session.baseURL = previous.0
            session.user = previous.1
            session.demo = previous.2
        }
        // 演示会话直接返回空能力，无有效凭据。仅使用本机保留端口检查路由。
        let base = try XCTUnwrap(URL(string: "https://127.0.0.1:1"))
        session.demo = true
        session.baseURL = base
        session.api = IMAPIClient(baseURL: IMSession.apiURL(base))
        let auth = IMAuthVC()
        let login = UINavigationController(rootViewController: auth)
        window.rootViewController = login
        window.isHidden = false
        auth.view.layoutIfNeeded()
        func recoverButton(_ view: UIView) -> UIButton? {
            if view.accessibilityIdentifier == "auth.recover" {
                return view as? UIButton
            }
            for child in view.subviews {
                if let button = recoverButton(child) {
                    return button
                }
            }
            return nil
        }
        let recover = try XCTUnwrap(recoverButton(auth.view))
        recover.sendActions(for: .touchUpInside)
        for _ in 0..<30 {
            if login.presentedViewController != nil {
                break
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        let support = try XCTUnwrap(login.presentedViewController as? UINavigationController)
        XCTAssertTrue(support.topViewController is IMVisitorSupportVC)
        for _ in 0..<40 {
            if !support.isBeingPresented, support.transitionCoordinator == nil {
                break
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        support.dismiss(animated: false)
        for _ in 0..<30 {
            if login.presentedViewController == nil {
                break
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertNil(login.presentedViewController)
        XCTAssertTrue(window.rootViewController === login)
        session.user = .object(["id": .string(UUID().uuidString)])
        let captured = try XCTUnwrap(auth.view.window)
        IMIdentityBindingVC.offer(in: captured,
                                  features: .object(["email_otp": .bool(true)]))
        try await Task.sleep(for: .milliseconds(180))
        XCTAssertNil(login.presentedViewController)
        let home = UIViewController()
        window.rootViewController = home
        for _ in 0..<30 {
            if home.presentedViewController != nil {
                break
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        let alert = try XCTUnwrap(home.presentedViewController as? UIAlertController)
        XCTAssertEqual(alert.title,
                       IMStrings.text("bindSuccess"))
        XCTAssertEqual(alert.actions.count,
                       2)
        try await Task.sleep(for: .milliseconds(500))
        home.dismiss(animated: false)
        IMIdentityBindingVC.offer(in: captured,
                                  features: .object([:]))
        try await Task.sleep(for: .milliseconds(180))
        XCTAssertNil(home.presentedViewController)
    }

    func testCompactRegistrationHintsAndPasswordButtons() throws {
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        defer {
            defaults.removeVolatileDomain(forName: domain)
            defaults.setVolatileDomain(previous,
                                       forName: domain)
        }
        for adjustment in [0, 4] {
            var arguments = previous
            arguments["language"] = "zh-Hans"
            arguments["fontScale"] = adjustment
            defaults.removeVolatileDomain(forName: domain)
            defaults.setVolatileDomain(arguments,
                                       forName: domain)
            XCTAssertEqual(defaults.integer(forKey: "fontScale"),
                           adjustment)
            try checkCompactRegistrationLayout()
        }
    }

    private func checkCompactRegistrationLayout() throws {
        let secret = IMAuthTextField("authConfirmPassword",
                                     secure: true,
                                     allowsClear: true)
            .byAuthIdentifier("auth.confirmPassword")
        let code = IMRegistrationCaptcha().field
        // 320pt 放大模式下，扣除侧栏、边距和图像后的可用宽度。
        for (field, width, hint) in [(secret, 184.0, "密码二次确认"), (code, 102.0, "验证码")] {
            field.frame = CGRect(x: 0,
                                 y: 0,
                                 width: width,
                                 height: 46)
            field.layoutIfNeeded()
            let title = try XCTUnwrap(field.attributedPlaceholder)
            XCTAssertTrue(title.string.hasSuffix(hint))
            XCTAssertLessThanOrEqual(ceil(title.size().width),
                                     field.placeholderRect(forBounds: field.bounds).width,
                                     hint)
        }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap {
            return $0 as? UIWindowScene
        }.first)
        let original = scene.keyWindow
        let window = UIWindow(windowScene: scene)
        let page = UIViewController()
        window.rootViewController = page
        window.makeKeyAndVisible()
        defer {
            secret.resignFirstResponder()
            window.isHidden = true
            window.rootViewController = nil
            original?.makeKey()
        }
        page.view.addSubview(secret)
        XCTAssertTrue(secret.becomeFirstResponder())
        secret.text = "FixturePassword2026"
        secret.sendActions(for: .editingChanged)
        secret.layoutIfNeeded()
        let buttons = try XCTUnwrap(secret.rightView as? UIStackView)
        buttons.layoutIfNeeded()
        let clear = try XCTUnwrap(buttons.arrangedSubviews.first as? UIButton)
        let eye = try XCTUnwrap(buttons.arrangedSubviews.last as? UIButton)
        for button in [clear, eye] {
            XCTAssertFalse(button.isHidden)
            XCTAssertGreaterThanOrEqual(button.frame.width,
                                        44)
            XCTAssertGreaterThanOrEqual(button.frame.height,
                                        44)
        }
        XCTAssertLessThanOrEqual(clear.frame.maxX,
                                 eye.frame.minX)
        XCTAssertLessThanOrEqual(secret.editingRect(forBounds: secret.bounds).maxX,
                                 buttons.frame.minX)
    }

    func testRegistrationIdentityControls() async throws {
        XCTAssertTrue(IMIdentityBindingVC.channels(.null).isEmpty)
        XCTAssertFalse(IMAuthVC.supportsRecovery(.object(["sms_otp": .bool(true)])))
        for email in [false, true] {
            for phone in [false, true] {
                for available in [false, true] {
                    let features = IMJSON.object([
                        "email_otp": .bool(email),
                        "sms_otp": .bool(phone),
                        "sms_recovery": .bool(available),
                    ])
                    XCTAssertEqual(IMAuthVC.supportsRecovery(features),
                                   email || (phone && available))
                }
                let channels = IMIdentityBindingVC.channels(.object([
                    "email_otp": .bool(email),
                    "sms_otp": .bool(phone),
                    "registration_captcha": .bool(true),
                ]))
                XCTAssertEqual(channels.contains(.email),
                               email)
                XCTAssertEqual(channels.contains(.phone),
                               phone)
            }
        }
        let captcha = IMRegistrationCaptcha()
        captcha.show(nil)
        XCTAssertTrue(captcha.row.isHidden && captcha.ready)
        XCTAssertTrue(captcha.identifier.isEmpty && captcha.code.isEmpty)
        let field = try XCTUnwrap(captcha.field.attributedPlaceholder)
        XCTAssertNotNil(field.attribute(.attachment,
                                        at: 0,
                                        effectiveRange: nil))
        let button = UIButton(type: .system)
        let finished = expectation(description: "Server cooldown restores the resend action")
        button.imStartCooldown(retryAfter: 1) {
            finished.fulfill()
        }
        XCTAssertTrue(button.imCoolingDown)
        XCTAssertFalse(button.isEnabled)
        await fulfillment(of: [finished],
                          timeout: 4)
        XCTAssertFalse(button.imCoolingDown)
        XCTAssertTrue(button.isEnabled)
    }

    func testContactMaskAndTrustedState() throws {
        let hints = ["m****@example.com",
                     "*@site.test"]
        XCTAssertTrue(IMAuthVC.matchesContact("maria@example.com",
                                              phone: false,
                                              hints: hints))
        XCTAssertFalse(IMAuthVC.matchesContact("mary@example.com",
                                               phone: false,
                                               hints: hints))
        XCTAssertFalse(IMAuthVC.matchesContact("maria@other.com",
                                               phone: false,
                                               hints: hints))
        XCTAssertTrue(IMAuthVC.matchesContact("a@site.test",
                                              phone: false,
                                              hints: hints))
        XCTAssertTrue(IMAuthVC.matchesContact("+1234567890",
                                              phone: true,
                                              hints: ["+1*******90"]))
        var details = try IMProfileContactDetails(.object(["emails": .array([.string("a@site.test")]),
                                                            "phones": .array([])]))
        XCTAssertTrue(details.verified(.email).isEmpty)
        details.updateBindings(.object(["email": .array([]),
                                        "phone": .array([]),
                                        "simulated": .bool(true)]))
        XCTAssertTrue(details.verified(.phone).isEmpty)
        details.updateBindings(.object(["email": .array([.object(["value": .string("a@site.test")])])]))
        XCTAssertEqual(details.listed(.email),
                       ["a@site.test"])
        XCTAssertEqual(details.verified(.email),
                       ["a@site.test"])
        let next = UUID().uuidString
        let proof = try IMPasswordChangeService.proof(current: "",
                                                      replacement: next,
                                                      confirmation: next,
                                                      otp: "")
        XCTAssertEqual(proof["newPassword"]?.text,
                       next)
        XCTAssertNil(proof["otp"])
    }

    func testRegistrationPreviewBeforeConnecting() throws {
        let session = IMSession.shared
        guard session.baseURL == nil,
              session.api == nil else {
            throw XCTSkip("Requires a simulator without a saved connection")
        }
        guard let deployment = IMDeploymentConfiguration.bundled(),
              deployment.mode == "debug",
              IMTrustStore.allowsLocalCode(for: deployment.url) else {
            XCTAssertEqual(session.registrationPasswordInputMinimum,
                           15)
            return
        }
        XCTAssertNotNil(try deployment.bundledTrust())
        XCTAssertEqual(session.registrationPasswordInputMinimum,
                       4)
        defer {
            session.baseURL = nil
        }
        session.baseURL = try XCTUnwrap(URL(string: "https://other.invalid:443"))
        XCTAssertEqual(session.registrationPasswordInputMinimum,
                       15)
    }

    func testRecoveryAndPasswordChangeUseInstanceMinimum() throws {
        let local = IMSession.passwordMinimum(from: .object(["registrationPasswordMinimum": .number(4)]))
        let short = "e\u{301}🧷字"
        let valid = short + "1"
        XCTAssertEqual(IMAuthVC.passwordViolation(short,
                                                  minimum: local),
                       "authPasswordTooShort")
        XCTAssertNil(IMAuthVC.passwordViolation(valid,
                                                minimum: local))
        let proof = try IMPasswordChangeService.proof(current: "",
                                                      replacement: valid,
                                                      confirmation: "é🧷字1",
                                                      otp: "",
                                                      minimum: local)
        XCTAssertEqual(proof["newPassword"]?.text,
                       "é🧷字1")
        XCTAssertThrowsError(try IMPasswordChangeService.proof(current: "",
                                                               replacement: short,
                                                               confirmation: short,
                                                               otp: "",
                                                               minimum: local))
        XCTAssertThrowsError(try IMPasswordChangeService.proof(current: "",
                                                               replacement: valid,
                                                               confirmation: valid,
                                                               otp: ""))
    }

    func testRegistrationPasswordUsesServerUnicodeLimits() {
        for weak in ["passwordpassword",
                     "123456789012345",
                     "1234567890123456",
                     "qwertyuiopasdfgh",
                     "letmeinletmeinletmein"] {
            XCTAssertEqual(IMAuthVC.passwordViolation(weak.uppercased()),
                           "authPasswordWeak")
        }
        XCTAssertEqual(IMAuthVC.passwordViolation(String(repeating: "a",
                                                         count: 14)),
                       "authPasswordTooShort")
        XCTAssertNil(IMAuthVC.passwordViolation(String(repeating: "a",
                                                       count: 15)))
        XCTAssertNil(IMAuthVC.passwordViolation(String(repeating: "🧷",
                                                       count: 128)))
        XCTAssertEqual(IMAuthVC.passwordViolation(String(repeating: "🧷",
                                                         count: 129)),
                       "authPasswordTooLong")
        XCTAssertEqual(IMAuthVC.passwordViolation(String(repeating: "e\u{301}",
                                                         count: 14)),
                       "authPasswordTooShort")
        XCTAssertNil(IMAuthVC.passwordViolation(String(repeating: "e\u{301}",
                                                       count: 15)))
        let localMinimum = IMSession.passwordMinimum(from: .object(["registrationPasswordMinimum": .number(4)]))
        XCTAssertEqual(IMAuthVC.passwordViolation("abc",
                                                  minimum: localMinimum),
                       "authPasswordTooShort")
        XCTAssertNil(IMAuthVC.passwordViolation("abc1",
                                                minimum: localMinimum))
        XCTAssertNil(IMAuthVC.passwordViolation(String(repeating: "e\u{301}",
                                                       count: 4),
                                                minimum: localMinimum))
        XCTAssertEqual(IMSession.passwordMinimum(from: .null),
                       15)
        XCTAssertEqual(IMSession.passwordMinimum(from: .object(["registrationPasswordMinimum": .string("4")])),
                       15)
        XCTAssertEqual(IMSession.passwordMinimum(from: .object(["registrationPasswordMinimum": .number(15)])),
                       15)
        XCTAssertEqual(IMSession.passwordMinimum(from: .object(["registrationPasswordMinimum": .number(1)])),
                       15)
    }

    func testServerDraftUsesHTTPSAndCertificateURLRequiresItsExactPath() {
        XCTAssertEqual(IMSession.serverAddress(from: "http://"),
                       "")
        XCTAssertEqual(IMSession.serverAddress(from: " Http://192.168.1.15:9443/ "),
                       "https://192.168.1.15:9443")
        XCTAssertEqual(IMSession.serverAddress(from: "example.com:443"),
                       "https://example.com:443")
        XCTAssertEqual(IMRemoteCertificate.downloadURL(from: "example.ngrok.app")?.absoluteString,
                       "https://example.ngrok.app/ca.crt")
        XCTAssertNil(IMRemoteCertificate.downloadURL(from: "http://example.ngrok.app"))
        XCTAssertNil(IMRemoteCertificate.downloadURL(from: "https://example.ngrok.app/api/health"))
        XCTAssertNil(IMRemoteCertificate.downloadURL(from: "https://user@example.ngrok.app"))
        XCTAssertNil(IMRemoteCertificate.downloadURL(from: "https://example.ngrok.app/ca.crt?token=value"))
    }

    func testLocalExportRedactsBodiesAndSeparatesAccounts() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory,
                                                withIntermediateDirectories: true)
        let store = try IMLocalStore(path: directory.appendingPathComponent("export.sqlite").path)
        let ns = IMNamespace(profile: "profile-a",
                             account: "alice",
                             demo: false)
        let other = IMNamespace(profile: "profile-b",
                                account: "alice",
                                demo: false)
        try store.save([.object(["id": .string("c"), "title": .string("Local history")])],
                       collection: "conversations",
                       namespace: ns)
        try store.save([.object([
                    "id": .string("normal"), "text": .string("Ordinary copy"),
                    "token": .string("never-export"),
                ]),
                        .object([
                    "id": .string("deleted"), "text": .string("deleted-body"), "deleted": .bool(true),
                    "attachmentId": .string("deleted-media"),
                ]),
                        .object([
                    "id": .string("unavailable"), "text": .string("unavailable-body"),
                    "contentUnavailable": .bool(true), "attachmentId": .string("unavailable-media"),
                ]),
                        .object([
                    "id": .string("pending"), "text": .string("not-confirmed"), "status": .string("queued"),
                ]),],
                       collection: "messages:c",
                       namespace: ns)
        let data = try IMHistoryExport.data(store: store,
                                            namespace: ns)
        let document = try JSONDecoder.make()
            .decode(IMJSON.self,
                    from: data)
        XCTAssertEqual(document["formatVersion"].text,
                       "1")
        XCTAssertEqual(document["importSupported"],
                       .bool(false))
        XCTAssertEqual(document["includesMediaBytes"],
                       .bool(false))
        XCTAssertEqual(document["accountId"].text,
                       "alice")
        XCTAssertEqual(document["conversations"].list.first?["messages"].list.count,
                       3)
        let text = String(decoding: data,
                          as: UTF8.self)
        XCTAssertTrue(text.contains("Ordinary copy"))
        for denied in ["never-export",
                       "deleted-body",
                       "deleted-media",
                       "unavailable-body",
                       "unavailable-media",
                       "not-confirmed",] {
            XCTAssertFalse(text.contains(denied))
        }
        let isolated = try JSONDecoder.make()
            .decode(IMJSON.self,
                    from: IMHistoryExport.data(store: store,
                                               namespace: other))
        XCTAssertTrue(isolated["conversations"].list.isEmpty)
    }
    func testRealDeviceRevocationAndOneUseAccountRecovery() async throws {
        let api = try IMIntegrationFixture.client()
        let username = "recovery_" + UUID().uuidString.replacingOccurrences(of: "-",
                                                                            with: "").prefix(16)
        let password = UUID().uuidString + UUID().uuidString
        let account = try await api.request("auth/register",
                                            method: "POST",
                                            body: [
                "username": .string(username), "password": .string(password),
                "requestId": .string(UUID().uuidString), "deviceName": .string("Native first device"),
            ])
        let login = try await api.request("auth/login",
                                          method: "POST",
                                          body: [
                "username": .string(username), "password": .string(password),
                "requestId": .string(UUID().uuidString), "deviceName": .string("Native second device"),
            ])
        let sessions = try await api.request("auth/sessions",
                                             token: login["token"].text)
        XCTAssertEqual(sessions["items"].list.count,
                       2)
        XCTAssertTrue(sessions["items"].list.contains {
            $0["name"].text == "Native first device"
        })
        _ = try await api.request("auth/sessions/" + account["deviceId"].text,
                                  method: "DELETE",
                                  token: login["token"].text)
        do {
            _ = try await api.request("me",
                                      token: account["token"].text)
            XCTFail("Revoked token accepted")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.status,
                           401)
        }
        let request = UUID().uuidString
        let material = try await api.request("auth/recovery-codes",
                                             method: "POST",
                                             body: ["password": .string(password), "requestId": .string(request)],
                                             token: login["token"].text)
        XCTAssertFalse(material["codes"].list.isEmpty)
        let code = try XCTUnwrap(material["codes"].list.first?.text)
        let repeated = try await api.request("auth/recovery-codes",
                                             method: "POST",
                                             body: ["password": .string(password), "requestId": .string(request)],
                                             token: login["token"].text)
        XCTAssertTrue(repeated["codes"].list.isEmpty)
        let newPassword = UUID().uuidString + UUID().uuidString
        let body: [String: IMJSON] = [
            "username": .string(username), "code": .string(code), "password": .string(newPassword),
            "requestId": .string(UUID().uuidString),
        ]
        let recovered = try await api.request("auth/recover",
                                              method: "POST",
                                              body: body)
        XCTAssertTrue(recovered["token"].text.isEmpty)
        do {
            _ = try await api.request("me",
                                      token: login["token"].text)
            XCTFail("Recovery retained old session")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.status,
                           401)
        }
        let fresh = try await api.request("auth/login",
                                          method: "POST",
                                          body: [
                "username": .string(username), "password": .string(newPassword),
                "requestId": .string(UUID().uuidString), "deviceName": .string("Recovered native device"),
            ])
        XCTAssertFalse(fresh["token"].text.isEmpty)
        do {
            _ = try await api.request("auth/recover",
                                      method: "POST",
                                      body: body.merging(["requestId": .string(UUID().uuidString)]) { _, new in
                                          new
                                      })
            XCTFail("Recovery code reused")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.status,
                           403)
        }
    }
    func testRealImageVideoAndFileAuthenticatedRoundtrip() async throws {
        let api = try IMIntegrationFixture.client()
        let account = try await IMIntegrationFixture.register(api)
        let stranger = try await IMIntegrationFixture.register(api)
        let token = account["token"].text
        let conversation = try await api.request("conversations",
                                                 method: "POST",
                                                 body: [
                "kind": .string("group"), "title": .string("Native media formats"), "memberIds": .array([]),
            ],
                                                 token: token)
        let image = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Avatar",
                                                             withExtension: "data"))
        let video = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "NativeVideo",
                                       withExtension: "data"))
        let text = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try Data("JobsIM native file roundtrip\n".utf8).write(to: text)
        for (source, type, mime, name) in [(image, "image", "image/png", "Native-image.png"),
                                           (video, "video", "video/mp4", "Native-video.mp4"),
                                           (text, "file", "text/plain", "Native-file.txt"),] {
            let media = try await api.upload(source,
                                             mimeType: mime,
                                             token: token)
            _ = try await api.request("conversations/" + conversation["id"].text + "/messages",
                                      method: "POST",
                                      body: [
                    "clientMsgId": .string(UUID().uuidString), "type": .string(type), "text": .string(name),
                    "attachmentId": media["id"], "restoreEpoch": .string("1"),
                    "sendAdmission": conversation["sendAdmission"],
                ],
                                      token: token)
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(
                UUID().uuidString + "-" + name)
            _ = try await api.download(media["id"].text,
                                       to: file,
                                       token: token)
            XCTAssertEqual(SHA256.hash(data: try Data(contentsOf: source)),
                           SHA256.hash(data: try Data(contentsOf: file)))
            if type == "image" {
                XCTAssertNotNil(UIImage.make(contentsOfFile: file.path))
            }
            if type == "video" {
                let tracks = try await AVURLAsset(url: file).loadTracks(withMediaType: .video)
                XCTAssertFalse(tracks.isEmpty)
            }
            do {
                let denied = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                _ = try await api.download(media["id"].text,
                                           to: denied,
                                           token: stranger["token"].text)
                XCTFail("Stranger downloaded private media")
            } catch let error as IMAPIError {
                XCTAssertTrue([403,
                               404].contains(error.status))
            }
        }
    }
    func testAuthorizedMediaCacheOfflineAndRevocationGate() async throws {
        let api = try IMIntegrationFixture.client()
        let account = try await IMIntegrationFixture.register(api)
        let token = account["token"].text
        let conversation = try await api.request("conversations",
                                                 method: "POST",
                                                 body: ["kind": .string("group"), "title": .string("Native cache"), "memberIds": .array([])],
                                                 token: token)
        let source = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Avatar",
                                                              withExtension: "data"))
        let media = try await api.upload(source,
                                         mimeType: "image/png",
                                         token: token)
        let message = try await api.request("conversations/" + conversation["id"].text + "/messages",
                                            method: "POST",
                                            body: [
                "clientMsgId": .string(UUID().uuidString), "type": .string("image"),
                "text": .string("cache.png"), "attachmentId": media["id"], "restoreEpoch": .string("1"),
                "sendAdmission": conversation["sendAdmission"],
            ],
                                            token: token)
        let session = IMSession.shared
        let original = (
            session.profile, session.user, session.token, session.demo, session.api, session.restoreEpoch,
            session.deployment
        )
        session.profile = UUID().uuidString
        session.user = account["user"]
        session.token = token
        session.demo = false
        session.api = api
        session.deployment = try await api.request("bootstrap")["deploymentId"].text
        session.restoreEpoch = "1"
        let ns = session.namespace
        defer {
            IMMediaCache.purge(messageID: message["id"].text,
                               namespace: ns)
            session.profile = original.0
            session.user = original.1
            session.token = original.2
            session.demo = original.3
            session.api = original.4
            session.restoreEpoch = original.5
            session.deployment = original.6
        }
        try session.store.save([message],
                               collection: "messages:" + conversation["id"].text,
                               namespace: ns)
        let online = try await IMMediaCache.file(message,
                                                 namespace: ns)
        XCTAssertEqual(try Data(contentsOf: online),
                       try Data(contentsOf: source))
        let sourceCertificate = try IMIntegrationFixture.certificate()
        let unreachableCertificate = try IMInstanceCertificate(address: "https://127.0.0.1:1",
                                                               certificate: sourceCertificate.certificateDER,
                                                               verifiedFingerprint: sourceCertificate.fingerprint)
        let offline = IMAPIClient(baseURL: URL(string: "https://127.0.0.1:1/api/")!,
                                  certificate: unreachableCertificate)
        session.api = offline
        let cached = try await IMMediaCache.file(message,
                                                 namespace: ns)
        XCTAssertEqual(cached,
                       online)
        session.api = api
        session.token = UUID().uuidString
        do {
            _ = try await IMMediaCache.file(message,
                                            namespace: ns)
            XCTFail("401 fell back to local media")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.status,
                           401)
        }
        session.token = token
        session.api = offline
        try session.store.save([message.setting("deleted",
                                                .bool(true)).setting("version",
                                                                     .string("99"))],
                               collection: "messages:" + conversation["id"].text,
                               namespace: ns)
        do {
            _ = try await IMMediaCache.file(message,
                                            namespace: ns)
            XCTFail("Old row bypassed a newer tombstone")
        } catch {}
        IMMediaCache.purge(messageID: message["id"].text,
                           namespace: ns)
        XCTAssertFalse(FileManager.default.fileExists(atPath: online.path))
    }
    func testContactPlaceholderColorUsesNormalizedUsername() throws {
        let contact = IMJSON.object([
            "id": .string(UUID().uuidString),
            "username": .string(" ＪＯＢＳＧＯ "),
            "displayName": .string("陈羽"),
        ])
        let view = IMAvatarView.make()
        view.show(contact,
                  showsContactInitial: true)

        let imageView = try XCTUnwrap(view.subviews.compactMap {
            $0 as? UIImageView
        }.first)
        let label = try XCTUnwrap(view.subviews.compactMap {
            $0 as? UILabel
        }.first)
        XCTAssertEqual(label.text,
                       "陈")
        XCTAssertEqual(label.textColor,
                       UIColor.white)
        XCTAssertEqual(imageView.backgroundColor,
                       JobsAvatarInitials.backgroundColor(for: "jobsgo"))
        XCTAssertEqual(JobsAvatarInitials.paletteIndex(for: "É"),
                       JobsAvatarInitials.paletteIndex(for: "é"))
        XCTAssertEqual(Set(["Alice Lin",
                            "Benjamin Wu",
                            "陈羽",
                            "👩🏽‍💻 Studio",
                            "123 Studio"]
            .map {
                JobsAvatarInitials.paletteIndex(for: $0)
            }).count > 2,
                       true)

        view.show(.null)
        XCTAssertTrue(label.isHidden)
        XCTAssertEqual(imageView.backgroundColor,
                       UIColor.clear)
    }

    func testContactIndexAccessibilitySkipsUnavailableSectionsWithoutWrapping() {
        var selections: [Int] = []
        let index = IMContactSectionIndex.make(keys: ["🌟",
                                                      "A",
                                                      "B",
                                                      "#"]) { selection in
            selections.append(selection)
        }
        index.updateAvailable(IndexSet([1,
                                        3]))

        index.accessibilityIncrement()
        XCTAssertEqual(index.accessibilityValue,
                       "A")
        index.accessibilityIncrement()
        index.accessibilityIncrement()
        XCTAssertEqual(index.accessibilityValue,
                       "#")
        index.accessibilityDecrement()
        index.accessibilityDecrement()
        XCTAssertEqual(index.accessibilityValue,
                       "A")
        XCTAssertEqual(selections,
                       [1,
                        3,
                        1])

        index.updateAvailable(IndexSet(integer: 3))
        XCTAssertNil(index.accessibilityValue)
        index.accessibilityDecrement()
        XCTAssertEqual(index.accessibilityValue,
                       "#")
        XCTAssertEqual(selections,
                       [1,
                        3,
                        1,
                        3])
    }

    func testReturnToAppOnlyAppearsOnLoginWithLeadingIcon() throws {
        func button(
            in root: UIView,
            named identifier: String
        ) -> UIButton? {
            if root.accessibilityIdentifier == identifier {
                return root as? UIButton
            }
            return root.subviews.lazy.compactMap {
                button(in: $0,
                       named: identifier)
            }.first
        }

        let controller = IMAuthVC()
        var returns = 0
        controller.onReturnToApp = {
            returns += 1
        }
        controller.loadViewIfNeeded()
        let returnToApp = try XCTUnwrap(button(in: controller.view,
                                               named: "auth.returnToApp"))
        let primary = try XCTUnwrap(button(in: controller.view,
                                           named: "auth.primary"))
        let switchMode = try XCTUnwrap(button(in: controller.view,
                                              named: "auth.modeSwitch"))
        let recover = try XCTUnwrap(button(in: controller.view,
                                           named: "auth.recover"))
        let form = try XCTUnwrap(primary.superview as? UIStackView)
        let primaryIndex = try XCTUnwrap(form.arrangedSubviews.firstIndex(of: primary))
        XCTAssertTrue(form.arrangedSubviews.dropFirst(primaryIndex + 1).first === returnToApp)
        XCTAssertFalse(returnToApp.isHidden)
        XCTAssertNotNil(returnToApp.configuration?.image)
        XCTAssertEqual(returnToApp.configuration?.imagePlacement,
                       .leading)

        switchMode.sendActions(for: .touchUpInside)
        XCTAssertTrue(returnToApp.isHidden)
        returnToApp.sendActions(for: .touchUpInside)
        XCTAssertEqual(returns,
                       0)
        switchMode.sendActions(for: .touchUpInside)
        XCTAssertFalse(returnToApp.isHidden)

        recover.sendActions(for: .touchUpInside)
        XCTAssertTrue(returnToApp.isHidden)
        switchMode.sendActions(for: .touchUpInside)
        XCTAssertFalse(returnToApp.isHidden)
        returnToApp.sendActions(for: .touchUpInside)
        XCTAssertEqual(returns,
                       1)

        let standalone = IMAuthVC()
        standalone.loadViewIfNeeded()
        XCTAssertTrue(try XCTUnwrap(button(in: standalone.view,
                                           named: "auth.returnToApp")).isHidden)
    }

    func testContactSeparatorFollowsDisplayedNameInBothDirections() throws {
        let cell = IMConversationCell(style: .default,
                                      reuseIdentifier: "contact")
        cell.frame = CGRect(x: 0,
                            y: 0,
                            width: 390,
                            height: 90)
        cell.setContactInsets(leading: 12,
                              trailing: 34)
        let separator = try XCTUnwrap(cell.contentView.subviews.first {
            $0.accessibilityIdentifier == "contacts.separator"
        })
        XCTAssertTrue(separator.isHidden)
        cell.setContactSeparatorVisible(true)

        let contact = IMJSON.object([
            "id": .string(UUID().uuidString),
            "username": .string("contact"),
            "displayName": .string("联系人"),
        ])
        for (direction, person, title): (UISemanticContentAttribute, IMJSON, String) in [(.forceLeftToRight, contact, "联系人"),
                                                                                         (.forceRightToLeft, contact.setting("displayName",
                                                                                                                             .null), "contact"),] {
            cell.semanticContentAttribute = direction
            cell.configure(person,
                           showsContactInitial: true)
            cell.setNeedsLayout()
            cell.layoutIfNeeded()
            let name = try XCTUnwrap(cell.contentView.subviews.compactMap {
                $0 as? UILabel
            }.first {
                $0.text == title
            })
            XCTAssertFalse(separator.isHidden)
            XCTAssertGreaterThan(separator.bounds.width,
                                 0)
            if direction == .forceLeftToRight {
                XCTAssertEqual(separator.frame.minX,
                               name.frame.minX,
                               accuracy: 0.5)
                XCTAssertEqual(separator.frame.maxX,
                               cell.contentView.bounds.maxX,
                               accuracy: 0.5)
            } else {
                XCTAssertEqual(separator.frame.maxX,
                               name.frame.maxX,
                               accuracy: 0.5)
                XCTAssertEqual(separator.frame.minX,
                               cell.contentView.bounds.minX,
                               accuracy: 0.5)
            }
        }

        cell.prepareForReuse()
        XCTAssertTrue(separator.isHidden)
    }

    func testContactRowKeepsAvatarInsideSparseRow() {
        let cell = IMConversationCell(style: .default,
                                      reuseIdentifier: "contact")
        cell.configure(.object(["id": .string(UUID().uuidString), "username": .string("JobsGo")]),
                       contactSignature: true,
                       showsContactInitial: true)
        let height = cell.contentView.systemLayoutSizeFitting(CGSize(width: 390,
                                                                     height: UIView.layoutFittingCompressedSize.height),
                                                              withHorizontalFittingPriority: .required,
                                                              verticalFittingPriority: .fittingSizeLevel).height
        XCTAssertGreaterThanOrEqual(height,
                                    74)
    }

    func testContactSwipeDeletionIsIconOnlyAndCannotRunOnFullSwipe() throws {
        let action = UIContextualAction.makeContactTrash { completion in
            completion(false)
        }
        let image = try XCTUnwrap(action.image)
        XCTAssertNil(action.title)
        XCTAssertEqual(action.accessibilityLabel,
                       IMStrings.text("deleteAction"))
        XCTAssertEqual(image.renderingMode,
                       .alwaysOriginal)
        XCTAssertEqual(action.backgroundColor?.cgColor.alpha,
                       0)
        XCTAssertFalse(UISwipeActionsConfiguration.makeContactActions([action]).performsFirstActionWithFullSwipe)
    }

    func testServerFailureShowsCertificateTimeoutAndRenewalAsDifferentCauses() {
        let certificate = IMAPIError(status: 0,
                                     code: "TRANSPORT_UNKNOWN",
                                     message: "diagnostic",
                                     transportFailure: .certificate)
        let timeout = IMAPIError(status: 0,
                                 code: "TRANSPORT_UNKNOWN",
                                 message: "diagnostic",
                                 transportFailure: .timeout)
        let renewal = IMAPIError(status: 0,
                                 code: "SAVED_ACCOUNT_REFRESH_UNKNOWN",
                                 message: "diagnostic",
                                 transportFailure: .timeout)
        XCTAssertNotEqual(IMUI.failureMessage(certificate),
                          IMUI.failureMessage(timeout))
        XCTAssertTrue(IMUI.failureMessage(renewal).hasPrefix(IMUI.failureMessage(timeout)))
        XCTAssertNotEqual(IMUI.failureMessage(renewal),
                          IMStrings.text("savedAccountReauthenticationRequired"))
        XCTAssertFalse(IMUI.failureMessage(certificate).contains("diagnostic"))
    }

    func testAllLanguagesIncludeActionFeedbackAndMatchingFormatArguments() throws {
        func translations(_ language: String) throws -> [String: String] {
            let folder = try XCTUnwrap(Bundle.main.url(forResource: language,
                                                       withExtension: "lproj"))
            let data = try Data(contentsOf: folder.appendingPathComponent("Localizable.strings"))
            return try PropertyListDecoder().decode([String: String].self,
                                                    from: data)
        }

        let format = try NSRegularExpression(pattern: #"%([0-9]+\$)?(lld|ld|d|@)"#)
        func arguments(_ text: String) -> [String] {
            let value = text as NSString
            return format.matches(in: text,
                                  range: NSRange(location: 0, length: value.length)).map {
                value.substring(with: $0.range)
            }
        }

        let reference = try translations("zh-Hans")
        let keys = Set(reference.keys)
        for language in IMStrings.languages {
            let localized = try translations(language.code)
            XCTAssertEqual(keys.symmetricDifference(localized.keys),
                           [],
                           language.code)
            for (key, value) in localized {
                XCTAssertFalse(value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                               "\(language.code) \(key)")
                XCTAssertEqual(arguments(value),
                               arguments(reference[key] ?? ""),
                               "\(language.code) \(key)")
            }
        }
    }

    func testServerDiagnosticsDoNotReplaceLocalizedActionFeedback() {
        let permission = IMAPIError(status: 403,
                                    code: "NOT_A_MEMBER",
                                    message: "Internal permission check",
                                    isServerResponse: true)
        let unknown = IMAPIError(status: 500,
                                 code: "UNRECOGNIZED",
                                 message: "Internal diagnostic",
                                 isServerResponse: true)
        XCTAssertEqual(IMUI.failureMessage(permission),
                       IMStrings.text("readOnly"))
        XCTAssertEqual(IMUI.failureMessage(unknown),
                       IMStrings.text("error"))
    }

    func testDialingRegionSelectionAndInternationalInput() throws {
        let regions = IMDialingRegion.all
        XCTAssertEqual(Set(regions.map(\.id)).count,
                       245)
        XCTAssertEqual(IMDialingRegion.initial(region: "ZZ").caption,
                       "🇨🇳 +86")
        let country = IMDialingRegion.initial(region: "ca")
        XCTAssertEqual(country.caption,
                       "🇨🇦 +1")
        XCTAssertEqual(country.split("+1 (613) 555-0123")?.region.id,
                       "CA")
        XCTAssertEqual(country.split("0086 138-0013-8000")?.national,
                       "13800138000")
        XCTAssertEqual(country.internationalNumber("+86 138-0013-8000"),
                       "+8613800138000")
        XCTAssertEqual(country.internationalNumber("613 555-0123"),
                       "+16135550123")
        XCTAssertNil(country.internationalNumber("613xx5550123"))
        XCTAssertNil(country.internationalNumber("0123456789012345"))
        let locale = Locale(identifier: "fr")
        for term in ["中国", "China", "Chine", "CN", "+86", "🇨🇳"] {
            XCTAssertTrue(IMDialingRegion.matching(term,
                                                   locale: locale).contains { $0.id == "CN" })
        }
        let pick = IMDialingRegion.initial(region: "JP")
        var selections: [IMDialingRegion] = []
        let controller = IMDialingPickerVC(selected: country) { region in
            selections.append(region)
        }
        controller.loadViewIfNeeded()
        let table = try XCTUnwrap(controller.view.subviews.compactMap { $0 as? UITableView }.first)
        let search = try XCTUnwrap(controller.view.subviews.compactMap { $0 as? UISearchTextField }.first)
        search.text = "+81"
        search.sendActions(for: .editingChanged)
        XCTAssertEqual(controller.tableView(table,
                                            numberOfRowsInSection: 0),
                       1)
        let index = IndexPath(row: 0,
                              section: 0)
        let row = controller.tableView(table,
                                       cellForRowAt: index)
        XCTAssertEqual(row.accessibilityIdentifier,
                       "jobs.country.JP")
        controller.tableView(table,
                             didSelectRowAt: index)
        XCTAssertEqual(selections,
                       [pick])
        var invalidations = 0
        let control = IMDialingControl(identifier: "test.phone") {
            invalidations += 1
        }
        let field = UITextField()
        field.text = "+86 13800138000"
        control.acceptInternationalNumber(in: field)
        XCTAssertEqual(field.text,
                       "13800138000")
        control.select(pick)
        control.select(pick)
        XCTAssertEqual(invalidations,
                       1)
        XCTAssertEqual(control.region.internationalNumber(field.text ?? ""),
                       "+8113800138000")
    }

    func testSimulatedSMSKeepsBindingWithoutUnavailableNotice() async throws {
        let editor = IMProfileContactEditorVC(kind: .phone) { _ in }
        editor.enableSMSSimulation()
        editor.sendVerification = { value in
            XCTAssertEqual(value,
                           "+12025550123")
            return ("simulation", true)
        }
        var received = ""
        editor.verifyCode = { challenge, input in
            XCTAssertEqual(challenge,
                           "simulation")
            received = input
        }
        editor.loadViewIfNeeded()
        func find(_ identifier: String) -> UIView? {
            var nodes = [editor.view!]
            while let current = nodes.popLast() {
                if current.accessibilityIdentifier == "profile.contact." + identifier {
                    return current
                }
                nodes.append(contentsOf: current.subviews)
            }
            return nil
        }
        let phone = try XCTUnwrap(find("phone") as? UITextField)
        let feedback = try XCTUnwrap(find("feedback") as? UILabel)
        let send = try XCTUnwrap(find("send") as? UIButton)
        let code = try XCTUnwrap(find("code") as? UITextField)
        let verify = try XCTUnwrap(find("verify") as? UIButton)
        phone.text = "+12025550123"
        phone.sendActions(for: .editingChanged)
        XCTAssertEqual(phone.text,
                       "2025550123")
        let country = try XCTUnwrap(find("country") as? UIButton)
        XCTAssertTrue(country.accessibilityValue?.hasSuffix("+1") == true)
        XCTAssertTrue(feedback.isHidden)
        XCTAssertTrue(code.isHidden)
        XCTAssertFalse(send.superview?.isHidden ?? true)
        send.sendActions(for: .touchUpInside)
        for _ in 0..<30 {
            if send.imCoolingDown && verify.isEnabled {
                break
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertTrue(send.imCoolingDown)
        XCTAssertTrue(feedback.isHidden)
        XCTAssertFalse(code.isHidden)
        XCTAssertEqual(code.keyboardType,
                       .default)
        code.text = "a测试!"
        verify.sendActions(for: .touchUpInside)
        for _ in 0..<30 {
            if !feedback.isHidden {
                break
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(received,
                       "a测试!")
        XCTAssertEqual(feedback.text,
                       IMStrings.text("bindSimulation"))
        XCTAssertTrue(editor.verified.isEmpty)
    }

    func testContactEditorUsesWhiteCancelAndLeftAlignedInputs() throws {
        func descendant(
            _ view: UIView,
            identifiedBy identifier: String
        ) -> UIView? {
            if view.accessibilityIdentifier == identifier {
                return view
            }
            for child in view.subviews {
                if let result = descendant(child,
                                           identifiedBy: identifier) {
                    return result
                }
            }
            return nil
        }

        for kind in IMProfileContactKind.allCases {
            let editor = IMProfileContactEditorVC(kind: kind) { _ in }
            editor.loadViewIfNeeded()
            let cancel = try XCTUnwrap(descendant(editor.view,
                                                  identifiedBy: "profile.contact.cancel") as? UIButton)
            XCTAssertEqual(cancel.configuration?.background.backgroundColor ?? cancel.backgroundColor,
                           .white)

            if kind == .email {
                let prefix = try XCTUnwrap(descendant(editor.view,
                                                      identifiedBy: "profile.contact.emailPrefix") as? UITextField)
                XCTAssertEqual(prefix.textAlignment,
                               .left)
            } else {
                let area = try XCTUnwrap(descendant(editor.view,
                                                    identifiedBy: "profile.contact.country") as? UIButton)
                let title = try XCTUnwrap(descendant(editor.view,
                                                     identifiedBy: "profile.contact.title"))
                let row = try XCTUnwrap(area.superview as? UIStackView)
                let column = try XCTUnwrap(title.superview as? UIStackView)
                XCTAssertEqual(area.configuration?.background.backgroundColor ?? area.backgroundColor,
                               IMUI.selection)
                XCTAssertTrue(row.arrangedSubviews.first === area)
                XCTAssertTrue(column.arrangedSubviews.first === title)
                XCTAssertTrue(column.arrangedSubviews.dropFirst().first === row)
            }
        }
    }

    func testAvatarDecodesStaticPNGAndTimedGIF() throws {
        let png = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Avatar",
                                                           withExtension: "data"))
        let still = try XCTUnwrap(UIImage.makeAvatar(contentsOfFile: png.path,
                                                     maxPixelSize: 120))
        XCTAssertNil(still.images)

        // Two solid frames with 200 ms and 300 ms delays.
        let base64 = "R0lGODdhAwADAKIAAAAAAAAA//8AAP///wAAAAAAAAAAAAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQFFAAEACwAAAAAAwADAAADAyi6mwAh+QQFHgAEACwAAAAAAwADAAADAxi6mwA7"
        let gif = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            try? FileManager.default.removeItem(at: gif)
        }
        try XCTUnwrap(Data(base64Encoded: base64)).write(to: gif)
        let animation = try XCTUnwrap(UIImage.makeAvatar(contentsOfFile: gif.path,
                                                         maxPixelSize: 120))
        let frames = try XCTUnwrap(animation.images)
        XCTAssertEqual(animation.duration,
                       0.5,
                       accuracy: 0.001)
        XCTAssertEqual(frames.count,
                       5)
        let colors = try frames.map {
            try XCTUnwrap($0.pngData())
        }
        let first = try XCTUnwrap(colors.first)
        let last = try XCTUnwrap(colors.last)
        XCTAssertNotEqual(first,
                          last)
        XCTAssertEqual(colors,
                       [first,
                        first,
                        last,
                        last,
                        last])
    }

    func testAvatarReuseClearsOmittedProfilesAndDeniedACL() async throws {
        let api = try IMIntegrationFixture.client()
        let descriptor = try await api.request("bootstrap")
        let serverProfile = UUID().uuidString
        let ownerID = UUID().uuidString
        let strangerID = UUID().uuidString
        let owner = try await IMIntegrationFixture.register(api,
                                                            requestID: ownerID)
        let stranger = try await IMIntegrationFixture.register(api,
                                                               requestID: strangerID)
        let ownerPair = try IMCredentialPair(response: owner,
                                             profile: serverProfile,
                                             deploymentID: descriptor["deploymentId"].text,
                                             requestID: ownerID)
        let strangerPair = try IMCredentialPair(response: stranger,
                                                profile: serverProfile,
                                                deploymentID: descriptor["deploymentId"].text,
                                                requestID: strangerID)
        let source = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Avatar",
                                                              withExtension: "data"))
        _ = try await api.upload(source,
                                 mimeType: "image/png",
                                 token: owner["token"].text,
                                 path: "me/avatar",
                                 form: ["requestId": UUID().uuidString, "expectedVersion": "1"])
        let profile = try await api.request("me",
                                            token: owner["token"].text)
        let session = IMSession.shared
        let original = (profile: session.profile, user: session.user, token: session.token,
                        demo: session.demo, api: session.api, deployment: session.deployment,
                        epoch: session.restoreEpoch, pair: session.credentialPair)
        defer {
            session.profile = original.profile
            session.token = original.token
            session.demo = original.demo
            session.api = original.api
            session.deployment = original.deployment
            session.restoreEpoch = original.epoch
            session.credentialPair = original.pair
            session.user = original.user
        }
        session.profile = serverProfile
        session.demo = false
        session.api = api
        session.deployment = ownerPair.deploymentID
        session.restoreEpoch = ownerPair.restoreEpoch
        session.credentialPair = ownerPair
        session.token = ownerPair.accessToken
        session.user = profile
        XCTAssertNotNil(UIImage.make(named: "Logo"))
        let view = IMAvatarView.make()
        view.show(profile)
        for _ in 0..<60 where view.accessibilityIdentifier != "avatar.remote" {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(view.accessibilityIdentifier,
                       "avatar.remote")
        view.show(.null)
        XCTAssertEqual(view.accessibilityIdentifier,
                       "avatar.fallback")
        view.show(profile)
        session.credentialPair = strangerPair
        session.token = strangerPair.accessToken
        session.user = stranger["user"]
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(view.accessibilityIdentifier,
                       "avatar.fallback")
        let thumbnail = try XCTUnwrap(URL(string: profile["avatarThumbnailURL"].text))
        XCTAssertNotNil(UUID(uuidString: thumbnail.lastPathComponent))
        let destination = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            try? FileManager.default.removeItem(at: destination)
        }
        do {
            _ = try await api.download(thumbnail.lastPathComponent,
                                       to: destination,
                                       token: strangerPair.accessToken,
                                       collection: "avatars")
            XCTFail("Unrelated accounts must be denied access to the owner's avatar")
        } catch let denial as IMAPIError {
            XCTAssertEqual(denial.status,
                           403)
            XCTAssertEqual(denial.code,
                           "AVATAR_FORBIDDEN")
        }
        let denied = await IMAvatarLoader.image(profile["avatarThumbnailURL"].text,
                                                namespace: session.namespace)
        XCTAssertNil(denied)
    }
    func testRevokedSessionLeavesFormalUIAndLateReplyCannotLogoutNewIdentity() async throws {
        let api = try IMIntegrationFixture.client()
        let account = try await IMIntegrationFixture.register(api)
        let session = IMSession.shared
        let original = (
            session.profile, session.user, session.token, session.demo, session.api, session.changed,
            session.deployment
        )
        session.changed = nil
        session.profile = UUID().uuidString
        session.user = account["user"]
        session.token = account["token"].text
        session.demo = false
        session.api = api
        session.deployment = try await api.request("bootstrap")["deploymentId"].text
        let ns = session.namespace
        let token = session.token
        defer {
            session.profile = original.0
            session.user = original.1
            session.token = original.2
            session.demo = original.3
            session.api = original.4
            session.changed = original.5
            session.deployment = original.6
        }
        try session.store.save([.object(["id": .string("draft"), "text": .string("Keep ordinary draft")])],
                               collection: "drafts",
                               namespace: ns)
        _ = try await api.request("auth/sessions/" + account["deviceId"].text,
                                  method: "DELETE",
                                  token: token)
        do {
            _ = try await session.action("me",
                                         method: "GET")
            XCTFail("Revoked identity remained authorized")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.status,
                           401)
        }
        XCTAssertNil(session.token)
        XCTAssertEqual(session.user,
                       .null)
        XCTAssertEqual(try session.store.list("drafts",
                                              namespace: ns).first?["text"].text,
                       "Keep ordinary draft")
        session.profile = UUID().uuidString
        session.user = .object(["id": .string("new-identity")])
        session.token = UUID().uuidString
        let newToken = session.token
        session.invalidateAuthentication(namespace: ns,
                                         token: token)
        XCTAssertEqual(session.token,
                       newToken)
        XCTAssertEqual(session.user["id"].text,
                       "new-identity")
    }
    func testPrepareNativePickerSession() async throws {
        let api = try IMIntegrationFixture.client()
        let owner = try await IMIntegrationFixture.register(api)
        let peer = try await IMIntegrationFixture.register(api)
        let token = owner["token"].text
        _ = try await api.request("me",
                                  method: "PATCH",
                                  body: ["displayName": .string("Native portrait peer")],
                                  token: peer["token"].text)
        let image = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Avatar",
                                                             withExtension: "data"))
        _ = try await api.upload(image,
                                 mimeType: "image/png",
                                 token: peer["token"].text,
                                 path: "me/avatar",
                                 form: ["requestId": UUID().uuidString, "expectedVersion": "1"])
        let request = try await api.request("contacts/requests",
                                            method: "POST",
                                            body: ["userId": owner["user"]["id"], "requestId": .string(UUID().uuidString)],
                                            token: peer["token"].text)
        _ = try await api.request("contacts/requests/" + request["id"].text + "/accept",
                                  method: "POST",
                                  token: token)
        let direct = try await api.request("conversations",
                                           method: "POST",
                                           body: [
                "kind": .string("direct"), "memberIds": .array([peer["user"]["id"]]),
                "requestId": .string(UUID().uuidString),
            ],
                                           token: token)
        let peerConversations = try await api.request("conversations",
                                                      token: peer["token"].text)
        let peerAdmission =
            peerConversations["items"].list.first {
                $0["id"] == direct["id"]
            }?["sendAdmission"] ?? .null
        let media = try await api.upload(image,
                                         mimeType: "image/png",
                                         token: peer["token"].text)
        _ = try await api.request("conversations/" + direct["id"].text + "/messages",
                                  method: "POST",
                                  body: [
                "clientMsgId": .string(UUID().uuidString), "type": .string("image"),
                "text": .string("Native image.png"), "attachmentId": media["id"],
                "restoreEpoch": .string("1"), "sendAdmission": peerAdmission,
            ],
                                  token: peer["token"].text)
        _ = try await api.request("conversations",
                                  method: "POST",
                                  body: [
                "kind": .string("group"), "title": .string("Native picker group"),
                "memberIds": .array([peer["user"]["id"]]),
            ],
                                  token: token)
        let profile = UUID().uuidString
        let user = try await api.request("me",
                                         token: token)
        let bootstrap = try await api.request("bootstrap")
        try IMKeychain.write(token,
                             key: profile + ":" + user["id"].text)
        UserDefaults.standard.set("https://127.0.0.1:8443",
                                  forKey: "instanceURL")
        UserDefaults.standard.set(profile,
                                  forKey: "instanceProfile")
        UserDefaults.standard.set(bootstrap["deploymentId"].text,
                                  forKey: "instanceDeployment")
        UserDefaults.standard.set("1",
                                  forKey: "epoch:" + profile)
        UserDefaults.standard.set(try JSONEncoder.make()
            .encode(user),
                                  forKey: "user:" + profile)
        UserDefaults.standard.set(try IMIntegrationFixture.certificate().fingerprint,
                                  forKey: "instanceTrustFingerprint")
        let keys = ["instanceURL",
                    "instanceProfile",
                    "instanceDeployment",
                    "instanceTrustFingerprint",
                    "user:" + profile,
                    "epoch:" + profile,]
        let snapshot = Dictionary(
            uniqueKeysWithValues: keys.compactMap { key in
                UserDefaults.standard.object(forKey: key).map {
                    (key, $0)
                }
            })
        UserDefaults.standard.set(snapshot,
                                  forKey: "ui-fixture:picker")
        let documents = FileManager.default.urls(for: .documentDirectory,
                                                 in: .userDomainMask)[0]
        try FileManager.default.createDirectory(at: documents,
                                                withIntermediateDirectories: true)
        try Data(contentsOf: image).write(to: documents.appendingPathComponent("JobsIM-Avatar.png"),
                                          options: .atomic)
        let certificate = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "IntegrationCA",
                                       withExtension: "pem"))
        try Data(contentsOf: certificate).write(to: documents.appendingPathComponent("JobsIM-CA.pem"),
                                                options: .atomic)
    }
}
