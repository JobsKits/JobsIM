//
//  IMMessageListTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import UIKit
import XCTest
import Foundation
import GKNavigationBarSwift  // 自定义导航栏与页面转场
@testable import JobsIM      // JobsIM 应用测试入口
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsIMStorage         // 即时通讯本地存储
import JobsIMTransport       // 即时通讯请求与实例信任

@MainActor
final class IMMessageListTests: XCTestCase {

    func testRealGroupCreationProjectsAndSendsBeforeReturningToContacts() async throws {
        let api = try await IMIntegrationFixture.sealedClient()
        let (_, creator) = try await IMIntegrationFixture.participant(api,
                                                                     test: self)
        let (_, one) = try await IMIntegrationFixture.participant(api,
                                                                 test: self)
        let (_, two) = try await IMIntegrationFixture.participant(api,
                                                                 test: self)
        let accounts = [creator,
                        one,
                        two]
        defer {
            for account in accounts {
                account.stopAuthoritativeSync()
            }
        }
        for follower in [one,
                         two] {
            let request = try await creator.action("contacts/requests",
                                                   body: ["userId": follower.user["id"], "requestId": .string(UUID().uuidString)])
            _ = try await follower.action("contacts/requests/" + request["id"].text + "/accept")
        }
        let known = await creator.synchronizeAuthoritatively()
        XCTAssertTrue(known,
                      creator.lastError ?? "Existing authority did not initialize")
        let contacts = await creator.contactsSnapshot(synchronize: false)
        XCTAssertEqual(contacts.count,
                       2)

        let group = try await IMCreateGroupService(session: creator).create(inviting: Set(contacts.map {
            $0["id"].text
        }),
                                                                            contacts: contacts,
                                                                            namespace: creator.namespace,
                                                                            family: creator.currentCredentialPair?.familyID)
        let id = group["id"].text
        XCTAssertEqual(group["memberCount"].text,
                       "3")
        XCTAssertFalse(group["sendAdmission"].text.isEmpty)
        XCTAssertTrue(creator.cachedConversationSnapshot().contains {
            $0["id"].text == id
        },
                      creator.lastError ?? "New group missing from cached projection")

        let selectedID = UUID().uuidString
        let firstMessage = "Created group immediately sends"
        let admission = try await creator.resolveSendAdmission(id)
        creator.activeConversation = id
        defer {
            creator.activeConversation = nil
        }
        var projected: [IMJSON] = []
        var queueState = "未收到入队回调"
        try await creator.send(firstMessage,
                               conversation: id,
                               admission: admission,
                               clientID: selectedID,
                               didEnqueue: {
                                   // 新群同步尚未收口时，聊天页也会合并本页刚提交的原单。
                                   do {
                                       let namespace = creator.namespace
                                       let state = try creator.store.syncStateIfPresent(namespace: namespace)
                                       let rows = try creator.store.submittedMessages([selectedID],
                                                                                      conversation: id,
                                                                                      namespace: namespace)
                                       let room = try creator.store.record(id,
                                                                           collection: "conversations",
                                                                           namespace: namespace)
                                       queueState = [
                                           "restriction=" + (state?["restriction"].text ?? "none"),
                                           "catchingUp=" + (state?["catchingUp"].text ?? "none"),
                                           "room=" + String(room != nil),
                                           "queued=" + String(rows.count),
                                           "maySubmit=" + String(creator.maySubmitAfterSync)
                                       ].joined(separator: ", ")
                                       XCTAssertEqual(rows.count,
                                                      1)
                                       XCTAssertTrue(rows.first?["text"].text.hasPrefix("JIM1.") == true)
                                   } catch {
                                       XCTFail("读取新群首条入队原件失败 " + error.localizedDescription)
                                   }
                                   let submitted = creator.currentComposerMessages(id,
                                                                                   submitted: [selectedID])
                                   let timeline = IMChatVC.mergeComposerMessages(creator.cachedMessages(id),
                                                                                 outgoing: submitted)
                                   projected = timeline.filter {
                                       $0["clientMsgId"].text == selectedID
                                   }
                               })
        XCTAssertEqual(projected.count,
                       1,
                       "首条消息在活动聊天页必须只出现一次，" + queueState)
        XCTAssertEqual(projected.first?["status"].text,
                       "queued")
        XCTAssertEqual(projected.first?["senderId"],
                       creator.user["id"])
        for account in accounts {
            let conversations = await account.conversationSnapshot()
            XCTAssertEqual(conversations.filter {
                $0["kind"] == .string("group")
            }.map {
                $0["id"].text
            },
                           [id],
                           account.lastError ?? "Group missing for active member")
            try account.store.syncRestrict(namespace: account.namespace,
                                           reason: "FIXTURE_PENDING_SYNC",
                                           resetSnapshot: true)
            XCTAssertFalse(account.permitsCachedHistory(in: account.namespace))
            let liveGroups = await account.refreshGroups()
            XCTAssertEqual(liveGroups.map {
                $0["id"].text
            },
                           [id])
            let history = try await account.action("conversations/" + id + "/messages?tail=true",
                                                   method: "GET")
            let matches = history["items"].list.filter {
                $0["clientMsgId"].text == selectedID
            }
            XCTAssertEqual(matches.count,
                           1)
            try await IMIntegrationFixture.assertSealed(try XCTUnwrap(matches.first),
                                                        session: account,
                                                        expected: firstMessage)
        }
    }

    func testContactsTitleShiftsLeftAfterHeaderSearchScrollsOffscreen() throws {
        let page = IMContactsVC()
        let navigation = UINavigationController.make(page)
        let window = UIWindow(frame: CGRect(x: 0,
                                            y: 0,
                                            width: 320,
                                            height: 680))
        window.rootViewController = navigation
        window.isHidden = false
        defer {
            window.isHidden = true
        }
        let animationWasEnabled = UIView.areAnimationsEnabled
        UIView.setAnimationsEnabled(false)
        defer {
            UIView.setAnimationsEnabled(animationWasEnabled)
        }
        page.loadViewIfNeeded()
        window.layoutIfNeeded()

        func descendants(_ view: UIView) -> [UIView] {
            return [view] + view.subviews.flatMap(descendants)
        }
        let table = try XCTUnwrap(descendants(page.view).first {
            $0.accessibilityIdentifier == "contacts.list"
        } as? UITableView)
        let heading = try XCTUnwrap(descendants(page.view).compactMap {
            $0 as? UILabel
        }
            .first {
                $0.text == page.screenTitle && $0.accessibilityTraits.contains(.header)
            })
        let cluster = try XCTUnwrap(heading.superview)
        let initialBounds = cluster.convert(cluster.bounds,
                                            to: window)
        let titleWidth = heading.bounds.width
        table.tableFooterView = UIView(frame: CGRect(x: 0,
                                                     y: 0,
                                                     width: 320,
                                                     height: 700))
        table.layoutIfNeeded()
        table.setContentOffset(CGPoint(x: 0,
                                       y: 100),
                               animated: false)
        page.view.layoutIfNeeded()

        let search = try XCTUnwrap(descendants(page.view).first {
            $0.accessibilityIdentifier == "contacts.navigationSearch"
        })
        let raisedBounds = cluster.convert(cluster.bounds,
                                           to: window)
        XCTAssertTrue(search.isUserInteractionEnabled)
        XCTAssertLessThan(raisedBounds.midX,
                          initialBounds.midX)
        XCTAssertLessThan(raisedBounds.maxX,
                          search.convert(search.bounds,
                                         to: window).minX)
        XCTAssertEqual(titleWidth,
                       heading.bounds.width,
                       accuracy: 1)

        table.setContentOffset(CGPoint(x: 0,
                                       y: -table.adjustedContentInset.top),
                               animated: false)
        page.view.layoutIfNeeded()
        XCTAssertNil(search.superview)
        XCTAssertEqual(initialBounds.midX,
                       cluster.convert(cluster.bounds,
                                       to: window).midX,
                       accuracy: 1)
    }

    func testContactRequestBadgesCountDistinctPendingRequesters() {
        let account = "recipient"
        let user: IMJSON = .object(["id": .string(account)])
        let namespace = IMNamespace(profile: UUID().uuidString,
                                    account: account,
                                    demo: true)
        func request(
            _ id: String,
            requester: String,
            recipient: String = account,
            state: String = "pending"
        ) -> IMJSON {
            return .object([
                "id": .string(id),
                "requesterId": .string(requester),
                "recipientId": .string(recipient),
                "state": .string(state),
            ])
        }
        let first = request("first",
                            requester: "alice")
        let second = request("second",
                             requester: "ALICE")
        let other = request("other",
                            requester: "bob")
        let previous = request("previous",
                               requester: "carol",
                               state: "accepted")
        let outgoing = request("outgoing",
                               requester: account,
                               recipient: "carol")
        let rows = [first,
                    second,
                    other,
                    previous,
                    outgoing]
        XCTAssertEqual(IMContactRequestsVC.pendingRequesterCount(rows,
                                                                 user: user,
                                                                 namespace: namespace),
                       2)
        XCTAssertEqual(IMContactRequestsVC.incoming(rows,
                                                    user: user,
                                                    namespace: namespace,
                                                    scope: .pending).count,
                       3)
        XCTAssertEqual(IMContactRequestsVC.pendingRequesterCount(Array(rows.dropFirst()),
                                                                 user: user,
                                                                 namespace: namespace),
                       2)
        XCTAssertEqual(IMContactRequestsVC.pendingRequesterCount([previous,
                                                                  outgoing],
                                                                 user: user,
                                                                 namespace: namespace),
                       0)
    }

    func testChatWindowAppendsWithoutRebindingAndKeepsReadingOffset() async throws {
        let session = IMSession.shared
        let previous = (session.demo, session.user, session.activeConversation)
        session.demo = true
        session.user = .object(["id": .string(UUID().uuidString)])
        let namespace = session.namespace
        let id = UUID().uuidString
        let room = IMJSON.object(["id": .string(id), "kind": .string("direct"), "title": .string("Test")])
        defer {
            try? session.store.replace([],
                                       collection: "messages:" + id,
                                       namespace: namespace)
            try? session.store.remove(id,
                                      collection: "conversations",
                                      namespace: namespace)
            session.user = previous.1
            session.demo = previous.0
            session.activeConversation = previous.2
        }
        func messages(_ range: ClosedRange<Int>) -> [IMJSON] {
            return range.map { index in
                return .object(["id": .string(String(index)), "type": .string("text"), "senderId": .string("peer"),
                                "text": .string("Test " + String(index)), "conversationId": .string(id),
                                "createdAt": .string("2026-12-25T10:00:00Z"), "creationEpoch": .string("1"),
                                "creationSequence": .string(String(index))])
            }
        }
        try session.store.save([room],
                               collection: "conversations",
                               namespace: namespace)
        try session.store.save(messages(1...300),
                               collection: "messages:" + id,
                               namespace: namespace)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let key = scene.windows.first {
            $0.isKeyWindow
        }
        let chat = IMChatVC(conversation: room)
        let window = UIWindow.make(scene: scene)
            .byRootViewController(chat)
            .byMakeKeyAndVisible()
        defer {
            window.byHidden(true)
                .byRootViewController(nil)
            key?.byMakeKeyAndVisible()
        }
        // 让真机完成窗口切换，避免上一页手势队列在下一条异步用例开始时才被销毁。
        await Task.yield()
        func findTable(_ root: UIView) -> UITableView? {
            if let table = root as? UITableView,
               table.dataSource === chat {
                return table
            }
            return root.subviews.lazy.compactMap(findTable).first
        }
        chat.view.byLayoutIfNeeded()
        chat.syncProjectionChanged()
        let table = try XCTUnwrap(findTable(chat.view))
        table.byLayoutIfNeeded()
        let fullHistory = ProcessInfo.processInfo.arguments.contains("--im-full-history")
        let fullReload = ProcessInfo.processInfo.arguments.contains("--im-full-reload")
        let initial = fullHistory ? 300 : 120
        XCTAssertEqual(table.numberOfRows(inSection: 0),
                       initial)
        let row = IndexPath(row: 45,
                            section: 0)
        table.byScrollToRow(row,
                            at: .top,
                            animated: false)
            .byLayoutIfNeeded()
        let cell = try XCTUnwrap(table.cellForRow(at: row))
        func offset(_ index: IndexPath) -> CGFloat {
            return table.rectForRow(at: index).minY - table.contentOffset.y
        }
        let original = offset(row)
        #if DEBUG
            let bindings = chat.historyCellBindings
        #endif
        try session.store.save(messages(301...320),
                               collection: "messages:" + id,
                               namespace: namespace)
        chat.syncProjectionChanged()
        table.byLayoutIfNeeded()
        let appended = initial + 20
        XCTAssertEqual(table.numberOfRows(inSection: 0),
                       appended)
        if !fullReload {
            XCTAssertTrue(table.cellForRow(at: row) === cell)
        }
        #if DEBUG
            let rebound = chat.historyCellBindings - bindings
            print("history-append fullHistory",
                  fullHistory,
                  "fullReload",
                  fullReload,
                  "bindings",
                  rebound)
            if fullReload {
                XCTAssertGreaterThan(rebound,
                                     0)
            } else {
                XCTAssertEqual(rebound,
                               0)
            }
        #endif
        XCTAssertEqual(offset(row),
                       original,
                       accuracy: 1)
        let first = IndexPath(row: 0,
                              section: 0)
        table.byScrollToRow(first,
                            at: .top,
                            animated: false)
            .byLayoutIfNeeded()
        let before = offset(first)
        chat.scrollViewDidEndDecelerating(table)
        table.byLayoutIfNeeded()
        let count = table.numberOfRows(inSection: 0)
        XCTAssertEqual(count,
                       fullHistory ? 320 : 260)
        let anchored = IndexPath(row: count - appended,
                                 section: 0)
        XCTAssertEqual(offset(anchored),
                       before,
                       accuracy: 1)
        XCTAssertEqual(try session.store.list("messages:" + id,
                                              namespace: namespace).count,
                       320)
        print("history-ui rows",
              count,
              "anchor drift",
              offset(anchored) - before)
    }

    func testChatTitleInstallsOneAccessibleMenuAndKeepsItOnRefresh() throws {
        let chat = IMChatVC(conversation: .object([
            "id": .string("chat-title"),
            "kind": .string("self"),
            "title": .string("Jobs"),
        ]))
        chat.loadViewIfNeeded()
        let title = try XCTUnwrap(chat.gk_navTitleView)
        XCTAssertEqual(title.accessibilityIdentifier,
                       "chat.title")
        XCTAssertTrue(title.isAccessibilityElement)
        XCTAssertTrue(title.accessibilityTraits.contains(.header))
        XCTAssertTrue(title.isUserInteractionEnabled)
        XCTAssertEqual(title.accessibilityCustomActions?.map(\.name),
                       [IMStrings.text("chatSettings")])
        let spokenTitle = try XCTUnwrap(title.accessibilityLabel)
        title.accessibilityLabel = nil
        NSObject.post(IMOwnProfilePresentation.didChange)
        XCTAssertEqual(title.accessibilityLabel,
                       spokenTitle)
        XCTAssertTrue(chat.gk_navTitleView === title)
        XCTAssertEqual(title.gestureRecognizers?.compactMap {
            $0 as? UILongPressGestureRecognizer
        }.count,
                       1)
    }

    func testEmptyMessageHomeDoesNotOfferBatchEditing() {
        let home = IMConversationsVC()
        let navigation = UINavigationController.make(home)
        home.loadViewIfNeeded()
        XCTAssertTrue(navigation.topViewController === home)
        XCTAssertFalse(home.hasEditableConversations)
        XCTAssertNil(home.gk_navLeftBarButtonItem)
        home.setBatchEditing(true,
                             animated: false)
        XCTAssertFalse(home.isBatchEditing)
        XCTAssertNil(home.gk_navLeftBarButtonItem)
    }

    func testConversationListShowsActualPreviewsAndClearsReusedPresence() {
        let cell = IMConversationCell(style: .default,
                                      reuseIdentifier: IMConversationCell.messageListReuseIdentifier)
        let direct: IMJSON = .object([
            "id": .string("friend-thread"), "kind": .string("direct"),
            "title": .string("Friend"), "username": .string("friend"),
        ])
        cell.configure(direct)
        XCTAssertEqual(cell.accessibilityLabel,
                       "Friend")

        cell.configure(direct.setting("lastMessage",
                                      .string("direct")))
        XCTAssertEqual(cell.accessibilityLabel,
                       "Friend, direct")
        cell.setContactPresence(false)
        XCTAssertEqual(cell.accessibilityValue,
                       IMPresence.title(false))
        cell.prepareForReuse()
        XCTAssertNil(cell.accessibilityValue)

        let personal: IMJSON = .object(["signature": .string("My signature")])
        cell.configure(direct.setting("kind",
                                      .string("self")),
                       avatarProfile: personal)
        XCTAssertEqual(cell.accessibilityLabel,
                       "Friend, My signature")
    }

    func testOutgoingMessageShowsRedRetryOnlyWhilePending() throws {
        let cell = IMMessageCell(style: .default,
                                 reuseIdentifier: nil)
        let message: IMJSON = .object([
            "id": .string("pending"), "clientMsgId": .string("original"),
            "text": .string("https://maps.apple.com/place?coordinate=37.331,-122.031"),
            "type": .string("text"), "status": .string("queued"), "localSendRetry": .bool(true),
        ])
        func retryButton(in view: UIView) -> UIButton? {
            if let button = view as? UIButton,
               button.accessibilityIdentifier == "message.sendRetry" {
                return button
            }
            return view.subviews.lazy.compactMap {
                retryButton(in: $0)
            }.first
        }
        cell.configure(message,
                       own: true,
                       sender: .null,
                       day: nil)
        let retry = try XCTUnwrap(retryButton(in: cell))
        XCTAssertFalse(retry.isHidden)
        XCTAssertEqual(retry.currentTitle,
                       IMStrings.text("resendFromBubble"))
        XCTAssertEqual(retry.titleColor(for: .normal)?.resolvedColor(with: cell.traitCollection),
                       IMUI.destructiveText.resolvedColor(with: cell.traitCollection))
        cell.configure(message.setting("status",
                                       .null).setting("localSendRetry",
                                                      .null),
                       own: true,
                       sender: .null,
                       day: nil)
        XCTAssertTrue(retry.isHidden)
    }

    func testGroupMentionPrefixColorsOnlyTheNoticeAndKeepsLatestPreview() throws {
        let cell = IMConversationCell(style: .default,
                                      reuseIdentifier: IMConversationCell.messageListReuseIdentifier)
        let message = "Latest group message"
        let prefix = "[" + IMStrings.text("conversationListMentionPrefix") + "]"
        let group: IMJSON = .object([
            "id": .string("group-thread"), "kind": .string("group"),
            "title": .string("Group"), "lastMessage": .string(message),
        ])
        cell.configure(group.setting("hasUnreadMention",
                                     .bool(true)),
                       draft: "Unsent draft")
        XCTAssertEqual(cell.accessibilityLabel,
                       "Group, " + prefix + " " + message)

        func labels(in view: UIView) -> [UILabel] {
            return (view as? UILabel).map {
                [$0]
            } ?? view.subviews.flatMap {
                labels(in: $0)
            }
        }
        let label = try XCTUnwrap(labels(in: cell).first {
            $0.text == prefix + " " + message
        })
        let preview = try XCTUnwrap(label.attributedText)
        let noticeColor = preview.attribute(.foregroundColor,
                                            at: 0,
                                            effectiveRange: nil) as? UIColor
        let messageColor = preview.attribute(.foregroundColor,
                                             at: prefix.utf16.count + 1,
                                             effectiveRange: nil) as? UIColor
        XCTAssertEqual(noticeColor,
                       UIColor.systemRed)
        XCTAssertEqual(messageColor,
                       IMUI.secondary)

        cell.configure(group)
        XCTAssertEqual(cell.accessibilityLabel,
                       "Group, " + message)
    }

    func testLegacyGroupTitleUsesCurrentMemberCountAndHonorsExplicitNames() {
        let legacy: IMJSON = .object([
            "id": .string("legacy-group"), "kind": .string("group"), "title": .string("群聊"),
            "memberIds": .array(["owner",
                                 "friend-a",
                                 "friend-b",
                                 "friend-b",
                                 ""].map(IMJSON.string)),
        ])
        let groupName = IMStrings.text("groupChats")
        XCTAssertEqual(legacy.groupDisplayTitle,
                       groupName + "（3）")
        XCTAssertEqual(IMChatVC.displayTitle(conversation: legacy,
                                             members: [],
                                             currentUserID: "owner"),
                       groupName + "（3）")

        let updated = legacy.setting("usesDefaultTitle",
                                     .bool(true)).setting("memberCount",
                                                          .number(42))
        XCTAssertEqual(updated.groupDisplayTitle,
                       groupName + "（42）")
        XCTAssertEqual(updated.setting("memberCount",
                                       .number(1)).groupDisplayTitle,
                       groupName + "（1）")

        let explicit = updated.setting("usesDefaultTitle",
                                       .bool(false))
        XCTAssertEqual(explicit.groupDisplayTitle,
                       "群聊")
        XCTAssertEqual(explicit.setting("title",
                                        .string("Family")).groupDisplayTitle,
                       "Family")
        XCTAssertNil(legacy.setting("kind",
                                    .string("direct")).groupDisplayTitle)
    }

    func testComposerMentionQueryFollowsUnicodeCaretAndRejectsCompletedTokens() throws {
        let prefix = "👋 @jo"
        let text = prefix + " more"
        let query = try XCTUnwrap(IMChatMentionDraft.query(in: text,
                                                           caret: prefix.utf16.count))
        XCTAssertEqual(query.keyword,
                       "jo")
        XCTAssertEqual(String(text[query.range]),
                       "@jo")
        XCTAssertNil(IMChatMentionDraft.query(in: text,
                                              caret: text.utf16.count))
        let wide = "你好＠"
        XCTAssertEqual(IMChatMentionDraft.query(in: wide,
                                                caret: wide.utf16.count)?.keyword,
                       "")
        XCTAssertNotNil(IMChatMentionDraft.restoreLegacy(userID: "member",
                                                         token: "@jobs",
                                                         in: "Hi @jobs, can you look?"))
        XCTAssertNil(IMChatMentionDraft.restoreLegacy(userID: "member",
                                                      token: "@jobs",
                                                      in: "Hi @jobs_2"))
        XCTAssertNil(IMChatMentionDraft.restoreLegacy(userID: "member",
                                                      token: "@jobs",
                                                      in: "@jobs @jobs"))
    }

    func testComposerMentionTracksOnlyTheSelectedOccurrenceDuringEdits() {
        let first = "👋 @jobs "
        let token = "@jobs"
        let occurrence = IMChatMentionDraft.Occurrence(userID: "member",
                                                       token: token,
                                                       location: first.utf16.count)
        let text = first + token
        XCTAssertTrue(occurrence.isValid(in: text))
        XCTAssertFalse(occurrence.isValid(in: text + "_2"))
        XCTAssertTrue(IMChatMentionDraft.afterEdit([occurrence],
                                                   replacing: occurrence.range,
                                                   with: "").isEmpty)
        XCTAssertTrue(IMChatMentionDraft.afterEdit([occurrence],
                                                   replacing: occurrence.range,
                                                   with: token).isEmpty)

        let editingBeforeMention = NSRange(location: 0,
                                           length: 2)
        let shifted = IMChatMentionDraft.afterEdit([occurrence],
                                                   replacing: editingBeforeMention,
                                                   with: "Hi")
        XCTAssertEqual(shifted,
                       [occurrence])
        let deleteLeadingText = NSRange(location: 0,
                                        length: first.utf16.count)
        let retained = IMChatMentionDraft.afterEdit([occurrence],
                                                    replacing: deleteLeadingText,
                                                    with: "")
        XCTAssertEqual(retained.first?.location,
                       0)
        XCTAssertTrue(retained.first?.isValid(in: token) == true)
    }

    func testJobsNavigationRejectsASecondPushFromTheOriginalScreen() {
        let home = IMConversationsVC()
        let navigation = UINavigationController.make(home)
        let destination = IMListVC(kind: .saved)
        home.byIMPush(destination)
        home.byIMPush(IMListVC(kind: .saved))
        XCTAssertEqual(navigation.viewControllers.count,
                       2)
        XCTAssertTrue(navigation.topViewController === destination)
        destination.byIMPop(animated: false)
        XCTAssertEqual(navigation.viewControllers.count,
                       1)
        XCTAssertTrue(navigation.topViewController === home)
    }

    func testChatBubbleSizesTextAndMediaIndependently() {
        let cell = IMMessageCell(style: .default,
                                 reuseIdentifier: nil)
        let short: IMJSON = .object([
            "type": .string("text"),
            "text": .string("OK"),
            "createdAt": .string("2026-11-28T02:01:02.125Z"),
        ])
        let voice = short.setting("type",
                                  .string("audio"))
            .setting("id",
                     .string("voice"))
            .setting("attachmentId",
                     .string("attachment"))
        let long = short.setting("text",
                                 .string(String(repeating: "A long message needs wrapping. ",
                                                count: 12)))

        func measure(_ message: IMJSON) -> CGSize {
            let width: CGFloat = 360
            cell.configure(message,
                           own: true,
                           receipt: "✓")
            cell.frame = CGRect(x: 0,
                                y: 0,
                                width: width,
                                height: 100)
            cell.layoutIfNeeded()
            let fitted = cell.contentView.systemLayoutSizeFitting(CGSize(width: width,
                                                                         height: UIView.layoutFittingCompressedSize.height),
                                                                  withHorizontalFittingPriority: .required,
                                                                  verticalFittingPriority: .fittingSizeLevel)
            cell.frame.size.height = fitted.height
            cell.layoutIfNeeded()
            return cell.observableMessageView.bounds.size
        }

        let voiceSize = measure(voice)
        let shortSize = measure(short)
        let longSize = measure(long)
        XCTAssertLessThan(shortSize.width,
                          voiceSize.width - 24)
        XCTAssertGreaterThan(longSize.width,
                             shortSize.width + 24)
        XCTAssertGreaterThan(longSize.height,
                             shortSize.height + 24)
    }

    func testRecallWindowUsesOriginalSendTimeAndClosesAtFiveMinutes() throws {
        let sent = "2026-11-28T02:01:02.125Z"
        let start = try XCTUnwrap(IMSyncProtocol.date(sent))
        let item: IMJSON = .object([
            "createdAt": .string(sent),
            "updatedAt": .string("2026-11-28T02:04:00Z"),
        ])
        XCTAssertEqual(IMMessageRecallWindow.remainingSeconds(for: item,
                                                              at: start),
                       300)
        XCTAssertEqual(IMMessageRecallWindow.remainingSeconds(for: item,
                                                              at: start.addingTimeInterval(1)),
                       299)
        XCTAssertEqual(IMMessageRecallWindow.remainingSeconds(for: item,
                                                              at: start.addingTimeInterval(299.99)),
                       1)
        XCTAssertNil(IMMessageRecallWindow.remainingSeconds(for: item,
                                                            at: start.addingTimeInterval(300)))
        XCTAssertNil(IMMessageRecallWindow.remainingSeconds(for: item,
                                                            at: start.addingTimeInterval(301)))
        XCTAssertNil(IMMessageRecallWindow.remainingSeconds(for: .null,
                                                            at: start))
    }

    func testRecallConfirmationPutsCountdownInTheButtonAndDisablesItAtExpiry() async throws {
        var remaining: Int? = 132
        var recallCount = 0
        let dialog = IMChatRecallConfirmationVC(prompt: "Recall?",
                                                remainingSeconds: {
                                                    remaining
                                                }) {
            recallCount += 1
        }
        dialog.loadViewIfNeeded()
        func buttons(in view: UIView) -> [UIButton] {
            if let button = view as? UIButton {
                return [button]
            }
            return view.subviews.flatMap {
                buttons(in: $0)
            }
        }
        let actions = buttons(in: dialog.view)
        let recall = try XCTUnwrap(actions.first {
            $0.accessibilityIdentifier == "chat.confirmRecall"
        })
        let cancel = try XCTUnwrap(actions.first {
            $0.accessibilityIdentifier == "chat.cancelRecall"
        })
        let action = IMStrings.text("recallMessage")
        XCTAssertEqual(recall.currentTitle,
                       action + " · 2:12")
        XCTAssertTrue(recall.isEnabled)
        XCTAssertEqual(recall.configuration?.background.backgroundColor?.resolvedColor(with: recall.traitCollection),
                       IMUI.destructiveFill.resolvedColor(with: recall.traitCollection))
        XCTAssertEqual(recall.configuration?.baseForegroundColor,
                       UIColor.white)
        XCTAssertEqual(cancel.configuration?.background.backgroundColor,
                       UIColor.clear)

        dialog.beginAppearanceTransition(true,
                                         animated: false)
        dialog.endAppearanceTransition()
        defer {
            dialog.beginAppearanceTransition(false,
                                             animated: false)
            dialog.endAppearanceTransition()
        }
        remaining = 131
        let tick = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            return recall.currentTitle == action + " · 2:11"
        },
                                             object: nil)
        await fulfillment(of: [tick],
                          timeout: 2)
        remaining = nil
        let expired = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            return !recall.isEnabled
        },
                                                object: nil)
        await fulfillment(of: [expired],
                          timeout: 2)
        recall.sendActions(for: .touchUpInside)
        XCTAssertEqual(recall.currentTitle,
                       action + " · 0:00")
        XCTAssertEqual(recall.configuration?.background.backgroundColor?.resolvedColor(with: recall.traitCollection),
                       IMUI.selection.resolvedColor(with: recall.traitCollection))
        XCTAssertEqual(recallCount,
                       0)
        XCTAssertTrue(cancel.isEnabled)
    }

    func testPinBarPagingUsesVerticalOffsetAndClampsAtBothEnds() {
        XCTAssertEqual(IMChatPinBar.pageIndex(offset: -19,
                                              pageHeight: 50,
                                              count: 3),
                       0)
        XCTAssertEqual(IMChatPinBar.pageIndex(offset: 55,
                                              pageHeight: 50,
                                              count: 3),
                       1)
        XCTAssertEqual(IMChatPinBar.pageIndex(offset: 150,
                                              pageHeight: 50,
                                              count: 3),
                       2)
        XCTAssertEqual(IMChatPinBar.pageIndex(offset: 150,
                                              pageHeight: 50,
                                              count: 1),
                       0)
    }

    func testRecallNoticeContainsReeditOnlyForRecoverableTextAndResetsOnReuse() throws {
        let original: IMJSON = .object(["type": .string("text"), "text": .string("original")])
        XCTAssertEqual(IMChatVC.editableRecallText(original),
                       "original")
        XCTAssertNil(IMChatVC.editableRecallText(original.setting("type",
                                                                  .string("image"))))
        XCTAssertNil(IMChatVC.editableRecallText(original.setting("contactCard",
                                                                  .bool(true))))

        let cell = IMMessageCell(style: .default,
                                 reuseIdentifier: nil)
        let recalled = original.setting("deleted",
                                        .bool(true)).setting("text",
                                                             .string(""))
        var edits = 0
        cell.configure(recalled,
                       own: true)
        cell.showRecallNotice(own: true) {
            edits += 1
        }
        func button(_ view: UIView) -> UIButton? {
            if let control = view as? UIButton,
               control.accessibilityIdentifier == "chat.reeditRecalledMessage" {
                return control
            }
            return view.subviews.lazy.compactMap(button).first
        }
        let edit = try XCTUnwrap(button(cell))
        XCTAssertFalse(edit.isHidden)
        edit.sendActions(for: .touchUpInside)
        XCTAssertEqual(edits,
                       1)
        cell.configure(recalled,
                       own: false)
        cell.showRecallNotice(own: false,
                              reedit: nil)
        XCTAssertTrue(edit.isHidden)
        cell.configure(original,
                       own: false)
        XCTAssertFalse(cell.observableMessageView.isHidden)
    }

    private func labels(in view: UIView) -> [UILabel] {
        guard !view.isHidden else {
            return []
        }
        return (view as? UILabel).map {
            [$0]
        } ?? view.subviews.flatMap {
            labels(in: $0)
        }
    }

    func testChatTextUsesAvailableWidthAfterResizeAndReuse() throws {
        let cell = IMMessageCell(style: .default,
                                 reuseIdentifier: nil)
        if #available(iOS 17.0, *) {
            cell.traitOverrides.preferredContentSizeCategory = .large
        }
        let text = "是的。让消息回到人与人之间。"
        let message: IMJSON = .object([
            "type": .string("text"),
            "text": .string(text),
            "createdAt": .string("2026-11-29T08:09:43.000Z"),
        ])
        func resize(_ width: CGFloat) {
            cell.byFrame(CGRect(x: 0,
                                y: 0,
                                width: width,
                                height: 300))
                .byLayoutIfNeeded()
        }

        cell.configure(message,
                       own: true,
                       receipt: "✓✓")
        resize(230)
        let body = try XCTUnwrap(labels(in: cell).first {
            $0.text == text
        })
        let footer = try XCTUnwrap(labels(in: cell).first {
            $0.accessibilityIdentifier == "message.metadata"
        })
        let line = try XCTUnwrap(body.attributedText).size()
        XCTAssertGreaterThan(body.bounds.height,
                             line.height + 1)
        for width: CGFloat in [382,
                               669,
                               382] {
            resize(width)
            XCTAssertGreaterThanOrEqual(body.bounds.width + 1,
                                        line.width)
            XCTAssertEqual(body.bounds.height,
                           line.height,
                           accuracy: 1)
            XCTAssertEqual(footer.bounds.height,
                           try XCTUnwrap(footer.attributedText).size().height,
                           accuracy: 1)
        }

        cell.configure(message.setting("text",
                                       .string("好")),
                       own: true,
                       receipt: "✓✓")
        cell.byLayoutIfNeeded()
        let timeSize = try XCTUnwrap(footer.attributedText).size()
        XCTAssertGreaterThanOrEqual(footer.bounds.width + 1,
                                    timeSize.width)
        XCTAssertEqual(footer.bounds.height,
                       timeSize.height,
                       accuracy: 1)
        XCTAssertLessThan(cell.observableMessageView.bounds.width,
                          line.width)

        cell.prepareForReuse()
        cell.configure(message.setting("text",
                                       .string("明天\n再见")),
                       own: false)
        cell.byLayoutIfNeeded()
        XCTAssertTrue(body.text?.hasPrefix("明天\n再见") == true)
        XCTAssertEqual(body.bounds.height,
                       line.height * 2,
                       accuracy: 2)
    }

    func testOutgoingTimestampAlwaysUsesSeparateRow() throws {
        let cell = IMMessageCell(style: .default,
                                 reuseIdentifier: nil)
        cell.frame = CGRect(x: 0,
                            y: 0,
                            width: 285,
                            height: 230)
        let createdAt = "2026-11-29T08:09:43.000Z"
        let timestamp = IMMessageCell.messageTimestamp(createdAt)
        XCTAssertNotNil(timestamp.range(of: #"^[0-9]{2}:[0-9]{2}$"#,
                                        options: .regularExpression))

        let text = String(repeating: "消息正文 ",
                          count: 8) + "最后一句"
        let message: IMJSON = .object([
            "id": .string("row"), "type": .string("text"), "text": .string(text), "createdAt": .string(createdAt),
        ])
        cell.configure(message,
                       own: true,
                       receipt: "✓✓")
        cell.layoutIfNeeded()
        let body = try XCTUnwrap(labels(in: cell).first {
            $0.attributedText?.string.hasPrefix(text) == true
        })
        XCTAssertEqual(body.attributedText?.string,
                       text)
        XCTAssertGreaterThan(body.bounds.height,
                             24)
        func checkOwnTime(
            below content: UILabel,
            receipt: String = ""
        ) throws {
            cell.layoutIfNeeded()
            let labels = labels(in: cell).filter {
                $0.accessibilityIdentifier == "message.metadata"
            }
            XCTAssertEqual(labels.count,
                           1)
            let time = try XCTUnwrap(labels.first)
            XCTAssertEqual(time.text,
                           timestamp + (receipt.isEmpty ? "" : "\u{00A0}\u{00A0}" + receipt))
            XCTAssertGreaterThanOrEqual(time.convert(time.bounds,
                                                     to: cell).minY,
                                        content.convert(content.bounds,
                                                        to: cell).maxY)
        }
        try checkOwnTime(below: body,
                         receipt: "✓✓")
        cell.configure(message.setting("text",
                                       .string("🙃😇")),
                       own: true,
                       receipt: "✓")
        XCTAssertEqual(body.text,
                       "🙃😇")
        try checkOwnTime(below: body,
                         receipt: "✓")
        cell.updateReceipt("✓✓")
        try checkOwnTime(below: body,
                         receipt: "✓✓")

        let voice = message.setting("type",
                                    .string("audio")).setting("attachmentId",
                                                              .string("media"))
        cell.configure(voice,
                       own: true,
                       voiceDuration: 2.5)
        let outgoingDuration = try XCTUnwrap(labels(in: cell).first {
            $0.accessibilityIdentifier == "message.voice.duration"
        })
        XCTAssertEqual(outgoingDuration.text,
                       "0:02")
        try checkOwnTime(below: outgoingDuration)
        cell.prepareForReuse()
        cell.configure(voice,
                       own: false)
        XCTAssertEqual(outgoingDuration.text,
                       "–:––")

        cell.configureForwardHistory(voice,
                                     own: false,
                                     sender: .null,
                                     day: nil,
                                     duration: 2)
        cell.layoutIfNeeded()
        let visibleLabels = labels(in: cell)
        let duration = try XCTUnwrap(visibleLabels.first {
            $0.accessibilityIdentifier == "message.voice.duration"
        })
        let voiceTimestamp = try XCTUnwrap(visibleLabels.first {
            $0.accessibilityIdentifier == "message.metadata"
        })
        XCTAssertEqual(duration.text,
                       "0:02")
        XCTAssertEqual(voiceTimestamp.text,
                       timestamp)
        let durationFrame = duration.convert(duration.bounds,
                                             to: cell)
        let timestampFrame = voiceTimestamp.convert(voiceTimestamp.bounds,
                                                    to: cell)
        XCTAssertEqual(durationFrame.midY,
                       timestampFrame.midY,
                       accuracy: 1)
        XCTAssertGreaterThanOrEqual(timestampFrame.minX,
                                    durationFrame.maxX)
        if #available(iOS 17.0, *) {
            cell.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
            cell.layoutIfNeeded()
            XCTAssertEqual((duration.superview as? UIStackView)?.axis,
                           .horizontal)
            XCTAssertEqual(voiceTimestamp.numberOfLines,
                           1)
            XCTAssertEqual(voiceTimestamp.text,
                           timestamp)
            cell.traitOverrides.remove(UITraitPreferredContentSizeCategory.self)
        }

        let person = IMJSON.object(["id": .string("sender"), "username": .string("lin")])
        let card = message.setting("senderId",
                                   person["id"]).setting("contactCard",
                                                         .bool(true))
        for cardText in ["林\n@lin",
                         "林"] {
            cell.configure(card.setting("text",
                                        .string(cardText)),
                           own: true,
                           sender: person)
            let last = cardText.components(separatedBy: "\n").last
            try checkOwnTime(below: XCTUnwrap(labels(in: cell).first {
                $0.text == last
            }))
            cell.configure(card.setting("text",
                                        .string(cardText)),
                           own: false,
                           sender: person)
            cell.layoutIfNeeded()
            let lastLine = cardText.components(separatedBy: "\n").last ?? ""
            let value = lastLine + "\u{00A0}\u{00A0}" + timestamp
            XCTAssertTrue(labels(in: cell).contains {
                $0.attributedText?.string == value
            })
            XCTAssertFalse(labels(in: cell).contains {
                $0.accessibilityIdentifier == "message.metadata"
            })
        }
    }

    func testDefaultListEmptyButtonUsesEffectiveThemeForTitleAndTemplateImage() throws {
        let button = IMUI.defaultListEmptyButton()
        let configuration = try XCTUnwrap(button.configuration)
        let titleColor = try XCTUnwrap(configuration.baseForegroundColor)
        let light = UITraitCollection(userInterfaceStyle: .light)
        let dark = UITraitCollection(userInterfaceStyle: .dark)
        XCTAssertEqual(configuration.image?.renderingMode,
                       .alwaysTemplate)
        XCTAssertEqual(titleColor.resolvedColor(with: dark),
                       .white)
        XCTAssertEqual(button.tintColor.resolvedColor(with: dark),
                       .white)
        XCTAssertEqual(titleColor.resolvedColor(with: light),
                       IMUI.foreground.resolvedColor(with: light))
        XCTAssertNotEqual(IMUI.secondary.resolvedColor(with: dark),
                          IMUI.background.resolvedColor(with: dark))
    }

    func testConnectionRetryIsOneActionUnderTheMessagesTitle() throws {
        let controller = IMConversationsVC()
        controller.loadViewIfNeeded()
        controller.view.frame = CGRect(x: 0,
                                       y: 0,
                                       width: 393,
                                       height: 852)
        let subtitle = try XCTUnwrap(controller.messageListSubtitle as? UIStackView)
        let status = try XCTUnwrap(subtitle.arrangedSubviews.first as? UILabel)
        let retry = try XCTUnwrap(subtitle.arrangedSubviews.last as? UIButton)
        XCTAssertEqual(retry.accessibilityIdentifier,
                       "messages.retryConnection")

        controller.renderConnectionStatus(.failed)
        controller.view.layoutIfNeeded()
        XCTAssertFalse(subtitle.isHidden)
        XCTAssertFalse(retry.isHidden)
        XCTAssertEqual(retry.currentTitle,
                       IMStrings.text("messagesConnectionRetry"))
        XCTAssertTrue(status.isHidden)
        XCTAssertGreaterThanOrEqual(retry.bounds.height,
                                    43.5)
        XCTAssertGreaterThanOrEqual(subtitle.convert(subtitle.bounds,
                                                     to: controller.view).minY,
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
        let acknowledged = nextMessage.setting("clientMsgId",
                                               .string("accepted-after-clear"))
        let restored = nextMessage.setting("creationEpoch",
                                           .string("2")).setting("creationSequence",
                                                                 .string("1"))
        XCTAssertFalse(IMChatHistoryCutoff.includes(editedBeforeClear,
                                                    after: cutoff))
        XCTAssertTrue(IMChatHistoryCutoff.includes(nextMessage,
                                                   after: cutoff))
        XCTAssertFalse(IMChatHistoryCutoff.includes(acknowledged,
                                                    after: cutoff))
        XCTAssertTrue(IMChatHistoryCutoff.includes(restored,
                                                   after: cutoff))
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
                    "items": .array([item,
                                     item]), "cursor": .string("opaque"), "hasMore": .bool(false),
                ])))
        let page = try IMMessagePage(
            .object([
                "items": .array([item]), "cursor": .string("opaque.signed"), "hasMore": .bool(false),
            ]))
        XCTAssertEqual(page.items.first?["id"].text,
                       "9007199254740993123")
        XCTAssertEqual(page.cursor,
                       "opaque.signed")
    }

    func testInputPlaceholderContrastInBothThemes() throws {
        let field = IMUI.field("Readable placeholder")
        let attributes = try XCTUnwrap(field.attributedPlaceholder?.attributes(at: 0,
                                                                               effectiveRange: nil))
        let foreground = try XCTUnwrap(attributes[.foregroundColor] as? UIColor)
        func luminance(_ color: UIColor) -> Double {
            var red: CGFloat = 0
            var green: CGFloat = 0
            var blue: CGFloat = 0
            var alpha: CGFloat = 0
            XCTAssertTrue(color.getRed(&red,
                                       green: &green,
                                       blue: &blue,
                                       alpha: &alpha))
            XCTAssertEqual(alpha,
                           1,
                           accuracy: 0.001)
            let values = [red,
                          green,
                          blue].map { value -> Double in
                              let component = Double(value)
                              return component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055,
                                                                                    2.4)
                          }
            return 0.2126 * values[0] + 0.7152 * values[1] + 0.0722 * values[2]
        }
        for style in [UIUserInterfaceStyle.light,
                      .dark] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            let a = luminance(foreground.resolvedColor(with: traits))
            let b = luminance(IMUI.panel.resolvedColor(with: traits))
            XCTAssertGreaterThanOrEqual((max(a,
                                             b) + 0.05) / (min(a,
                                                               b) + 0.05),
                                        4.5)
        }
    }

    func testHTTPSFavoritesPaginationAndCurrentSourceACL() async throws {
        let api = try await IMIntegrationFixture.sealedClient()
        let (a, session) = try await IMIntegrationFixture.participant(api,
                                                                     test: self)
        let (b, peer) = try await IMIntegrationFixture.participant(api,
                                                                  test: self)
        let at = a["token"].text
        let bt = b["token"].text
        do {
            let request = try await api.request("contacts/requests",
                                                method: "POST",
                                                body: ["userId": b["user"]["id"], "requestId": .string(UUID().uuidString)],
                                                token: at)
            _ = try await api.request("contacts/requests/" + request["id"].text + "/accept",
                                      method: "POST",
                                      token: bt)
            let conversation = try await api.request("conversations",
                                                     method: "POST",
                                                     body: [
                    "kind": .string("group"), "title": .string("Native list source"),
                    "memberIds": .array([b["user"]["id"]]),
                ],
                                                     token: at)
            var originals: [IMJSON] = []
            for number in 0..<3 {
                let message = try await IMIntegrationFixture.postSealed("Native source " + String(number),
                                                                        conversation: conversation,
                                                                        session: session)
                originals.append(message)
                _ = try await api.request("messages/" + message["id"].text + "/favorite",
                                          method: "PUT",
                                          token: at)
            }
            let service = IMMessageListService(session: session)
            let first = try await service.page(favorites: true,
                                               limit: 2)
            XCTAssertEqual(first.items.count,
                           2)
            XCTAssertTrue(first.hasMore)
            let second = try await service.page(favorites: true,
                                                cursor: first.cursor,
                                                limit: 2)
            XCTAssertEqual(second.items.count,
                           1)
            XCTAssertFalse(second.hasMore)
            XCTAssertEqual(Set((first.items + second.items).map {
                $0["id"].text
            }).count,
                           3)
            XCTAssertEqual(Set((first.items + second.items).map {
                $0["text"].text
            }),
                           Set(["Native source 0", "Native source 1", "Native source 2"]))
            let located = try await service.locate(originals[0])
            XCTAssertEqual(located.message["id"],
                           originals[0]["id"])
            XCTAssertEqual(located.conversation["kind"].text,
                           "group")
            let source = originals[0]
            _ = try await api.request("messages/" + source["id"].text + "/favorite",
                                      method: "PUT",
                                      token: bt)
            let members = try await api.request("conversations/" + conversation["id"].text + "/members",
                                                token: at)
            let generation = try XCTUnwrap(
                members["items"].list.first {
                    $0["id"] == b["user"]["id"]
                }?["membershipGeneration"].text)
            _ = try await api.request("conversations/" + conversation["id"].text + "/members/" + b["user"]["id"].text
                    + "?membershipGeneration=" + generation,
                                      method: "DELETE",
                                      token: at)
            let removed = IMMessageListService(session: peer)
            let inaccessible = try await removed.page(favorites: true)
            XCTAssertTrue(inaccessible.items.isEmpty)
            do {
                _ = try await removed.locate(source)
                XCTFail("A removed member located a former cloud source")
            } catch let error as IMAPIError {
                XCTAssertEqual(error.status,
                               403)
            }
        }
    }

    func testFrozenOriginalLookupCannotCreateWithStillValidAdmission() async throws {
        let api = try await IMIntegrationFixture.sealedClient()
        let (account, session) = try await IMIntegrationFixture.participant(api,
                                                                           test: self)
        let token = account["token"].text
        do {
            let conversation = try await api.request("conversations",
                                                     method: "POST",
                                                     body: ["kind": .string("self")],
                                                     token: token)
            let id = UUID().uuidString
            let text = "Frozen before a revocation request could reach server"
            let original = try await IMIntegrationFixture.sealedOriginal(text,
                                                                         conversation: conversation,
                                                                         session: session,
                                                                         id: id)
            let wire = IMSession.wireFields(original.fields)
            let namespace = session.namespace
            try session.store.enqueue(original,
                                      conversation: conversation["id"].text,
                                      namespace: namespace)
            try session.store.freezeOutbox(clientID: id,
                                           conversation: conversation["id"].text,
                                           namespace: namespace,
                                           reason: "membership_changed")
            do {
                try await session.reconcileOriginalMessage(id)
                XCTFail("Read-only lookup created a missing message")
            } catch let error as IMAPIError {
                XCTAssertEqual(error.status,
                               404)
                XCTAssertEqual(error.code,
                               "MESSAGE_RESULT_NOT_FOUND")
            }
            let history = try await api.request("conversations/" + conversation["id"].text + "/messages?after=0",
                                                token: token)
            XCTAssertFalse(history["items"].list.contains {
                $0["clientMsgId"].text == id
            })
            XCTAssertEqual(try session.store.originalOutbox(clientID: id,
                                                            namespace: namespace),
                           original)
            let accepted = try await api.request("conversations/" + conversation["id"].text + "/messages",
                                                 method: "POST",
                                                 body: wire,
                                                 token: token)
            let confirmed = try await session.reconcileOriginalMessage(id)
            XCTAssertEqual(confirmed["text"],
                           original["text"])
            try await IMIntegrationFixture.assertSealed(confirmed,
                                                        session: session,
                                                        expected: text)
            XCTAssertNil(try session.store.originalOutbox(clientID: id,
                                                          namespace: namespace))
            XCTAssertTrue(
                try session.store.list("messages:" + conversation["id"].text,
                                       namespace: namespace).contains {
                                           $0["id"] == accepted["id"]
                                       })
        }
    }

    func testPrepareSavedSearchUIFixture() async throws {
        let api = try await IMIntegrationFixture.sealedClient()
        let (account, session) = try await IMIntegrationFixture.participant(api,
                                                                           test: self,
                                                                           keepForUI: prepareExternalUI)
        let token = account["token"].text
        let suffix = String(UUID().uuidString.prefix(8))
        let conversation = try await api.request("conversations",
                                                 method: "POST",
                                                 body: ["kind": .string("group"), "title": .string("Native paged source " + suffix)],
                                                 token: token)
        let sourceText = "Native selected source " + suffix
        var selected: IMJSON = .null
        for number in 0..<55 {
            let text = number == 0 ? sourceText : "Native saved note " + String(number)
            let message = try await IMIntegrationFixture.postSealed(text,
                                                                    conversation: conversation,
                                                                    session: session)
            _ = try await api.request("messages/" + message["id"].text + "/favorite",
                                      method: "PUT",
                                      token: token)
            if number == 0 {
                selected = message
            }
        }
        for number in 0..<101 {
            _ = try await api.request("conversations",
                                      method: "POST",
                                      body: ["kind": .string("group"), "title": .string("Other native scope " + String(number))],
                                      token: token)
        }
        let service = IMMessageListService(session: session)
        let page = try await service.page(favorites: true)
        XCTAssertEqual(page.items.count,
                       50)
        XCTAssertTrue(page.hasMore)
        let tail = try await service.page(favorites: true,
                                          cursor: page.cursor)
        XCTAssertFalse(tail.hasMore)
        XCTAssertEqual(tail.items.count,
                       5)
        let source = try XCTUnwrap(tail.items.first {
            $0["id"] == selected["id"]
        })
        XCTAssertEqual(source["text"].text,
                       sourceText)
        let location = try await service.locate(source)
        XCTAssertEqual(location.conversation["id"],
                       conversation["id"])
        let synced = await session.synchronizeAuthoritatively()
        defer {
            session.stopAuthoritativeSync()
        }
        XCTAssertTrue(synced,
                      session.lastError ?? "同步收藏来源失败")
        let matches = try await service.page(favorites: false,
                                             query: sourceText)
        XCTAssertEqual(matches.items.map {
            $0["id"]
        },
                       [selected["id"]])
        guard prepareExternalUI else {
            return
        }
        try saveUIProfile(session,
                          name: "saved-search")
        UserDefaults.standard.set(sourceText,
                                  forKey: "ui-source-text")
        UserDefaults.standard.set(selected["id"].text,
                                  forKey: "ui-source-id")
        XCTAssertFalse(selected["id"].text.isEmpty)
    }

    private func transferOwnership(
        of conversation: String,
        from owner: IMSession,
        to successor: IMSession
    ) async throws {
        let path = "conversations/" + conversation + "/governance"
        let actor = try await owner.action(path,
                                           method: "GET")
        let target = try await successor.action(path,
                                                method: "GET")
        XCTAssertEqual(actor["role"].text,
                       "owner")
        XCTAssertEqual(target["role"].text,
                       "member")
        let request = UUID().uuidString
        let result = try await owner.action(path,
                                            body: [
                                                "requestId": .string(request), "version": actor["version"],
                                                "action": .string("transfer"), "targetId": successor.user["id"],
                                                "membershipGeneration": actor["membershipGeneration"],
                                                "roleGeneration": actor["roleGeneration"],
                                                "targetMembershipGeneration": target["membershipGeneration"],
                                                "targetRoleGeneration": target["roleGeneration"]
                                            ])
        XCTAssertEqual(result["status"].text,
                       "applied")
        XCTAssertEqual(result["requestId"].text,
                       request)
        let metadata = try await IMMessageListService(session: owner).conversation(conversation)
        XCTAssertEqual(metadata["ownerId"],
                       successor.user["id"])
        XCTAssertNotEqual(metadata["roleGeneration"],
                          actor["roleGeneration"])
    }

    func testStructuredMentionIntentAndRoleRejectionRemainFrozen() async throws {
        let api = try await IMIntegrationFixture.sealedClient()
        let (a, session) = try await IMIntegrationFixture.participant(api,
                                                                     test: self)
        let (b, peer) = try await IMIntegrationFixture.participant(api,
                                                                  test: self)
        let at = a["token"].text
        let bt = b["token"].text
        do {
            let request = try await api.request("contacts/requests",
                                                method: "POST",
                                                body: ["userId": b["user"]["id"], "requestId": .string(UUID().uuidString)],
                                                token: at)
            _ = try await api.request("contacts/requests/" + request["id"].text + "/accept",
                                      method: "POST",
                                      token: bt)
            let group = try await api.request("conversations",
                                              method: "POST",
                                              body: [
                    "kind": .string("group"), "title": .string("Native structured mention scope"),
                    "memberIds": .array([b["user"]["id"]]),
                ],
                                              token: at)
            let conversation = group["id"].text
            try session.store.save([group],
                                   collection: "conversations",
                                   namespace: session.namespace)
            let id = UUID().uuidString
            try await session.send("Structured native mention",
                                   conversation: conversation,
                                   clientID: id,
                                   mentionedUserIDs: [b["user"]["id"].text])
            let history = try await api.request("conversations/" + conversation + "/messages?after=0",
                                                token: bt)
            let selected = try XCTUnwrap(history["items"].list.first {
                $0["clientMsgId"].text == id
            })
            try await IMIntegrationFixture.assertSealed(selected,
                                                        session: peer,
                                                        expected: "Structured native mention")
            XCTAssertEqual(selected["mentionedUserIds"].list.map {
                $0.text
            },
                           [b["user"]["id"].text])
            XCTAssertEqual(selected["mentionedMe"],
                           .bool(true))
            let plainID = UUID().uuidString
            try await session.send("@all is plain user text",
                                   conversation: conversation,
                                   clientID: plainID)
            let plainHistory = try await api.request("conversations/" + conversation + "/messages?after=0",
                                                     token: bt)
            let plain = try XCTUnwrap(plainHistory["items"].list.first {
                $0["clientMsgId"].text == plainID
            })
            try await IMIntegrationFixture.assertSealed(plain,
                                                        session: peer,
                                                        expected: "@all is plain user text")
            XCTAssertNotEqual(plain["mentionedMe"],
                              .bool(true))
            try await transferOwnership(of: conversation,
                                        from: session,
                                        to: peer)
            let forbiddenID = UUID().uuidString
            do {
                try await session.send("Original all-mention without current role",
                                       conversation: conversation,
                                       clientID: forbiddenID,
                                       mentionAll: true)
                XCTFail("A former owner mentioned all")
            } catch let error as IMAPIError {
                XCTAssertEqual(error.code,
                               "MENTION_ALL_FORBIDDEN")
            }
            let original = try XCTUnwrap(
                session.store.originalOutbox(clientID: forbiddenID,
                                             namespace: session.namespace))
            let local = try session.store.list("messages:" + conversation,
                                               namespace: session.namespace).first
            {
                                                   $0["clientMsgId"].text == forbiddenID
                                               }
            XCTAssertEqual(local?["status"].text,
                           "frozen")
            try await transferOwnership(of: conversation,
                                        from: peer,
                                        to: session)
            let updated = try await IMMessageListService(session: session).conversation(conversation)
            XCTAssertEqual(updated["ownerId"],
                           session.user["id"])
            await session.flushPending()
            XCTAssertEqual(try session.store.originalOutbox(clientID: forbiddenID,
                                                            namespace: session.namespace),
                           original)
            let current = try await api.request("conversations/" + conversation + "/messages?after=0",
                                                token: bt)
            XCTAssertFalse(current["items"].list.contains {
                $0["clientMsgId"].text == forbiddenID
            })
        }
    }

    func testAnnouncementLostResultUsesOnlyOriginalLookupAndContentVersion() async throws {
        let api = try await IMIntegrationFixture.sealedClient()
        let (account, session) = try await IMIntegrationFixture.participant(api,
                                                                           test: self)
        let token = account["token"].text
        do {
            let group = try await api.request("conversations",
                                              method: "POST",
                                              body: ["kind": .string("group"), "title": .string("Native announcement protocol")],
                                              token: token)
            let conversation = group["id"].text
            let sourceText = "Authoritative native announcement source"
            let source = try await IMIntegrationFixture.postSealed(sourceText,
                                                                   conversation: group,
                                                                   session: session)
            var puts = 0
            let writer = IMAnnouncementService(session: session) { path, method, body in
                if method == "PUT" {
                    puts += 1
                    let pending = try XCTUnwrap(IMAnnouncementService(session: session).pending(conversation))
                    XCTAssertEqual(pending["payload"],
                                   .object(body))
                    XCTAssertEqual(body["roleGeneration"],
                                   group["roleGeneration"])
                    _ = try await api.request(path,
                                              method: method,
                                              body: body,
                                              token: token)
                    throw IMAPIError(status: 0,
                                     code: "TRANSPORT_UNKNOWN",
                                     message: "Controlled response loss")
                }
                return try await api.request(path,
                                             method: method,
                                             body: body,
                                             token: token)
            }
            do {
                _ = try await writer.publish(source)
                XCTFail("Controlled missing response was treated as confirmed")
            } catch let error as IMAPIError {
                XCTAssertEqual(error.code,
                               "TRANSPORT_UNKNOWN")
            }
            let operation = try XCTUnwrap(writer.pending(conversation))
            let resumed = IMAnnouncementService(session: session)
            let original = try await resumed.checkOriginal(conversation)
            XCTAssertEqual(original["operationId"],
                           operation["id"])
            XCTAssertEqual(puts,
                           1)
            var live = try await resumed.load(conversation)
            XCTAssertEqual(live["version"].text,
                           "1")
            XCTAssertEqual(live["state"].text,
                           "active")
            XCTAssertTrue(live["message"]["text"].text.hasPrefix("JIM1."))
            let preview = try await resumed.preview(live)
            XCTAssertFalse(preview.contains("JIM1."))
            XCTAssertEqual(preview,
                           sourceText)
            _ = try await api.request("messages/" + source["id"].text + "/favorite",
                                      method: "PUT",
                                      token: token)
            live = try await resumed.load(conversation)
            XCTAssertEqual(live["state"].text,
                           "active")
            let current = try await api.request("messages/" + source["id"].text,
                                                token: token)
            do {
                _ = try await api.request("messages/" + source["id"].text,
                                          method: "PATCH",
                                          body: [
                                              "text": .string("New source content"), "expectedVersion": current["version"],
                                              "requestId": .string(UUID().uuidString)
                                          ],
                                          token: token)
                XCTFail("禁止使用旧明文编辑接口修改公告原件")
            } catch let error as IMAPIError {
                XCTAssertEqual(error.status,
                               422)
                XCTAssertEqual(error.code,
                               "E2EE_REQUIRED")
            }
            live = try await resumed.load(conversation)
            XCTAssertEqual(live["state"].text,
                           "active")
            XCTAssertEqual(live["message"]["text"],
                           source["text"])
            _ = try await api.request("messages/" + source["id"].text,
                                      method: "DELETE",
                                      body: [
                                          "expectedVersion": current["version"], "requestId": .string(UUID().uuidString)
                                      ],
                                      token: token)
            live = try await resumed.load(conversation)
            XCTAssertEqual(live["state"].text,
                           "unavailable")
            XCTAssertTrue(live["message"].fields.isEmpty)
            _ = try await resumed.clear(conversation,
                                        expectedVersion: live["version"].text)
            let empty = try await resumed.load(conversation)
            XCTAssertEqual(empty["state"].text,
                           "empty")
            let record = try XCTUnwrap(
                session.store.list("announcement-operations:" + conversation,
                                   namespace: session.namespace).first)
            XCTAssertNil(record["payload"].fields["text"])
            XCTAssertNil(record.fields["message"])
        }
    }

    private var prepareExternalUI: Bool {
        return ProcessInfo.processInfo.environment["JOBS_IM_NATIVE_UI_FIXTURE"] == "prepare"
    }

    private func saveUIProfile(
        _ session: IMSession,
        name: String
    ) throws {
        let certificate = try IMIntegrationFixture.sealedCertificate()
        let snapshot: [String: Any] = [
            "instanceURL": certificate.address, "instanceProfile": session.profile,
            "instanceDeployment": session.deployment,
            "instanceTrustFingerprint": certificate.fingerprint,
            "user:" + session.profile: try JSONEncoder.make().encode(session.user),
            "epoch:" + session.profile: session.restoreEpoch
        ]
        UserDefaults.standard.set(snapshot,
                                  forKey: "ui-fixture:" + name)
    }

    private func interactionFixture(
        _ api: IMAPIClient,
        keepForUI: Bool
    ) async throws -> (IMSession, IMSession, IMJSON) {
        let (a, session) = try await IMIntegrationFixture.participant(api,
                                                                     test: self,
                                                                     keepForUI: keepForUI)
        let (b, peer) = try await IMIntegrationFixture.participant(api,
                                                                  test: self,
                                                                  keepForUI: keepForUI)
        let at = a["token"].text
        let bt = b["token"].text
        _ = try await api.request("me",
                                  method: "PATCH",
                                  body: ["displayName": .string("Native mention peer")],
                                  token: bt)
        let request = try await api.request("contacts/requests",
                                            method: "POST",
                                            body: ["userId": b["user"]["id"], "requestId": .string(UUID().uuidString)],
                                            token: at)
        _ = try await api.request("contacts/requests/" + request["id"].text + "/accept",
                                  method: "POST",
                                  token: bt)
        let group = try await api.request("conversations",
                                          method: "POST",
                                          body: [
                "kind": .string("group"), "title": .string("Native interactions"),
                "memberIds": .array([b["user"]["id"]]),
            ],
                                          token: at)
        let source = try await IMIntegrationFixture.postSealed("Native announcement source",
                                                               conversation: group,
                                                               session: session)
        try await IMIntegrationFixture.assertSealed(source,
                                                    session: peer,
                                                    expected: "Native announcement source")
        let writer = IMAnnouncementService(session: session) { path, method, body in
            let result = try await api.request(path,
                                               method: method,
                                               body: body,
                                               token: at)
            if method == "PUT" {
                throw IMAPIError(status: 0,
                                 code: "TRANSPORT_UNKNOWN",
                                 message: "Controlled native fixture response loss")
            }
            return result
        }
        do {
            _ = try await writer.publish(source)
            XCTFail("Expected response loss")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.code,
                           "TRANSPORT_UNKNOWN")
        }
        XCTAssertNotNil(try writer.pending(group["id"].text))
        return (session, peer, source)
    }

    func testPrepareMentionAnnouncementUIFixture() async throws {
        let api = try await IMIntegrationFixture.sealedClient()
        let (session, peer, source) = try await interactionFixture(api,
                                                                   keepForUI: prepareExternalUI)
        let conversation = source["conversationId"].text
        let writer = IMAnnouncementService(session: session)
        let pending = try XCTUnwrap(writer.pending(conversation))
        let remote = try await IMAnnouncementService(session: peer).load(conversation)
        XCTAssertEqual(remote["message"]["id"],
                       source["id"])
        if prepareExternalUI {
            try saveUIProfile(session,
                              name: "interactions")
            UserDefaults.standard.set(peer.profile,
                                      forKey: "ui-interaction-peer-profile")
            UserDefaults.standard.set(session.deployment,
                                      forKey: "ui-interaction-deployment")
            UserDefaults.standard.set(conversation,
                                      forKey: "ui-interaction-conversation")
            return
        }
        let confirmation = try await writer.checkOriginal(conversation)
        XCTAssertEqual(confirmation["operationId"],
                       pending["id"])
        XCTAssertNil(try writer.pending(conversation))
    }

    // 独立执行时由正式会话发送。跨进程验收则只查 UI 已完成的结果，缺少准备数据必须报错。
    func testVerifyNativeInteractionUIAcceptedOnServer() async throws {
        let api = try await IMIntegrationFixture.sealedClient()
        let peer: IMSession
        let conversation: String
        if ProcessInfo.processInfo.environment["JOBS_IM_NATIVE_UI_FIXTURE"] == "verify" {
            let defaults = UserDefaults.standard
            let descriptor = try await api.request("bootstrap")
            guard defaults.string(forKey: "ui-interaction-deployment") == descriptor["deploymentId"].text else {
                throw IMAPIError(status: 0,
                                 code: "INTERACTION_FIXTURE_REQUIRED",
                                 message: "请在同一实例上先运行 prepare 和交互 UI 测试")
            }
            conversation = try XCTUnwrap(defaults.string(forKey: "ui-interaction-conversation"))
            peer = IMSession(store: IMSession.shared.store)
            peer.profile = try XCTUnwrap(defaults.string(forKey: "ui-interaction-peer-profile"))
            peer.deployment = descriptor["deploymentId"].text
            peer.restoreEpoch = descriptor["restoreEpoch"].text
            peer.api = api
            try peer.authentication.restore()
            _ = try XCTUnwrap(peer.currentCredentialPair)
        } else {
            let (session, receiver, source) = try await interactionFixture(api,
                                                                          keepForUI: false)
            peer = receiver
            conversation = source["conversationId"].text
            let writer = IMAnnouncementService(session: session)
            _ = try await writer.checkOriginal(conversation)
            try await session.send("Native structured UI mention",
                                   conversation: conversation,
                                   mentionedUserIDs: [peer.user["id"].text])
            try await session.send("Native all UI mention",
                                   conversation: conversation,
                                   mentionAll: true)
            _ = try await writer.publish(source,
                                         expectedVersion: "1")
            _ = try await writer.clear(conversation,
                                       expectedVersion: "2")
        }
        let history = try await peer.action("conversations/" + conversation + "/messages?after=0",
                                            method: "GET")
        var messages: [String: IMJSON] = [:]
        for row in history["items"].list {
            let opened = try await IMIntegrationFixture.assertSealed(row,
                                                                     session: peer)
            messages[opened.text] = row
        }
        let selected = try XCTUnwrap(messages["Native structured UI mention"])
        let all = try XCTUnwrap(messages["Native all UI mention"])
        XCTAssertEqual(selected["mentionedMe"],
                       .bool(true))
        XCTAssertEqual(selected["mentionedUserIds"].list,
                       [peer.user["id"]])
        XCTAssertEqual(all["mentionedMe"],
                       .bool(true))
        XCTAssertEqual(all["mentionAll"],
                       .bool(true))
        let announcement = try await IMAnnouncementService(session: peer).load(conversation)
        XCTAssertEqual(announcement["state"].text,
                       "empty")
        XCTAssertEqual(announcement["version"].text,
                       "3")
    }
}
