//
//  IMSendAdmissionTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import UIKit
import XCTest
import SQLite3
import Foundation
import AVFoundation
@testable import JobsIM  // JobsIM 应用测试入口
import JobsIMCore        // 即时通讯基础模型与协议
import JobsIMStorage     // 即时通讯本地存储
import JobsIMTransport   // 即时通讯请求与实例信任

@MainActor
final class IMSendAdmissionTests: XCTestCase {

    func testPrepareLegacyAcceptedMessageBeforeUpgrade() async throws {
        let legacy = ProcessInfo.processInfo.environment["JOBS_IM_NATIVE_LEGACY_PHASE"] == "prepare"
        let api = try await IMIntegrationFixture.sealedClient(legacy: legacy)
        let descriptor = try await api.request("bootstrap")
        let account = try await IMIntegrationFixture.register(api)
        let conversation = try await api.request("conversations",
                                                 method: "POST",
                                                 body: [
                "kind": .string("group"), "title": .string("Native legacy admission proof"),
                "memberIds": .array([]),
            ],
                                                 token: account["token"].text)
        let body: [String: IMJSON] = [
            "clientMsgId": .string(UUID().uuidString), "type": .string("text"),
            "text": .string("Original committed legacy message"), "restoreEpoch": descriptor["restoreEpoch"]
        ]
        if !legacy {
            // 新实例即使准入有效，也只能拒收明文，查单接口同样不得接收旧原件。
            let path = "conversations/" + conversation["id"].text
            var admitted = body
            admitted["sendAdmission"] = conversation["sendAdmission"]
            XCTAssertFalse(conversation["sendAdmission"].text.isEmpty)
            for endpoint in ["/messages", "/message-results"] {
                do {
                    _ = try await api.request(path + endpoint,
                                              method: "POST",
                                              body: admitted,
                                              token: account["token"].text)
                    XCTFail("新实例接收了旧版明文请求")
                } catch let error as IMAPIError {
                    XCTAssertEqual(error.status,
                                   422)
                    XCTAssertEqual(error.code,
                                   "E2EE_REQUIRED")
                }
            }
            let history = try await api.request(path + "/messages?after=0",
                                                token: account["token"].text)
            XCTAssertTrue(history["items"].list.isEmpty)
            return
        }
        let accepted = try await api.request("conversations/" + conversation["id"].text + "/messages",
                                             method: "POST",
                                             body: body,
                                             token: account["token"].text)
        XCTAssertEqual(accepted["clientMsgId"],
                       body["clientMsgId"])
        let profile = UUID().uuidString
        try IMKeychain.write(account["token"].text,
                             key: profile + ":" + account["user"]["id"].text)
        let fixture = IMJSON.object([
            "profile": .string(profile), "user": account["user"], "conversation": conversation,
            "body": .object(body), "accepted": accepted, "deploymentId": descriptor["deploymentId"]
        ])
        UserDefaults.standard.set(try JSONEncoder.make()
            .encode(fixture),
                                  forKey: "admissionLegacyFixture")
    }
    private func installSession(
        _ api: IMAPIClient?,
        user: IMJSON,
        conversation: IMJSON
    ) async throws
        -> @MainActor () -> Void {
        let descriptor = try await api?.request("bootstrap")
        let session = IMSession.shared
        let old = (
            session.profile, session.user, session.token, session.demo, session.api, session.restoreEpoch,
            session.changed, session.deployment
        )
        session.changed = nil
        session.profile = UUID().uuidString
        session.user = user["user"].fields.isEmpty ? user : user["user"]
        session.token = user["token"].text.isEmpty ? nil : user["token"].text
        session.demo = false
        session.api = api
        session.restoreEpoch = "1"
        session.deployment = descriptor?["deploymentId"].text ?? "no-api-fixture"
        try session.store.save([conversation],
                               collection: "conversations",
                               namespace: session.namespace)
        return {
            session.profile = old.0
            session.user = old.1
            session.token = old.2
            session.demo = old.3
            session.api = old.4
            session.restoreEpoch = old.5
            session.changed = old.6
            session.deployment = old.7
        }
    }
    private func original(
        _ id: String = UUID().uuidString,
        conversation: String = "c",
        admission: String? = "original-admission"
    ) -> IMJSON {
        var value = IMJSON.object([
            "id": .string(id), "clientMsgId": .string(id), "conversationId": .string(conversation),
            "type": .string("text"), "text": .string("Original user intent"), "restoreEpoch": .string("1"),
            "status": .string("queued"),
        ])
        if let admission {
            value = value.setting("sendAdmission",
                                  .string(admission))
        }
        return value
    }
    func testLegacyDatabaseUpgradeFreezesWithoutRewritingPayload() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString + ".sqlite"
        ).path
        let namespace = IMNamespace(profile: "old-profile",
                                    account: "same-account",
                                    demo: false)
        let legacy = original("legacy-message",
                              admission: nil)
        let bytes = try JSONEncoder.make()
            .encode(legacy)
        let hex = bytes.map {
            String(format: "%02x",
                   $0)
        }.joined()
        var connection: OpaquePointer?
        XCTAssertEqual(sqlite3_open(path,
                                    &connection),
                       SQLITE_OK)
        let sql = """
            CREATE TABLE grdb_migrations(identifier TEXT NOT NULL PRIMARY KEY);
            INSERT INTO grdb_migrations VALUES('initial-durable-outbox');
            CREATE TABLE records(namespace TEXT NOT NULL,collection TEXT NOT NULL,id TEXT NOT NULL,body BLOB NOT NULL,ordering TEXT NOT NULL,PRIMARY KEY(namespace,collection,id));
            CREATE TABLE outbox(namespace TEXT NOT NULL,id TEXT NOT NULL,conversation TEXT NOT NULL,body BLOB NOT NULL,status TEXT NOT NULL,PRIMARY KEY(namespace,id));
            INSERT INTO records VALUES('\(namespace.key)','messages:c','legacy-message',X'\(hex)','original-order');
            INSERT INTO outbox VALUES('\(namespace.key)','legacy-message','c',X'\(hex)','queued');
            """
        XCTAssertEqual(sqlite3_exec(connection,
                                    sql,
                                    nil,
                                    nil,
                                    nil),
                       SQLITE_OK)
        sqlite3_close(connection)
        let upgraded = try IMLocalStore(path: path)
        XCTAssertTrue(try upgraded.pending(namespace: namespace).isEmpty)
        XCTAssertEqual(try upgraded.originalOutbox(clientID: "legacy-message",
                                                   namespace: namespace),
                       legacy)
        XCTAssertEqual(try upgraded.list("messages:c",
                                         namespace: namespace).first?["status"].text,
                       "frozen")
        XCTAssertThrowsError(
            try upgraded.enqueue(legacy.setting("sendAdmission",
                                                .string("new-admission")),
                                 conversation: "c",
                                 namespace: namespace))
        XCTAssertEqual(sqlite3_open(path,
                                    &connection),
                       SQLITE_OK)
        defer {
            sqlite3_close(connection)
        }
        var statement: OpaquePointer?
        XCTAssertEqual(sqlite3_prepare_v2(connection,
                                          "SELECT hex(body) FROM outbox WHERE id='legacy-message'",
                                          -1,
                                          &statement,
                                          nil),
                       SQLITE_OK)
        defer {
            sqlite3_finalize(statement)
        }
        XCTAssertEqual(sqlite3_step(statement),
                       SQLITE_ROW)
        XCTAssertEqual(String(cString: sqlite3_column_text(statement,
                                                           0)).lowercased(),
                       hex)
        let reopened = try IMLocalStore(path: path)
        XCTAssertTrue(try reopened.pending(namespace: namespace).isEmpty)
        XCTAssertEqual(try reopened.originalOutbox(clientID: "legacy-message",
                                                   namespace: namespace),
                       legacy)
    }
    func testFrozenSnapshotCannotBeReplacedOrAutomaticallyQueued() throws {
        let store = try IMLocalStore(path: ":memory:")
        let namespace = IMNamespace(profile: "profile",
                                    account: "user",
                                    demo: false)
        let body = original("immutable-client-id")
        try store.enqueue(body,
                          conversation: "c",
                          namespace: namespace)
        try store.save([.object(["id": .string("c"), "sendAdmission": .string("latest-admission")])],
                       collection: "conversations",
                       namespace: namespace)
        XCTAssertEqual(try store.pending(namespace: namespace).first?["sendAdmission"].text,
                       "original-admission")
        try store.freezeOutbox(clientID: "immutable-client-id",
                               conversation: "c",
                               namespace: namespace,
                               reason: "admission_changed")
        XCTAssertTrue(try store.pending(namespace: namespace).isEmpty)
        try store.enqueue(body,
                          conversation: "c",
                          namespace: namespace)
        XCTAssertTrue(try store.pending(namespace: namespace).isEmpty)
        XCTAssertThrowsError(
            try store.enqueue(body.setting("sendAdmission",
                                           .string("latest-admission")),
                              conversation: "c",
                              namespace: namespace))
        XCTAssertEqual(try store.originalOutbox(clientID: "immutable-client-id",
                                                namespace: namespace),
                       body)
        let accepted = body.setting("id",
                                    .string("server-message")).setting("status",
                                                                       .string("accepted"))
        try store.acknowledge(clientID: "immutable-client-id",
                              message: accepted,
                              conversation: "c",
                              namespace: namespace)
        XCTAssertNil(try store.originalOutbox(clientID: "immutable-client-id",
                                              namespace: namespace))
        XCTAssertEqual(try store.list("messages:c",
                                      namespace: namespace),
                       [accepted])
    }
    func testMissingSnapshotIsFrozenInFormalSpaceWithoutAffectingDemo() throws {
        let store = try IMLocalStore(path: ":memory:")
        let formal = IMNamespace(profile: "profile",
                                 account: "user",
                                 demo: false)
        let demo = IMNamespace(profile: "profile",
                               account: "user",
                               demo: true)
        let body = original("missing-client-id",
                            admission: nil)
        try store.enqueue(body,
                          conversation: "c",
                          namespace: formal)
        try store.enqueue(body,
                          conversation: "c",
                          namespace: demo)
        XCTAssertTrue(try store.pending(namespace: formal).isEmpty)
        XCTAssertEqual(try store.pending(namespace: demo),
                       [body])
        XCTAssertEqual(try store.originalOutbox(clientID: "missing-client-id",
                                                namespace: formal),
                       body)
        XCTAssertTrue(
            try store.originalOutbox(clientID: "missing-client-id",
                                     namespace: formal)?["sendAdmission"].text
                .isEmpty == true)
    }
    func testMissingAdmissionDoesNotConsumeDraftAndUploadSnapshotRemainsOriginal() async throws {
        let restore = try await installSession(nil,
                                               user: .object(["id": .string("snapshot-user")]),
                                               conversation: .object(["id": .string("c"), "readOnly": .bool(false)]))
        defer {
            restore()
        }
        let session = IMSession.shared
        let namespace = session.namespace
        let draft = IMJSON.object(["id": .string("c"), "text": .string("Keep this draft")])
        try session.store.save([draft],
                               collection: "drafts",
                               namespace: namespace)
        do {
            try await session.send("Keep this draft",
                                   conversation: "c",
                                   didEnqueue: {
                                       XCTFail("Missing snapshot committed a new intent")
                                   })
            XCTFail("Missing admission accepted")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.code,
                           "SEND_ADMISSION_UNAVAILABLE")
        }
        XCTAssertTrue(try session.store.pending(namespace: namespace).isEmpty)
        XCTAssertEqual(try session.store.list("drafts",
                                              namespace: namespace),
                       [draft])
        try session.store.save([.object(["id": .string("c"), "sendAdmission": .string("new-after-upload")])],
                               collection: "conversations",
                               namespace: namespace)
        XCTAssertEqual(try session.admissionSnapshot("c",
                                                     supplied: "captured-before-upload"),
                       "captured-before-upload")
        try session.store.save([.object(["id": .string("c"), "sendAdmission": .number(99)])],
                               collection: "conversations",
                               namespace: namespace)
        XCTAssertThrowsError(try session.admissionSnapshot("c"))
    }
    func testFrozenMessageDoesNotClaimServerAcceptance() {
        let cell = IMMessageCell(style: .default,
                                 reuseIdentifier: nil)
        cell.configure(original("frozen-bubble").setting("status",
                                                         .string("frozen")),
                       own: true)
        func texts(_ view: UIView) -> [String] {
            return (view as? UILabel).flatMap {
                $0.text
            }.map {
                [$0]
            } ?? view.subviews.flatMap(texts)
        }
        let labels = texts(cell)
        XCTAssertTrue(labels.contains {
            $0.contains(IMStrings.text("sendAdmissionPaused"))
        })
        XCTAssertFalse(labels.contains {
            $0.contains(IMStrings.text("accepted"))
        })
        cell.configure(original("confirmed-bubble").setting("status",
                                                            .string("acceptedPendingSync")),
                       own: true)
        XCTAssertTrue(texts(cell).contains {
            $0.contains(IMStrings.text("accepted"))
        })
        XCTAssertFalse(texts(cell).contains {
            $0.contains("✓")
        })
    }

    private func strictClient() async throws -> IMAPIClient {
        let api = try await IMIntegrationFixture.sealedClient()
        let bootstrap = try await api.request("bootstrap")
        XCTAssertEqual(bootstrap["features"]["send_admission"],
                       .bool(true))
        guard bootstrap["features"]["send_admission"] == .bool(true) else {
            throw IMSession.SessionError.invalidInstance
        }
        return api
    }
    private func friends(
        _ first: IMJSON,
        _ second: IMJSON,
        api: IMAPIClient
    ) async throws {
        let request = try await api.request("contacts/requests",
                                            method: "POST",
                                            body: ["userId": second["user"]["id"], "requestId": .string(UUID().uuidString)],
                                            token: first["token"].text)
        XCTAssertEqual(request["state"].text,
                       "pending")
        let id = try XCTUnwrap(UUID(uuidString: request["id"].text))
        let accepted = try await api.request("contacts/requests/" + id.uuidString.lowercased() + "/accept",
                                             method: "POST",
                                             token: second["token"].text)
        XCTAssertEqual(accepted["state"].text,
                       "accepted")
    }
    private func conversation(
        _ id: String,
        account: IMJSON,
        api: IMAPIClient
    ) async throws -> IMJSON {
        let list = try await api.request("conversations",
                                         token: account["token"].text)
        return try XCTUnwrap(list["items"].list.first {
            $0["id"].text == id
        })
    }
    private func directSendFixture() async throws -> (api: IMAPIClient, session: IMSession, conversation: IMJSON, peer: IMSession) {
        let api = try await strictClient()
        let (sender, session) = try await IMIntegrationFixture.participant(api,
                                                                          test: self)
        let (peer, receiver) = try await IMIntegrationFixture.participant(api,
                                                                         test: self)
        try await friends(sender,
                          peer,
                          api: api)
        let conversation = try await api.request("conversations",
                                                 method: "POST",
                                                 body: [
                                                     "kind": .string("direct"),
                                                     "memberIds": .array([peer["user"]["id"]]),
                                                 ],
                                                 token: sender["token"].text)
        try session.store.save([conversation.setting("sendAdmission",
                                                     .null)],
                               collection: "conversations",
                               namespace: session.namespace)

        return (api, session, conversation, receiver)
    }

    func testConfirmedLocationRecoversAdmissionWithoutSendingAfterPermissionLoss() async throws {
        let (api, session, conversation, peer) = try await directSendFixture()
        let id = conversation["id"].text
        let ns = session.namespace
        let link = "https://maps.apple.com/place?coordinate=37.331,-122.031"
        XCTAssertEqual(IMLocationService.sharedMapLink(in: link)?.absoluteString,
                       link)
        XCTAssertThrowsError(try session.admissionSnapshot(id)) { error in
            XCTAssertEqual((error as? IMAPIError)?.code,
                           "SEND_ADMISSION_UNAVAILABLE")
        }

        var canSend = true
        do {
            try await IMChatVC.submitComposerShare(link,
                                                   conversation: id,
                                                   session: session,
                                                   canSend: {
                                                       let allowed = canSend
                                                       canSend = false
                                                       return allowed
                                                   })
            XCTFail("A location was submitted after losing permission to send")
        } catch is CancellationError {
            XCTAssertFalse(canSend)
        }
        XCTAssertTrue(try session.store.allOutbox(namespace: ns).isEmpty)
        XCTAssertTrue(try session.store.list("messages:" + id,
                                             namespace: ns).isEmpty)
        XCTAssertEqual(try session.admissionSnapshot(id),
                       conversation["sendAdmission"].text)
        try session.store.save([conversation.setting("sendAdmission",
                                                     .null)],
                               collection: "conversations",
                               namespace: ns)

        try await IMChatVC.submitComposerShare(link,
                                               conversation: id,
                                               session: session,
                                               canSend: {
                                                   true
                                               })
        let accepted = try XCTUnwrap(session.store.list("messages:" + id,
                                                        namespace: ns).first)
        let clientID = accepted["clientMsgId"].text
        XCTAssertFalse(clientID.isEmpty)
        try await IMIntegrationFixture.assertSealed(accepted,
                                                    session: session,
                                                    expected: link)
        XCTAssertTrue(try session.store.allOutbox(namespace: ns).isEmpty)

        let history = try await api.request("conversations/" + id + "/messages?after=0",
                                            token: peer.token)
        let delivered = history["items"].list
        XCTAssertEqual(delivered.count,
                       1)
        XCTAssertEqual(delivered.first?["clientMsgId"].text,
                       clientID)
        let received = try XCTUnwrap(delivered.first)
        XCTAssertEqual(received["text"],
                       accepted["text"])
        try await IMIntegrationFixture.assertSealed(received,
                                                    session: peer,
                                                    expected: link)
    }

    func testLocationProjectsDuringAFailedSendAndRetriesTheOriginal() async throws {
        let (api, session, conversation, peer) = try await directSendFixture()
        let conversationID = conversation["id"].text
        let id = UUID().uuidString
        let link = "https://maps.apple.com/place?coordinate=37.331,-122.031"
        _ = try await session.resolveSendAdmission(conversationID)
        let unavailable = try XCTUnwrap(URL(string: "https://127.0.0.1:1/api/"))
        func current() -> [IMJSON] {
            return session.currentComposerMessages(conversationID,
                                                   submitted: [id])
        }
        do {
            try await IMChatVC.submitComposerShare(link,
                                                   conversation: conversationID,
                                                   session: session,
                                                   clientID: id,
                                                   canSend: {
                                                       true
                                                   },
                                                   didEnqueue: {
                                                       XCTAssertTrue(session.isSendingOriginal(id))
                                                       // 先取齐成员公钥并加密入队，再模拟网络故障。
                                                       session.api = IMAPIClient(baseURL: unavailable)
                                                       XCTAssertEqual(current().first?["status"].text,
                                                                      "queued")
                                                   })
            XCTFail("The simulated network failure should keep the original pending")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.code,
                           "TRANSPORT_UNKNOWN")
            XCTAssertFalse(session.isSendingOriginal(id))
        }
        session.api = api
        let queued = try XCTUnwrap(session.store.originalOutbox(clientID: id,
                                                               namespace: session.namespace))
        try await IMIntegrationFixture.assertSealed(queued,
                                                    session: session,
                                                    expected: link)
        _ = await session.sealedChat.opened(queued)
        XCTAssertEqual(current().first?["text"].text,
                       link)
        XCTAssertEqual(current().count,
                       1)
        XCTAssertEqual(current().first?["status"].text,
                       "queued")
        XCTAssertTrue(session.currentComposerMessages(conversationID,
                                                      submitted: ["different-client-id"]).isEmpty)
        try await session.retryOriginalMessage(id)
        let confirmed = try XCTUnwrap(current().first)
        XCTAssertEqual(confirmed["clientMsgId"].text,
                       id)
        XCTAssertNotEqual(confirmed["id"].text,
                          id)
        XCTAssertEqual(confirmed["text"].text,
                       link)
        XCTAssertEqual(IMChatVC.mergeComposerMessages([confirmed],
                                                      outgoing: current()).count,
                       1)
        let history = try await api.request("conversations/" + conversationID + "/messages?after=0",
                                            token: peer.token)
        let received = try XCTUnwrap(history["items"].list.first)
        XCTAssertEqual(received["text"],
                       queued["text"])
        try await IMIntegrationFixture.assertSealed(received,
                                                    session: peer,
                                                    expected: link)
        XCTAssertEqual(history["items"].list.map {
            $0["clientMsgId"].text
        },
                       [id])
    }

    func testRecordedAudioResolvesMissingAdmissionAndReconcilesOriginal() async throws {
        let (api, session, conversation, peer) = try await directSendFixture()
        let ns = session.namespace
        let id = conversation["id"].text
        let pair = try XCTUnwrap(session.currentCredentialPair)
        XCTAssertThrowsError(try session.admissionSnapshot(id)) { error in
            XCTAssertEqual((error as? IMAPIError)?.code,
                           "SEND_ADMISSION_UNAVAILABLE")
        }

        let admission = try await session.resolveSendAdmission(id)
        XCTAssertFalse(admission.isEmpty)
        XCTAssertEqual(admission,
                       conversation["sendAdmission"].text)
        try await session.requireSendAdmissionProtocol(synchronizationFamily: pair.familyID)

        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
        defer {
            try? FileManager.default.removeItem(at: file)
        }
        do {
            let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 22_050,
                                                     channels: 1))
            let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format,
                                                        frameCapacity: 11_025))
            buffer.frameLength = buffer.frameCapacity
            let samples = try XCTUnwrap(buffer.floatChannelData?[0])
            for frame in 0..<Int(buffer.frameLength) {
                samples[frame] = 0
            }
            let audio = try AVAudioFile(forWriting: file,
                                        settings: [
                                            AVFormatIDKey: kAudioFormatMPEG4AAC,
                                            AVSampleRateKey: format.sampleRate,
                                            AVNumberOfChannelsKey: format.channelCount,
                                        ])
            try audio.write(from: buffer)
        }
        let audio = try await IMDurableAttachment.prepare(file,
                                                          type: "audio",
                                                          mime: "audio/mp4",
                                                          namespace: ns,
                                                          family: pair.familyID)
        XCTAssertFalse(audio.bytes.isEmpty)
        let clientID = UUID().uuidString
        var enqueued: Result<IMJSON?, Error>?
        try await session.send(file.lastPathComponent,
                               conversation: id,
                               type: "audio",
                               admission: admission,
                               clientID: clientID,
                               originalFile: audio,
                               didEnqueue: {
                                   enqueued = Result {
                                       try session.store.originalOutbox(clientID: clientID,
                                                                        namespace: ns)
                                   }
                               })
        let original = try XCTUnwrap(enqueued).get()
        XCTAssertEqual(original?["status"].text,
                       "queued")
        XCTAssertEqual(original?["sendAdmission"].text,
                       admission)
        let wire = try XCTUnwrap(original)
        XCTAssertNil(wire.fields["attachmentId"])
        XCTAssertNil(wire.fields["attachmentManifest"])
        XCTAssertFalse(wire["text"].text.contains(file.lastPathComponent))
        XCTAssertNil(try session.store.originalOutbox(clientID: clientID,
                                                      namespace: ns))
        let accepted = try XCTUnwrap(session.store.list("messages:" + id,
                                                        namespace: ns).first)
        XCTAssertEqual(accepted["clientMsgId"].text,
                       clientID)
        XCTAssertEqual(accepted["text"],
                       wire["text"])
        let local = try await IMIntegrationFixture.assertSealed(accepted,
                                                                session: session)
        XCTAssertEqual(local.file?.bytes,
                       audio.bytes)
        let history = try await api.request("conversations/" + id + "/messages?after=0",
                                            token: peer.token)
        let received = try XCTUnwrap(history["items"].list.first {
            $0["clientMsgId"].text == clientID
        })
        XCTAssertEqual(received["id"],
                       accepted["id"])
        XCTAssertEqual(received["text"],
                       wire["text"])
        let content = try await IMIntegrationFixture.assertSealed(received,
                                                                  session: peer)
        let attachment = try XCTUnwrap(content.file)
        XCTAssertEqual(attachment.name,
                       file.lastPathComponent)
        XCTAssertEqual(attachment.mime,
                       audio.mime)
        XCTAssertEqual(attachment.bytes,
                       try Data(contentsOf: file))
    }

    func testRealGroupRejoinFreezesUnobservedOriginalIntent() async throws {
        let api = try await strictClient()
        let (owner, ownerSession) = try await IMIntegrationFixture.participant(api,
                                                                               test: self)
        let (member, session) = try await IMIntegrationFixture.participant(api,
                                                                          test: self)
        try await friends(owner,
                          member,
                          api: api)
        let created = try await api.request("conversations",
                                            method: "POST",
                                            body: [
                "kind": .string("group"), "title": .string("Native admission group"),
                "memberIds": .array([member["user"]["id"]]),
            ],
                                            token: owner["token"].text)
        let id = created["id"].text
        let before = try await conversation(id,
                                            account: member,
                                            api: api)
        XCTAssertFalse(before["sendAdmission"].text.isEmpty)
        try session.store.save([before],
                               collection: "conversations",
                               namespace: session.namespace)
        let namespace = session.namespace
        let pending = try await IMIntegrationFixture.sealedOriginal("Original group intent",
                                                                    conversation: before,
                                                                    session: session)
        try session.store.enqueue(pending,
                                  conversation: id,
                                  namespace: namespace)
        let members = try await api.request("conversations/" + id + "/members",
                                            token: owner["token"].text)
        let generation = try XCTUnwrap(
            members["items"].list.first {
                $0["id"] == member["user"]["id"]
            }?["membershipGeneration"].text)
        _ = try await api.request("conversations/" + id + "/members/" + member["user"]["id"].text + "?membershipGeneration="
                + generation,
                                  method: "DELETE",
                                  token: owner["token"].text)
        _ = try await api.request("conversations/" + id + "/members",
                                  method: "POST",
                                  body: ["userId": member["user"]["id"]],
                                  token: owner["token"].text)
        let after = try await conversation(id,
                                           account: member,
                                           api: api)
        XCTAssertNotEqual(after["membershipGeneration"],
                          before["membershipGeneration"])
        XCTAssertTrue(after["sendAdmission"] != before["sendAdmission"])
        try session.store.save([after],
                               collection: "conversations",
                               namespace: namespace)
        try await assertAdmissionExpired(pending,
                                         session: session)
        XCTAssertTrue(try session.store.pending(namespace: namespace).isEmpty)
        XCTAssertTrue(
            try session.store.originalOutbox(clientID: pending["clientMsgId"].text,
                                             namespace: namespace)
                == pending)
        XCTAssertEqual(try session.store.list("messages:" + id,
                                              namespace: namespace).first?["status"].text,
                       "frozen")
        do {
            try await session.reconcileOriginalMessage(pending["clientMsgId"].text)
            XCTFail("Old uncommitted group intent was admitted")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.code,
                           "MESSAGE_RESULT_NOT_FOUND")
        }
        try await session.send("New explicit authorized group intent",
                               conversation: id)
        let history = try await api.request("conversations/" + id + "/messages?after=0",
                                            token: member["token"].text)
        XCTAssertFalse(history["items"].list.contains {
            $0["clientMsgId"] == pending["clientMsgId"]
        })
        let delivered = try XCTUnwrap(history["items"].list.first)
        try await IMIntegrationFixture.assertSealed(delivered,
                                                    session: ownerSession,
                                                    expected: "New explicit authorized group intent")
    }
    func testRealDirectRemovalAndBlockCyclesDoNotRevivePending() async throws {
        let api = try await strictClient()
        let (first, session) = try await IMIntegrationFixture.participant(api,
                                                                         test: self)
        let (second, peer) = try await IMIntegrationFixture.participant(api,
                                                                       test: self)
        try await friends(first,
                          second,
                          api: api)
        let created = try await api.request("conversations",
                                            method: "POST",
                                            body: ["kind": .string("direct"), "memberIds": .array([second["user"]["id"]])],
                                            token: first["token"].text)
        let id = created["id"].text
        try session.store.save([created],
                               collection: "conversations",
                               namespace: session.namespace)
        let namespace = session.namespace
        for cycle in ["remove",
                      "block"] {
            let before = try await conversation(id,
                                                account: first,
                                                api: api)
            let committed = try await IMIntegrationFixture.sealedOriginal("Committed before " + cycle,
                                                                          conversation: before,
                                                                          session: session)
            let body = IMSession.wireFields(committed.fields)
            let accepted = try await api.request("conversations/" + id + "/messages",
                                                 method: "POST",
                                                 body: body,
                                                 token: first["token"].text)
            try session.store.enqueue(committed,
                                      conversation: id,
                                      namespace: namespace)
            try await IMIntegrationFixture.assertSealed(accepted,
                                                        session: peer,
                                                        expected: "Committed before " + cycle)
            let neverCommitted = try await IMIntegrationFixture.sealedOriginal("Unsent before " + cycle,
                                                                               conversation: before,
                                                                               session: session)
            try session.store.enqueue(neverCommitted,
                                      conversation: id,
                                      namespace: namespace)
            let relationship = "contacts/" + first["user"]["id"].text + "/relationship"
            if cycle == "block" {
                _ = try await api.request("blocks/" + first["user"]["id"].text,
                                          method: "PUT",
                                          token: second["token"].text)
                let blocked = try await api.request(relationship,
                                                    token: second["token"].text)
                XCTAssertEqual(blocked["blockedByMe"],
                               .bool(true))
                _ = try await api.request("blocks/" + first["user"]["id"].text,
                                          method: "DELETE",
                                          token: second["token"].text)
                _ = try await api.request("contacts/" + first["user"]["id"].text + "/reopen",
                                          method: "POST",
                                          body: ["requestId": .string(UUID().uuidString)],
                                          token: second["token"].text)
            } else {
                _ = try await api.request("contacts/" + first["user"]["id"].text,
                                          method: "DELETE",
                                          token: second["token"].text)
            }
            // 已提交事实走当前read ACL，不要求此时仍有新的direct发送许可。
            try await session.reconcileOriginalMessage(committed["clientMsgId"].text)
            XCTAssertNil(
                try session.store.originalOutbox(clientID: committed["clientMsgId"].text,
                                                 namespace: namespace))
            XCTAssertTrue(
                try session.store.list("messages:" + id,
                                       namespace: namespace).contains {
                                           $0["id"] == accepted["id"]
                                       })
            let restored = try await api.request(relationship,
                                                 token: second["token"].text)
            XCTAssertEqual(restored["blockedByMe"],
                           .bool(false))
            if cycle == "remove" {
                XCTAssertEqual(restored["friend"],
                               .bool(false))
                try await friends(first,
                                  second,
                                  api: api)
            } else {
                // 拉黑与解除会轮换准入，但保留好友关系，不会生成新的待同意请求。
                XCTAssertEqual(restored["friend"],
                               .bool(true))
            }
            let linked = try await api.request("contacts/" + second["user"]["id"].text + "/relationship",
                                               token: first["token"].text)
            XCTAssertEqual(linked["friend"],
                           .bool(true))
            let after = try await conversation(id,
                                               account: first,
                                               api: api)
            XCTAssertTrue(after["sendAdmission"] != before["sendAdmission"])
            try session.store.save([after],
                                   collection: "conversations",
                                   namespace: namespace)
            try await assertAdmissionExpired(neverCommitted,
                                             session: session)
            XCTAssertTrue(try session.store.pending(namespace: namespace).isEmpty)
            XCTAssertTrue(
                try session.store.originalOutbox(clientID: neverCommitted["clientMsgId"].text,
                                                 namespace: namespace) == neverCommitted)
            XCTAssertTrue(
                try session.store.list("messages:" + id,
                                       namespace: namespace).contains {
                                           $0["clientMsgId"] == neverCommitted["clientMsgId"] && $0["status"].text == "frozen"
                                       })
            let history = try await api.request("conversations/" + id + "/messages?after=0",
                                                token: first["token"].text)
            XCTAssertTrue(history["items"].list.contains {
                $0["id"] == accepted["id"]
            })
            XCTAssertFalse(
                history["items"].list.contains {
                    $0["clientMsgId"] == neverCommitted["clientMsgId"]
                })
        }
    }
    private func assertAdmissionExpired(
        _ pending: IMJSON,
        session: IMSession
    ) async throws {
        // flushPending 只查已交付过的原单。确认旧原单没有被重发，再显式重试触发资格核验。
        await session.flushPending()
        let id = pending["clientMsgId"].text
        XCTAssertEqual(try session.store.originalOutbox(clientID: id,
                                                       namespace: session.namespace),
                       pending)
        do {
            try await session.retryOriginalMessage(id)
            XCTFail("资格变更后旧原单不应被重新发送")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.code,
                           "SEND_ADMISSION_CHANGED")
        }
    }

    func testRealLegacySuccessReconcilesButMissingOriginalCannotCreate() async throws {
        let api = try await strictClient()
        if ProcessInfo.processInfo.environment["JOBS_IM_NATIVE_LEGACY_PHASE"] == "verify" {
            try await verifyUpgradedHistory(api)
            return
        }
        // 现网可复现的旧队列形态为没有 originFamilyId 的原件。仅密文可进入正式查单。
        let (_, session) = try await IMIntegrationFixture.participant(api,
                                                                     test: self)
        let room = try await session.action("conversations",
                                            body: ["kind": .string("self")])
        let id = room["id"].text
        let namespace = session.namespace
        let original = try await IMIntegrationFixture.sealedOriginal("Committed before local upgrade",
                                                                     conversation: room,
                                                                     session: session)
        let prior = IMJSON.object(original.fields.filter {
            $0.key != "originFamilyId"
        })
        let accepted = try await api.request("conversations/" + id + "/messages",
                                             method: "POST",
                                             body: IMSession.wireFields(prior.fields),
                                             token: session.token)
        try session.store.enqueue(prior,
                                  conversation: id,
                                  namespace: namespace)
        try session.store.freezeOutbox(clientID: prior["clientMsgId"].text,
                                       conversation: id,
                                       namespace: namespace,
                                       reason: "legacy")
        XCTAssertTrue(try session.store.pending(namespace: namespace).isEmpty)
        let confirmed = try await session.reconcileOriginalMessage(prior["clientMsgId"].text)
        XCTAssertEqual(confirmed["id"],
                       accepted["id"])
        XCTAssertNil(try session.store.originalOutbox(clientID: prior["clientMsgId"].text,
                                                      namespace: namespace))
        let saved = try XCTUnwrap(session.store.list("messages:" + id,
                                                     namespace: namespace).first)
        XCTAssertEqual(saved["id"],
                       accepted["id"])
        try await IMIntegrationFixture.assertSealed(saved,
                                                    session: session,
                                                    expected: "Committed before local upgrade")
        let missing = try await IMIntegrationFixture.sealedOriginal("Missing before local upgrade",
                                                                    conversation: room,
                                                                    session: session)
        let absent = IMJSON.object(missing.fields.filter {
            $0.key != "originFamilyId" && $0.key != "sendAdmission"
        })
        try session.store.enqueue(absent,
                                  conversation: id,
                                  namespace: namespace)
        do {
            try await session.reconcileOriginalMessage(absent["clientMsgId"].text)
            XCTFail("查单接口创建了缺失的旧密文原单")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.code,
                           "MESSAGE_RESULT_NOT_FOUND")
        }
        XCTAssertEqual(try session.store.originalOutbox(clientID: absent["clientMsgId"].text,
                                                       namespace: namespace),
                       absent)
        try await assertPlaintextStaysLocal(session,
                                            conversation: id)
        let history = try await session.action("conversations/" + id + "/messages?after=0",
                                               method: "GET")
        XCTAssertEqual(history["items"].list.map {
            $0["id"]
        },
                       [accepted["id"]])
    }

    private func verifyUpgradedHistory(_ api: IMAPIClient) async throws {
        let data = try XCTUnwrap(UserDefaults.standard.data(forKey: "admissionLegacyFixture"),
                                 "请先对旧实例以 JOBS_IM_NATIVE_LEGACY_PHASE=prepare 运行准备用例，并保留数据库升级")
        let fixture = try JSONDecoder.make()
            .decode(IMJSON.self,
                    from: data)
        let descriptor = try await api.request("bootstrap")
        guard fixture["deploymentId"] == descriptor["deploymentId"] else {
            throw IMSession.SessionError.invalidInstance
        }
        let key = fixture["profile"].text + ":" + fixture["user"]["id"].text
        let token = try XCTUnwrap(IMKeychain.read(key))
        let account = IMJSON.object(["user": fixture["user"], "token": .string(token)])
        let id = fixture["conversation"]["id"].text
        let current = try await conversation(id,
                                             account: account,
                                             api: api)
        let session = IMSession(store: try IMLocalStore(path: ":memory:"))
        session.profile = fixture["profile"].text
        session.deployment = descriptor["deploymentId"].text
        session.restoreEpoch = descriptor["restoreEpoch"].text
        session.api = api
        session.user = account["user"]
        session.token = token
        try session.store.save([current],
                               collection: "conversations",
                               namespace: session.namespace)
        let namespace = session.namespace
        let prior = fixture["body"].setting("id",
                                            fixture["body"]["clientMsgId"]).setting("conversationId",
                                                                                    .string(id)).setting("status",
                                                                                                         .string("queued"))
        try session.store.enqueue(prior,
                                  conversation: id,
                                  namespace: namespace)
        XCTAssertTrue(try session.store.pending(namespace: namespace).isEmpty)
        // 已接受的明文只按既有服务端 ID 读取。绝不将旧原件发给新服务的查单接口。
        let accepted = try await api.request("messages/" + fixture["accepted"]["id"].text,
                                             token: token)
        XCTAssertEqual(accepted["text"],
                       prior["text"])
        let content = try await session.sealedChat.crypto.open(accepted["text"].text,
                                                               conversation: id,
                                                               message: accepted["clientMsgId"].text,
                                                               owner: accepted["senderId"].text)
        XCTAssertTrue(content.legacy)
        XCTAssertEqual(content.text,
                       prior["text"].text)
        try session.acceptOriginalResult(accepted,
                                         original: prior,
                                         namespace: namespace,
                                         family: nil)
        XCTAssertNil(
            try session.store.originalOutbox(clientID: prior["clientMsgId"].text,
                                             namespace: namespace))
        XCTAssertTrue(
            try session.store.list("messages:" + id,
                                   namespace: namespace).contains {
                                       $0["id"] == fixture["accepted"]["id"]
                                   })
        try await assertPlaintextStaysLocal(session,
                                            conversation: id)
        try IMKeychain.write(nil,
                             key: key)
        UserDefaults.standard.removeObject(forKey: "admissionLegacyFixture")
    }

    private func assertPlaintextStaysLocal(
        _ session: IMSession,
        conversation id: String
    ) async throws {
        let namespace = session.namespace
        let absent = original(conversation: id,
                              admission: nil)
        try session.store.enqueue(absent,
                                  conversation: id,
                                  namespace: namespace)
        do {
            try await session.reconcileOriginalMessage(absent["clientMsgId"].text)
            XCTFail("Legacy missing snapshot created a message")
        } catch let error as IMSealFailure {
            XCTAssertEqual(error,
                           .unavailable)
        }
        XCTAssertEqual(try session.store.originalOutbox(clientID: absent["clientMsgId"].text,
                                                        namespace: namespace),
                       absent)
        XCTAssertTrue(try session.store.pending(namespace: namespace).isEmpty)
        // 真升级时仅有旧版只读令牌，不能用 refresh 协议伪造一对新凭据。
        let api = try XCTUnwrap(session.api)
        let history = try await api.request("conversations/" + id + "/messages?after=0",
                                            token: session.token)
        XCTAssertFalse(history["items"].list.contains {
            $0["clientMsgId"] == absent["clientMsgId"]
        })
    }

}
