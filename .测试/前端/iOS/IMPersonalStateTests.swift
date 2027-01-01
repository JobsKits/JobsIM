//
//  IMPersonalStateTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月16日，星期一.
//

import UIKit
import XCTest
import Foundation
@testable import JobsIM      // JobsIM 应用测试入口
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsIMStorage         // 即时通讯本地存储
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMPersonalStateTests: XCTestCase {

    func testSharedThemeFollowsAppPreferenceAndSceneAppearance() async throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Overriding the host scene's system appearance requires iOS 17.")
        }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = try XCTUnwrap((scene.delegate as? SceneDelegate)?.window)
        let originalPreference = IMThemePreference.current
        let originalSetting = UserDefaults.standard.object(forKey: "theme")
        let previousOverride = scene.traitOverrides.contains(UITraitUserInterfaceStyle.self)
            ? scene.traitOverrides.userInterfaceStyle : nil
        defer {
            if let previousOverride {
                scene.traitOverrides.userInterfaceStyle = previousOverride
            } else {
                scene.traitOverrides.remove(UITraitUserInterfaceStyle.self)
            }
            originalPreference.select()
            UserDefaults.standard.set(originalSetting,
                                      forKey: "theme")
        }

        let label = UILabel.jobsMake {
            $0.byTextColor(JobsCor.label)
        }
        IMThemePreference.light.select()
        XCTAssertEqual(label.textColor,
                       UIColor.black)
        var events: [String] = []
        let observer = NSObject.onNotification(IMSettingsVC.themePreferenceDidChange.rawValue,
                                               on: .main) { note in
            if let mode = note.userInfo?["theme"] as? String {
                events.append(mode)
            }
        }
        defer {
            observer.cancel()
        }
        IMThemePreference.dark.select()
        IMThemePreference.dark.select()
        XCTAssertEqual(label.textColor,
                       UIColor.white)
        XCTAssertEqual(window.overrideUserInterfaceStyle,
                       .dark)
        IMThemePreference.system.select()
        XCTAssertEqual(window.overrideUserInterfaceStyle,
                       .unspecified)
        XCTAssertEqual(events,
                       ["dark",
                        "system"])
        let systemIsDark = scene.traitCollection.userInterfaceStyle == .dark
        XCTAssertEqual(label.textColor,
                       systemIsDark ? UIColor.white : UIColor.black)

        let systemChanged = expectation(description: "Scene appearance reached the bound shared control")
        let systemObserver = NSObject.onNotification(IMSettingsVC.themePreferenceDidChange.rawValue,
                                                     on: .main) { _ in
            systemChanged.fulfill()
        }
        defer {
            systemObserver.cancel()
        }
        scene.traitOverrides.userInterfaceStyle = systemIsDark ? .light : .dark
        await fulfillment(of: [systemChanged],
                          timeout: 5)
        XCTAssertEqual(label.textColor,
                       systemIsDark ? UIColor.black : UIColor.white)
        XCTAssertEqual(events,
                       ["dark",
                        "system",
                        "system"])
    }

    private let conversation = "11111111-1111-4111-8111-111111111111"
    private let message = "22222222-2222-4222-8222-222222222222"
    private var namespace: IMNamespace {
        return IMNamespace(profile: "owned-self-" + conversation,
                           account: "55555555-5555-4555-8555-555555555555",
                           demo: false,
                           restoreEpoch: "2",
                           deploymentID: "66666666-6666-4666-8666-666666666666",
                           sourceContextID: "personal",
                           deviceID: "77777777-7777-4777-8777-777777777777")
    }

    private func original(_ kind: String = "draft") -> IMJSON {
        let body: IMJSON = .object(["requestId": .string("opaque-original-request"), "revisionEpoch": .string("2"),
                                    "expectedVersion": .string("9007199254740993"), "draftAdmission": .string("da1.original"),
                                    "ownedText": .string("Independent \"text\"\n原字节"), "reply": .null])
        return .object(["id": .string("opaque-original-request"), "path": .string("conversations/" + conversation + "/" + kind),
                        "method": .string("PUT"), "conversationId": .string(conversation), "familyId": .string("owned-family"),
                        "body": body, "state": .string("pending")])
    }

    private func result(_ status: String = "applied") -> IMJSON {
        return .object(["operationId": .string("33333333-3333-4333-8333-333333333333"), "status": .string(status),
                        "current": .bool(false), "result": .object(["revisionEpoch": .string("2"), "version": .string("9007199254740994"),
                        "contentState": .string("owned"), "replyState": .string("none")])])
    }

    private func draft() -> IMJSON {
        return .object(["id": .string(message), "scopeId": .string(namespace.deploymentID), "sourceContextId": .string("personal"),
                        "userId": .string(namespace.account), "conversationId": .string(conversation), "revisionEpoch": .string("2"),
                        "version": .string("9007199254740993"), "contentState": .string("owned"), "ownedText": .string("own input"),
                        "replyState": .string("none"), "reply": .null, "draftAdmission": .string("da1.original"), "writable": .bool(true)])
    }

    func testExactDraftValidatesPrincipalEpochOriginalStringsAndSeparateAdmission() throws {
        let value = draft()
        try IMPersonalStateService.validateCurrent(value,
                                                   kind: "draft",
                                                   conversation: conversation,
                                                   namespace: namespace)
        for wrong in [value.setting("userId",
                                    .string(message)),
                      value.setting("version",
                                    .number(1)),
                      value.setting("draftAdmission",
                                    .string("dr1.not-a-draft-admission")),
                      value.setting("revisionEpoch",
                                    .string("1"))] {
            XCTAssertThrowsError(try IMPersonalStateService.validateCurrent(wrong,
                                                                            kind: "draft",
                                                                            conversation: conversation,
                                                                            namespace: namespace))
        }
        XCTAssertEqual(value["version"].text,
                       "9007199254740993")
    }

    func testDraftReadonlyQueryPreservesFullBodyAndMethodWithoutNewProof() {
        let pending = original()
        let query = IMPersonalStateService.resultQuery(pending)
        XCTAssertEqual(query,
                       ["method": pending["method"], "body": pending["body"]])
        XCTAssertEqual(pending["body"]["draftAdmission"],
                       .string("da1.original"))
        XCTAssertNil(query["requestId"])
        XCTAssertEqual(IMPersonalStateService.resultQuery(pending.setting("method",
                                                                          .string("DELETE")))["method"],
                       .string("DELETE"))
    }

    func testPreparedAndRetiredAreDistinctFromAppliedAndDoNotCarryOldText() throws {
        for status in ["prepared",
                       "applied",
                       "retired"] {
            try IMPersonalStateService.validateResult(result(status),
                                                      original: original(),
                                                      namespace: namespace)
        }
        XCTAssertThrowsError(try IMPersonalStateService.validateResult(result("unknown"),
                                                                       original: original(),
                                                                       namespace: namespace))
        let leaked = result().setting("result",
                                      result()["result"].setting("ownedText",
                                                                 .string("old server body")))
        XCTAssertThrowsError(try IMPersonalStateService.validateResult(leaked,
                                                                       original: original(),
                                                                       namespace: namespace))
    }

    func testReadServerOperationUUIDDoesNotNeedToEqualClientNonceAndIDsStayExact() throws {
        let body: IMJSON = .object(["revisionEpoch": .string("2"), "membershipGeneration": .string("4"),
                                    "observedMessageIds": .array([.string(message)]), "requestId": .string("client-nonce-32hex")])
        let pending = original("read").setting("body",
                                               body)
        let value = result().setting("result",
                                     .object(["revisionEpoch": .string("2"), "version": .string("1"),
            "membershipGeneration": .string("4"), "readPoint": .object(["epoch": .string("2"), "sequence": .string("0")]),
            "observedMessageIds": .array([.string(message)]), "countStatus": .string("not_computed")]))
        try IMPersonalStateService.validateResult(value,
                                                  original: pending,
                                                  namespace: namespace)
        XCTAssertNotEqual(value["operationId"],
                          body["requestId"])
        XCTAssertThrowsError(try IMPersonalStateService.validateResult(value.setting("result",
                                                                                     value["result"].setting("observedMessageIds",
                                                                                                             .array([]))),
                                                                       original: pending,
                                                                       namespace: namespace))
        let currentRead: IMJSON = .object(["membershipGeneration": .string("4"), "writable": .bool(true),
                                           "countStatus": .string("exact_current_source")])
        try IMPersonalStateService.requireObservedMembership(currentRead,
                                                             original: "4")
        XCTAssertThrowsError(try IMPersonalStateService.requireObservedMembership(currentRead,
                                                                                  original: "3"))
    }

    private func readFixture() throws -> (IMLocalStore, IMJSON, IMJSON) {
        let store = try IMLocalStore(path: ":memory:")
        let selected = try store.syncSelectSchema(namespace: namespace,
                                                   expected: store.syncState(namespace: namespace),
                                                   schema: "2")
        let ready = selected.setting("restriction",
                                     .string(""))
            .setting("permissionGeneration",
                     .string("unchanged"))
            .setting("streamId",
                     .string(UUID().uuidString.lowercased()))
        let baseline = try store.syncUpdate(namespace: namespace,
                                            expected: selected,
                                            next: ready)
        let pending = original("read").setting("body",
                                               .object(["revisionEpoch": .string(namespace.restoreEpoch),
                                                        "requestId": original("read")["id"],
                                                        "membershipGeneration": .string("4"),
                                                        "observedMessageIds": .array([.string(message)])]))
        try store.save([pending],
                       collection: "self-state-operations",
                       namespace: namespace)
        try store.save([.object(["id": .string(conversation), "state": .string("active"),
                                 "membershipGeneration": .string("4")])],
                       collection: "conversations",
                       namespace: namespace)
        return (store, baseline, pending)
    }

    func testReadCanFinishAfterEmptySyncAndOnlyClearsObservedUnread() throws {
        let (store, before, pending) = try readFixture()
        let unread = "unread:" + conversation
        let other = "44444444-4444-4444-8444-444444444444"
        try store.save([message, other].map {
            .object(["id": .string($0)])
        },
                       collection: unread,
                       namespace: namespace)
        let applied = result().setting("current",
                                       .bool(true))
            .setting("result",
                     .object(["revisionEpoch": .string("2"), "version": .string("1"),
                              "membershipGeneration": .string("4"), "countStatus": .string("not_computed"),
                              "readPoint": .object(["epoch": .string("2"), "sequence": .string("0")]),
                              "observedMessageIds": .array([.string(message)])]))
        let after = try store.syncUpdate(namespace: namespace,
                                         expected: before,
                                         next: before)
        try IMPersonalStateService.validateResult(applied,
                                                  original: pending,
                                                  namespace: namespace)
        XCTAssertThrowsError(try store.completeSelfStateOperation(namespace: namespace,
                                                                  expectedGuard: before,
                                                                  original: pending,
                                                                  result: applied))
        let current = try IMPersonalStateService.completionGuard(for: pending,
                                                                 previous: before,
                                                                 namespace: namespace,
                                                                 store: store)
        XCTAssertEqual(current,
                       after)
        try store.completeSelfStateOperation(namespace: namespace,
                                             expectedGuard: current,
                                             original: pending,
                                             result: applied)
        let saved = try XCTUnwrap(store.list("self-state-operations",
                                             namespace: namespace).first)
        XCTAssertEqual(saved["state"],
                       .string("applied"))
        XCTAssertEqual(saved["body"],
                       pending["body"])
        XCTAssertEqual(try store.list(unread,
                                      namespace: namespace).map { $0["id"].text },
                       [other])
    }

    func testReadCannotCrossMembershipPermissionOrSnapshotChanges() throws {
        for key in ["membershipGeneration", "permissionGeneration", "restriction", "snapshotIntent", "streamId"] {
            let (store, before, pending) = try readFixture()
            let updated: IMJSON
            if key == "membershipGeneration" {
                try store.save([.object(["id": .string(conversation), "state": .string("active"),
                                         "membershipGeneration": .string("5")])],
                               collection: "conversations",
                               namespace: namespace)
                updated = before
            } else {
                updated = before.setting(key,
                                         .string("changed"))
            }
            _ = try store.syncUpdate(namespace: namespace,
                                     expected: before,
                                     next: updated)
            XCTAssertThrowsError(try IMPersonalStateService.completionGuard(for: pending,
                                                                            previous: before,
                                                                            namespace: namespace,
                                                                            store: store),
                                 key)
        }
    }

    func testReadProgressDoesNotRebindOtherOperationsOrBypassStoreComparison() throws {
        let (store, before, pending) = try readFixture()
        let after = try store.syncUpdate(namespace: namespace,
                                         expected: before,
                                         next: before.setting("position",
                                                              .string("1")))
        XCTAssertThrowsError(try IMPersonalStateService.completionGuard(for: original(),
                                                                        previous: before,
                                                                        namespace: namespace,
                                                                        store: store))
        let current = try IMPersonalStateService.completionGuard(for: pending,
                                                                 previous: before,
                                                                 namespace: namespace,
                                                                 store: store)
        _ = try store.syncUpdate(namespace: namespace,
                                 expected: after,
                                 next: after)
        XCTAssertThrowsError(try store.completeSelfStateOperation(namespace: namespace,
                                                                  expectedGuard: current,
                                                                  original: pending,
                                                                  result: result()))
    }

    func testEditorAdoptionRejectsLateLocalTextReplyAndMentionChanges() throws {
        let original = IMPersonalEditorSnapshot(text: "unsent input",
                                                reply: .null,
                                                mentionIDs: [],
                                                mentionAll: false)
        try original.requireUnchanged(original)
        for current in [IMPersonalEditorSnapshot(text: "new input",
                                                 reply: .null,
                                                 mentionIDs: [],
                                                 mentionAll: false),
                        IMPersonalEditorSnapshot(text: original.text,
                                                 reply: .object(["messageId": .string(message)]),
                                                 mentionIDs: [],
                                                 mentionAll: false),
                        IMPersonalEditorSnapshot(text: original.text,
                                                 reply: .null,
                                                 mentionIDs: [message],
                                                 mentionAll: false)] {
            XCTAssertThrowsError(try original.requireUnchanged(current))
        }
    }

    func testRecoveryListsHideByDefaultKeepManualUnreadAndSortOriginalPinRank() {
        func row(
            _ id: String,
            _ view: [String: IMJSON],
            count: String = "0"
        ) -> IMJSON {
            return .object(["id": .string(id), "kind": .string("group"), "unreadCount": .string(count), "personalView": .object(view)])
        }
        let values = [row("ordinary",
                          [:]),
                      row("archived",
                          ["archived": .bool(true)]),
                      row("hidden",
                          ["hidden": .bool(true)]),
                      row("hidden-archive",
                          ["archived": .bool(true), "hidden": .bool(true)]),
                      row("manual",
                          ["manualUnread": .bool(true), "pinnedRank": .number(2)])]
        XCTAssertEqual(IMPersonalStateService.displayedConversations(values,
                                                                     filter: 0).map {
                                                                         $0["id"].text
                                                                     },
                       ["manual",
                        "ordinary"])
        XCTAssertEqual(IMPersonalStateService.displayedConversations(values,
                                                                     filter: 1).map {
                                                                         $0["id"].text
                                                                     },
                       ["manual"])
        XCTAssertEqual(IMPersonalStateService.displayedConversations(values,
                                                                     filter: 3).map {
                                                                         $0["id"].text
                                                                     },
                       ["archived"])
        XCTAssertEqual(IMPersonalStateService.displayedConversations(values,
                                                                     filter: 4).map {
                                                                         $0["id"].text
                                                                     },
                       ["hidden",
                        "hidden-archive"])
        XCTAssertEqual(values[1]["personalView"]["archived"],
                       .bool(true))
        let retired = original().setting("state",
                                         .string("retired"))
        XCTAssertEqual(IMPersonalStateService.recoverableDraftConversations(drafts: [],
                                                                            operations: [retired],
                                                                            family: "owned-family",
                                                                            epoch: "2"),
                       Set([conversation]))
        XCTAssertTrue(IMPersonalStateService.recoverableDraftConversations(drafts: [],
                                                                           operations: [retired],
                                                                           family: "different-family",
                                                                           epoch: "2").isEmpty)
        XCTAssertTrue(IMPersonalStateService.recoverableDraftConversations(drafts: [],
                                                                           operations: [retired],
                                                                           family: "owned-family",
                                                                           epoch: "3").isEmpty)
    }

    func testPendingIncomingCountUsesOnlyUnprocessedPeerMessages() {
        let account = namespace.account
        let generation = IMJSON.string("4")
        let room: IMJSON = .object(["id": .string(conversation), "membershipGeneration": generation,
                                    "unreadCount": .string("99"), "personalView": .object(["manualUnread": .bool(true)])])
        func row(
            _ id: String,
            _ sequence: String,
            sender: String = "peer"
        ) -> IMJSON {
            return .object(["id": .string(id), "senderId": .string(sender), "status": .string("accepted"),
                            "creationEpoch": .string("2"), "creationSequence": .string(sequence)])
        }
        let read: IMJSON = .object(["membershipGeneration": generation, "writable": .bool(true),
                                    "readPoint": .object(["epoch": .string("2"), "sequence": .string("9007199254740993")])])
        let observed: IMJSON = .object(["messageId": .string("observed"), "membershipGeneration": generation,
                                        "currentlyApplicable": .bool(true), "eligibleAtObservation": .bool(true)])
        let input = [row("old",
                         "9007199254740993"),
                     row("observed",
                         "9007199254740994"),
                     row("pending",
                         "9007199254740995"),
                     row("self",
                         "9007199254740996",
                         sender: account),
                     row("deleted",
                         "9007199254740997").setting("deleted",
                                                     .bool(true)),
                     row("draft",
                         "9007199254740998",
                         sender: ""),
                     row("queued",
                         "9007199254740999").setting("status",
                                                     .string("queued"))]
        XCTAssertEqual(IMConversationListState.countPendingIncoming(input,
                                                                    unread: [],
                                                                    conversation: room,
                                                                    account: account,
                                                                    authoritative: true,
                                                                    read: read,
                                                                    observations: [observed],
                                                                    cutoff: nil,
                                                                    explicitRead: .null),
                       1)
        XCTAssertEqual(IMConversationListState.countPendingIncoming(input,
                                                                    unread: [],
                                                                    conversation: room,
                                                                    account: account,
                                                                    authoritative: false,
                                                                    read: .null,
                                                                    observations: [],
                                                                    cutoff: nil,
                                                                    explicitRead: .null),
                       0)
        let marker: IMJSON = .object(["creationEpoch": .string("2"), "creationSequence": .string("9007199254740995")])
        XCTAssertEqual(IMConversationListState.countPendingIncoming(input,
                                                                    unread: [input[2]],
                                                                    conversation: room,
                                                                    account: account,
                                                                    authoritative: false,
                                                                    read: .null,
                                                                    observations: [],
                                                                    cutoff: nil,
                                                                    explicitRead: marker),
                       0)
    }

    func testFinalIncomingDecisionReturnsToContactsAndClearsOnlyThatBadge() async throws {
        let session = IMSession.shared
        let previous = (session.demo, session.user)
        session.demo = true
        session.user = .object(["id": .string(UUID().uuidString)])
        let ns = session.namespace
        let requests = (0..<2).map { _ in
            IMJSON.object(["id": .string(UUID().uuidString),
                           "recipientId": .string(ns.account),
                           "requesterId": .string(UUID().uuidString),
                           "requesterName": .string("Friend"),
                           "state": .string("pending")])
        }
        defer {
            for request in requests {
                try? session.store.remove(request["id"].text,
                                          collection: "contact-requests",
                                          namespace: ns)
            }
            session.user = previous.1
            session.demo = previous.0
        }
        try session.store.save(requests,
                               collection: "contact-requests",
                               namespace: ns)
        let root = IMRootVC()
        root.loadViewIfNeeded()
        let navigation = try XCTUnwrap(root.viewControllers?.first as? UINavigationController)
        let contacts = try XCTUnwrap(navigation.topViewController as? IMContactsVC)
        let pending = IMContactRequestsVC()
        navigation.pushViewController(pending,
                                      animated: false)
        pending.loadViewIfNeeded()
        pending.viewWillAppear(false)
        let table = UITableView()
        for _ in 0..<100 where pending.numberOfSections(in: table) != 2 {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(pending.numberOfSections(in: table),
                       2)
        let badge = try XCTUnwrap(root.tabBar.items?.first)
        XCTAssertEqual(badge.badgeValue,
                       "2")
        pending.resolveRequest(requests[0]["id"].text,
                               accept: false)
        for _ in 0..<100 where badge.badgeValue != "1" {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(badge.badgeValue,
                       "1")
        XCTAssertTrue(navigation.topViewController === pending)
        pending.resolveRequest(requests[1]["id"].text,
                               accept: true)
        for _ in 0..<100 where navigation.topViewController !== contacts {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertTrue(navigation.topViewController === contacts)
        XCTAssertNil(badge.badgeValue)
    }

    func testTabUsesOnlyCurrentExactSourceForSameAccountEpochAndMembership() {
        let thread: IMJSON = .object(["id": .string(conversation), "membershipGeneration": .string("4")])
        let direct: IMJSON = .object(["id": .string(message), "scopeId": .string(namespace.deploymentID),
                                      "sourceContextId": .string("personal"), "userId": .string(namespace.account),
                                      "conversationId": .string(conversation), "revisionEpoch": .string("2"),
                                      "version": .string("7"), "membershipGeneration": .string("4"), "writable": .bool(true),
                                      "readPoint": .object(["epoch": .string("0"), "sequence": .string("0")]),
                                      "countStatus": .string("exact_current_source"), "countSourceWatermark": .string("901"),
                                      "unreadCount": .string("8")])
        XCTAssertEqual(IMConversationListState.verifiedTabRead(direct,
                                                               for: thread,
                                                               in: namespace),
                       direct)
        for (key, wrong) in [("scopeId", IMJSON.string("other")),
                             ("userId", .string("other")),
                             ("sourceContextId", .string("other")),
                             ("conversationId", .string(message)),
                             ("revisionEpoch", .string("3")),
                             ("membershipGeneration", .string("3")),
                             ("writable", .bool(false)),
                             ("countStatus", .string("not_computed")),
                             ("countSourceWatermark", .number(9)),
                             ("unreadCount", .string("~8"))] {
            XCTAssertNil(IMConversationListState.verifiedTabRead(direct.setting(key,
                                                                                wrong),
                                                                 for: thread,
                                                                 in: namespace),
                         key)
        }
        XCTAssertNil(IMConversationListState.verifiedTabRead(nil,
                                                             for: thread,
                                                             in: namespace))
        XCTAssertNil(IMConversationListState.verifiedTabRead(direct,
                                                             for: thread,
                                                             in: namespace,
                                                             cachedRead: direct.setting("version",
                                                                                        .string("8"))))
    }

    func testTabDismissedExactCountSuppressesLateHistoryAndSurvivesEqualTotalWithNewDelivery() {
        typealias Room = IMConversationListState.TabRoom
        func row(_ sequence: String) -> IMJSON {
            .object(["creationEpoch": .string("2"), "creationSequence": .string(sequence)])
        }
        let marker = IMJSON.object(["count": .string("8"), "generation": .string("4"), "cursor": .string("2:100")])
        let downloaded = ["cached": row("80")]
        let dismissed: Set<String> = ["cached"]
        let before = Room(generation: "4",
                          epoch: "2",
                          incoming: downloaded,
                          exactCount: 8)
        XCTAssertEqual(before.visible(since: .null,
                                      dismissedIDs: []),
                       8)
        XCTAssertEqual(before.visible(since: marker,
                                      dismissedIDs: dismissed),
                       0)
        let late = downloaded.merging(["late": row("95")]) { old, _ in
            old
        }
        XCTAssertEqual(Room(generation: "4",
                            epoch: "2",
                            incoming: late,
                            exactCount: nil)
            .visible(since: marker,
                     dismissedIDs: dismissed),
                       0)
        XCTAssertEqual(Room(generation: "4",
                            epoch: "2",
                            incoming: late,
                            exactCount: 11)
            .visible(since: marker,
                     dismissedIDs: dismissed),
                       3)
        let new = late.merging(["new": row("101")]) { old, _ in
            old
        }
        XCTAssertEqual(Room(generation: "4",
                            epoch: "2",
                            incoming: new,
                            exactCount: 8)
            .visible(since: marker,
                     dismissedIDs: dismissed),
                       1)
        XCTAssertEqual(Room(generation: "4",
                            epoch: "2",
                            incoming: new,
                            exactCount: 0)
            .visible(since: marker,
                     dismissedIDs: dismissed),
                       0)
        XCTAssertEqual(Room(generation: "5",
                            epoch: "2",
                            incoming: [:],
                            exactCount: 2)
            .visible(since: marker,
                     dismissedIDs: dismissed),
                       2)
        XCTAssertEqual(Room(generation: "4",
                            epoch: "2",
                            incoming: [:],
                            exactCount: nil).count,
                       0)
        let notice = IMJSON.object(["id": .string("dismissed"), "rooms": .object(["room": marker])])
        let readElsewhere = Room(generation: "4",
                                 epoch: "2",
                                 incoming: [:],
                                 exactCount: 0)
        let reconciled = IMConversationListState.reconciledNotice(notice,
                                                                  rooms: ["room": readElsewhere])
        XCTAssertEqual(Room(generation: "4",
                            epoch: "2",
                            incoming: [:],
                            exactCount: 2)
            .visible(since: reconciled["rooms"]["room"],
                     dismissedIDs: dismissed),
                       2)
        XCTAssertEqual(Room(generation: "4",
                            epoch: "2",
                            incoming: [:],
                            exactCount: 3,
                            readThrough: 100)
            .visible(since: marker,
                     dismissedIDs: dismissed),
                       3)
    }

    func testDismissDisplayedTabDuringOfflineUsesOriginalSnapshotAndDoesNotAbsorbLaterTail() throws {
        typealias Room = IMConversationListState.TabRoom
        let session = IMSession.shared
        let previous = (session.demo, session.user)
        session.demo = true
        session.user = .object(["id": .string(UUID().uuidString)])
        let ns = session.namespace
        defer {
            try? session.store.remove("dismissed",
                                      collection: "message-tab-notices",
                                      namespace: ns)
            session.user = previous.1
            session.demo = previous.0
        }
        let shown = Room(generation: "4",
                         epoch: ns.restoreEpoch,
                         incoming: [:],
                         exactCount: 5,
                         readVersion: "7",
                         sourceWatermark: "900")
        try IMConversationListState.dismissTabRooms(["room": shown],
                                                    in: ns)
        let notice = IMConversationListState.tabNotice(in: ns)
        let marker = notice["rooms"]["room"]
        XCTAssertEqual(shown.visible(since: marker,
                                     dismissedIDs: []),
                       0)
        XCTAssertEqual(marker["cursor"],
                       .null)
        var later = Room(generation: "4",
                         epoch: ns.restoreEpoch,
                         incoming: [:],
                         exactCount: 6,
                         historyCursor: ns.restoreEpoch + ":30",
                         readVersion: "7",
                         sourceWatermark: "901")
        let newer = IMConversationListState.reconciledNotice(notice,
                                                             rooms: ["room": later])
        XCTAssertEqual(newer["rooms"]["room"]["cursor"],
                       .null)
        XCTAssertEqual(later.visible(since: newer["rooms"]["room"],
                                     dismissedIDs: []),
                       1)
        later.sourceWatermark = "900"
        let inconsistent = IMConversationListState.reconciledNotice(notice,
                                                                    rooms: ["room": later])
        XCTAssertEqual(inconsistent["rooms"]["room"]["cursor"],
                       .null)
        var matching = shown
        matching.historyCursor = ns.restoreEpoch + ":25"
        let originalSource = IMConversationListState.reconciledNotice(notice,
                                                                      rooms: ["room": matching])
        XCTAssertEqual(originalSource["rooms"]["room"]["cursor"],
                       .string(ns.restoreEpoch + ":25"))
    }

    func testTabDismissalSurvivesRefreshAndPreservesConversationUnread() throws {
        let session = IMSession.shared
        let previous = (session.demo, session.user)
        session.demo = true
        session.user = .object(["id": .string(UUID().uuidString)])
        let ns = session.namespace
        let room = UUID().uuidString
        let incoming: IMJSON = .object(["id": .string("first"), "senderId": .string("peer")])
        let next = incoming.setting("id",
                                    .string("next"))
        let thread: IMJSON = .object(["id": .string(room), "kind": .string("direct"), "unreadCount": .number(1)])
        defer {
            for entry in [("conversations", room),
                          ("message-tab-notices", "dismissed"),
                          ("messages:" + room, "first"),
                          ("messages:" + room, "next"),
                          ("unread:" + room, "next"),
                          ("unread:" + room, "first")] {
                try? session.store.remove(entry.1,
                                          collection: entry.0,
                                          namespace: ns)
            }
            session.user = previous.1
            session.demo = previous.0
        }
        try session.store.save([thread],
                               collection: "conversations",
                               namespace: ns)
        for collection in ["messages:" + room,
                           "unread:" + room] {
            try session.store.save([incoming],
                                   collection: collection,
                                   namespace: ns)
        }

        let root = IMRootVC()
        root.loadViewIfNeeded()
        root.refreshMessageBadge()
        let tab = try XCTUnwrap(root.tabBar.items?[IMRootVC.messagesTabIndex])
        XCTAssertEqual(tab.badgeValue,
                       "1")
        try IMConversationListState.dismissTabRooms(IMConversationListState.tabRooms(in: ns),
                                                    in: ns)
        root.refreshMessageBadge()
        XCTAssertNil(tab.badgeValue)
        XCTAssertEqual(try session.store.list("unread:" + room,
                                              namespace: ns),
                       [incoming])
        XCTAssertEqual(try session.store.list("conversations",
                                              namespace: ns),
                       [thread])

        // The new arrival must reappear even when another message became read and the total stayed at one.
        try session.store.remove("first",
                                 collection: "unread:" + room,
                                 namespace: ns)
        for collection in ["messages:" + room,
                           "unread:" + room] {
            try session.store.save([next],
                                   collection: collection,
                                   namespace: ns)
        }
        root.refreshMessageBadge()
        XCTAssertEqual(tab.badgeValue,
                       "1")
        session.user = .object(["id": .string(UUID().uuidString)])
        XCTAssertTrue(IMConversationListState.tabNotice(in: session.namespace) == .null)
    }

    func testInterruptedReadRequiresEveryOriginalRowInTheSameMembership() {
        let original: IMJSON = .object([
            "method": .string("PUT"),
            "body": .object(["requestId": .string("original"),
                             "membershipGeneration": .string("2"),
                             "revisionEpoch": .string("7"),
                             "observedMessageIds": .array([.string("a"),
                                                           .string("b")])])
        ])
        func allowed(
            _ visible: Set<String>,
            generation: String = "2",
            epoch: String = "7"
        ) -> Bool {
            return IMPersonalStateService.mayRetryObservation(original,
                                                              visible: visible,
                                                              membership: .string(generation),
                                                              epoch: epoch)
        }
        XCTAssertTrue(allowed(["a",
                               "b",
                               "c"]))
        XCTAssertFalse(allowed(["b",
                                "c"]))
        XCTAssertFalse(allowed(["a",
                                "b"],
                               generation: "3"))
        XCTAssertFalse(allowed(["a",
                                "b"],
                               epoch: "8"))
    }

    func testRosterOnlyMarksOwnerAndAdministratorsAndRemovesOldRoles() throws {
        let cell = IMGroupRosterCell(style: .default,
                                     reuseIdentifier: nil)
        func view(
            in root: UIView,
            named id: String
        ) -> UIView? {
            if root.accessibilityIdentifier == id {
                return root
            }
            for child in root.subviews {
                if let match = view(in: child,
                                    named: id) {
                    return match
                }
            }
            return nil
        }
        func render(_ role: String) {
            let people: [IMJSON] = [.object(["id": .string("a"), "username": .string("A"), "role": .string("owner")]),
                                    .object(["id": .string("b"), "username": .string("B"), "role": .string(role)]),
                                    .object(["id": .string("c"), "username": .string("C"), "role": .string("member")])]
            cell.configure(members: people,
                           ownerID: "a",
                           open: { _ in },
                           remove: {},
                           add: {})
            cell.frame = CGRect(x: 0,
                                y: 0,
                                width: 340,
                                height: 204)
            cell.layoutIfNeeded()
        }
        render("admin")
        for (id, key) in [("a", "owner"),
                          ("b", "groupAdminBadge")] {
            let tile = try XCTUnwrap(view(in: cell,
                                          named: "group.member." + id))
            let badge = try XCTUnwrap(view(in: tile,
                                           named: "group.member." + id + ".role") as? UILabel)
            XCTAssertEqual(badge.text?.trimmingCharacters(in: .whitespaces),
                           IMStrings.text(key))
            XCTAssertEqual(badge.textColor,
                           IMUI.destructiveText)
            XCTAssertEqual(badge.frame.maxX,
                           tile.bounds.maxX,
                           accuracy: 1)
            XCTAssertLessThanOrEqual(badge.frame.minY,
                                     0)
        }
        XCTAssertNil(view(in: cell,
                          named: "group.member.c.role"))
        for action in ["add",
                       "remove"] {
            let tile = try XCTUnwrap(view(in: cell,
                                          named: "group.roster." + action))
            let disc = try XCTUnwrap(tile.subviews.first {
                $0.layer.cornerRadius == 25
            })
            XCTAssertEqual(disc.bounds.width,
                           50)
            XCTAssertEqual(disc.bounds.height,
                           50)
        }
        render("member")
        XCTAssertNil(view(in: cell,
                          named: "group.member.b.role"))
    }

    func testReversingParkingDragDoesNotCrossLeftEdge() {
        let progress = [0,
                        250,
                        80,
                        -12].map {
                            IMChatParkingGesture.progress(translation: CGFloat($0),
                                                          width: 400)
                        }
        XCTAssertEqual(progress,
                       [0,
                        0.625,
                        0.2,
                        0])
        XCTAssertEqual(IMChatParkingGesture.destination(fraction: progress[3],
                                                        cancelled: false),
                       .chat)
    }

    func testParkingThresholdAndCancellation() {
        XCTAssertEqual(IMChatParkingGesture.destination(fraction: 0.24,
                                                        cancelled: false),
                       .chat)
        XCTAssertEqual(IMChatParkingGesture.destination(fraction: 0.25,
                                                        cancelled: false),
                       .list)
        XCTAssertEqual(IMChatParkingGesture.destination(fraction: 0.80,
                                                        cancelled: false),
                       .parked)
        XCTAssertEqual(IMChatParkingGesture.destination(fraction: 0.95,
                                                        cancelled: true),
                       .chat)
    }

    func testParkedButtonDeduplicatesAndClearsOnlyEntries() {
        let root = IMRootVC()
        root.loadViewIfNeeded()
        let first: IMJSON = .object(["id": .string("room-A")])
        let second: IMJSON = .object(["id": .string("room-B")])
        let parking = root.parkedChats
        parking.park(first)
        parking.park(second)
        parking.park(first)
        let button = root.view.subviews.first {
            $0.accessibilityIdentifier == "chat.parked"
        }
        XCTAssertEqual(button?.accessibilityValue,
                       "2")
        let badge = button?.subviews.compactMap {
            $0 as? IMUnreadCountBadge
        }.first
        XCTAssertEqual(badge?.text,
                       "2")
        XCTAssertEqual(badge?.isHidden,
                       false)
        XCTAssertEqual(badge?.textColor,
                       UIColor.white)
        XCTAssertTrue((badge?.frame.minY ?? 1) <= 0)
        XCTAssertTrue((badge?.frame.midX ?? 0) > (button?.bounds.midX ?? 0))
        XCTAssertEqual(badge?.frame.width,
                       badge?.frame.height)
        parking.remove("room-A")
        XCTAssertEqual(button?.accessibilityValue,
                       "1")
        XCTAssertEqual(badge?.isHidden,
                       true)
        root.motionEnded(.motionShake,
                         with: nil)
        XCTAssertNil(button?.superview)
        XCTAssertFalse(parking.clear())
    }

    func testOnlyFavoriteChangesKeepRenderedMessages() {
        let message: IMJSON = .object(["id": .string("A"), "text": .string("Hi")])
        let marked = message.setting("favorite",
                                     .bool(true))
        XCTAssertTrue(IMChatVC.sameMessagePresentation([message],
                                                       [marked]))
        XCTAssertTrue(IMChatVC.sameMessagePresentation([marked],
                                                       [message]))
        XCTAssertFalse(IMChatVC.sameMessagePresentation([marked],
                                                        [message.setting("text",
                                                                         .string("New"))]))
        XCTAssertFalse(IMChatVC.sameMessagePresentation([marked],
                                                        []))
    }

    func testMessageBatchEditingShakeRestoresNormalMode() async throws {
        let session = IMSession.shared
        let previous = (session.demo, session.user)
        session.demo = true
        session.user = .object(["id": .string(UUID().uuidString)])
        let namespace = session.namespace
        let id = UUID().uuidString
        let row: IMJSON = .object(["id": .string(id), "kind": .string("direct"), "title": .string("Peer")])
        defer {
            try? session.store.remove(id,
                                      collection: "conversations",
                                      namespace: namespace)
            session.user = previous.1
            session.demo = previous.0
        }
        try session.store.save([row],
                               collection: "conversations",
                               namespace: namespace)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let previousWindow = scene.windows.first {
            $0.isKeyWindow
        }
        let controller = IMConversationsVC()
        let window = UIWindow.make(scene: scene)
            .byRootViewController(controller)
            .byMakeKeyAndVisible()
        defer {
            window.byHidden(true)
                .byRootViewController(nil)
            previousWindow?.byMakeKeyAndVisible()
        }
        window.layoutIfNeeded()
        controller.viewWillAppear(false)
        defer {
            controller.viewDidDisappear(false)
        }
        for _ in 0..<100 where !controller.hasEditableConversations {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertTrue(controller.hasEditableConversations)
        controller.setBatchEditing(true,
                                   animated: false)
        XCTAssertTrue(controller.isBatchEditing)
        XCTAssertTrue(controller.canBecomeFirstResponder)

        controller.motionEnded(.motionShake,
                               with: nil)

        XCTAssertFalse(controller.isBatchEditing)
        XCTAssertFalse(controller.hasBatchSelection)
        XCTAssertFalse(controller.canBecomeFirstResponder)
    }

    func testLottieTabSelectionRendersGlyphAndRestoresNativeImage() async throws {
        let animation = IMTabSelectionAnimation()
        let tabs = [(0, "Contacts", IMRootVC.contactsSymbol),
                    (IMRootVC.messagesTabIndex, "Messages", IMRootVC.messagesSymbol)]
        for (tag, title, symbol) in tabs {
            let item = UITabBarItem.make(title,
                                         symbol: symbol,
                                         tag: tag)
            item.selectedImage = UIImage.make(symbol: symbol)
            let nativeSelection = try XCTUnwrap(item.selectedImage)
            item.badgeValue = "12"
            animation.play(on: item,
                           accent: .systemGreen)
            try await Task.sleep(for: .milliseconds(90))
            let rendered = try XCTUnwrap(item.selectedImage)
            XCTAssertNotEqual(rendered,
                              nativeSelection,
                              title)
            let provider = try XCTUnwrap(rendered.cgImage?.dataProvider?.data)
            XCTAssertTrue((provider as Data).contains {
                $0 != 0
            },
                          title)
            for _ in 0..<18 where item.selectedImage != nativeSelection {
                try await Task.sleep(for: .milliseconds(60))
            }
            XCTAssertEqual(item.selectedImage,
                           nativeSelection,
                           title)
            XCTAssertEqual(item.badgeValue,
                           "12")
        }
    }

    func testCoveredOrModalMessageCellIsNotAnObservation() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let previous = scene.windows.first {
            $0.isKeyWindow
        }
        let controller = UIViewController.jobsMake { _ in }
        let window = UIWindow.make(scene: scene)
            .byRootViewController(controller)
            .byMakeKeyAndVisible()
        defer {
            window.byHidden(true)
                .byRootViewController(nil)
            previous?.byMakeKeyAndVisible()
        }
        let table = UITableView.make()
            .byFrame(CGRect(x: 0,
                            y: 100,
                            width: 300,
                            height: 300))
            .byAddTo(controller.view)
        let cell = UITableViewCell.make(style: .default,
                                        reuseIdentifier: nil)
            .byFrame(CGRect(x: 0,
                            y: 0,
                            width: 300,
                            height: 80))
            .byAddTo(table)
        controller.view.byLayoutIfNeeded()
        XCTAssertTrue(IMChatVC.isActuallyVisible(cell,
                                                 table: table,
                                                 controller: controller))
        let overlay = UIView.jobsMake { view in
            view.byFrame(CGRect(x: 0,
                                y: 100,
                                width: 300,
                                height: 300))
                .byAddTo(controller.view)
        }
        XCTAssertFalse(IMChatVC.isActuallyVisible(cell,
                                                  table: table,
                                                  controller: controller))
        overlay.byRemoveFromSuperview()
        let modal = UIViewController.jobsMake { _ in }
        controller.present(modal,
                           animated: false)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertFalse(IMChatVC.isActuallyVisible(cell,
                                                  table: table,
                                                  controller: controller))
        controller.dismiss(animated: false)
    }

    func testCurrentGuardCanFinishOriginalPendingAfterReopenWithoutRebindingBody() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("self-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder,
                                                withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: folder)
        }
        let file = folder.appendingPathComponent("store.sqlite").path
        let pending = original()
        var first: IMLocalStore? = try IMLocalStore(path: file)
        let initial = try first!.syncState(namespace: namespace)
        try first!.save([pending],
                        collection: "self-state-operations",
                        namespace: namespace)
        try first!.syncRestrict(namespace: namespace,
                                reason: "TEST_NEW_GUARD")
        XCTAssertThrowsError(try first!.completeSelfStateOperation(namespace: namespace,
                                                                   expectedGuard: initial,
                                                                   original: pending,
                                                                   result: result()))
        first = nil
        let reopened = try IMLocalStore(path: file)
        let current = try XCTUnwrap(reopened.syncStateIfPresent(namespace: namespace))
        XCTAssertEqual(try reopened.list("self-state-operations",
                                         namespace: namespace).first,
                       pending)
        try reopened.completeSelfStateOperation(namespace: namespace,
                                                expectedGuard: current,
                                                original: pending,
                                                result: result())
        let done = try XCTUnwrap(reopened.list("self-state-operations",
                                               namespace: namespace).first)
        XCTAssertEqual(done["body"],
                       pending["body"])
        XCTAssertEqual(done["state"],
                       .string("applied"))
    }

    func testRejectedArchiveIsOriginalBodyCASAndRetiredNeverBecomesCurrentCloudText() throws {
        let store = try IMLocalStore(path: ":memory:")
        let guardState = try store.syncState(namespace: namespace)
        let pending = original()
        try store.save([pending],
                       collection: "self-state-operations",
                       namespace: namespace)
        try store.transitionSelfStateOperation(namespace: namespace,
                                               expectedGuard: guardState,
                                               original: pending,
                                               state: "rejected",
                                               reason: "DRAFT_VERSION_CONFLICT")
        XCTAssertThrowsError(try store.transitionSelfStateOperation(namespace: namespace,
                                                                    expectedGuard: guardState,
                                                                    original: pending,
                                                                    state: "archived",
                                                                    reason: ""))
        let rejected = try XCTUnwrap(store.list("self-state-operations",
                                                namespace: namespace).first)
        try store.transitionSelfStateOperation(namespace: namespace,
                                               expectedGuard: guardState,
                                               original: rejected,
                                               state: "archived",
                                               reason: "DRAFT_VERSION_CONFLICT")
        XCTAssertEqual(try store.list("self-state-operations",
                                      namespace: namespace).first?["body"],
                       pending["body"])
        let next = pending.setting("id",
                                   .string("next-original-request"))
        try store.save([next],
                       collection: "self-state-operations",
                       namespace: namespace)
        try store.completeSelfStateOperation(namespace: namespace,
                                             expectedGuard: guardState,
                                             original: next,
                                             result: result("retired"))
        XCTAssertTrue(try store.list("self:draft",
                                     namespace: namespace).isEmpty)
        XCTAssertEqual(try store.list("self-state-operations",
                                      namespace: namespace).first {
                                          $0["id"] == next["id"]
                                      }?["state"],
                       .string("retired"))
    }

    func testPublicNativeFixtureSurvivesMissingPreferencesAndRejectsExtraSecretKeys() throws {
        let identifier = "s2-" + UUID().uuidString.lowercased()
        let file = try XCTUnwrap(AppDelegate.nativeUITestFixtureURL(identifier))
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: file)
        }
        let profile = "s2-ios-" + UUID().uuidString.lowercased()
        let address = "https://127.0.0.1:54443"
        let bytes = Data("public-certificate-fixture".utf8)
        var snapshot: [String: Any] = ["instanceURL": address, "instanceProfile": profile,
            "instanceDeployment": namespace.deploymentID, "instanceTrustFingerprint": "public-fingerprint",
            "user:" + profile: Data("public-user-fixture".utf8), "epoch:" + profile: "2",
            "instanceCA:" + address: bytes, "language": "en", "theme": "light", "fontScale": 0]
        var record: [String: Any] = ["schemaVersion": 1, "identifier": identifier, "profile": profile,
                                    "conversation": conversation, "snapshot": snapshot, "previous": [String: Any]()]
        XCTAssertNil(UserDefaults.standard.dictionary(forKey: "ui-fixture:" + identifier))
        try PropertyListSerialization.data(fromPropertyList: record,
                                           format: .binary,
                                           options: 0)
            .write(to: file,
                   options: .atomic)
        let restored = try XCTUnwrap(AppDelegate.nativeUITestFixture(identifier))
        let restoredSnapshot = try XCTUnwrap(restored["snapshot"] as? [String: Any])
        XCTAssertEqual(restoredSnapshot["instanceCA:" + address] as? Data,
                       bytes)
        XCTAssertEqual(restored["conversation"] as? String,
                       conversation)
        XCTAssertNil(AppDelegate.nativeUITestFixtureURL("s2-../" + identifier))
        snapshot["refreshToken"] = "forbidden-fixture-field"
        record["snapshot"] = snapshot
        try PropertyListSerialization.data(fromPropertyList: record,
                                           format: .binary,
                                           options: 0)
            .write(to: file,
                   options: .atomic)
        XCTAssertNil(AppDelegate.nativeUITestFixture(identifier))
    }
}
