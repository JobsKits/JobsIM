//
//  IMMediaTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import AVFoundation
import CryptoKit
import XCTest

import JobsIMCore
import JobsIMTransport
import JobsVoicePlayback
@testable import JobsIM

@MainActor
final class IMMediaTests: XCTestCase {

    func testCancelledVoiceStartupCannotStopReplacementPlayback() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".caf")
        defer { try? FileManager.default.removeItem(at: file) }
        try await Task.detached {
            guard let format = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1),
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 64_000),
                  let samples = buffer.floatChannelData?[0] else {
                throw CocoaError(.fileWriteUnknown)
            }
            buffer.frameLength = buffer.frameCapacity
            for frame in 0..<Int(buffer.frameLength) {
                samples[frame] = 0
            }
            let audio = try AVAudioFile(forWriting: file, settings: format.settings)
            try audio.write(from: buffer)
        }.value
        let player = JobsVoicePlayback()
        defer { player.stop() }

        let previous = Task { try await player.play(file, id: "cancelled") }
        await Task.yield()
        previous.cancel()
        player.stop()

        let replacement = expectation(description: "Replacement voice starts")
        replacement.assertForOverFulfill = false
        player.onChange = { state in
            XCTAssertNotEqual(state?.id, "cancelled")
            if state?.id == "replacement", state?.isPlaying == true {
                replacement.fulfill()
            }
        }
        try await player.play(file, id: "replacement", from: 0.25)
        _ = await previous.result
        await fulfillment(of: [replacement], timeout: 4)
        XCTAssertEqual(player.state?.id, "replacement")
        XCTAssertGreaterThanOrEqual(player.state?.elapsed ?? 0, 1)
    }

    func testRealNativeM4AUploadBindDownloadAndPlayback() async throws {
        let client = try IMIntegrationFixture.client()
        let identity = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let response = try await client.request(
            "auth/register", method: "POST",
            body: [
                "username": .string("media_" + identity.prefix(16)),
                "password": .string(UUID().uuidString + UUID().uuidString),
                "requestId": .string(UUID().uuidString),
                "deviceName": .string("JobsIM Native media verification"),
            ])
        let token = response["token"].text
        XCTAssertFalse(token.isEmpty)
        let context = try await client.request("auth/context", token: token)
        let conversation = try await client.request(
            "conversations", method: "POST",
            body: [
                "kind": .string("group"), "title": .string("Native recorded audio"),
                "memberIds": .array([]), "requestId": .string(UUID().uuidString),
            ], token: token)

        let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Verification", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let original = directory.appendingPathComponent("NativeRecorded.m4a")
        let downloaded = directory.appendingPathComponent("NativeDownloaded.m4a")
        let owner = UUID()
        defer {
            JobsVoicePlayback.deactivateRecording(owner)
        }
        try await JobsVoicePlayback.activateRecording(owner)
        try? FileManager.default.removeItem(at: original)
        try await JobsVoicePlayback.startRecording(owner, to: original) { file in
            return try AVAudioRecorder.make(url: file)
        }
        try await Task.sleep(for: .seconds(1.8))
        let recordedDuration = await withCheckedContinuation { continuation in
            JobsVoicePlayback.finishRecording(owner) { duration in
                continuation.resume(returning: duration)
            }
        }
        XCTAssertGreaterThan(recordedDuration, 1)
        let originalBytes = try Data(contentsOf: original)
        XCTAssertGreaterThan(originalBytes.count, 512)
        let media = try await client.upload(original, mimeType: "audio/mp4", token: token)
        XCTAssertEqual(media["contentType"].text, "audio/mp4")
        let clientID = UUID().uuidString
        let body: [String: IMJSON] = [
            "clientMsgId": .string(clientID), "type": .string("audio"), "text": .string("NativeRecorded.m4a"),
            "attachmentId": media["id"], "restoreEpoch": context["restoreEpoch"],
            "sendAdmission": conversation["sendAdmission"],
        ]
        let message = try await client.request(
            "conversations/\(conversation["id"].text)/messages", method: "POST", body: body, token: token)
        XCTAssertEqual(message["attachmentId"], media["id"])
        let reconciled = try await client.request(
            "conversations/\(conversation["id"].text)/messages", method: "POST", body: body, token: token)
        XCTAssertEqual(reconciled["id"], message["id"])
        let history = try await client.request(
            "conversations/\(conversation["id"].text)/messages?after=0&limit=100", token: token)
        XCTAssertTrue(history["items"].list.contains { $0["id"] == message["id"] })
        XCTAssertNotNil(IMCursor(raw: history["cursor"].text, expectedEpoch: context["restoreEpoch"].text))
        _ = try await client.download(media["id"].text, to: downloaded, token: token)
        let received = try Data(contentsOf: downloaded)
        XCTAssertEqual(SHA256.hash(data: received), SHA256.hash(data: originalBytes))
        let player = JobsVoicePlayback()
        defer { player.stop() }
        try await player.play(downloaded, id: message["id"].text)
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertGreaterThan(player.state?.duration ?? 0, 1)
        XCTAssertEqual(player.state?.isPlaying, true)
        player.stop()
        _ = try await client.request("auth/logout", method: "POST", token: token)
    }
}
