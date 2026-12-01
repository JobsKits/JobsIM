//
//  IMMessageListTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import Foundation
import GKNavigationBarSwift
import JobsByUIKit
import JobsIMCore
import JobsIMTransport
import UIKit
import XCTest

@testable import JobsIM

@MainActor
final class IMMessageListTests: XCTestCase {

    func testEmptyMessageHomeDoesNotOfferBatchEditing() {
        let home = IMConversationsVC()
        let navigation = UINavigationController.make(home)
        home.loadViewIfNeeded()
        XCTAssertTrue(navigation.topViewController === home)
        XCTAssertFalse(home.hasEditableConversations)
        XCTAssertNil(home.gk_navLeftBarButtonItem)
        home.setBatchEditing(true, animated: false)
        XCTAssertFalse(home.isBatchEditing)
        XCTAssertNil(home.gk_navLeftBarButtonItem)
    }

    func testConversationListShowsActualPreviewsAndClearsReusedPresence() {
        let cell = IMConversationCell(style: .default, reuseIdentifier: IMConversationCell.messageListReuseIdentifier)
        let direct: IMJSON = .object([
            "id": .string("friend-thread"), "kind": .string("direct"),
            "title": .string("Friend"), "username": .string("friend"),
        ])
        cell.configure(direct)
        XCTAssertEqual(cell.accessibilityLabel, "Friend")

        cell.configure(direct.setting("lastMessage", .string("direct")))
        XCTAssertEqual(cell.accessibilityLabel, "Friend, direct")
        cell.setContactPresence(false)
        XCTAssertEqual(cell.accessibilityValue, IMPresence.title(false))
        cell.prepareForReuse()
        XCTAssertNil(cell.accessibilityValue)

        let personal: IMJSON = .object(["signature": .string("My signature")])
        cell.configure(direct.setting("kind", .string("self")), avatarProfile: personal)
        XCTAssertEqual(cell.accessibilityLabel, "Friend, My signature")
    }

    func testGroupMentionPrefixColorsOnlyTheNoticeAndKeepsLatestPreview() throws {
        let cell = IMConversationCell(style: .default, reuseIdentifier: IMConversationCell.messageListReuseIdentifier)
        let message = "Latest group message"
        let prefix = "[" + IMStrings.text("conversationListMentionPrefix") + "]"
        let group: IMJSON = .object([
            "id": .string("group-thread"), "kind": .string("group"),
            "title": .string("Group"), "lastMessage": .string(message),
        ])
        cell.configure(group.setting("hasUnreadMention", .bool(true)), draft: "Unsent draft")
        XCTAssertEqual(cell.accessibilityLabel, "Group, " + prefix + " " + message)

        func labels(in view: UIView) -> [UILabel] {
            return (view as? UILabel).map { [$0] } ?? view.subviews.flatMap { labels(in: $0) }
        }
        let label = try XCTUnwrap(labels(in: cell).first { $0.text == prefix + " " + message })
        let preview = try XCTUnwrap(label.attributedText)
        let noticeColor = preview.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor
        let messageColor = preview.attribute(.foregroundColor, at: prefix.utf16.count + 1, effectiveRange: nil) as? UIColor
        XCTAssertEqual(noticeColor, UIColor.systemRed)
        XCTAssertEqual(messageColor, IMUI.secondary)

        cell.configure(group)
        XCTAssertEqual(cell.accessibilityLabel, "Group, " + message)
    }

    func testLegacyGroupTitleUsesCurrentMemberCountAndHonorsExplicitNames() {
        let legacy: IMJSON = .object([
            "id": .string("legacy-group"), "kind": .string("group"), "title": .string("群聊"),
            "memberIds": .array(["owner", "friend-a", "friend-b", "friend-b", ""].map(IMJSON.string)),
        ])
        let groupName = IMStrings.text("groupChats")
        XCTAssertEqual(legacy.groupDisplayTitle, groupName + "（3）")
        XCTAssertEqual(IMChatVC.displayTitle(conversation: legacy, members: [], currentUserID: "owner"),
                       groupName + "（3）")

        let updated = legacy.setting("usesDefaultTitle", .bool(true)).setting("memberCount", .number(42))
        XCTAssertEqual(updated.groupDisplayTitle, groupName + "（42）")
        XCTAssertEqual(updated.setting("memberCount", .number(1)).groupDisplayTitle, groupName + "（1）")

        let explicit = updated.setting("usesDefaultTitle", .bool(false))
        XCTAssertEqual(explicit.groupDisplayTitle, "群聊")
        XCTAssertEqual(explicit.setting("title", .string("Family")).groupDisplayTitle, "Family")
        XCTAssertNil(legacy.setting("kind", .string("direct")).groupDisplayTitle)
    }

    func testComposerMentionQueryFollowsUnicodeCaretAndRejectsCompletedTokens() throws {
        let prefix = "👋 @jo"
        let text = prefix + " more"
        let query = try XCTUnwrap(IMChatMentionDraft.query(in: text, caret: prefix.utf16.count))
        XCTAssertEqual(query.keyword, "jo")
        XCTAssertEqual(String(text[query.range]), "@jo")
        XCTAssertNil(IMChatMentionDraft.query(in: text, caret: text.utf16.count))
        let wide = "你好＠"
        XCTAssertEqual(IMChatMentionDraft.query(in: wide, caret: wide.utf16.count)?.keyword, "")
        XCTAssertNotNil(IMChatMentionDraft.restoreLegacy(userID: "member", token: "@jobs", in: "Hi @jobs, can you look?"))
        XCTAssertNil(IMChatMentionDraft.restoreLegacy(userID: "member", token: "@jobs", in: "Hi @jobs_2"))
        XCTAssertNil(IMChatMentionDraft.restoreLegacy(userID: "member", token: "@jobs", in: "@jobs @jobs"))
    }

    func testComposerMentionTracksOnlyTheSelectedOccurrenceDuringEdits() {
        let first = "👋 @jobs "
        let token = "@jobs"
        let occurrence = IMChatMentionDraft.Occurrence(userID: "member", token: token, location: first.utf16.count)
        let text = first + token
        XCTAssertTrue(occurrence.isValid(in: text))
        XCTAssertFalse(occurrence.isValid(in: text + "_2"))
        XCTAssertTrue(IMChatMentionDraft.afterEdit([occurrence], replacing: occurrence.range, with: "").isEmpty)
        XCTAssertTrue(IMChatMentionDraft.afterEdit([occurrence], replacing: occurrence.range, with: token).isEmpty)

        let editingBeforeMention = NSRange(location: 0, length: 2)
        let shifted = IMChatMentionDraft.afterEdit([occurrence], replacing: editingBeforeMention, with: "Hi")
        XCTAssertEqual(shifted, [occurrence])
        let deleteLeadingText = NSRange(location: 0, length: first.utf16.count)
        let retained = IMChatMentionDraft.afterEdit([occurrence], replacing: deleteLeadingText, with: "")
        XCTAssertEqual(retained.first?.location, 0)
        XCTAssertTrue(retained.first?.isValid(in: token) == true)
    }

    func testJobsNavigationRejectsASecondPushFromTheOriginalScreen() {
        let home = IMConversationsVC()
        let navigation = UINavigationController.make(home)
        let destination = IMListVC(kind: .saved)
        home.byIMPush(destination)
        home.byIMPush(IMListVC(kind: .saved))
        XCTAssertEqual(navigation.viewControllers.count, 2)
        XCTAssertTrue(navigation.topViewController === destination)
        destination.byIMPop(animated: false)
        XCTAssertEqual(navigation.viewControllers.count, 1)
        XCTAssertTrue(navigation.topViewController === home)
    }

    func testChatBubbleSizesTextAndMediaIndependently() {
        let cell = IMMessageCell(style: .default, reuseIdentifier: nil)
        let short: IMJSON = .object([
            "type": .string("text"),
            "text": .string("OK"),
            "createdAt": .string("2026-11-28T02:01:02.125Z"),
        ])
        let voice = short.setting("type", .string("audio"))
            .setting("id", .string("voice"))
            .setting("attachmentId", .string("attachment"))
        let long = short.setting("text", .string(String(repeating: "A long message needs wrapping. ", count: 12)))

        func measure(_ message: IMJSON) -> CGSize {
            let width: CGFloat = 360
            cell.configure(message, own: true, receipt: "✓")
            cell.frame = CGRect(x: 0, y: 0, width: width, height: 100)
            cell.layoutIfNeeded()
            let fitted = cell.contentView.systemLayoutSizeFitting(
                CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
                withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
            cell.frame.size.height = fitted.height
            cell.layoutIfNeeded()
            return cell.observableMessageView.bounds.size
        }

        let voiceSize = measure(voice)
        let shortSize = measure(short)
        let longSize = measure(long)
        XCTAssertLessThan(shortSize.width, voiceSize.width - 24)
        XCTAssertGreaterThan(longSize.width, shortSize.width + 24)
        XCTAssertGreaterThan(longSize.height, shortSize.height + 24)
    }

    func testRecallWindowUsesOriginalSendTimeAndClosesAtFiveMinutes() throws {
        let sent = "2026-11-28T02:01:02.125Z"
        let start = try XCTUnwrap(IMSyncProtocol.date(sent))
        let item: IMJSON = .object([
            "createdAt": .string(sent),
            "updatedAt": .string("2026-11-28T02:04:00Z"),
        ])
        XCTAssertEqual(IMMessageRecallWindow.remainingSeconds(for: item, at: start), 300)
        XCTAssertEqual(IMMessageRecallWindow.remainingSeconds(for: item, at: start.addingTimeInterval(1)), 299)
        XCTAssertEqual(IMMessageRecallWindow.remainingSeconds(for: item, at: start.addingTimeInterval(299.99)), 1)
        XCTAssertNil(IMMessageRecallWindow.remainingSeconds(for: item, at: start.addingTimeInterval(300)))
        XCTAssertNil(IMMessageRecallWindow.remainingSeconds(for: item, at: start.addingTimeInterval(301)))
        XCTAssertNil(IMMessageRecallWindow.remainingSeconds(for: .null, at: start))
    }

    func testChatTimestampFollowsTextAndSharesTheVoiceDurationRow() throws {
        let cell = IMMessageCell(style: .default, reuseIdentifier: nil)
        cell.frame = CGRect(x: 0, y: 0, width: 285, height: 230)
        let createdAt = "2026-11-29T08:09:43.000Z"
        let timestamp = IMMessageCell.messageTimestamp(createdAt)
        XCTAssertNotNil(timestamp.range(of: #"^[0-9]{2}:[0-9]{2}$"#, options: .regularExpression))

        func labels(in view: UIView) -> [UILabel] {
            guard !view.isHidden else { return [] }
            return (view as? UILabel).map { [$0] } ?? view.subviews.flatMap { labels(in: $0) }
        }

        let text = String(repeating: "消息正文 ", count: 8) + "最后一句"
        let message: IMJSON = .object([
            "id": .string("row"), "type": .string("text"), "text": .string(text), "createdAt": .string(createdAt),
        ])
        cell.configure(message, own: true, receipt: "✓✓")
        cell.layoutIfNeeded()
        let body = try XCTUnwrap(labels(in: cell).first { $0.attributedText?.string.hasPrefix(text) == true })
        XCTAssertEqual(body.attributedText?.string, text + "\u{00A0}\u{00A0}" + timestamp + "\u{00A0}\u{00A0}✓✓")
        XCTAssertGreaterThan(body.bounds.height, 24)
        let metadata = (body.accessibilityElements as? [UIAccessibilityElement])?.first {
            $0.accessibilityIdentifier == "message.metadata"
        }
        XCTAssertEqual(metadata?.accessibilityLabel, timestamp + "  ✓✓")

        let voice = message.setting("type", .string("audio")).setting("attachmentId", .string("media"))
        cell.configureForwardHistory(voice, own: false, sender: .null, day: nil, duration: 2)
        cell.layoutIfNeeded()
        let visibleLabels = labels(in: cell)
        let duration = try XCTUnwrap(visibleLabels.first { $0.accessibilityIdentifier == "message.voice.duration" })
        let voiceTimestamp = try XCTUnwrap(visibleLabels.first { $0.accessibilityIdentifier == "message.metadata" })
        XCTAssertEqual(duration.text, "0:02")
        XCTAssertEqual(voiceTimestamp.text, timestamp)
        let durationFrame = duration.convert(duration.bounds, to: cell)
        let timestampFrame = voiceTimestamp.convert(voiceTimestamp.bounds, to: cell)
        XCTAssertEqual(durationFrame.midY, timestampFrame.midY, accuracy: 1)
        XCTAssertGreaterThanOrEqual(timestampFrame.minX, durationFrame.maxX)
        if #available(iOS 17.0, *) {
            cell.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
            cell.layoutIfNeeded()
            XCTAssertEqual((duration.superview as? UIStackView)?.axis, .horizontal)
            XCTAssertEqual(voiceTimestamp.numberOfLines, 1)
            XCTAssertEqual(voiceTimestamp.text, timestamp)
            cell.traitOverrides.remove(UITraitPreferredContentSizeCategory.self)
        }

        let person = IMJSON.object(["id": .string("sender"), "username": .string("lin")])
        let card = message.setting("senderId", person["id"]).setting("contactCard", .bool(true))
        for cardText in ["林\n@lin", "林"] {
            cell.configure(card.setting("text", .string(cardText)), own: false, sender: person)
            cell.layoutIfNeeded()
            let lastLine = cardText.components(separatedBy: "\n").last ?? ""
            let value = lastLine + "\u{00A0}\u{00A0}" + timestamp
            XCTAssertTrue(labels(in: cell).contains { $0.attributedText?.string == value })
            XCTAssertFalse(labels(in: cell).contains { $0.accessibilityIdentifier == "message.metadata" })
        }
    }

    func testDefaultListEmptyButtonUsesEffectiveThemeForTitleAndTemplateImage() throws {
        let button = IMUI.defaultListEmptyButton()
        let configuration = try XCTUnwrap(button.configuration)
        let titleColor = try XCTUnwrap(configuration.baseForegroundColor)
        let light = UITraitCollection(userInterfaceStyle: .light)
        let dark = UITraitCollection(userInterfaceStyle: .dark)
        XCTAssertEqual(configuration.image?.renderingMode, .alwaysTemplate)
        XCTAssertEqual(titleColor.resolvedColor(with: dark), .white)
        XCTAssertEqual(button.tintColor.resolvedColor(with: dark), .white)
        XCTAssertEqual(titleColor.resolvedColor(with: light), IMUI.foreground.resolvedColor(with: light))
        XCTAssertNotEqual(IMUI.secondary.resolvedColor(with: dark), IMUI.background.resolvedColor(with: dark))
    }

    func testConnectionRetryIsOneActionUnderTheMessagesTitle() throws {
        let controller = IMConversationsVC()
        controller.loadViewIfNeeded()
        controller.view.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        let subtitle = try XCTUnwrap(controller.messageListSubtitle as? UIStackView)
        let status = try XCTUnwrap(subtitle.arrangedSubviews.first as? UILabel)
        let retry = try XCTUnwrap(subtitle.arrangedSubviews.last as? UIButton)
        XCTAssertEqual(retry.accessibilityIdentifier, "messages.retryConnection")

        controller.renderConnectionStatus(.failed)
        controller.view.layoutIfNeeded()
        XCTAssertFalse(subtitle.isHidden)
        XCTAssertFalse(retry.isHidden)
        XCTAssertEqual(retry.currentTitle, IMStrings.text("messagesConnectionRetry"))
        XCTAssertTrue(status.isHidden)
        XCTAssertGreaterThanOrEqual(retry.bounds.height, 43.5)
        XCTAssertGreaterThanOrEqual(subtitle.convert(subtitle.bounds, to: controller.view).minY,
                                    controller.gk_navigationBar.frame.maxY)
        controller.renderConnectionStatus(.connecting)
        XCTAssertTrue(retry.isHidden)
        XCTAssertFalse(status.isHidden)
        controller.renderConnectionStatus(.connected)
        XCTAssertTrue(subtitle.isHidden)
    }

    func testDeviceHistoryCutoffUsesMessageCreationAndOriginalClientID() {
        let cutoff: IMJSON = .object([
            "creationEpoch": .string("1"),
            "creationSequence": .string("9007199254740993"),
            "createdAt": .string("2026-11-26T12:00:00Z"),
            "clientIDs": .array([.string("accepted-after-clear")]),
        ])
        let editedBeforeClear: IMJSON = .object([
            "creationEpoch": .string("1"),
            "creationSequence": .string("9007199254740992"),
            "sequence": .string("9007199254740995"),
            "version": .string("2"),
        ])
        let nextMessage: IMJSON = .object([
            "creationEpoch": .string("1"),
            "creationSequence": .string("9007199254740994"),
        ])
        let acknowledged = nextMessage.setting("clientMsgId", .string("accepted-after-clear"))
        let restored = nextMessage.setting("creationEpoch", .string("2")).setting("creationSequence", .string("1"))
        XCTAssertFalse(IMChatHistoryCutoff.includes(editedBeforeClear, after: cutoff))
        XCTAssertTrue(IMChatHistoryCutoff.includes(nextMessage, after: cutoff))
        XCTAssertFalse(IMChatHistoryCutoff.includes(acknowledged, after: cutoff))
        XCTAssertTrue(IMChatHistoryCutoff.includes(restored, after: cutoff))
    }

    private func client() throws -> IMAPIClient {
        let original = try IMIntegrationFixture.certificate()
        let certificate = try IMInstanceCertificate(
            address: "https://127.0.0.1:20443", certificate: original.certificateDER,
            verifiedFingerprint: original.fingerprint)
        try IMTrustStore.shared.save(certificate)
        return IMAPIClient(
            baseURL: URL(string: certificate.address + "/api/")!, certificate: certificate)
    }

    private func install(_ api: IMAPIClient, account: IMJSON, descriptor: IMJSON) -> () -> Void {
        let session = IMSession.shared
        let old = (
            session.profile, session.user, session.token, session.demo, session.api, session.restoreEpoch,
            session.changed, session.baseURL, session.deployment
        )
        IMSyncCoordinator.shared.stop()
        session.changed = nil
        session.profile = UUID().uuidString
        session.user = account["user"]
        session.token = account["token"].text
        session.demo = false
        session.api = api
        session.baseURL = URL(string: "https://127.0.0.1:20443")
        session.deployment = descriptor["deploymentId"].text
        session.restoreEpoch = descriptor["restoreEpoch"].text
        return {
            session.profile = old.0
            session.user = old.1
            session.token = old.2
            session.demo = old.3
            session.api = old.4
            session.restoreEpoch = old.5
            session.changed = old.6
            session.baseURL = old.7
            session.deployment = old.8
            IMSyncCoordinator.shared.start()
        }
    }

    func testPageRejectsMalformedOrRepeatedIdentities() throws {
        XCTAssertThrowsError(try IMMessagePage(.object(["items": .array([])])))
        XCTAssertThrowsError(
            try IMMessagePage(
                .object([
                    "items": .array([]), "cursor": .string("opaque"), "hasMore": .bool(true),
                ])))
        let item = IMJSON.object(["id": .string("9007199254740993123")])
        XCTAssertThrowsError(
            try IMMessagePage(
                .object([
                    "items": .array([item, item]), "cursor": .string("opaque"), "hasMore": .bool(false),
                ])))
        let page = try IMMessagePage(
            .object([
                "items": .array([item]), "cursor": .string("opaque.signed"), "hasMore": .bool(false),
            ]))
        XCTAssertEqual(page.items.first?["id"].text, "9007199254740993123")
        XCTAssertEqual(page.cursor, "opaque.signed")
    }

    func testInputPlaceholderContrastInBothThemes() throws {
        let field = IMUI.field("Readable placeholder")
        let attributes = try XCTUnwrap(field.attributedPlaceholder?.attributes(at: 0, effectiveRange: nil))
        let foreground = try XCTUnwrap(attributes[.foregroundColor] as? UIColor)
        func luminance(_ color: UIColor) -> Double {
            var red: CGFloat = 0
            var green: CGFloat = 0
            var blue: CGFloat = 0
            var alpha: CGFloat = 0
            XCTAssertTrue(color.getRed(&red, green: &green, blue: &blue, alpha: &alpha))
            XCTAssertEqual(alpha, 1, accuracy: 0.001)
            let values = [red, green, blue].map { value -> Double in
                let component = Double(value)
                return component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * values[0] + 0.7152 * values[1] + 0.0722 * values[2]
        }
        for style in [UIUserInterfaceStyle.light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            let a = luminance(foreground.resolvedColor(with: traits))
            let b = luminance(IMUI.panel.resolvedColor(with: traits))
            XCTAssertGreaterThanOrEqual((max(a, b) + 0.05) / (min(a, b) + 0.05), 4.5)
        }
    }

    func testHTTPSFavoritesPaginationAndCurrentSourceACL() async throws {
        let api = try client()
        let descriptor = try await api.request("bootstrap")
        let a = try await IMIntegrationFixture.register(api)
        let b = try await IMIntegrationFixture.register(api)
        let at = a["token"].text
        let bt = b["token"].text
        let restore = install(api, account: a, descriptor: descriptor)
        defer { restore() }
        do {
            let request = try await api.request(
                "contacts/requests", method: "POST",
                body: ["userId": b["user"]["id"], "requestId": .string(UUID().uuidString)], token: at)
            _ = try await api.request(
                "contacts/requests/" + request["id"].text + "/accept", method: "POST", token: bt)
            let conversation = try await api.request(
                "conversations", method: "POST",
                body: [
                    "kind": .string("group"), "title": .string("Native list source"),
                    "memberIds": .array([b["user"]["id"]]),
                ], token: at)
            var originals: [IMJSON] = []
            for number in 0..<3 {
                let message = try await api.request(
                    "conversations/" + conversation["id"].text + "/messages", method: "POST",
                    body: [
                        "clientMsgId": .string(UUID().uuidString), "type": .string("text"),
                        "text": .string("Native source " + String(number)),
                        "restoreEpoch": descriptor["restoreEpoch"],
                        "sendAdmission": conversation["sendAdmission"],
                    ], token: at)
                originals.append(message)
                _ = try await api.request(
                    "messages/" + message["id"].text + "/favorite", method: "PUT", token: at)
            }
            let service = IMMessageListService()
            let first = try await service.page(favorites: true, limit: 2)
            XCTAssertEqual(first.items.count, 2)
            XCTAssertTrue(first.hasMore)
            let second = try await service.page(favorites: true, cursor: first.cursor, limit: 2)
            XCTAssertEqual(second.items.count, 1)
            XCTAssertFalse(second.hasMore)
            XCTAssertEqual(Set((first.items + second.items).map { $0["id"].text }).count, 3)
            let located = try await service.locate(originals[0])
            XCTAssertEqual(located.message["id"], originals[0]["id"])
            XCTAssertEqual(located.conversation["kind"].text, "group")
            let source = originals[0]
            _ = try await api.request(
                "messages/" + source["id"].text + "/favorite", method: "PUT", token: bt)
            let members = try await api.request(
                "conversations/" + conversation["id"].text + "/members", token: at)
            let generation = try XCTUnwrap(
                members["items"].list.first { $0["id"] == b["user"]["id"] }?["membershipGeneration"].text)
            _ = try await api.request(
                "conversations/" + conversation["id"].text + "/members/" + b["user"]["id"].text
                    + "?membershipGeneration=" + generation, method: "DELETE", token: at)
            IMSession.shared.user = b["user"]
            IMSession.shared.token = bt
            let inaccessible = try await service.page(favorites: true)
            XCTAssertTrue(inaccessible.items.isEmpty)
            do {
                _ = try await service.locate(source)
                XCTFail("A removed member located a former cloud source")
            } catch let error as IMAPIError {
                XCTAssertEqual(error.status, 403)
            }
        } catch {
            _ = try? await api.request("auth/logout", method: "POST", token: at)
            _ = try? await api.request("auth/logout", method: "POST", token: bt)
            throw error
        }
        _ = try? await api.request("auth/logout", method: "POST", token: at)
        _ = try? await api.request("auth/logout", method: "POST", token: bt)
    }

    func testFrozenOriginalLookupCannotCreateWithStillValidAdmission() async throws {
        let api = try client()
        let descriptor = try await api.request("bootstrap")
        let account = try await IMIntegrationFixture.register(api)
        let token = account["token"].text
        let restore = install(api, account: account, descriptor: descriptor)
        defer { restore() }
        do {
            let conversation = try await api.request(
                "conversations", method: "POST", body: ["kind": .string("self")], token: token)
            let id = UUID().uuidString
            let wire: [String: IMJSON] = [
                "clientMsgId": .string(id), "type": .string("text"),
                "text": .string("Frozen before a revocation request could reach server"),
                "restoreEpoch": descriptor["restoreEpoch"], "sendAdmission": conversation["sendAdmission"],
            ]
            let original = IMJSON.object(wire).setting("id", .string(id)).setting(
                "conversationId", conversation["id"]
            ).setting("status", .string("queued"))
            let session = IMSession.shared
            let namespace = session.namespace
            try session.store.enqueue(
                original, conversation: conversation["id"].text, namespace: namespace)
            try session.store.freezeOutbox(
                clientID: id, conversation: conversation["id"].text, namespace: namespace,
                reason: "membership_changed")
            do {
                try await session.reconcileOriginalMessage(id)
                XCTFail("Read-only lookup created a missing message")
            } catch let error as IMAPIError {
                XCTAssertEqual(error.status, 404)
                XCTAssertEqual(error.code, "MESSAGE_RESULT_NOT_FOUND")
            }
            let history = try await api.request(
                "conversations/" + conversation["id"].text + "/messages?after=0", token: token)
            XCTAssertFalse(history["items"].list.contains { $0["clientMsgId"].text == id })
            XCTAssertEqual(try session.store.originalOutbox(clientID: id, namespace: namespace), original)
            let accepted = try await api.request(
                "conversations/" + conversation["id"].text + "/messages", method: "POST", body: wire,
                token: token)
            try await session.reconcileOriginalMessage(id)
            XCTAssertNil(try session.store.originalOutbox(clientID: id, namespace: namespace))
            XCTAssertTrue(
                try session.store.list("messages:" + conversation["id"].text, namespace: namespace).contains {
                    $0["id"] == accepted["id"]
                })
        } catch {
            _ = try? await api.request("auth/logout", method: "POST", token: token)
            throw error
        }
        _ = try? await api.request("auth/logout", method: "POST", token: token)
    }

    func testPrepareSavedSearchUIFixture() async throws {
        let api = try client()
        let descriptor = try await api.request("bootstrap")
        let account = try await IMIntegrationFixture.register(api)
        let token = account["token"].text
        let suffix = String(UUID().uuidString.prefix(8))
        let conversation = try await api.request(
            "conversations", method: "POST",
            body: ["kind": .string("group"), "title": .string("Native paged source " + suffix)],
            token: token)
        let sourceText = "Native selected source " + suffix
        var selected: IMJSON = .null
        for number in 0..<55 {
            let message = try await api.request(
                "conversations/" + conversation["id"].text + "/messages", method: "POST",
                body: [
                    "clientMsgId": .string(UUID().uuidString), "type": .string("text"),
                    "text": .string(number == 0 ? sourceText : "Native saved note " + String(number)),
                    "restoreEpoch": descriptor["restoreEpoch"],
                    "sendAdmission": conversation["sendAdmission"],
                ], token: token)
            _ = try await api.request(
                "messages/" + message["id"].text + "/favorite", method: "PUT", token: token)
            if number == 0 { selected = message }
        }
        for number in 0..<101 {
            _ = try await api.request(
                "conversations", method: "POST",
                body: ["kind": .string("group"), "title": .string("Other native scope " + String(number))],
                token: token)
        }
        let profile = UUID().uuidString
        try IMKeychain.write(token, key: profile + ":" + account["user"]["id"].text)
        let snapshot: [String: Any] = [
            "instanceURL": "https://127.0.0.1:20443", "instanceProfile": profile,
            "instanceDeployment": descriptor["deploymentId"].text,
            "instanceTrustFingerprint": try IMIntegrationFixture.certificate().fingerprint,
            "user:" + profile: try JSONEncoder.make().encode(account["user"]),
            "epoch:" + profile: descriptor["restoreEpoch"].text,
        ]
        UserDefaults.standard.set(snapshot, forKey: "ui-fixture:saved-search")
        UserDefaults.standard.set(sourceText, forKey: "ui-source-text")
        UserDefaults.standard.set(selected["id"].text, forKey: "ui-source-id")
        XCTAssertFalse(selected["id"].text.isEmpty)
    }

    func testStructuredMentionIntentAndRoleRejectionRemainFrozen() async throws {
        let api = try client()
        let descriptor = try await api.request("bootstrap")
        let a = try await IMIntegrationFixture.register(api)
        let b = try await IMIntegrationFixture.register(api)
        let at = a["token"].text
        let bt = b["token"].text
        let restore = install(api, account: a, descriptor: descriptor)
        defer { restore() }
        do {
            let request = try await api.request(
                "contacts/requests", method: "POST",
                body: ["userId": b["user"]["id"], "requestId": .string(UUID().uuidString)], token: at)
            _ = try await api.request(
                "contacts/requests/" + request["id"].text + "/accept", method: "POST", token: bt)
            let group = try await api.request(
                "conversations", method: "POST",
                body: [
                    "kind": .string("group"), "title": .string("Native structured mention scope"),
                    "memberIds": .array([b["user"]["id"]]),
                ], token: at)
            let conversation = group["id"].text
            let session = IMSession.shared
            try session.store.save([group], collection: "conversations", namespace: session.namespace)
            let id = UUID().uuidString
            try await session.send(
                "Structured native mention", conversation: conversation, clientID: id,
                mentionedUserIDs: [b["user"]["id"].text])
            let history = try await api.request(
                "conversations/" + conversation + "/messages?after=0", token: bt)
            let selected = try XCTUnwrap(history["items"].list.first { $0["clientMsgId"].text == id })
            XCTAssertEqual(selected["mentionedUserIds"].list.map { $0.text }, [b["user"]["id"].text])
            XCTAssertEqual(selected["mentionedMe"], .bool(true))
            let plainID = UUID().uuidString
            try await session.send("@all is plain user text", conversation: conversation, clientID: plainID)
            let plainHistory = try await api.request(
                "conversations/" + conversation + "/messages?after=0", token: bt)
            let plain = try XCTUnwrap(plainHistory["items"].list.first { $0["clientMsgId"].text == plainID })
            XCTAssertNotEqual(plain["mentionedMe"], .bool(true))
            _ = try await api.request(
                "conversations/" + conversation, method: "PATCH", body: ["ownerId": b["user"]["id"]],
                token: at)
            _ = try await IMMessageListService().conversation(conversation)
            let forbiddenID = UUID().uuidString
            do {
                try await session.send(
                    "Original all-mention without current role", conversation: conversation,
                    clientID: forbiddenID, mentionAll: true)
                XCTFail("A former owner mentioned all")
            } catch let error as IMAPIError { XCTAssertEqual(error.code, "MENTION_ALL_FORBIDDEN") }
            let original = try XCTUnwrap(
                session.store.originalOutbox(clientID: forbiddenID, namespace: session.namespace))
            let local = try session.store.list("messages:" + conversation, namespace: session.namespace).first
            { $0["clientMsgId"].text == forbiddenID }
            XCTAssertEqual(local?["status"].text, "frozen")
            _ = try await api.request(
                "conversations/" + conversation, method: "PATCH", body: ["ownerId": a["user"]["id"]],
                token: bt)
            _ = try await IMMessageListService().conversation(conversation)
            await session.flushPending()
            XCTAssertEqual(
                try session.store.originalOutbox(clientID: forbiddenID, namespace: session.namespace),
                original)
            let current = try await api.request(
                "conversations/" + conversation + "/messages?after=0", token: bt)
            XCTAssertFalse(current["items"].list.contains { $0["clientMsgId"].text == forbiddenID })
        } catch {
            _ = try? await api.request("auth/logout", method: "POST", token: at)
            _ = try? await api.request("auth/logout", method: "POST", token: bt)
            throw error
        }
        _ = try? await api.request("auth/logout", method: "POST", token: at)
        _ = try? await api.request("auth/logout", method: "POST", token: bt)
    }

    func testAnnouncementLostResultUsesOnlyOriginalLookupAndContentVersion() async throws {
        let api = try client()
        let descriptor = try await api.request("bootstrap")
        let account = try await IMIntegrationFixture.register(api)
        let token = account["token"].text
        let restore = install(api, account: account, descriptor: descriptor)
        defer { restore() }
        do {
            let group = try await api.request(
                "conversations", method: "POST",
                body: ["kind": .string("group"), "title": .string("Native announcement protocol")],
                token: token)
            let conversation = group["id"].text
            let source = try await api.request(
                "conversations/" + conversation + "/messages", method: "POST",
                body: [
                    "clientMsgId": .string(UUID().uuidString), "type": .string("text"),
                    "text": .string("Authoritative native announcement source"),
                    "restoreEpoch": descriptor["restoreEpoch"], "sendAdmission": group["sendAdmission"],
                ], token: token)
            var puts = 0
            let writer = IMAnnouncementService(request: { path, method, body in
                if method == "PUT" {
                    puts += 1
                    let pending = try XCTUnwrap(IMAnnouncementService().pending(conversation))
                    XCTAssertEqual(pending["payload"], .object(body))
                    XCTAssertEqual(body["roleGeneration"], group["roleGeneration"])
                    _ = try await api.request(path, method: method, body: body, token: token)
                    throw IMAPIError(
                        status: 0, code: "TRANSPORT_UNKNOWN", message: "Controlled response loss")
                }
                return try await api.request(path, method: method, body: body, token: token)
            })
            do {
                _ = try await writer.publish(source)
                XCTFail("Controlled missing response was treated as confirmed")
            } catch let error as IMAPIError { XCTAssertEqual(error.code, "TRANSPORT_UNKNOWN") }
            let operation = try XCTUnwrap(writer.pending(conversation))
            let resumed = IMAnnouncementService()
            let original = try await resumed.checkOriginal(conversation)
            XCTAssertEqual(original["operationId"], operation["id"])
            XCTAssertEqual(puts, 1)
            var live = try await resumed.load(conversation)
            XCTAssertEqual(live["version"].text, "1")
            XCTAssertEqual(live["state"].text, "active")
            _ = try await api.request(
                "messages/" + source["id"].text + "/favorite", method: "PUT", token: token)
            live = try await resumed.load(conversation)
            XCTAssertEqual(live["state"].text, "active")
            let current = try await api.request("messages/" + source["id"].text, token: token)
            _ = try await api.request(
                "messages/" + source["id"].text, method: "PATCH",
                body: [
                    "text": .string("New source content"), "expectedVersion": current["version"],
                    "requestId": .string(UUID().uuidString),
                ], token: token)
            live = try await resumed.load(conversation)
            XCTAssertEqual(live["state"].text, "unavailable")
            XCTAssertTrue(live["message"].fields.isEmpty)
            _ = try await resumed.clear(conversation, expectedVersion: live["version"].text)
            let empty = try await resumed.load(conversation)
            XCTAssertEqual(empty["state"].text, "empty")
            let record = try XCTUnwrap(
                IMSession.shared.store.list(
                    "announcement-operations:" + conversation, namespace: IMSession.shared.namespace
                ).first)
            XCTAssertNil(record["payload"].fields["text"])
            XCTAssertNil(record.fields["message"])
        } catch {
            _ = try? await api.request("auth/logout", method: "POST", token: token)
            throw error
        }
        _ = try? await api.request("auth/logout", method: "POST", token: token)
    }

    func testPrepareMentionAnnouncementUIFixture() async throws {
        let api = try client()
        let descriptor = try await api.request("bootstrap")
        let a = try await IMIntegrationFixture.register(api)
        let b = try await IMIntegrationFixture.register(api)
        let at = a["token"].text
        let bt = b["token"].text
        _ = try await api.request(
            "me", method: "PATCH", body: ["displayName": .string("Native mention peer")], token: bt)
        let request = try await api.request(
            "contacts/requests", method: "POST",
            body: ["userId": b["user"]["id"], "requestId": .string(UUID().uuidString)], token: at)
        _ = try await api.request(
            "contacts/requests/" + request["id"].text + "/accept", method: "POST", token: bt)
        let group = try await api.request(
            "conversations", method: "POST",
            body: [
                "kind": .string("group"), "title": .string("Native interactions"),
                "memberIds": .array([b["user"]["id"]]),
            ], token: at)
        let source = try await api.request(
            "conversations/" + group["id"].text + "/messages", method: "POST",
            body: [
                "clientMsgId": .string(UUID().uuidString), "type": .string("text"),
                "text": .string("Native announcement source"), "restoreEpoch": descriptor["restoreEpoch"],
                "sendAdmission": group["sendAdmission"],
            ], token: at)
        let restore = install(api, account: a, descriptor: descriptor)
        defer { restore() }
        let session = IMSession.shared
        let writer = IMAnnouncementService(request: { path, method, body in
            let result = try await api.request(path, method: method, body: body, token: at)
            if method == "PUT" {
                throw IMAPIError(
                    status: 0, code: "TRANSPORT_UNKNOWN", message: "Controlled native fixture response loss")
            }
            return result
        })
        do {
            _ = try await writer.publish(source)
            XCTFail("Expected response loss")
        } catch let error as IMAPIError { XCTAssertEqual(error.code, "TRANSPORT_UNKNOWN") }
        let profile = session.profile
        try IMKeychain.write(at, key: profile + ":" + a["user"]["id"].text)
        try IMKeychain.write(bt, key: "interaction-peer:" + profile)
        UserDefaults.standard.set(
            [
                "instanceURL": "https://127.0.0.1:20443", "instanceProfile": profile,
                "instanceDeployment": descriptor["deploymentId"].text,
                "instanceTrustFingerprint": try IMIntegrationFixture.certificate().fingerprint,
                "user:" + profile: try JSONEncoder.make().encode(a["user"]),
                "epoch:" + profile: descriptor["restoreEpoch"].text,
            ] as [String: Any], forKey: "ui-fixture:interactions")
        UserDefaults.standard.set(profile, forKey: "ui-interaction-profile")
        UserDefaults.standard.set(group["id"].text, forKey: "ui-interaction-conversation")
        XCTAssertNotNil(try writer.pending(group["id"].text))
    }

    func testVerifyNativeInteractionUIAcceptedOnServer() async throws {
        let profile = try XCTUnwrap(UserDefaults.standard.string(forKey: "ui-interaction-profile"))
        let conversation = try XCTUnwrap(UserDefaults.standard.string(forKey: "ui-interaction-conversation"))
        let token = try XCTUnwrap(IMKeychain.read("interaction-peer:" + profile))
        let api = try client()
        do {
            let history = try await api.request(
                "conversations/" + conversation + "/messages?after=0", token: token)
            let selected = try XCTUnwrap(
                history["items"].list.first { $0["text"].text == "Native structured UI mention" })
            let all = try XCTUnwrap(
                history["items"].list.first { $0["text"].text == "Native all UI mention" })
            XCTAssertEqual(selected["mentionedMe"], .bool(true))
            XCTAssertEqual(all["mentionedMe"], .bool(true))
            XCTAssertEqual(all["mentionAll"], .bool(true))
            let announcement = try await api.request(
                "conversations/" + conversation + "/announcement", token: token)
            XCTAssertEqual(announcement["state"].text, "empty")
            XCTAssertEqual(announcement["version"].text, "3")
        } catch {
            _ = try? await api.request("auth/logout", method: "POST", token: token)
            try? IMKeychain.write(nil, key: "interaction-peer:" + profile)
            throw error
        }
        _ = try? await api.request("auth/logout", method: "POST", token: token)
        try IMKeychain.write(nil, key: "interaction-peer:" + profile)
    }
}
