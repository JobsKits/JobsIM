//
//  IMSealedChatTests.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月31日，星期四.
//

import CryptoKit
import Foundation

#if !JOBS_IM_SEALED_TEST
#error("Run in ephemeral key mode with -D JOBS_IM_SEALED_TEST")
#endif

private actor DeviceDirectory {

    private var items = [IMSealedDevice]()
    private var missing: [String] = []
    private var members: Set<String> = []

    func roster(
        _ users: [String],
        missing: [String] = []
    ) {
        self.members = Set(users)
        self.missing = missing
    }

    func handle(
        _ path: String,
        _ fields: [String: String]?,
        _ user: String
    ) throws -> Data {
        if path == "e2ee/devices",
           let fields,
           let signing = fields["signingKey"],
           let bytes = Data(base64Encoded: signing.replacingOccurrences(of: "-", with: "+")
               .replacingOccurrences(of: "_", with: "/")),
           let encryption = fields["encryptionKey"],
           let proof = fields["proof"] {
            let kid = Data(SHA256.hash(data: bytes)).base64EncodedString()
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
            let row = IMSealedDevice(userId: user,
                                     kid: kid,
                                     encryptionKey: encryption,
                                     signingKey: signing,
                                     proof: proof,
                                     status: "active")
            if !items.contains(row) {
                items.append(row)
            }
            return try JSONEncoder.make().encode(row)
        }
        if path.hasPrefix("conversations/") {
            let devices = items.filter {
                members.contains($0.userId)
            }
            let records = try JSONSerialization.jsonObject(with: JSONEncoder.make().encode(devices))
            return try JSONSerialization.data(withJSONObject: ["items": records, "missing": missing])
        }
        if path.hasPrefix("e2ee/keys/"),
           let sender = items.first(where: {
               path == "e2ee/keys/" + $0.kid
           }) {
            return try JSONEncoder.make().encode(sender)
        }
        if path == "e2ee/devices" {
            return try JSONEncoder.make().encode(["items": items.filter {
                $0.userId == user
            }])
        }
        throw IMSealFailure.invalid
    }
}

@main
enum IMSealedChatTests {

    static func main() async throws {
        let directory = DeviceDirectory()
        let room = UUID().uuidString.lowercased()
        let message = UUID().uuidString.lowercased()
        func client(_ user: String) -> IMSealedChat {
            return IMSealedChat(instance: room,
                                user: user) { path, fields in
                return try await directory.handle(path,
                                                  fields,
                                                  user)
            }
        }
        let alice = client("alice")
        let bob = client("bob")
        let carol = client("carol")
        for session in [alice, bob, carol] {
            try await session.register()
        }
        func read(
            _ wire: String,
            _ device: IMSealedChat,
            conversation: String = "",
            owner: String = "alice",
            mid: String = ""
        ) async throws -> IMSealedContent {
            return try await device.open(wire,
                                         conversation: conversation.isEmpty ? room : conversation,
                                         message: mid.isEmpty ? message : mid,
                                         owner: owner)
        }
        await directory.roster(["alice", "bob"])
        let text = "☁️ 海上升明月"
        let wire = try await alice.seal(text,
                                        conversation: room,
                                        message: message)
        precondition(wire.hasPrefix("JIM1.") && !wire.contains(text))
        try await alice.verifyOriginal(wire,
                                       conversation: room,
                                       message: message)
        for invalid in ["JIM1.原来的明文", "JIM1.", String(wire.dropLast())] {
            do {
                try await alice.verifyOriginal(invalid,
                                               conversation: room,
                                               message: message)
                fatalError("unsigned outbox item accepted")
            } catch {}
        }
        do {
            try await bob.verifyOriginal(wire,
                                         conversation: room,
                                         message: message)
            fatalError("foreign outbox signature accepted")
        } catch {}
        do {
            try await alice.verifyOriginal(wire,
                                           conversation: "other",
                                           message: message)
            fatalError("wrong outbox context accepted")
        } catch {}
        for device in [alice, bob] {
            let content = try await read(wire, device)
            precondition(content.text == text && !content.legacy)
        }
        let wrongRoom = try? await read(wire, bob, conversation: "wrong")
        let wrongSender = try? await read(wire, bob, owner: "wrong")
        let wrongMessage = try? await read(wire, bob, mid: "wrong")
        let outsider = try? await read(wire, carol)
        let truncated = try? await read(String(wire.dropLast()), bob)
        precondition(wrongRoom == nil && wrongSender == nil && wrongMessage == nil)
        precondition(outsider == nil && truncated == nil)
        await directory.roster(["alice", "bob", "carol"])
        let bytes = Data(repeating: 0x5e,
                         count: 262_144)
        let payload = try IMSealedContent.payload(text: text,
                                                 bytes: bytes,
                                                 name: "会议.pdf",
                                                 mime: "application/pdf")
        let group = try await alice.seal(payload,
                                         conversation: room,
                                         message: message)
        for device in [alice, bob, carol] {
            let content = try await read(group, device)
            precondition(content.file?.bytes == bytes && content.file?.caption == text)
        }
        let legacy = try await read("old", bob)
        precondition(legacy.legacy)
        await directory.roster(["alice", "bob"], missing: ["carol"])
        do {
            _ = try await alice.seal(text,
                                     conversation: room,
                                     message: message)
            fatalError("missing member accepted")
        } catch IMSealFailure.missing {}
        await directory.roster(["alice", "bob"])
        let extra = client("bob")
        let newKey = try await extra.register()
        do {
            _ = try await alice.seal(text,
                                     conversation: room,
                                     message: message)
            fatalError("device change silently accepted")
        } catch IMSealFailure.changed {}
        let request = try await alice.devices()
        precondition(request.changes == [newKey])
        try await alice.verify(newKey)
        let after = try await alice.seal(text,
                                         conversation: room,
                                         message: message)
        let approved = try await read(after, extra)
        precondition(approved.text == text)
        print("Apple JIM1 • direct + group + 256 KiB + binding + device change passed")
    }
}
