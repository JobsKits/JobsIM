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
        for signature in ["", "  \n\t", "See you tomorrow"] {
            let person = IMJSON.object([
                "id": .string(UUID().uuidString),
                "username": .string("peer"),
                "signature": .string(signature),
                "createdAt": .string("2026-11-14T08:21:00Z"),
            ])
            let page = IMUserProfileVC(user: person)
            page.loadViewIfNeeded()
            let table = try XCTUnwrap(page.content.subviews.compactMap { $0 as? UITableView }.first)
            let hasSignature = signature == "See you tomorrow"
            let detailsIndex = hasSignature ? 2 : 1
            XCTAssertEqual(page.numberOfSections(in: table), detailsIndex + 1)
            if hasSignature {
                let header = page.tableView(table,
                                            viewForHeaderInSection: 1)
                XCTAssertEqual(header?.accessibilityIdentifier, "profile.section.profileIntroductionSection")
            }
            let header = try XCTUnwrap(page.tableView(table,
                                                      viewForHeaderInSection: detailsIndex) as? UIButton)
            XCTAssertEqual(header.accessibilityIdentifier, "profile.section.profileDetailsSection")
            let path = IndexPath(row: 1,
                                 section: detailsIndex)
            let registered = page.tableView(table,
                                            cellForRowAt: path)
            XCTAssertEqual(registered.accessibilityIdentifier, "profile.profileRegisteredAt")
            let stack = try XCTUnwrap(registered.contentView.subviews.compactMap { $0 as? UIStackView }.first)
            XCTAssertTrue(stack.arrangedSubviews.first is IMProfileClockView)
            header.sendActions(for: .touchUpInside)
            XCTAssertEqual(page.tableView(table, numberOfRowsInSection: detailsIndex), 0)
            header.sendActions(for: .touchUpInside)
            XCTAssertEqual(page.tableView(table, numberOfRowsInSection: detailsIndex), 2)
        }
    }

    func testFriendSearchProfileKeepsCustomLabelsInDarkMode() throws {
        let person = IMJSON.object([
            "id": .string(UUID().uuidString),
            "username": .string("jobsgo"),
            "displayName": .string("JobsGO"),
        ])
        let controller = IMFriendSearchVC(scope: .contacts, people: [person])
        controller.overrideUserInterfaceStyle = .dark
        controller.loadViewIfNeeded()
        let table = try XCTUnwrap(controller.content.subviews.compactMap { $0 as? UITableView }.first)
        let cell = controller.tableView(table, cellForRowAt: IndexPath(row: 0, section: 0))
        XCTAssertNil(cell.contentConfiguration)
        let labels = cell.contentView.subviews.compactMap { $0 as? UILabel }
        XCTAssertTrue(labels.contains { $0.text == "JobsGO" && !$0.isHidden })
        XCTAssertTrue(labels.contains { $0.text == "@jobsgo" && !$0.isHidden })
    }

    func testRegistrationPasswordUsesServerUnicodeLimits() {
        XCTAssertEqual(IMAuthVC.passwordViolation(String(repeating: "a", count: 14)), "authPasswordTooShort")
        XCTAssertNil(IMAuthVC.passwordViolation(String(repeating: "a", count: 15)))
        XCTAssertNil(IMAuthVC.passwordViolation(String(repeating: "🧷", count: 128)))
        XCTAssertEqual(IMAuthVC.passwordViolation(String(repeating: "🧷", count: 129)), "authPasswordTooLong")
        XCTAssertEqual(IMAuthVC.passwordViolation(String(repeating: "e\u{301}", count: 14)), "authPasswordTooShort")
        XCTAssertNil(IMAuthVC.passwordViolation(String(repeating: "e\u{301}", count: 15)))
        let localMinimum = IMSession.passwordMinimum(from: .object(["registrationPasswordMinimum": .number(4)]))
        XCTAssertEqual(IMAuthVC.passwordViolation("abc", minimum: localMinimum), "authPasswordTooShort")
        XCTAssertNil(IMAuthVC.passwordViolation("abc1", minimum: localMinimum))
        XCTAssertNil(IMAuthVC.passwordViolation(String(repeating: "e\u{301}", count: 4), minimum: localMinimum))
        XCTAssertEqual(IMSession.passwordMinimum(from: .null), 15)
        XCTAssertEqual(IMSession.passwordMinimum(from: .object(["registrationPasswordMinimum": .number(1)])), 15)
    }

    func testServerDraftUsesHTTPSAndCertificateURLRequiresItsExactPath() {
        XCTAssertEqual(IMSession.serverAddress(from: "http://"), "")
        XCTAssertEqual(IMSession.serverAddress(from: " Http://192.168.1.15:9443/ "), "https://192.168.1.15:9443")
        XCTAssertEqual(IMSession.serverAddress(from: "example.com:443"), "https://example.com:443")
        XCTAssertEqual(IMRemoteCertificate.downloadURL(from: "example.ngrok.app")?.absoluteString,
                       "https://example.ngrok.app/ca.crt")
        XCTAssertNil(IMRemoteCertificate.downloadURL(from: "http://example.ngrok.app"))
        XCTAssertNil(IMRemoteCertificate.downloadURL(from: "https://example.ngrok.app/api/health"))
        XCTAssertNil(IMRemoteCertificate.downloadURL(from: "https://user@example.ngrok.app"))
        XCTAssertNil(IMRemoteCertificate.downloadURL(from: "https://example.ngrok.app/ca.crt?token=value"))
    }

    func testLocalExportRedactsBodiesAndSeparatesAccounts() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let store = try IMLocalStore(path: directory.appendingPathComponent("export.sqlite").path)
        let ns = IMNamespace(profile: "profile-a", account: "alice", demo: false)
        let other = IMNamespace(profile: "profile-b", account: "alice", demo: false)
        try store.save(
            [.object(["id": .string("c"), "title": .string("Local history")])], collection: "conversations",
            namespace: ns)
        try store.save(
            [
                .object([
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
                ]),
            ], collection: "messages:c", namespace: ns)
        let data = try IMHistoryExport.data(store: store, namespace: ns)
        let document = try JSONDecoder.make().decode(IMJSON.self, from: data)
        XCTAssertEqual(document["formatVersion"].text, "1")
        XCTAssertEqual(document["importSupported"], .bool(false))
        XCTAssertEqual(document["includesMediaBytes"], .bool(false))
        XCTAssertEqual(document["accountId"].text, "alice")
        XCTAssertEqual(document["conversations"].list.first?["messages"].list.count, 3)
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(text.contains("Ordinary copy"))
        for denied in [
            "never-export", "deleted-body", "deleted-media", "unavailable-body", "unavailable-media",
            "not-confirmed",
        ] {
            XCTAssertFalse(text.contains(denied))
        }
        let isolated = try JSONDecoder.make().decode(
            IMJSON.self, from: IMHistoryExport.data(store: store, namespace: other))
        XCTAssertTrue(isolated["conversations"].list.isEmpty)
    }
    func testRealDeviceRevocationAndOneUseAccountRecovery() async throws {
        let api = try IMIntegrationFixture.client()
        let username = "recovery_" + UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(16)
        let password = UUID().uuidString + UUID().uuidString
        let account = try await api.request(
            "auth/register", method: "POST",
            body: [
                "username": .string(username), "password": .string(password),
                "requestId": .string(UUID().uuidString), "deviceName": .string("Native first device"),
            ])
        let login = try await api.request(
            "auth/login", method: "POST",
            body: [
                "username": .string(username), "password": .string(password),
                "requestId": .string(UUID().uuidString), "deviceName": .string("Native second device"),
            ])
        let sessions = try await api.request("auth/sessions", token: login["token"].text)
        XCTAssertEqual(sessions["items"].list.count, 2)
        XCTAssertTrue(sessions["items"].list.contains { $0["name"].text == "Native first device" })
        _ = try await api.request(
            "auth/sessions/" + account["deviceId"].text, method: "DELETE", token: login["token"].text)
        do {
            _ = try await api.request("me", token: account["token"].text)
            XCTFail("Revoked token accepted")
        } catch let error as IMAPIError { XCTAssertEqual(error.status, 401) }
        let request = UUID().uuidString
        let material = try await api.request(
            "auth/recovery-codes", method: "POST",
            body: ["password": .string(password), "requestId": .string(request)], token: login["token"].text)
        XCTAssertFalse(material["codes"].list.isEmpty)
        let code = try XCTUnwrap(material["codes"].list.first?.text)
        let repeated = try await api.request(
            "auth/recovery-codes", method: "POST",
            body: ["password": .string(password), "requestId": .string(request)], token: login["token"].text)
        XCTAssertTrue(repeated["codes"].list.isEmpty)
        let newPassword = UUID().uuidString + UUID().uuidString
        let body: [String: IMJSON] = [
            "username": .string(username), "code": .string(code), "password": .string(newPassword),
            "requestId": .string(UUID().uuidString),
        ]
        let recovered = try await api.request("auth/recover", method: "POST", body: body)
        XCTAssertTrue(recovered["token"].text.isEmpty)
        do {
            _ = try await api.request("me", token: login["token"].text)
            XCTFail("Recovery retained old session")
        } catch let error as IMAPIError { XCTAssertEqual(error.status, 401) }
        let fresh = try await api.request(
            "auth/login", method: "POST",
            body: [
                "username": .string(username), "password": .string(newPassword),
                "requestId": .string(UUID().uuidString), "deviceName": .string("Recovered native device"),
            ])
        XCTAssertFalse(fresh["token"].text.isEmpty)
        do {
            _ = try await api.request(
                "auth/recover", method: "POST",
                body: body.merging(["requestId": .string(UUID().uuidString)]) { _, new in new })
            XCTFail("Recovery code reused")
        } catch let error as IMAPIError { XCTAssertEqual(error.status, 403) }
    }
    func testRealImageVideoAndFileAuthenticatedRoundtrip() async throws {
        let api = try IMIntegrationFixture.client()
        let account = try await IMIntegrationFixture.register(api)
        let stranger = try await IMIntegrationFixture.register(api)
        let token = account["token"].text
        let conversation = try await api.request(
            "conversations", method: "POST",
            body: [
                "kind": .string("group"), "title": .string("Native media formats"), "memberIds": .array([]),
            ], token: token)
        let image = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Avatar", withExtension: "data"))
        let video = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "NativeVideo", withExtension: "data"))
        let text = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try Data("JobsIM native file roundtrip\n".utf8).write(to: text)
        for (source, type, mime, name) in [
            (image, "image", "image/png", "Native-image.png"),
            (video, "video", "video/mp4", "Native-video.mp4"),
            (text, "file", "text/plain", "Native-file.txt"),
        ] {
            let media = try await api.upload(source, mimeType: mime, token: token)
            _ = try await api.request(
                "conversations/" + conversation["id"].text + "/messages", method: "POST",
                body: [
                    "clientMsgId": .string(UUID().uuidString), "type": .string(type), "text": .string(name),
                    "attachmentId": media["id"], "restoreEpoch": .string("1"),
                    "sendAdmission": conversation["sendAdmission"],
                ], token: token)
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(
                UUID().uuidString + "-" + name)
            _ = try await api.download(media["id"].text, to: file, token: token)
            XCTAssertEqual(
                SHA256.hash(data: try Data(contentsOf: source)), SHA256.hash(data: try Data(contentsOf: file))
            )
            if type == "image" { XCTAssertNotNil(UIImage.make(contentsOfFile: file.path)) }
            if type == "video" {
                let tracks = try await AVURLAsset(url: file).loadTracks(withMediaType: .video)
                XCTAssertFalse(tracks.isEmpty)
            }
            do {
                let denied = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                _ = try await api.download(media["id"].text, to: denied, token: stranger["token"].text)
                XCTFail("Stranger downloaded private media")
            } catch let error as IMAPIError { XCTAssertTrue([403, 404].contains(error.status)) }
        }
    }
    func testAuthorizedMediaCacheOfflineAndRevocationGate() async throws {
        let api = try IMIntegrationFixture.client()
        let account = try await IMIntegrationFixture.register(api)
        let token = account["token"].text
        let conversation = try await api.request(
            "conversations", method: "POST",
            body: ["kind": .string("group"), "title": .string("Native cache"), "memberIds": .array([])],
            token: token)
        let source = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Avatar", withExtension: "data"))
        let media = try await api.upload(source, mimeType: "image/png", token: token)
        let message = try await api.request(
            "conversations/" + conversation["id"].text + "/messages", method: "POST",
            body: [
                "clientMsgId": .string(UUID().uuidString), "type": .string("image"),
                "text": .string("cache.png"), "attachmentId": media["id"], "restoreEpoch": .string("1"),
                "sendAdmission": conversation["sendAdmission"],
            ], token: token)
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
            IMMediaCache.purge(messageID: message["id"].text, namespace: ns)
            session.profile = original.0
            session.user = original.1
            session.token = original.2
            session.demo = original.3
            session.api = original.4
            session.restoreEpoch = original.5
            session.deployment = original.6
        }
        try session.store.save([message], collection: "messages:" + conversation["id"].text, namespace: ns)
        let online = try await IMMediaCache.file(message, namespace: ns)
        XCTAssertEqual(try Data(contentsOf: online), try Data(contentsOf: source))
        let sourceCertificate = try IMIntegrationFixture.certificate()
        let unreachableCertificate = try IMInstanceCertificate(
            address: "https://127.0.0.1:1", certificate: sourceCertificate.certificateDER,
            verifiedFingerprint: sourceCertificate.fingerprint)
        let offline = IMAPIClient(
            baseURL: URL(string: "https://127.0.0.1:1/api/")!, certificate: unreachableCertificate)
        session.api = offline
        let cached = try await IMMediaCache.file(message, namespace: ns)
        XCTAssertEqual(cached, online)
        session.api = api
        session.token = UUID().uuidString
        do {
            _ = try await IMMediaCache.file(message, namespace: ns)
            XCTFail("401 fell back to local media")
        } catch let error as IMAPIError { XCTAssertEqual(error.status, 401) }
        session.token = token
        session.api = offline
        try session.store.save(
            [message.setting("deleted", .bool(true)).setting("version", .string("99"))],
            collection: "messages:" + conversation["id"].text, namespace: ns)
        do {
            _ = try await IMMediaCache.file(message, namespace: ns)
            XCTFail("Old row bypassed a newer tombstone")
        } catch {}
        IMMediaCache.purge(messageID: message["id"].text, namespace: ns)
        XCTAssertFalse(FileManager.default.fileExists(atPath: online.path))
    }
    func testContactPlaceholderColorUsesNormalizedUsername() throws {
        let contact = IMJSON.object([
            "id": .string(UUID().uuidString),
            "username": .string(" ＪＯＢＳＧＯ "),
            "displayName": .string("陈羽"),
        ])
        let view = IMAvatarView.make()
        view.show(contact, showsContactInitial: true)

        let imageView = try XCTUnwrap(view.subviews.compactMap { $0 as? UIImageView }.first)
        let label = try XCTUnwrap(view.subviews.compactMap { $0 as? UILabel }.first)
        XCTAssertEqual(label.text, "陈")
        XCTAssertEqual(label.textColor, UIColor.white)
        XCTAssertEqual(imageView.backgroundColor, JobsAvatarInitials.backgroundColor(for: "jobsgo"))
        XCTAssertEqual(JobsAvatarInitials.paletteIndex(for: "É"), JobsAvatarInitials.paletteIndex(for: "é"))
        XCTAssertEqual(Set(["Alice Lin", "Benjamin Wu", "陈羽", "👩🏽‍💻 Studio", "123 Studio"]
            .map { JobsAvatarInitials.paletteIndex(for: $0) }).count > 2, true)

        view.show(.null)
        XCTAssertTrue(label.isHidden)
        XCTAssertEqual(imageView.backgroundColor, UIColor.clear)
    }

    func testContactIndexAccessibilitySkipsUnavailableSectionsWithoutWrapping() {
        var selections: [Int] = []
        let index = IMContactSectionIndex.make(keys: ["🌟", "A", "B", "#"]) { selection in
            selections.append(selection)
        }
        index.updateAvailable(IndexSet([1, 3]))

        index.accessibilityIncrement()
        XCTAssertEqual(index.accessibilityValue, "A")
        index.accessibilityIncrement()
        index.accessibilityIncrement()
        XCTAssertEqual(index.accessibilityValue, "#")
        index.accessibilityDecrement()
        index.accessibilityDecrement()
        XCTAssertEqual(index.accessibilityValue, "A")
        XCTAssertEqual(selections, [1, 3, 1])

        index.updateAvailable(IndexSet(integer: 3))
        XCTAssertNil(index.accessibilityValue)
        index.accessibilityDecrement()
        XCTAssertEqual(index.accessibilityValue, "#")
        XCTAssertEqual(selections, [1, 3, 1, 3])
    }

    func testReturnToAppOnlyAppearsOnLoginWithLeadingIcon() throws {
        func button(in root: UIView, named identifier: String) -> UIButton? {
            if root.accessibilityIdentifier == identifier {
                return root as? UIButton
            }
            return root.subviews.lazy.compactMap { button(in: $0, named: identifier) }.first
        }

        let controller = IMAuthVC()
        var returns = 0
        controller.onReturnToApp = { returns += 1 }
        controller.loadViewIfNeeded()
        let returnToApp = try XCTUnwrap(button(in: controller.view, named: "auth.returnToApp"))
        let primary = try XCTUnwrap(button(in: controller.view, named: "auth.primary"))
        let switchMode = try XCTUnwrap(button(in: controller.view, named: "auth.modeSwitch"))
        let recover = try XCTUnwrap(button(in: controller.view, named: "auth.recover"))
        let form = try XCTUnwrap(primary.superview as? UIStackView)
        let primaryIndex = try XCTUnwrap(form.arrangedSubviews.firstIndex(of: primary))
        XCTAssertTrue(form.arrangedSubviews.dropFirst(primaryIndex + 1).first === returnToApp)
        XCTAssertFalse(returnToApp.isHidden)
        XCTAssertNotNil(returnToApp.configuration?.image)
        XCTAssertEqual(returnToApp.configuration?.imagePlacement, .leading)

        switchMode.sendActions(for: .touchUpInside)
        XCTAssertTrue(returnToApp.isHidden)
        returnToApp.sendActions(for: .touchUpInside)
        XCTAssertEqual(returns, 0)
        switchMode.sendActions(for: .touchUpInside)
        XCTAssertFalse(returnToApp.isHidden)

        recover.sendActions(for: .touchUpInside)
        XCTAssertTrue(returnToApp.isHidden)
        switchMode.sendActions(for: .touchUpInside)
        XCTAssertFalse(returnToApp.isHidden)
        returnToApp.sendActions(for: .touchUpInside)
        XCTAssertEqual(returns, 1)

        let standalone = IMAuthVC()
        standalone.loadViewIfNeeded()
        XCTAssertTrue(try XCTUnwrap(button(in: standalone.view, named: "auth.returnToApp")).isHidden)
    }

    func testContactSeparatorFollowsDisplayedNameInBothDirections() throws {
        let cell = IMConversationCell(style: .default, reuseIdentifier: "contact")
        cell.frame = CGRect(x: 0, y: 0, width: 390, height: 90)
        cell.setContactInsets(leading: 12, trailing: 34)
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
        for (direction, person, title): (UISemanticContentAttribute, IMJSON, String) in [
            (.forceLeftToRight, contact, "联系人"),
            (.forceRightToLeft, contact.setting("displayName", .null), "contact"),
        ] {
            cell.semanticContentAttribute = direction
            cell.configure(person, showsContactInitial: true)
            cell.setNeedsLayout()
            cell.layoutIfNeeded()
            let name = try XCTUnwrap(cell.contentView.subviews.compactMap {
                $0 as? UILabel
            }.first {
                $0.text == title
            })
            XCTAssertFalse(separator.isHidden)
            XCTAssertGreaterThan(separator.bounds.width, 0)
            if direction == .forceLeftToRight {
                XCTAssertEqual(separator.frame.minX, name.frame.minX, accuracy: 0.5)
                XCTAssertEqual(separator.frame.maxX, cell.contentView.bounds.maxX, accuracy: 0.5)
            } else {
                XCTAssertEqual(separator.frame.maxX, name.frame.maxX, accuracy: 0.5)
                XCTAssertEqual(separator.frame.minX, cell.contentView.bounds.minX, accuracy: 0.5)
            }
        }

        cell.prepareForReuse()
        XCTAssertTrue(separator.isHidden)
    }

    func testContactRowKeepsAvatarInsideSparseRow() {
        let cell = IMConversationCell(style: .default, reuseIdentifier: "contact")
        cell.configure(.object(["id": .string(UUID().uuidString), "username": .string("JobsGo")]),
                       contactSignature: true, showsContactInitial: true)
        let height = cell.contentView.systemLayoutSizeFitting(
            CGSize(width: 390, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        XCTAssertGreaterThanOrEqual(height, 74)
    }

    func testContactSwipeDeletionIsIconOnlyAndCannotRunOnFullSwipe() throws {
        let action = UIContextualAction.makeContactTrash { completion in
            completion(false)
        }
        let image = try XCTUnwrap(action.image)
        XCTAssertNil(action.title)
        XCTAssertEqual(action.accessibilityLabel, IMStrings.text("deleteAction"))
        XCTAssertEqual(image.renderingMode, .alwaysOriginal)
        XCTAssertEqual(action.backgroundColor?.cgColor.alpha, 0)
        XCTAssertFalse(UISwipeActionsConfiguration.makeContactActions([action]).performsFirstActionWithFullSwipe)
    }

    func testServerFailureShowsCertificateTimeoutAndRenewalAsDifferentCauses() {
        let certificate = IMAPIError(status: 0, code: "TRANSPORT_UNKNOWN", message: "diagnostic",
                                     transportFailure: .certificate)
        let timeout = IMAPIError(status: 0, code: "TRANSPORT_UNKNOWN", message: "diagnostic",
                                 transportFailure: .timeout)
        let renewal = IMAPIError(status: 0, code: "SAVED_ACCOUNT_REFRESH_UNKNOWN", message: "diagnostic",
                                 transportFailure: .timeout)
        XCTAssertNotEqual(IMUI.failureMessage(certificate), IMUI.failureMessage(timeout))
        XCTAssertTrue(IMUI.failureMessage(renewal).hasPrefix(IMUI.failureMessage(timeout)))
        XCTAssertNotEqual(IMUI.failureMessage(renewal), IMStrings.text("savedAccountReauthenticationRequired"))
        XCTAssertFalse(IMUI.failureMessage(certificate).contains("diagnostic"))
    }

    func testServerDiagnosticsDoNotReplaceLocalizedActionFeedback() {
        let permission = IMAPIError(status: 403, code: "NOT_A_MEMBER", message: "Internal permission check",
                                    isServerResponse: true)
        let unknown = IMAPIError(status: 500, code: "UNRECOGNIZED", message: "Internal diagnostic",
                                 isServerResponse: true)
        XCTAssertEqual(IMUI.failureMessage(permission), IMStrings.text("readOnly"))
        XCTAssertEqual(IMUI.failureMessage(unknown), IMStrings.text("error"))
    }

    func testContactEditorUsesWhiteCancelAndLeftAlignedInputs() throws {
        func descendant(_ view: UIView, identifiedBy identifier: String) -> UIView? {
            if view.accessibilityIdentifier == identifier {
                return view
            }
            for child in view.subviews {
                if let result = descendant(child, identifiedBy: identifier) {
                    return result
                }
            }
            return nil
        }

        for kind in IMProfileContactKind.allCases {
            let editor = IMProfileContactEditorVC(kind: kind) { _ in }
            editor.loadViewIfNeeded()
            let cancel = try XCTUnwrap(descendant(editor.view, identifiedBy: "profile.contact.cancel") as? UIButton)
            XCTAssertEqual(cancel.configuration?.background.backgroundColor ?? cancel.backgroundColor, .white)

            if kind == .email {
                let prefix = try XCTUnwrap(descendant(editor.view, identifiedBy: "profile.contact.emailPrefix") as? UITextField)
                XCTAssertEqual(prefix.textAlignment, .left)
            } else {
                let area = try XCTUnwrap(descendant(editor.view, identifiedBy: "profile.contact.country") as? UIButton)
                let title = try XCTUnwrap(descendant(editor.view, identifiedBy: "profile.contact.title"))
                let row = try XCTUnwrap(area.superview as? UIStackView)
                let column = try XCTUnwrap(title.superview as? UIStackView)
                XCTAssertEqual(area.configuration?.background.backgroundColor ?? area.backgroundColor, IMUI.selection)
                XCTAssertTrue(row.arrangedSubviews.first === area)
                XCTAssertTrue(column.arrangedSubviews.first === title)
                XCTAssertTrue(column.arrangedSubviews.dropFirst().first === row)
            }
        }
    }

    func testAvatarDecodesStaticPNGAndTimedGIF() throws {
        let png = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Avatar", withExtension: "data"))
        let still = try XCTUnwrap(UIImage.makeAvatar(contentsOfFile: png.path, maxPixelSize: 120))
        XCTAssertNil(still.images)

        // Two solid frames with 200 ms and 300 ms delays.
        let base64 = "R0lGODdhAwADAKIAAAAAAAAA//8AAP///wAAAAAAAAAAAAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQFFAAEACwAAAAAAwADAAADAyi6mwAh+QQFHgAEACwAAAAAAwADAAADAxi6mwA7"
        let gif = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            try? FileManager.default.removeItem(at: gif)
        }
        try XCTUnwrap(Data(base64Encoded: base64)).write(to: gif)
        let animation = try XCTUnwrap(UIImage.makeAvatar(contentsOfFile: gif.path, maxPixelSize: 120))
        let frames = try XCTUnwrap(animation.images)
        XCTAssertEqual(animation.duration, 0.5, accuracy: 0.001)
        XCTAssertEqual(frames.count, 5)
        let colors = try frames.map { try XCTUnwrap($0.pngData()) }
        let first = try XCTUnwrap(colors.first)
        let last = try XCTUnwrap(colors.last)
        XCTAssertNotEqual(first, last)
        XCTAssertEqual(colors, [first, first, last, last, last])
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
        let source = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Avatar", withExtension: "data"))
        _ = try await api.upload(
            source, mimeType: "image/png", token: owner["token"].text, path: "me/avatar",
            form: ["requestId": UUID().uuidString, "expectedVersion": "1"])
        let profile = try await api.request("me", token: owner["token"].text)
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
        XCTAssertEqual(view.accessibilityIdentifier, "avatar.remote")
        view.show(.null)
        XCTAssertEqual(view.accessibilityIdentifier, "avatar.fallback")
        view.show(profile)
        session.credentialPair = strangerPair
        session.token = strangerPair.accessToken
        session.user = stranger["user"]
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(view.accessibilityIdentifier, "avatar.fallback")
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
            XCTAssertEqual(denial.status, 403)
            XCTAssertEqual(denial.code, "AVATAR_FORBIDDEN")
        }
        let denied = await IMAvatarLoader.image(
            profile["avatarThumbnailURL"].text, namespace: session.namespace)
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
        try session.store.save(
            [.object(["id": .string("draft"), "text": .string("Keep ordinary draft")])], collection: "drafts",
            namespace: ns)
        _ = try await api.request("auth/sessions/" + account["deviceId"].text, method: "DELETE", token: token)
        do {
            _ = try await session.action("me", method: "GET")
            XCTFail("Revoked identity remained authorized")
        } catch let error as IMAPIError { XCTAssertEqual(error.status, 401) }
        XCTAssertNil(session.token)
        XCTAssertEqual(session.user, .null)
        XCTAssertEqual(
            try session.store.list("drafts", namespace: ns).first?["text"].text, "Keep ordinary draft")
        session.profile = UUID().uuidString
        session.user = .object(["id": .string("new-identity")])
        session.token = UUID().uuidString
        let newToken = session.token
        session.invalidateAuthentication(namespace: ns, token: token)
        XCTAssertEqual(session.token, newToken)
        XCTAssertEqual(session.user["id"].text, "new-identity")
    }
    func testPrepareNativePickerSession() async throws {
        let api = try IMIntegrationFixture.client()
        let owner = try await IMIntegrationFixture.register(api)
        let peer = try await IMIntegrationFixture.register(api)
        let token = owner["token"].text
        _ = try await api.request(
            "me", method: "PATCH", body: ["displayName": .string("Native portrait peer")],
            token: peer["token"].text)
        let image = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Avatar", withExtension: "data"))
        _ = try await api.upload(
            image, mimeType: "image/png", token: peer["token"].text, path: "me/avatar",
            form: ["requestId": UUID().uuidString, "expectedVersion": "1"])
        let request = try await api.request(
            "contacts/requests", method: "POST",
            body: ["userId": owner["user"]["id"], "requestId": .string(UUID().uuidString)],
            token: peer["token"].text)
        _ = try await api.request(
            "contacts/requests/" + request["id"].text + "/accept", method: "POST", token: token)
        let direct = try await api.request(
            "conversations", method: "POST",
            body: [
                "kind": .string("direct"), "memberIds": .array([peer["user"]["id"]]),
                "requestId": .string(UUID().uuidString),
            ], token: token)
        let peerConversations = try await api.request("conversations", token: peer["token"].text)
        let peerAdmission =
            peerConversations["items"].list.first { $0["id"] == direct["id"] }?["sendAdmission"] ?? .null
        let media = try await api.upload(image, mimeType: "image/png", token: peer["token"].text)
        _ = try await api.request(
            "conversations/" + direct["id"].text + "/messages", method: "POST",
            body: [
                "clientMsgId": .string(UUID().uuidString), "type": .string("image"),
                "text": .string("Native image.png"), "attachmentId": media["id"],
                "restoreEpoch": .string("1"), "sendAdmission": peerAdmission,
            ], token: peer["token"].text)
        _ = try await api.request(
            "conversations", method: "POST",
            body: [
                "kind": .string("group"), "title": .string("Native picker group"),
                "memberIds": .array([peer["user"]["id"]]),
            ], token: token)
        let profile = UUID().uuidString
        let user = try await api.request("me", token: token)
        let bootstrap = try await api.request("bootstrap")
        try IMKeychain.write(token, key: profile + ":" + user["id"].text)
        UserDefaults.standard.set("https://127.0.0.1:8443", forKey: "instanceURL")
        UserDefaults.standard.set(profile, forKey: "instanceProfile")
        UserDefaults.standard.set(bootstrap["deploymentId"].text, forKey: "instanceDeployment")
        UserDefaults.standard.set("1", forKey: "epoch:" + profile)
        UserDefaults.standard.set(try JSONEncoder.make().encode(user), forKey: "user:" + profile)
        UserDefaults.standard.set(
            try IMIntegrationFixture.certificate().fingerprint, forKey: "instanceTrustFingerprint")
        let keys = [
            "instanceURL", "instanceProfile", "instanceDeployment", "instanceTrustFingerprint",
            "user:" + profile, "epoch:" + profile,
        ]
        let snapshot = Dictionary(
            uniqueKeysWithValues: keys.compactMap { key in
                UserDefaults.standard.object(forKey: key).map { (key, $0) }
            })
        UserDefaults.standard.set(snapshot, forKey: "ui-fixture:picker")
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
        try Data(contentsOf: image).write(
            to: documents.appendingPathComponent("JobsIM-Avatar.png"), options: .atomic)
        let certificate = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "IntegrationCA", withExtension: "pem"))
        try Data(contentsOf: certificate).write(
            to: documents.appendingPathComponent("JobsIM-CA.pem"), options: .atomic)
    }
}
