//
//  IMDurableSendTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年12月25日，星期五.
//

import UIKit
import XCTest
import SQLite3
import ImageIO
import Foundation
import UniformTypeIdentifiers
@testable import JobsIM  // 发送与恢复
import JobsIMCore        // 即时通讯基础模型与协议
import JobsIMStorage     // 持久待发与原件

final class IMDurableSendTests: XCTestCase {

    private let namespace = IMNamespace(profile: "local",
                                        account: "11111111-1111-4111-8111-111111111111",
                                        demo: false,
                                        deploymentID: "22222222-2222-4222-8222-222222222222",
                                        sourceContextID: "personal",
                                        deviceID: "33333333-3333-4333-8333-333333333333")
    private let family = "44444444-4444-4444-8444-444444444444"

    private func original(_ id: String) -> IMJSON {
        return .object([
            "id": .string(id), "clientMsgId": .string(id), "conversationId": .string("chat"),
            "senderId": .string(namespace.account), "status": .string("queued"), "type": .string("text"),
            "text": .string("intent"), "restoreEpoch": .string("1"), "sendAdmission": .string("original"),
            "originFamilyId": .string(family)
        ])
    }

    func testExistingIntentRemainsImmutableAndNamespaceScoped() throws {
        let store = try IMLocalStore(path: ":memory:")
        let row = original("a")
        try store.enqueue(row,
                          conversation: "chat",
                          namespace: namespace)
        XCTAssertThrowsError(try store.enqueue(row.setting("text",
                                                           .string("changed")),
                                               conversation: "chat",
                                               namespace: namespace))
        XCTAssertEqual(try store.pending(namespace: namespace),
                       [row])
        let demo = IMNamespace(profile: namespace.profile,
                               account: namespace.account,
                               demo: true)
        XCTAssertTrue(try store.pending(namespace: demo).isEmpty)
    }

    private func folder() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,
                                                                                      isDirectory: true)
        try FileManager.default.createDirectory(at: directory,
                                                withIntermediateDirectories: false)
        return directory
    }

    func testDraftSnapshotAndDispatchBoundarySurviveReopen() throws {
        let root = try folder()
        defer {
            try? FileManager.default.removeItem(at: root)
        }
        let path = root.appendingPathComponent("db.sqlite").path
        let draft = IMJSON.object(["id": .string("chat"), "text": .string("intent"), "revision": .string("1")])
        let intent = original("a")
        do {
            let store = try IMLocalStore(path: path)
            try store.save([draft],
                           collection: "drafts",
                           namespace: namespace)
            try store.enqueue(intent,
                              conversation: "chat",
                              namespace: namespace,
                              consuming: draft)
        }
        let reopened = try IMLocalStore(path: path)
        XCTAssertTrue(try reopened.list("drafts",
                                        namespace: namespace).isEmpty)
        XCTAssertEqual(try reopened.recoverableSends(namespace: namespace).first?["original"],
                       intent)
        XCTAssertEqual(try reopened.dispatchState("a",
                                                  namespace: namespace),
                       "unsent")
        let newer = draft.setting("revision",
                                  .string("2"))
        try reopened.save([newer],
                          collection: "drafts",
                          namespace: namespace)
        try reopened.enqueue(original("b"),
                             conversation: "chat",
                             namespace: namespace,
                             consuming: draft)
        XCTAssertEqual(try reopened.list("drafts",
                                         namespace: namespace),
                       [newer])
        try reopened.markPossibleSubmission(intent,
                                            namespace: namespace,
                                            explicitRetry: false)
        let restart = try IMLocalStore(path: path)
        XCTAssertEqual(try restart.dispatchState("a",
                                                 namespace: namespace),
                       "unknown")
        XCTAssertEqual(try restart.recoverableSends(namespace: namespace).map {
            $0["original"]
        },
                       [original("b")])
        XCTAssertThrowsError(try restart.markPossibleSubmission(intent,
                                                                namespace: namespace,
                                                                explicitRetry: false))
        XCTAssertThrowsError(try restart.cancelUnsent(intent,
                                                      namespace: namespace))
        try restart.cancelUnsent(original("b"),
                                 namespace: namespace)
        XCTAssertEqual(try restart.pending(namespace: namespace),
                       [intent])
        try restart.freezeOutbox(clientID: "a",
                                 conversation: "chat",
                                 namespace: namespace,
                                 reason: "revoked")
        XCTAssertThrowsError(try restart.markPossibleSubmission(intent,
                                                                namespace: namespace,
                                                                explicitRetry: true))
        XCTAssertTrue(try restart.pending(namespace: namespace).isEmpty)
        XCTAssertEqual(try restart.allOutbox(namespace: namespace),
                       [intent])
    }

    func testFailedProjectionRollsBackDraftAndOriginal() throws {
        let root = try folder()
        defer {
            try? FileManager.default.removeItem(at: root)
        }
        let path = root.appendingPathComponent("db.sqlite").path
        let store = try IMLocalStore(path: path)
        let draft = IMJSON.object(["id": .string("chat"), "text": .string("intent")])
        try store.save([draft],
                       collection: "drafts",
                       namespace: namespace)
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(path,
                                    &db),
                       SQLITE_OK)
        defer {
            sqlite3_close(db)
        }
        let trigger = """
            CREATE TRIGGER reject_projection BEFORE INSERT ON records WHEN NEW.collection='messages:chat'
            BEGIN SELECT RAISE(ABORT,'storage failure'); END
            """
        XCTAssertEqual(sqlite3_exec(db,
                                    trigger,
                                    nil,
                                    nil,
                                    nil),
                       SQLITE_OK)
        XCTAssertThrowsError(try store.enqueue(original("a"),
                                               conversation: "chat",
                                               namespace: namespace,
                                               consuming: draft))
        XCTAssertTrue(try store.pending(namespace: namespace).isEmpty)
        XCTAssertTrue(try store.list("messages:chat",
                                     namespace: namespace).isEmpty)
        XCTAssertEqual(try store.list("drafts",
                                      namespace: namespace),
                       [draft])
    }

    func testQueueLimitsProtectOriginalsAndDoNotRejectDuplicate() throws {
        let store = try IMLocalStore(path: ":memory:")
        let draft = IMJSON.object(["id": .string("chat"), "text": .string("intent")])
        try store.save([draft],
                       collection: "drafts",
                       namespace: namespace)
        let large = original("large").setting("text",
                                              .string(String(repeating: "a",
                                                             count: 16 * 1024 * 1024)))
        XCTAssertThrowsError(try store.enqueue(large,
                                               conversation: "chat",
                                               namespace: namespace))
        for index in 0..<1000 {
            try store.enqueue(original(String(index)),
                              conversation: "chat",
                              namespace: namespace)
        }
        try store.enqueue(original("1"),
                          conversation: "chat",
                          namespace: namespace)
        XCTAssertThrowsError(try store.enqueue(original("1000"),
                                               conversation: "chat",
                                               namespace: namespace,
                                               consuming: draft))
        XCTAssertEqual(try store.list("drafts",
                                      namespace: namespace),
                       [draft])
        let rows = try store.pending(namespace: namespace)
        XCTAssertEqual(rows.count,
                       1000)
        XCTAssertEqual(rows.first,
                       original("0"))
        XCTAssertEqual(rows.last,
                       original("999"))
        let first = try store.recoverableSends(namespace: namespace,
                                               family: family,
                                               limit: 8)
        XCTAssertEqual(first.count,
                       8)
        let cursor = try XCTUnwrap(Int64(first.last?["cursor"].text ?? ""))
        let next = try store.recoverableSends(namespace: namespace,
                                              family: family,
                                              after: cursor,
                                              limit: 8)
        XCTAssertEqual(next.first?["original"],
                       original("8"))
        XCTAssertTrue(try store.recoverableSends(namespace: namespace,
                                                 family: "unexpected").isEmpty)
    }

    @MainActor
    func testStableAttachmentCannotPublishFromLookupOrChangeIdentity() async throws {
        let root = try folder()
        defer {
            try? FileManager.default.removeItem(at: root)
        }
        let path = root.appendingPathComponent("db.sqlite").path
        let file = root.appendingPathComponent("fixture.txt")
        let bytes = Data("local durable body".utf8)
        try bytes.write(to: file)
        let source = try await IMDurableAttachment.prepare(file,
                                                           type: "file",
                                                           mime: "text/plain",
                                                           namespace: namespace,
                                                           family: family)
        let manifest = source.manifest
        let client = UUID().uuidString.lowercased()
        let id = UUID().uuidString.lowercased()
        XCTAssertNotEqual(client,
                          manifest["requestId"].text)
        let intent = original(client).setting("attachmentManifest",
                                              manifest)
            .setting("text",
                     manifest["name"])
            .setting("type",
                     .string("file"))
        do {
            let store = try IMLocalStore(path: path)
            try store.enqueue(intent,
                              conversation: "chat",
                              namespace: namespace,
                              attachmentBytes: source.bytes)
            try store.markPossibleUpload(intent,
                                         namespace: namespace,
                                         explicitRetry: false)
        }
        try FileManager.default.removeItem(at: file)
        let store = try IMLocalStore(path: path)
        XCTAssertEqual(try store.attachmentSource(intent,
                                                  namespace: namespace),
                       bytes)
        XCTAssertEqual(try store.recoverableSends(namespace: namespace).first?["upload"],
                       .string("unknown"))
        XCTAssertThrowsError(try store.markPossibleUpload(intent,
                                                          namespace: namespace,
                                                          explicitRetry: false))
        let other = IMNamespace(profile: namespace.profile,
                                account: namespace.account,
                                demo: false,
                                restoreEpoch: "2")
        XCTAssertThrowsError(try store.attachmentSource(intent,
                                                        namespace: other))
        let receipt: IMJSON = .object([
            "protocol": .string("stable-upload-v1"), "requestId": manifest["requestId"],
            "uploadState": .string("committed"), "url": .string("/api/media/" + id), "id": .string(id),
            "size": .number(Decimal(bytes.count)), "name": manifest["name"], "sha256": manifest["sha256"],
            "contentType": .string("text/plain")
        ])
        for field in ["protocol",
                      "requestId",
                      "id",
                      "url",
                      "size",
                      "name",
                      "sha256",
                      "contentType"] {
            XCTAssertThrowsError(try IMDurableAttachment.committed(receipt.setting(field,
                                                                                   .string("wrong")),
                                                                   original: intent))
        }
        XCTAssertTrue(try IMDurableAttachment.committed(receipt,
                                                        original: intent))
        let textResult = receipt.setting("contentType",
                                         .string("text/plain; charset=utf-8"))
        XCTAssertTrue(try IMDurableAttachment.committed(textResult,
                                                        original: intent))
        _ = try store.recordAttachmentResult(intent,
                                             namespace: namespace,
                                             reference: id,
                                             committed: true,
                                             publish: false)
        XCTAssertTrue(try store.recoverableSends(namespace: namespace).isEmpty)
        XCTAssertThrowsError(try store.markPossibleSubmission(intent,
                                                              namespace: namespace,
                                                              explicitRetry: true))
        XCTAssertThrowsError(try store.recordAttachmentResult(intent,
                                                              namespace: namespace,
                                                              reference: UUID().uuidString,
                                                              committed: true,
                                                              publish: true))
        let prepared = try store.recordAttachmentResult(intent,
                                                        namespace: namespace,
                                                        reference: id,
                                                        committed: true,
                                                        publish: true)
        let wire = IMSession.wireFields(prepared.fields)
        XCTAssertNil(wire["attachmentManifest"])
        XCTAssertNil(wire["originFamilyId"])
        XCTAssertEqual(wire["clientMsgId"],
                       .string(client))
        XCTAssertEqual(wire["attachmentId"],
                       .string(id))
        try store.markPossibleSubmission(prepared,
                                         namespace: namespace,
                                         explicitRetry: false)
        let restart = try IMLocalStore(path: path)
        XCTAssertTrue(try restart.recoverableSends(namespace: namespace).isEmpty)
        XCTAssertEqual(try restart.pending(namespace: namespace),
                       [prepared])
        let acknowledged = prepared.setting("id",
                                            .string("server"))
            .setting("status",
                     .string("accepted"))
        try restart.acknowledgeOriginal(prepared,
                                        message: acknowledged,
                                        namespace: namespace)
        XCTAssertTrue(try restart.allOutbox(namespace: namespace).isEmpty)
        XCTAssertEqual(try restart.list("messages:chat",
                                        namespace: namespace).count,
                       1)
    }

    func testLegacyOutboxHasUnknownDispatchAndNeverReplaysOnReopen() throws {
        let root = try folder()
        defer {
            try? FileManager.default.removeItem(at: root)
        }
        let path = root.appendingPathComponent("legacy.sqlite").path
        var fields = original("legacy").fields
        fields.removeValue(forKey: "originFamilyId")
        let legacy = IMJSON.object(fields)
        do {
            let store = try IMLocalStore(path: path)
            try store.enqueue(legacy,
                              conversation: "chat",
                              namespace: namespace)
        }
        let reopened = try IMLocalStore(path: path)
        XCTAssertEqual(try reopened.dispatchState("legacy",
                                                  namespace: namespace),
                       "unknown")
        XCTAssertTrue(try reopened.recoverableSends(namespace: namespace).isEmpty)
        XCTAssertThrowsError(try reopened.cancelUnsent(legacy,
                                                       namespace: namespace))
        XCTAssertEqual(try reopened.pending(namespace: namespace),
                       [legacy])
    }

    @MainActor
    func testVideoLifecyclePreservesUserPauseAndOnlyRestoresSameProcessSource() async throws {
        let session = IMSession(store: try IMLocalStore(path: ":memory:"))
        session.demo = true
        session.profile = UUID().uuidString
        session.user = .object(["id": .string(UUID().uuidString)])
        let namespace = session.namespace
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "NativeVideo",
                                                               withExtension: "data"))
        let staged = try IMChatPhotoSelection.stage(fixture,
                                                    type: .mpeg4Movie,
                                                    suggestedName: "Lifecycle.mp4")
        let id = staged.directory.lastPathComponent
        defer {
            try? FileManager.default.removeItem(at: staged.directory)
        }
        var permitted = true
        func openPage() -> IMChatVideoUploads {
            return IMChatVideoUploads(namespace: namespace,
                                      family: nil,
                                      conversation: "chat",
                                      session: session,
                                      canSend: {
                                          permitted
                                      },
                                      projectionChanged: {},
                                      progressChanged: { _ in })
        }
        let upload = openPage()
        try await upload.start(staged,
                               mentions: [],
                               mentionAll: false)
        upload.enterBackground()
        guard case .paused = upload.state(id) else {
            return XCTFail("Background must pause")
        }
        permitted = false
        upload.enterForeground()
        guard case .paused = upload.state(id) else {
            return XCTFail("Cannot resume until sync permits submission")
        }
        permitted = true
        upload.resumeAfterSync()
        guard case .uploading = upload.state(id) else {
            return XCTFail("System pause must resume")
        }
        upload.toggle(id)
        upload.enterBackground()
        upload.enterForeground()
        guard case .paused = upload.state(id) else {
            return XCTFail("User pause must not resume")
        }
        upload.leaveConversation()
        let reopened = openPage()
        XCTAssertTrue(FileManager.default.fileExists(atPath: staged.file.path))
        guard case .paused = reopened.state(id) else {
            return XCTFail("Page handoff must wait for an explicit resume")
        }
        reopened.interrupt()
        let afterLoss = openPage()
        defer {
            afterLoss.clear()
        }
        guard case .interrupted = afterLoss.state(id) else {
            return XCTFail("Lost source must never upload")
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: staged.file.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: try afterLoss.poster(id).path))
    }

    @MainActor
    func testPreviewCoalescesOnlyMatchingScopeAndCancelsAfterLastSubscriber() async throws {
        let session = IMSession(store: try IMLocalStore(path: ":memory:"))
        session.demo = true
        let message = original("media").setting("contentVersion",
                                                .string("7"))
        func key(
            _ item: IMJSON,
            in scope: IMNamespace
        ) -> IMPreviewRequests.Key {
            return IMPreviewRequests.Key(item,
                                         namespace: scope,
                                         session: session,
                                         local: nil,
                                         video: false,
                                         staticOnly: false)
        }
        let shared = key(message,
                         in: namespace)
        XCTAssertEqual(shared,
                       key(message,
                           in: namespace))
        XCTAssertNotEqual(shared,
                          key(message.setting("contentVersion",
                                              .string("8")),
                              in: namespace))
        XCTAssertNotEqual(shared,
                          key(message.setting("forwarded",
                                              .bool(true)),
                              in: namespace))
        XCTAssertNotEqual(shared,
                          key(message.setting("qualificationId",
                                              .string("revoked")),
                              in: namespace))
        XCTAssertNotEqual(shared,
                          key(message,
                              in: session.namespace))
        let pool = IMPreviewRequests()
        let started = expectation(description: "预览只创建一次")
        let stopped = expectation(description: "最后一个订阅离屏后底层取消")
        var count = 0
        var cancellations = 0
        func subscribe() -> Task<UIImage?, Never> {
            return Task {
                await pool.request(shared) {
                    count += 1
                    started.fulfill()
                    do {
                        try await Task.sleep(for: .seconds(10))
                    } catch {
                        cancellations += 1
                        stopped.fulfill()
                    }
                    return nil
                }
            }
        }
        let first = subscribe()
        let second = subscribe()
        await fulfillment(of: [started],
                          timeout: 2)
        for _ in 0..<100 where pool.subscriberCount < 2 {
            await Task.yield()
        }
        XCTAssertEqual(pool.subscriberCount,
                       2)
        first.cancel()
        _ = await first.value
        XCTAssertEqual(pool.subscriberCount,
                       1)
        XCTAssertEqual(cancellations,
                       0)
        second.cancel()
        _ = await second.value
        await fulfillment(of: [stopped],
                          timeout: 2)
        XCTAssertEqual(count,
                       1)
        XCTAssertEqual(cancellations,
                       1)
        XCTAssertEqual(pool.subscriberCount,
                       0)
    }

    @MainActor
    func testAnimatedPreviewPixelBudgetAndRevocationDuringRendering() throws {
        let root = try folder()
        defer {
            try? FileManager.default.removeItem(at: root)
        }
        let file = root.appendingPathComponent("animated.gif")
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(file as CFURL,
                                                                        UTType.gif.identifier as CFString,
                                                                        2,
                                                                        nil))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let frame = CGRect(x: 0,
                           y: 0,
                           width: 960,
                           height: 640)
        let renderer = UIGraphicsImageRenderer(size: frame.size,
                                               format: format)
        for color in [UIColor.red,
                      UIColor.blue] {
            let image = renderer.image { context in
                color.setFill()
                context.fill(frame)
            }
            CGImageDestinationAddImage(destination,
                                       try XCTUnwrap(image.cgImage),
                                       nil)
        }
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        let animated = try XCTUnwrap(IMMediaLoader.imagePreview(file,
                                                                reduceMotion: false)?.cgImage)
        let still = try XCTUnwrap(IMMediaLoader.imagePreview(file,
                                                             reduceMotion: true)?.cgImage)
        XCTAssertLessThanOrEqual(animated.width,
                                 360)
        XCTAssertLessThanOrEqual(still.width,
                                 640)
        XCTAssertGreaterThan(still.width,
                             animated.width)
        let session = IMSession(store: try IMLocalStore(path: ":memory:"))
        let message = original("media").setting("attachmentId",
                                                .string("file"))
            .setting("contentVersion",
                     .string("1"))
        let scope = session.namespace
        try session.store.save([message],
                               collection: "messages:chat",
                               namespace: scope)
        XCTAssertTrue(IMMediaCache.permitsPreview(message,
                                                  namespace: scope,
                                                  session: session))
        try session.store.replace([message.setting("contentUnavailable",
                                                   .bool(true))],
                                  collection: "messages:chat",
                                  namespace: scope)
        XCTAssertFalse(IMMediaCache.permitsPreview(message,
                                                   namespace: scope,
                                                   session: session))
    }

    @MainActor
    func testPreviewBudgetAndMemoryWarningCancelWaitingJobs() async throws {
        let session = IMSession(store: try IMLocalStore(path: ":memory:"))
        let pool = IMPreviewRequests()
        var started = 0
        let consumers = (0..<12).map { index in
            Task {
                let key = IMPreviewRequests.Key(original(String(index)),
                                                namespace: namespace,
                                                session: session,
                                                local: nil,
                                                video: false,
                                                staticOnly: false)
                return await pool.request(key) {
                    started += 1
                    try? await Task.sleep(for: .seconds(10))
                    return nil
                }
            }
        }
        for _ in 0..<200 where pool.subscriberCount != 12 || started < 3 {
            await Task.yield()
        }
        XCTAssertEqual(pool.subscriberCount,
                       12)
        XCTAssertEqual(started,
                       3)
        pool.cancelAll()
        for task in consumers {
            _ = await task.value
        }
        XCTAssertEqual(started,
                       3)
        XCTAssertEqual(pool.subscriberCount,
                       0)
    }
}
