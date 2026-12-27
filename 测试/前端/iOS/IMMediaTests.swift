//
//  IMMediaTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import XCTest
import CryptoKit
import AVFoundation
import UniformTypeIdentifiers
@testable import JobsIM   // JobsIM 应用测试入口
import JobsIMCore         // 即时通讯基础模型与协议
import JobsMediaGrid      // 媒体网格与预览
import JobsIMStorage      // 即时通讯本地存储
import JobsIMTransport    // 即时通讯请求与实例信任
import JobsVoicePlayback  // 语音播放与波形

@MainActor
final class IMMediaTests: XCTestCase {

    func testContactRequestGridPreservesRemoteMediaKeysAndDefersLoading() throws {
        let firstID = UUID()
        let secondID = UUID()
        let first = try XCTUnwrap(IMContactRequestGridMedia.placeholder(id: firstID.uuidString,
                                                                        isVideo: false,
                                                                        isAnimated: true))
        let second = try XCTUnwrap(IMContactRequestGridMedia.placeholder(id: secondID.uuidString,
                                                                         isVideo: true,
                                                                         isAnimated: false))
        XCTAssertEqual(first.id,
                       firstID)
        XCTAssertEqual(first.kind,
                       .deferred(.animatedImage))
        XCTAssertEqual(second.id,
                       secondID)
        XCTAssertEqual(second.kind,
                       .deferred(.video))
        XCTAssertNil(IMContactRequestGridMedia.placeholder(id: "invalid",
                                                           isVideo: false,
                                                           isAnimated: false))
    }

    func testContactRequestGridCleansDownloadedVideoAndKeepsTheSendingDraft() async throws {
        let received = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
        let draft = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
        defer {
            try? FileManager.default.removeItem(at: received)
            try? FileManager.default.removeItem(at: draft)
        }
        try Data([1]).write(to: received)
        try Data([2]).write(to: draft)
        let item = JobsMediaGridItem(kind: .deferred(.video))
        var preview: JobsMediaGridItem? = try await IMContactRequestGridMedia.resolve(item,
                                                                                      at: received,
                                                                                      deletingWhenFinished: true)
        XCTAssertEqual(preview?.id,
                       item.id)
        XCTAssertEqual(preview?.kind,
                       .video(received))
        XCTAssertTrue(FileManager.default.fileExists(atPath: received.path))
        preview = nil
        XCTAssertFalse(FileManager.default.fileExists(atPath: received.path))

        _ = try await IMContactRequestGridMedia.resolve(item,
                                                        at: draft)
        XCTAssertTrue(FileManager.default.fileExists(atPath: draft.path))
    }

    func testContactRequestIncomingCellMakesReadOnlyRowsAndKeepsAttachmentIDs() throws {
        let sender = UUID().uuidString.lowercased()
        let attachment = IMIncomingContactRequestMedia(id: UUID().uuidString.lowercased(),
                                                       type: .jpeg)
        let host = UIViewController()
        let cell = IMIncomingContactRequestCell(style: .default,
                                                reuseIdentifier: nil)
        let thumbnail = UIImage(systemName: "photo")
        cell.configure(id: sender,
                       title: "Sender",
                       summary: "",
                       message: "Hi",
                       expanded: true,
                       media: [attachment],
                       thumbnail: { _ in
                           thumbnail
                       },
                       presenter: host,
                       canPreview: {
                           true
                       },
                       load: {
                           $0
                       },
                       toggle: {},
                       decide: nil)
        let grid = try XCTUnwrap(descendants(of: cell).first(where: {
            $0 is JobsMediaGridView
        }) as? JobsMediaGridView)
        XCTAssertEqual(grid.items.first?.id.uuidString.lowercased(),
                       attachment.id)
        XCTAssertFalse(grid.isEditing)
        XCTAssertTrue(cell.missingThumbnails.isEmpty)
        XCTAssertTrue(descendants(of: grid).contains {
            $0.accessibilityIdentifier == "contact-request.media.\(sender).0"
        })
    }

    private func descendants(of view: UIView) -> [UIView] {
        return view.subviews + view.subviews.flatMap {
            descendants(of: $0)
        }
    }

    func testCancelledVoiceStartupCannotStopReplacementPlayback() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".caf")
        defer {
            try? FileManager.default.removeItem(at: file)
        }
        try await Task.detached {
            guard let format = AVAudioFormat(standardFormatWithSampleRate: 16_000,
                                             channels: 1),
                  let buffer = AVAudioPCMBuffer(pcmFormat: format,
                                                frameCapacity: 64_000),
                  let samples = buffer.floatChannelData?[0] else {
                throw CocoaError(.fileWriteUnknown)
            }
            buffer.frameLength = buffer.frameCapacity
            for frame in 0..<Int(buffer.frameLength) {
                samples[frame] = 0
            }
            let audio = try AVAudioFile(forWriting: file,
                                        settings: format.settings)
            try audio.write(from: buffer)
        }.value
        let player = JobsVoicePlayback()
        defer {
            player.stop()
        }

        let previous = Task {
            try await player.play(file,
                                  id: "cancelled")
        }
        await Task.yield()
        previous.cancel()
        player.stop()

        let replacement = expectation(description: "Replacement voice starts")
        replacement.assertForOverFulfill = false
        player.onChange = { state in
            XCTAssertNotEqual(state?.id,
                              "cancelled")
            if state?.id == "replacement",
               state?.isPlaying == true {
                replacement.fulfill()
            }
        }
        try await player.play(file,
                              id: "replacement",
                              from: 0.25)
        _ = await previous.result
        await fulfillment(of: [replacement],
                          timeout: 4)
        XCTAssertEqual(player.state?.id,
                       "replacement")
        XCTAssertGreaterThanOrEqual(player.state?.elapsed ?? 0,
                                    1)
    }

    func testRealDurableAttachmentRestoresReceiptBeforeExplicitPublication() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["JOBS_IM_NATIVE_MEDIA_FIXTURE"] == "1",
                          "Isolated HTTPS media fixture required")
        let api = try IMIntegrationFixture.client()
        let descriptor = try await api.request("bootstrap")
        let registerID = UUID().uuidString
        let sender = try await IMIntegrationFixture.register(api,
                                                             requestID: registerID)
        let profile = UUID().uuidString
        let pair = try IMCredentialPair(response: sender,
                                        profile: profile,
                                        deploymentID: descriptor["deploymentId"].text,
                                        requestID: registerID)
        let conversation = try await api.request("conversations",
                                                 method: "POST",
                                                 body: [
                                                     "kind": .string("group"), "title": .string("Durable original"),
                                                     "memberIds": .array([])
                                                 ],
                                                 token: pair.accessToken)
        let id = conversation["id"].text
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,
                                                                                 isDirectory: true)
        try FileManager.default.createDirectory(at: root,
                                                withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: root)
        }
        let path = root.appendingPathComponent("db.sqlite").path
        let file = root.appendingPathComponent("原件.txt")
        let bytes = Data("One local original, one authoritative message.".utf8)
        try bytes.write(to: file)
        let source = try await IMDurableAttachment.prepare(file,
                                                           type: "file",
                                                           mime: "text/plain",
                                                           namespace: pair.namespace,
                                                           family: pair.familyID)
        let clientID = UUID().uuidString.lowercased()
        let intent: IMJSON = .object([
            "id": .string(clientID), "clientMsgId": .string(clientID), "conversationId": .string(id),
            "type": .string("file"), "text": source.manifest["name"], "senderId": sender["user"]["id"],
            "restoreEpoch": .string(pair.restoreEpoch), "sendAdmission": conversation["sendAdmission"],
            "status": .string("queued"), "originFamilyId": .string(pair.familyID),
            "attachmentManifest": source.manifest, "attachmentMime": .string(source.mime)
        ])
        do {
            let store = try IMLocalStore(path: path)
            try store.enqueue(intent,
                              conversation: id,
                              namespace: pair.namespace,
                              attachmentBytes: source.bytes)
            try store.markPossibleUpload(intent,
                                         namespace: pair.namespace,
                                         explicitRetry: false)
        }
        // 原上传已成功，但回执尚未落盘，系统文件选择器的临时件也已失效。
        let receipt = try await api.uploadOriginal(source.bytes,
                                                   mimeType: source.mime,
                                                   token: pair.accessToken,
                                                   manifest: source.manifest.fields.mapValues(\.text))
        try FileManager.default.removeItem(at: file)
        let session = IMSession(store: try IMLocalStore(path: path))
        session.profile = profile
        session.deployment = descriptor["deploymentId"].text
        session.restoreEpoch = pair.restoreEpoch
        session.api = api
        session.user = sender["user"]
        session.credentialPair = pair
        session.token = pair.accessToken
        _ = try await session.reconcileOriginalMessage(clientID)
        let history = "conversations/" + id + "/messages?after=0"
        let before = try await api.request(history,
                                           token: pair.accessToken)
        XCTAssertFalse(before["items"].list.contains {
            $0["clientMsgId"].text == clientID
        })
        XCTAssertTrue(try session.store.recoverableSends(namespace: pair.namespace).isEmpty)
        XCTAssertEqual(try session.store.attachmentSource(intent,
                                                          namespace: pair.namespace),
                       bytes)
        // 在服务端仍为空时安装基线。把真实增量限制为一条，验证连续游标与落库。
        var pages = 0
        let driver = IMAuthoritativeSync(store: session.store,
                                         namespace: pair.namespace,
                                         request: { path, method, body in
                                             let route = path.replacingOccurrences(of: "&limit=500",
                                                                                   with: "&limit=1")
                                             if path.hasPrefix("sync/changes?") {
                                                 pages += 1
                                             }
                                             return try await session.action(route,
                                                                             method: method,
                                                                             body: body,
                                                                             synchronizationFamily: pair.familyID)
                                         },
                                         isCurrent: {
                                             return session.ownsSynchronization(namespace: pair.namespace,
                                                                                family: pair.familyID)
                                         },
                                         family: pair.familyID)
        try await driver.run()
        pages = 0
        try await session.retryOriginalMessage(clientID)
        let after = try await api.request(history,
                                          token: pair.accessToken)
        let accepted = after["items"].list.filter {
            $0["clientMsgId"].text == clientID
        }
        XCTAssertEqual(accepted.count,
                       1)
        XCTAssertEqual(accepted.first?["attachmentId"],
                       receipt["id"])
        XCTAssertTrue(try session.store.allOutbox(namespace: pair.namespace).isEmpty)
        let legacyID = UUID().uuidString
        let legacy: IMJSON = .object([
            "id": .string(legacyID), "clientMsgId": .string(legacyID), "conversationId": .string(id),
            "type": .string("text"), "text": .string("explicit legacy retry"), "senderId": sender["user"]["id"],
            "restoreEpoch": .string(pair.restoreEpoch), "sendAdmission": conversation["sendAdmission"],
            "status": .string("queued")
        ])
        try session.store.enqueue(legacy,
                                  conversation: id,
                                  namespace: pair.namespace)
        XCTAssertTrue(try session.store.recoverableSends(namespace: pair.namespace).isEmpty)
        try await session.retryOriginalMessage(legacyID)
        let final = try await api.request(history,
                                          token: pair.accessToken)
        XCTAssertEqual(final["items"].list.filter {
            $0["clientMsgId"].text == legacyID
        }.count,
                       1)
        XCTAssertEqual(final["items"].list.filter {
            $0["clientMsgId"].text == clientID
        }.count,
                       1)
        try await driver.run()
        XCTAssertGreaterThanOrEqual(pages,
                                    2)
        let reopened = try IMLocalStore(path: path)
        let state = try reopened.syncState(namespace: pair.namespace)
        XCTAssertEqual(state["catchingUp"],
                       .bool(false))
        XCTAssertFalse(state["cursor"].text.isEmpty)
        let persisted = try reopened.list("messages:" + id,
                                          namespace: pair.namespace)
        XCTAssertEqual(persisted.filter {
            $0["clientMsgId"].text == clientID
        }.count,
                       1)
        XCTAssertEqual(persisted.filter {
            $0["clientMsgId"].text == legacyID
        }.count,
                       1)
        let expected = final["items"].list.filter {
            $0["clientMsgId"].text == clientID || $0["clientMsgId"].text == legacyID
        }
        XCTAssertEqual(persisted.filter {
            $0["clientMsgId"].text == clientID || $0["clientMsgId"].text == legacyID
        }.map {
            $0["id"].text
        },
                       expected.map {
                           $0["id"].text
                       })
        print("media-sync verified pages",
              pages,
              "verified original IDs",
              expected.count)
    }

    func testRealChatVideoResumesAndDeliversPosterAndLargeOriginal() async throws {
        let api = try IMIntegrationFixture.client()
        let descriptor = try await api.request("bootstrap")
        let requestID = UUID().uuidString
        let sender = try await IMIntegrationFixture.register(api,
                                                             requestID: requestID)
        let peerRequestID = UUID().uuidString
        let peer = try await IMIntegrationFixture.register(api,
                                                           requestID: peerRequestID)
        let friendship = try await api.request("contacts/requests",
                                               method: "POST",
                                               body: [
                                                    "userId": peer["user"]["id"],
                                                    "requestId": .string(UUID().uuidString),
                                                ],
                                               token: sender["token"].text)
        _ = try await api.request("contacts/requests/" + friendship["id"].text + "/accept",
                                  method: "POST",
                                  token: peer["token"].text)
        let conversation = try await api.request("conversations",
                                                 method: "POST",
                                                 body: [
                                                     "kind": .string("direct"),
                                                     "memberIds": .array([peer["user"]["id"]]),
                                                 ],
                                                 token: sender["token"].text)
        let chat = conversation["id"].text
        let session = IMSession(store: try IMLocalStore(path: ":memory:"))
        session.profile = UUID().uuidString
        session.deployment = descriptor["deploymentId"].text
        session.restoreEpoch = descriptor["restoreEpoch"].text
        session.api = api
        session.user = sender["user"]
        let pair = try IMCredentialPair(response: sender,
                                        profile: session.profile,
                                        deploymentID: session.deployment,
                                        requestID: requestID)
        session.credentialPair = pair
        session.token = pair.accessToken
        let namespace = session.namespace
        try session.store.save([conversation.setting("sendAdmission",
                                                     .null)],
                               collection: "conversations",
                               namespace: namespace)

        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "NativeVideo",
                                                               withExtension: "data"))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,
                                                                                      isDirectory: true)
        try FileManager.default.createDirectory(at: directory,
                                                withIntermediateDirectories: false)
        defer {
            try? FileManager.default.removeItem(at: directory)
        }
        let input = directory.appendingPathComponent("Native Video.mp4")
        try FileManager.default.copyItem(at: fixture,
                                         to: input)
        do {
            // 正常 MP4 加一段填充盒，保留可解码视频并跨过原 64 MiB 上传边界。
            let handle = try FileHandle(forWritingTo: input)
            defer {
                try? handle.close()
            }
            let freeBoxSize = 65 * 1024 * 1024
            var size = UInt32(freeBoxSize).bigEndian
            let header = withUnsafeBytes(of: &size) {
                Data($0)
            } + Data("free".utf8)
            let offset = try handle.seekToEnd()
            try handle.write(contentsOf: header)
            try handle.truncate(atOffset: offset + UInt64(freeBoxSize))
        }
        let staged = try IMChatPhotoSelection.stage(input,
                                                    type: .mpeg4Movie,
                                                    suggestedName: "Native Video.mp4")
        defer {
            try? FileManager.default.removeItem(at: staged.directory)
        }
        let id = staged.directory.lastPathComponent
        let messages = "messages:" + chat
        let delivery = expectation(description: "服务器确认原视频消息")
        let pause = expectation(description: "已传分片后暂停")
        var didPause = false
        var accepted: IMJSON?
        var queuedPoster: Data?
        weak var active: IMChatVideoUploads?
        let upload = IMChatVideoUploads(namespace: namespace,
                                        family: pair.familyID,
                                        conversation: chat,
                                        session: session,
                                        canSend: {
                                            true
                                        },
                                        projectionChanged: {
                                            if queuedPoster == nil,
                                               let queued = (try? session.store.list(messages,
                                                                                     namespace: namespace))?.first(
                                                                                        where: {
                                                                                            $0["id"].text == id
                                                                                        }) {
                                                queuedPoster = try? IMMediaCache.outgoingVideoPoster(queued,
                                                                                                     namespace: namespace,
                                                                                                     session: session)
                                            }
                                            guard accepted == nil,
                                                  let sent = (try? session.store.list(messages,
                                                                                      namespace: namespace))?.first(where: {
                                                                                          $0["clientMsgId"].text.lowercased() == id.lowercased()
                                                          && $0["id"].text.lowercased() != id.lowercased()
                                                                                      }) else {
                                                return
                                            }
                                            accepted = sent
                                            delivery.fulfill()
                                        },
                                        progressChanged: { requestID in
                                            guard !didPause,
                                                  let active,
                                                  case .uploading(let fraction) = active.state(requestID),
                                                  fraction > 0,
                                                  fraction < 1 else {
                                                return
                                            }
                                            didPause = true
                                            active.toggle(requestID)
                                            pause.fulfill()
                                        })
        active = upload
        defer {
            upload.clear()
        }
        try await upload.start(staged,
                               mentions: [],
                               mentionAll: false)
        await fulfillment(of: [pause],
                          timeout: 30)
        guard case .paused(let progress) = upload.state(id) else {
            XCTFail("上传未保留可继续的暂停状态")
            return
        }
        XCTAssertGreaterThan(progress,
                             0)
        let initialPoster = try Data(contentsOf: upload.poster(id))
        let status = try await api.chatVideoRequest("media/video-uploads/" + id,
                                                    method: "GET",
                                                    token: pair.accessToken,
                                                    family: pair.familyID)
        XCTAssertEqual(status["state"].text,
                       "prepared")
        XCTAssertGreaterThan(Int64(status["received"].text) ?? 0,
                             0)
        upload.toggle(id)
        await fulfillment(of: [delivery],
                          timeout: 90)
        let result = try XCTUnwrap(accepted)
        XCTAssertEqual(result["type"].text,
                       "video")
        XCTAssertEqual(queuedPoster,
                       initialPoster)
        let attachment = result["attachmentId"].text
        XCTAssertNotNil(UUID(uuidString: attachment))
        XCTAssertTrue(try session.store.allOutbox(namespace: namespace).isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: staged.directory.path))

        let history = try await api.request("conversations/" + chat + "/messages?after=0",
                                            token: peer["token"].text)
        let rows = history["items"].list
        XCTAssertEqual(rows.count,
                       1)
        XCTAssertEqual(rows.first?["clientMsgId"],
                       result["clientMsgId"])
        XCTAssertEqual(rows.first?["attachmentId"],
                       result["attachmentId"])
        let peerMessage = try XCTUnwrap(rows.first)
        let peerSession = IMSession(store: try IMLocalStore(path: ":memory:"))
        peerSession.profile = UUID().uuidString
        peerSession.deployment = session.deployment
        peerSession.restoreEpoch = session.restoreEpoch
        peerSession.api = api
        peerSession.user = peer["user"]
        let peerPair = try IMCredentialPair(response: peer,
                                            profile: peerSession.profile,
                                            deploymentID: peerSession.deployment,
                                            requestID: peerRequestID)
        peerSession.credentialPair = peerPair
        peerSession.token = peerPair.accessToken
        XCTAssertTrue(try peerSession.store.list(messages,
                                                 namespace: peerSession.namespace).isEmpty)
        let rendered = await IMMediaLoader.preview(peerMessage,
                                                   video: true,
                                                   namespace: peerSession.namespace,
                                                   localFile: nil,
                                                   session: peerSession)
        let frame = try XCTUnwrap(rendered?.cgImage)
        var pixel = [UInt8](repeating: 0,
                            count: 4)
        try pixel.withUnsafeMutableBytes { bytes in
            let context = try XCTUnwrap(CGContext(data: bytes.baseAddress,
                                                  width: 1,
                                                  height: 1,
                                                  bitsPerComponent: 8,
                                                  bytesPerRow: 4,
                                                  space: CGColorSpaceCreateDeviceRGB(),
                                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue |
                                                   CGBitmapInfo.byteOrder32Big.rawValue))
            context.draw(frame,
                         in: CGRect(x: 0,
                                    y: 0,
                                    width: 1,
                                    height: 1))
        }
        XCTAssertGreaterThan(Int(pixel[1]),
                             Int(pixel[0]) + 20)
        XCTAssertGreaterThan(pixel[1],
                             pixel[2])

        let poster = directory.appendingPathComponent("received.jpg")
        let video = directory.appendingPathComponent("received.mp4")
        async let receivedPoster = api.downloadChatVideoPoster(attachment,
                                                               to: poster,
                                                               token: peer["token"].text)
        async let receivedVideo = api.downloadChatVideo(attachment,
                                                        to: video,
                                                        token: peer["token"].text)
        _ = try await (receivedPoster, receivedVideo)
        XCTAssertEqual(try Data(contentsOf: poster),
                       initialPoster)
        let hash = SHA256.hash(data: try Data(contentsOf: input,
                                              options: .mappedIfSafe))
        XCTAssertEqual(SHA256.hash(data: try Data(contentsOf: video,
                                                  options: .mappedIfSafe)),
                       hash)
        let tracks = try await AVURLAsset(url: video).loadTracks(withMediaType: .video)
        XCTAssertFalse(tracks.isEmpty)

        let interrupted = try IMChatPhotoSelection.stage(fixture,
                                                         type: .mpeg4Movie,
                                                         suggestedName: "Interrupted.mp4")
        defer {
            try? FileManager.default.removeItem(at: interrupted.directory)
        }
        let interruptedID = interrupted.directory.lastPathComponent
        try await upload.start(interrupted,
                               mentions: [],
                               mentionAll: false)
        let interruptedPoster = try Data(contentsOf: upload.poster(interruptedID))
        upload.interrupt()
        let reopened = IMChatVideoUploads(namespace: namespace,
                                          family: pair.familyID,
                                          conversation: chat,
                                          session: session,
                                          canSend: {
                                              true
                                          },
                                          projectionChanged: {},
                                          progressChanged: { _ in })
        defer {
            reopened.clear()
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: interrupted.directory.path))
        XCTAssertEqual(reopened.rows(merging: []).first?["id"].text,
                       interruptedID)
        XCTAssertEqual(try Data(contentsOf: reopened.poster(interruptedID)),
                       interruptedPoster)
        if case .interrupted = reopened.state(interruptedID) {
            XCTAssertEqual(reopened.rows(merging: []).count,
                           1)
        } else {
            XCTFail("重新进入会话时，未完成上传的首帧应保留中断状态")
        }
    }

    func testOutgoingVideoPosterFollowsTheServerIDAndHonorsRevocation() async throws {
        let session = IMSession(store: try IMLocalStore(path: ":memory:"))
        session.demo = true
        session.profile = UUID().uuidString
        session.user = .object(["id": .string(UUID().uuidString)])
        let namespace = session.namespace
        let clientID = UUID().uuidString
        let serverID = UUID().uuidString
        let attachmentID = UUID().uuidString
        let conversationID = UUID().uuidString
        let collection = "messages:" + conversationID
        let source = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "NativeVideo",
                                                               withExtension: "data"))
        let movie = source.deletingPathExtension().appendingPathExtension("mp4")
        try FileManager.default.copyItem(at: fixture,
                                         to: movie)
        let image = await IMMediaLoader.videoPoster(movie)
        let jpeg = try XCTUnwrap(image?.jpegData(compressionQuality: 0.8))
        try jpeg.write(to: source)
        defer {
            try? FileManager.default.removeItem(at: source)
            try? FileManager.default.removeItem(at: movie)
            IMMediaCache.purge(messageID: clientID,
                               namespace: namespace)
            IMMediaCache.purge(messageID: serverID,
                               namespace: namespace)
        }
        let queued = IMJSON.object([
            "id": .string(clientID), "clientMsgId": .string(clientID), "attachmentId": .string(attachmentID),
            "senderId": .string(namespace.account), "conversationId": .string(conversationID),
            "type": .string("video"), "status": .string("queued"),
        ])
        try session.store.replace([queued],
                                  collection: collection,
                                  namespace: namespace)
        try IMMediaCache.keepOutgoingVideoPoster(source,
                                                 clientID: clientID,
                                                 attachmentID: attachmentID,
                                                 namespace: namespace)
        XCTAssertEqual(try IMMediaCache.outgoingVideoPoster(queued,
                                                            namespace: namespace,
                                                            session: session),
                       jpeg)
        let accepted = queued.setting("id",
                                      .string(serverID)).setting("status",
                                                                 .null)
        try session.store.replace([accepted],
                                  collection: collection,
                                  namespace: namespace)
        let rendered = await IMMediaLoader.preview(accepted,
                                                   video: true,
                                                   namespace: namespace,
                                                   localFile: nil,
                                                   session: session)
        XCTAssertNotNil(rendered?.cgImage)
        try session.store.replace([accepted.setting("contentUnavailable",
                                                    .bool(true))],
                                  collection: collection,
                                  namespace: namespace)
        XCTAssertNil(try IMMediaCache.outgoingVideoPoster(accepted,
                                                          namespace: namespace,
                                                          session: session))
    }

    func testRealNativeM4AUploadBindDownloadAndPlayback() async throws {
        let client = try IMIntegrationFixture.client()
        let identity = UUID().uuidString.replacingOccurrences(of: "-",
                                                              with: "").lowercased()
        let response = try await client.request("auth/register",
                                                method: "POST",
                                                body: [
                "username": .string("media_" + identity.prefix(16)),
                "password": .string(UUID().uuidString + UUID().uuidString),
                "requestId": .string(UUID().uuidString),
                "deviceName": .string("JobsIM Native media verification"),
            ])
        let token = response["token"].text
        XCTAssertFalse(token.isEmpty)
        let context = try await client.request("auth/context",
                                               token: token)
        let conversation = try await client.request("conversations",
                                                    method: "POST",
                                                    body: [
                "kind": .string("group"), "title": .string("Native recorded audio"),
                "memberIds": .array([]), "requestId": .string(UUID().uuidString),
            ],
                                                    token: token)

        let directory = FileManager.default.urls(for: .documentDirectory,
                                                 in: .userDomainMask)[0]
            .appendingPathComponent("Verification",
                                    isDirectory: true)
        try FileManager.default.createDirectory(at: directory,
                                                withIntermediateDirectories: true)
        let original = directory.appendingPathComponent("NativeRecorded.m4a")
        let downloaded = directory.appendingPathComponent("NativeDownloaded.m4a")
        let owner = UUID()
        defer {
            JobsVoicePlayback.deactivateRecording(owner)
        }
        try await JobsVoicePlayback.activateRecording(owner)
        try? FileManager.default.removeItem(at: original)
        try await JobsVoicePlayback.startRecording(owner,
                                                   to: original) { file in
            return try AVAudioRecorder.make(url: file)
        }
        try await Task.sleep(for: .seconds(1.8))
        let recordedDuration = await withCheckedContinuation { continuation in
            JobsVoicePlayback.finishRecording(owner) { duration in
                continuation.resume(returning: duration)
            }
        }
        XCTAssertGreaterThan(recordedDuration,
                             1)
        let originalBytes = try Data(contentsOf: original)
        XCTAssertGreaterThan(originalBytes.count,
                             512)
        let media = try await client.upload(original,
                                            mimeType: "audio/mp4",
                                            token: token)
        XCTAssertEqual(media["contentType"].text,
                       "audio/mp4")
        let clientID = UUID().uuidString
        let body: [String: IMJSON] = [
            "clientMsgId": .string(clientID), "type": .string("audio"), "text": .string("NativeRecorded.m4a"),
            "attachmentId": media["id"], "restoreEpoch": context["restoreEpoch"],
            "sendAdmission": conversation["sendAdmission"],
        ]
        let message = try await client.request("conversations/\(conversation["id"].text)/messages",
                                               method: "POST",
                                               body: body,
                                               token: token)
        XCTAssertEqual(message["attachmentId"],
                       media["id"])
        let reconciled = try await client.request("conversations/\(conversation["id"].text)/messages",
                                                  method: "POST",
                                                  body: body,
                                                  token: token)
        XCTAssertEqual(reconciled["id"],
                       message["id"])
        let history = try await client.request("conversations/\(conversation["id"].text)/messages?after=0&limit=100",
                                               token: token)
        XCTAssertTrue(history["items"].list.contains {
            $0["id"] == message["id"]
        })
        XCTAssertNotNil(IMCursor(raw: history["cursor"].text,
                                 expectedEpoch: context["restoreEpoch"].text))
        _ = try await client.download(media["id"].text,
                                      to: downloaded,
                                      token: token)
        let received = try Data(contentsOf: downloaded)
        XCTAssertEqual(SHA256.hash(data: received),
                       SHA256.hash(data: originalBytes))
        let player = JobsVoicePlayback()
        defer {
            player.stop()
        }
        try await player.play(downloaded,
                              id: message["id"].text)
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertGreaterThan(player.state?.duration ?? 0,
                             1)
        XCTAssertEqual(player.state?.isPlaying,
                       true)
        player.stop()
        _ = try await client.request("auth/logout",
                                     method: "POST",
                                     token: token)
    }
}
