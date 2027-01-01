//
//  IMStorageTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import XCTest
import SQLite3
@testable import JobsIM  // JobsIM 应用测试入口
import JobsIMCore        // 即时通讯基础模型与协议
import JobsIMStorage     // 即时通讯本地存储

final class IMStorageTests: XCTestCase {

    func testHistoricalSortMigrationKeepsBodiesAndVisibleReadScope() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder,
                                                withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: folder)
        }
        let path = folder.appendingPathComponent("legacy.sqlite").path
        let ns = IMNamespace(profile: "old",
                             account: "reader",
                             demo: false)
        func row(
            _ id: String,
            _ epoch: String,
            _ order: String,
            _ time: String
        ) -> IMJSON {
            return .object(["id": .string(id), "conversationId": .string("c"), "clientMsgId": .string(id),
                            "creationEpoch": .string(epoch), "creationSequence": .string(order),
                            "createdAt": .string(time), "text": .string(id)])
        }
        let messages = [row("a",
                            "1",
                            "10",
                            "01:01:01"),
                        row("b",
                            "2",
                            "1",
                            "01:01:00"),
                        row("f",
                            "1",
                            "9",
                            "01:01:01"),
                        row("legacy",
                            "",
                            "",
                            "12:00:00"),
                        row("z",
                            "2",
                            "9007199254740992",
                            "01:02:00"),
                        row("c",
                            "2",
                            "9007199254740993",
                            "01:00:00"),
                        row("d",
                            "2",
                            "9007199254740993",
                            "00:00:00").setting("deleted",
                                                .bool(true)),
                        row("pending",
                            "",
                            "",
                            "00:00:00").setting("status",
                                                .string("queued")),]
        do {
            let initial = try IMLocalStore(path: path)
            try initial.save(messages,
                             collection: "messages:c",
                             namespace: ns)
            try initial.save([.object(["id": .string("c")])],
                             collection: "conversations",
                             namespace: ns)
            try initial.save(Array(messages.prefix(2)),
                             collection: "unread:c",
                             namespace: ns)
        }
        var database: OpaquePointer?
        XCTAssertEqual(sqlite3_open(path,
                                    &database),
                       SQLITE_OK)
        let downgrade = """
            DROP INDEX records_ordered;
            DROP INDEX messages_client;
            DROP INDEX message_visibility;
            UPDATE records SET ordering=json_extract(CAST(body AS TEXT),'$.createdAt') WHERE collection='messages:c';
            DELETE FROM grdb_migrations WHERE identifier='message-creation-order';
            """
        XCTAssertEqual(sqlite3_exec(database,
                                    downgrade,
                                    nil,
                                    nil,
                                    nil),
                       SQLITE_OK)
        XCTAssertEqual(sqlite3_close(database),
                       SQLITE_OK)
        for _ in 0..<2 {
            let store = try IMLocalStore(path: path)
            let all = try store.list("messages:c",
                                     namespace: ns)
            XCTAssertEqual(all.map {
                $0["id"].text
            },
                           ["legacy",
                            "f",
                            "a",
                            "b",
                            "z",
                            "c",
                            "d",
                            "pending"])
            let window = try store.messageWindow(conversation: "c",
                                                 namespace: ns,
                                                 limit: 3)
            XCTAssertEqual(window,
                           Array(all.suffix(3)))
            XCTAssertEqual(try store.record("f",
                                            collection: "messages:c",
                                            namespace: ns),
                           messages[2])
            XCTAssertEqual(try store.submittedMessages(["a",
                                                        "f"],
                                                       conversation: "c",
                                                       namespace: ns),
                           [messages[2],
                            messages[0]])
            XCTAssertEqual(try store.synchronizationMessages(namespace: ns).restricted.map {
                $0["id"].text
            },
                           ["d"])
        }
        let store = try IMLocalStore(path: path)
        XCTAssertEqual(try store.consumeVisibleUnread(["b"],
                                                      conversation: "c",
                                                      namespace: ns),
                       1)
        XCTAssertEqual(try store.synchronizationMessages(namespace: ns).unread,
                       [messages[0]])
        XCTAssertNil(try store.consumeVisibleUnread(["b"],
                                                    conversation: "c",
                                                    namespace: ns))
        let tombstone = IMJSON.object(["id": .string("a"), "deleted": .bool(true)])
        try store.save([tombstone],
                       collection: "messages:c",
                       namespace: ns)
        let afterRecall = try store.list("messages:c",
                                         namespace: ns)
        XCTAssertEqual(afterRecall[2]["id"].text,
                       "a")
        XCTAssertEqual(afterRecall[2]["creationSequence"].text,
                       "10")
        XCTAssertEqual(afterRecall[2]["text"],
                       .null)
    }

    @MainActor
    func testAppendRequiresUnmodifiedPrefixAndNotifiesOnlyNewCreations() {
        func message(_ order: String) -> IMJSON {
            return .object(["id": .string(order), "conversationId": .string("c"), "senderId": .string("peer"),
                            "creationEpoch": .string("1"), "creationSequence": .string(order)])
        }
        let previous = [message("9"),
                        message("10")]
        let next = previous + [message("11")]
        XCTAssertEqual(IMChatVC.appendRange(previous,
                                            updated: next),
                       2..<3)
        XCTAssertNil(IMChatVC.appendRange(previous,
                                          updated: [message("8")] + next))
        XCTAssertNil(IMChatVC.appendRange(previous,
                                          updated: [message("9"),
                                                    message("11"),
                                                    message("12")]))
        XCTAssertEqual(IMChatVC.newMessageIDs(previous: previous,
                                              current: [message("8")] + next,
                                              currentUser: "me",
                                              conversation: "c"),
                       ["11"])
    }

    @MainActor
    func testHistoryProjectionWorkload() throws {
        let store = try IMLocalStore(path: ":memory:")
        let ns = IMNamespace(profile: "benchmark",
                             account: "reader",
                             demo: false)
        let rows: [IMJSON] = (1...2_000).map { i in
            return .object(["id": .string(String(i)),
                            "conversationId": .string("chat"),
                            "creationEpoch": .string("3"),
                            "creationSequence": .string(String(i)),
                            "createdAt": .string(String(format: "%08d",
                                                        i)),
                            "text": .string(String(repeating: "普通消息",
                                                   count: 16))])
        }
        try store.save(rows,
                       collection: "messages:chat",
                       namespace: ns)
        let start = ContinuousClock.now
        var ids: [String] = []
        for _ in 0..<8 {
            let page = try store.list("messages:chat",
                                      namespace: ns)
            ids.append(contentsOf: page.suffix(120).map {
                $0["id"].text
            })
        }
        print("history-workload full rows 16000",
              start.duration(to: .now))
        XCTAssertEqual(ids.count,
                       960)
        XCTAssertEqual(ids.last,
                       "2000")
        let windowStart = ContinuousClock.now
        var shortIDs: [String] = []
        for _ in 0..<8 {
            let page = try store.messageWindow(conversation: "chat",
                                               namespace: ns,
                                               limit: 120)
            shortIDs.append(contentsOf: page.map {
                $0["id"].text
            })
        }
        print("history-workload window rows 960",
              windowStart.duration(to: .now))
        XCTAssertEqual(shortIDs,
                       ids)
        let preserved = try store.messageWindow(conversation: "chat",
                                                namespace: ns,
                                                limit: 120,
                                                preservingID: "450")
        XCTAssertEqual(preserved.first?["id"].text,
                       "434")
        XCTAssertEqual(preserved.last?["id"].text,
                       "2000")
        XCTAssertEqual(try store.list("messages:chat",
                                      namespace: ns).count,
                       2_000)
    }

    @MainActor
    func testProfileQRCodeDiskReloadsOnlyCurrentAccountAndRejectsLateWrites() async throws {
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString).appendingPathExtension("plist")
        defer {
            try? FileManager.default.removeItem(at: file)
        }
        let owner = IMProfileQRCodeDisk.Scope(namespace: "owner",
                                              family: "one",
                                              deployment: "home",
                                              preview: false)
        let other = IMProfileQRCodeDisk.Scope(namespace: "other",
                                              family: "two",
                                              deployment: "home",
                                              preview: false)
        let first = IMProfileQRCodeDisk(file: file)
        let link = try XCTUnwrap(IMProfileQRPayload.url(kind: .contact,
                                                        deployment: UUID().uuidString,
                                                        code: UUID().uuidString))
        let raster = await first.render(link)
        let png = try XCTUnwrap(raster)
        let photo = file.appendingPathExtension("png")
        defer {
            try? FileManager.default.removeItem(at: photo)
        }
        try png.write(to: photo)
        XCTAssertEqual(IMProfileQRScannerVC.decode(photo),
                       link)
        let qrImage = try XCTUnwrap(UIImage(data: png))
        let avatar = try XCTUnwrap(IMAvatarView.fallbackImage)
        let branded = IMProfileQRCodeVC.makeCodeArtwork(qrImage,
                                                        avatar: avatar,
                                                        username: "sample_contact_username_01234567")
        try XCTUnwrap(branded.pngData()).write(to: photo)
        XCTAssertEqual(IMProfileQRScannerVC.decode(photo),
                       link)
        let record = IMProfileQRCodeDisk.Record(link: link,
                                                expires: Date().addingTimeInterval(300),
                                                png: png)
        await first.save(["contact": record],
                         scope: owner,
                         generation: 1)
        let reopened = IMProfileQRCodeDisk(file: file)
        let loaded = await reopened.load(scope: owner,
                                         generation: 1)["contact"]
        XCTAssertEqual(loaded?.link,
                       record.link)
        XCTAssertEqual(loaded?.expires,
                       record.expires)
        XCTAssertEqual(loaded?.png,
                       record.png)
        let rejected = await reopened.load(scope: other,
                                           generation: 2)
        XCTAssertTrue(rejected.isEmpty)
        await reopened.save(["contact": record],
                            scope: owner,
                            generation: 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testNamespacesIsolateAccountsInstancesAndDemo() throws {
        let store = try IMLocalStore(path: ":memory:")
        let formal = IMNamespace(profile: "A",
                                 account: "jobs",
                                 demo: false)
        let sample = IMJSON.object(["id": .string("m1"), "text": .string("private")])
        try store.save([sample],
                       collection: "messages:c1",
                       namespace: formal)
        for other in [IMNamespace(profile: "B",
                                  account: "jobs",
                                  demo: false),
                      IMNamespace(profile: "A",
                                  account: "other",
                                  demo: false),
                      IMNamespace(profile: "A",
                                  account: "jobs",
                                  demo: true),
                      IMNamespace(profile: "A",
                                  account: "jobs",
                                  demo: false,
                                  restoreEpoch: "2"),] {
            XCTAssertEqual(try store.list("messages:c1",
                                          namespace: other),
                           [])
        }
        XCTAssertEqual(try store.list("messages:c1",
                                      namespace: formal),
                       [sample])
    }

    func testOutboxIdentityIsStableAndCommitIsAtomic() throws {
        let store = try IMLocalStore(path: ":memory:")
        let namespace = IMNamespace(profile: "A",
                                    account: "jobs",
                                    demo: false)
        let message = IMJSON.object([
            "id": .string("client-1"), "clientMsgId": .string("client-1"), "text": .string("hello"),
            "sendAdmission": .string("test-admission"),
        ])
        try store.enqueue(message,
                          conversation: "c1",
                          namespace: namespace)
        try store.enqueue(message,
                          conversation: "c1",
                          namespace: namespace)
        XCTAssertEqual(try store.pending(namespace: namespace).count,
                       1)
        XCTAssertThrowsError(
            try store.enqueue(message.setting("text",
                                              .string("changed")),
                              conversation: "c1",
                              namespace: namespace))
        XCTAssertThrowsError(
            try store.acknowledge(clientID: "client-1",
                                  message: .null,
                                  conversation: "c1",
                                  namespace: namespace))
        XCTAssertEqual(try store.pending(namespace: namespace).count,
                       1)
        let accepted = message.setting("id",
                                       .string("server-42"))
        try store.acknowledge(clientID: "client-1",
                              message: accepted,
                              conversation: "c1",
                              namespace: namespace)
        XCTAssertEqual(try store.pending(namespace: namespace),
                       [])
        XCTAssertEqual(try store.list("messages:c1",
                                      namespace: namespace),
                       [accepted])
    }

    func testOutboxSurvivesReopeningStore() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString + ".sqlite"
        ).path
        let namespace = IMNamespace(profile: "A",
                                    account: "jobs",
                                    demo: false)
        let message = IMJSON.object([
            "id": .string("kept"), "clientMsgId": .string("kept"), "text": .string("not yet confirmed"),
            "sendAdmission": .string("test-admission"),
        ])
        do {
            let store = try IMLocalStore(path: path)
            try store.enqueue(message,
                              conversation: "c",
                              namespace: namespace)
        }
        let reopened = try IMLocalStore(path: path)
        XCTAssertEqual(try reopened.pending(namespace: namespace),
                       [message])
        XCTAssertEqual(try reopened.list("messages:c",
                                         namespace: namespace),
                       [message])
    }

    func testCompleteEmptyListReplacesStaleProjection() throws {
        let store = try IMLocalStore(path: ":memory:")
        let namespace = IMNamespace(profile: "A",
                                    account: "jobs",
                                    demo: false)
        try store.save([.object(["id": .string("old")])],
                       collection: "contacts",
                       namespace: namespace)
        try store.replace([],
                          collection: "contacts",
                          namespace: namespace)
        XCTAssertEqual(try store.list("contacts",
                                      namespace: namespace),
                       [])
    }

    func testDebugResetRetiresOnlyTheSelectedDeploymentAcrossAccountsAndEpochs() throws {
        let store = try IMLocalStore(path: ":memory:")
        let resetDeployment = UUID().uuidString
        let otherDeployment = UUID().uuidString
        let own = UUID().uuidString
        let other = UUID().uuidString
        let current = IMNamespace(profile: "A",
                                  account: own,
                                  demo: false,
                                  restoreEpoch: "1",
                                  deploymentID: resetDeployment,
                                  sourceContextID: "personal")
        let previous = IMNamespace(profile: "B",
                                   account: other,
                                   demo: false,
                                   restoreEpoch: "2",
                                   deploymentID: resetDeployment,
                                   sourceContextID: "personal")
        let preserved = IMNamespace(profile: "C",
                                    account: own,
                                    demo: false,
                                    deploymentID: otherDeployment,
                                    sourceContextID: "personal")
        let demo = IMNamespace(profile: "A",
                               account: own,
                               demo: true)
        let oldAuth = IMNamespace(profile: "B",
                                  account: "__auth_state__",
                                  demo: false,
                                  restoreEpoch: "2",
                                  deploymentID: resetDeployment,
                                  sourceContextID: "personal")
        let keepAuth = IMNamespace(profile: "C",
                                   account: "__auth_state__",
                                   demo: false,
                                   deploymentID: otherDeployment,
                                   sourceContextID: "personal")
        let sample = IMJSON.object(["id": .string("private-data")])
        for namespace in [current,
                          previous,
                          preserved,
                          demo] {
            try store.save([sample],
                           collection: "contacts",
                           namespace: namespace)
        }
        for namespace in [oldAuth,
                          keepAuth] {
            let binding: IMJSON = .object(["id": .string("binding:" + own), "profile": .string(namespace.profile),
                                            "deploymentId": .string(namespace.deploymentID), "userId": .string(own)])
            try store.save([binding,
                            sample],
                           collection: "auth-state",
                           namespace: namespace)
        }
        let accounts = try store.debugResetAccounts(deployment: resetDeployment)
        XCTAssertEqual(accounts,
                       ["A": Set([own]), "B": Set([other])])
        for (profile, users) in accounts {
            for user in users {
                _ = try store.beginAccountDeletionCleanup(profile: profile,
                                                          deployment: resetDeployment,
                                                          user: user,
                                                          originalNamespace: "")
            }
        }
        try store.finishDebugResetMetadata(deployment: resetDeployment,
                                           profiles: Set(accounts.keys),
                                           epochs: ["1"])
        for (profile, users) in accounts {
            for user in users {
                try store.finishAccountDeletionCleanup(profile: profile,
                                                       deployment: resetDeployment,
                                                       user: user)
            }
        }
        XCTAssertThrowsError(try store.list("contacts",
                                            namespace: current))
        XCTAssertThrowsError(try store.save([sample],
                                            collection: "contacts",
                                            namespace: previous))
        XCTAssertEqual(try store.list("auth-state",
                                      namespace: oldAuth),
                       [])
        XCTAssertEqual(try store.list("auth-state",
                                      namespace: keepAuth).count,
                       2)
        XCTAssertEqual(try store.list("contacts",
                                      namespace: preserved),
                       [sample])
        XCTAssertEqual(try store.list("contacts",
                                      namespace: demo),
                       [sample])
        let fresh = IMNamespace(profile: current.profile,
                                account: UUID().uuidString,
                                demo: false,
                                restoreEpoch: "3",
                                deploymentID: resetDeployment,
                                sourceContextID: "personal")
        try store.save([sample],
                       collection: "contacts",
                       namespace: fresh)
        XCTAssertEqual(try store.list("contacts",
                                      namespace: fresh),
                       [sample])
    }

    func testStringIdentifiersKeepLargeValuesExact() throws {
        let value = try JSONDecoder().decode(IMJSON.self,
                                             from: Data("{\"id\":\"18446744073709551615\",\"sequence\":\"9007199254740993\"}".utf8))
        XCTAssertEqual(value["id"].text,
                       "18446744073709551615")
        XCTAssertEqual(value["sequence"].text,
                       "9007199254740993")
        XCTAssertEqual(try JSONDecoder().decode(IMJSON.self,
                                                from: JSONEncoder().encode(value)),
                       value)
    }

    func testMessageCursorAndProjectionCommitTogetherWithoutVersionRegression() throws {
        let store = try IMLocalStore(path: ":memory:")
        let namespace = IMNamespace(profile: "A",
                                    account: "jobs",
                                    demo: false)
        let latest = IMJSON.object([
            "id": .string("server"), "text": .string("edited"), "version": .string("2"),
        ])
        try store.applyMessagePage([latest],
                                   conversation: "c",
                                   cursor: "1:12",
                                   namespace: namespace)
        XCTAssertThrowsError(
            try store.applyMessagePage([latest,
                                        .null],
                                       conversation: "c",
                                       cursor: "1:13",
                                       namespace: namespace))
        XCTAssertEqual(try store.list("cursors",
                                      namespace: namespace).first?["cursor"].text,
                       "1:12")
        let old = latest.setting("version",
                                 .string("1")).setting("text",
                                                       .string("old"))
        try store.applyMessagePage([old],
                                   conversation: "c",
                                   cursor: "1:14",
                                   namespace: namespace)
        XCTAssertEqual(try store.list("messages:c",
                                      namespace: namespace),
                       [latest])
        let deleted = latest.setting("version",
                                     .string("3")).setting("deleted",
                                                           .bool(true)).setting("text",
                                                                                .string(""))
        try store.save([deleted],
                       collection: "messages:c",
                       namespace: namespace)
        try store.save([latest],
                       collection: "messages:c",
                       namespace: namespace)
        XCTAssertEqual(try store.list("messages:c",
                                      namespace: namespace),
                       [deleted])
    }

    func testEpochCursorIsExactAndRejectsWrongEpochOrRegression() throws {
        let baseline = try XCTUnwrap(IMCursor(raw: "0",
                                              expectedEpoch: "1"))
        let first = try XCTUnwrap(IMCursor(raw: "1:9007199254740993",
                                           expectedEpoch: "1"))
        let latest = try XCTUnwrap(IMCursor(raw: "1:18446744073709551615",
                                            expectedEpoch: "1"))
        XCTAssertTrue(first.isAtLeast(baseline))
        XCTAssertTrue(latest.isAtLeast(first))
        XCTAssertFalse(first.isAtLeast(latest))
        XCTAssertNil(IMCursor(raw: "2:9",
                              expectedEpoch: "1"))
        XCTAssertNil(IMCursor(raw: "1:01",
                              expectedEpoch: "1"))
        XCTAssertNil(IMCursor(raw: "9",
                              expectedEpoch: "1"))
    }

    func testIncomingUnreadIsAtomicDeduplicatedAndCursorCannotRegress() throws {
        let store = try IMLocalStore(path: ":memory:")
        let ns = IMNamespace(profile: "p",
                             account: "self",
                             demo: false)
        let message = IMJSON.object([
            "id": .string("new"), "senderId": .string("peer"), "conversationId": .string("c"),
            "version": .string("1"),
        ])
        XCTAssertEqual(try store.applyMessagePage([message],
                                                  conversation: "c",
                                                  cursor: "1:3",
                                                  namespace: ns,
                                                  readerID: "self").count,
                       1)
        XCTAssertEqual(try store.applyMessagePage([message],
                                                  conversation: "c",
                                                  cursor: "1:3",
                                                  namespace: ns,
                                                  readerID: "self").count,
                       0)
        try store.applyMessagePage([],
                                   conversation: "c",
                                   cursor: "1:2",
                                   namespace: ns,
                                   readerID: "self")
        XCTAssertEqual(try store.list("cursors",
                                      namespace: ns).first?["cursor"].text,
                       "1:3")
        XCTAssertEqual(try store.list("unread:c",
                                      namespace: ns).count,
                       1)
        try store.applyMessagePage([],
                                   conversation: "c",
                                   cursor: "1:3",
                                   namespace: ns,
                                   readerID: "self",
                                   isVisible: true)
        XCTAssertTrue(try store.list("unread:c",
                                     namespace: ns).isEmpty)
    }

    func testUnreadAndDraftSurviveReopeningWithoutReadReceipt() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString + ".sqlite")
        let ns = IMNamespace(profile: "restart",
                             account: "reader",
                             demo: false)
        do {
            let store = try IMLocalStore(path: file.path)
            try store.save([.object(["id": .string("c"), "text": .string("Persistent draft")])],
                           collection: "drafts",
                           namespace: ns)
            _ = try store.applyMessagePage([
                    .object([
                        "id": .string("incoming"), "senderId": .string("peer"),
                        "text": .string("Unread ordinary message"), "version": .string("1"),
                    ])
                ],
                                           conversation: "c",
                                           cursor: "1:1",
                                           namespace: ns,
                                           readerID: "reader")
        }
        let reopened = try IMLocalStore(path: file.path)
        XCTAssertEqual(try reopened.list("unread:c",
                                         namespace: ns).count,
                       1)
        XCTAssertEqual(try reopened.list("drafts",
                                         namespace: ns).first?["text"].text,
                       "Persistent draft")
        XCTAssertEqual(try reopened.list("cursors",
                                         namespace: ns).first?["cursor"].text,
                       "1:1")
        try reopened.replace([],
                             collection: "unread:c",
                             namespace: ns)
        XCTAssertTrue(try reopened.list("unread:c",
                                        namespace: ns).isEmpty)
        XCTAssertFalse(try reopened.list("messages:c",
                                         namespace: ns).isEmpty)
        XCTAssertTrue(try reopened.pending(namespace: ns).isEmpty)
    }

}
