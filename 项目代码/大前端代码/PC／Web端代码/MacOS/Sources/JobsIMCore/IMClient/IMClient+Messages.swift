//
//  IMClient+Messages.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import CryptoKit
import Foundation

extension IMClient {

    struct SendIntent {

        let conversationID: String
        let membership: String
        let family: String
        let file: URL?
        var fields: [String: String]
        let source: String
        var attempted = false
        var frozen = false
    }

    struct CompletedSend {

        let id: String
        let digest: SHA256.Digest
    }

    private static func fingerprint(
        room: String,
        text: String,
        file: URL?
    ) throws -> SHA256.Digest {
        let data = try JSONEncoder.make().encode([room, text, file?.absoluteString ?? ""])
        return SHA256.hash(data: data)
    }

    private func rememberSend(
        _ message: IMMessage,
        intent: SendIntent
    ) throws {
        let digest = try Self.fingerprint(room: intent.conversationID,
                                          text: intent.source,
                                          file: intent.file)
        completed[message.clientID] = CompletedSend(id: message.id,
                                                    digest: digest)
        pending[message.clientID] = nil
    }

    func reconcile(_ message: IMMessage) throws {
        if let intent = pending[message.clientID],
           intent.conversationID == message.conversationID,
           intent.attempted,
           message.senderID == credentials?.user.id {
            try rememberSend(message,
                             intent: intent)
        }
    }

    func send(
        conversationID: String,
        text: String,
        clientID: String
    ) async throws -> IMMessage {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw IMClientError("EMPTY_MESSAGE")
        }
        guard text.utf8.count <= 16_384 else {
            throw IMClientError("TEXT_LIMIT")
        }
        return try await submit(conversationID: conversationID,
                                text: text,
                                file: nil,
                                clientID: clientID)
    }

    func sendFile(
        conversationID: String,
        fileURL: URL,
        clientID: String
    ) async throws -> IMMessage {
        guard fileURL.isFileURL else {
            throw IMClientError("FILE_UNAVAILABLE")
        }
        return try await submit(conversationID: conversationID,
                                text: fileURL.lastPathComponent,
                                file: fileURL,
                                clientID: clientID)
    }

    private func submit(
        conversationID: String,
        text: String,
        file: URL?,
        clientID: String
    ) async throws -> IMMessage {
        let current = try session()
        guard (8...128).contains(clientID.utf8.count) else {
            throw IMClientError("INVALID_MESSAGE_ID")
        }
        guard sending.insert(clientID).inserted else {
            throw IMClientError("REQUEST_IN_PROGRESS")
        }
        defer {
            if credentials?.familyId == current.familyId {
                sending.remove(clientID)
            }
        }
        let base = "conversations/\(conversationID)/"
        if let prior = completed[clientID] {
            let digest = try Self.fingerprint(room: conversationID,
                                              text: text,
                                              file: file)
            guard digest == prior.digest else {
                throw IMClientError("IDEMPOTENCY_CONFLICT")
            }
            let data = try await request("messages/\(prior.id)")
            let result: IMMessage = try decode(data)
            guard result.senderID == current.user.id,
                  result.id == prior.id,
                  result.clientID == clientID,
                  result.conversationID == conversationID else {
                throw IMClientError("INVALID_RESPONSE")
            }
            let opened = try await displayMessage(result)
            preview(opened)
            return opened
        }
        var intent: SendIntent
        if let saved = pending[clientID] {
            guard saved.conversationID == conversationID,
                  saved.source.utf8.elementsEqual(text.utf8),
                  saved.file == file,
                  saved.family == current.familyId else {
                throw IMClientError("IDEMPOTENCY_CONFLICT")
            }
            intent = saved
        } else {
            if rooms[conversationID] == nil {
                _ = try await conversation(conversationID)
            }
            guard instance?.features["send_admission"] == true,
                  let room = rooms[conversationID],
                  !room.readOnly,
                  !room.sendAdmission.isEmpty else {
                throw IMClientError("SEND_ADMISSION_CHANGED")
            }
            guard let sealed else {
                throw IMSealFailure.noKey
            }
            let payload = try IMSealedContent.payload(text: file == nil ? text : "",
                                                      bytes: file.map {
                                                          try fileContents($0,
                                                                           limit: 262_144)
                                                      },
                                                      name: file?.lastPathComponent ?? "",
                                                      mime: "application/octet-stream")
            let cipher = try await sealed.seal(payload,
                                               conversation: conversationID,
                                               message: clientID)
            guard credentials?.familyId == current.familyId else {
                throw IMClientError("AUTH_CONTEXT_CHANGED")
            }
            let fields = ["clientMsgId": clientID,
                          "restoreEpoch": current.restoreEpoch,
                          "sendAdmission": room.sendAdmission,
                          "type": "text",
                          "text": cipher]
            intent = SendIntent(conversationID: conversationID,
                                membership: room.membershipGeneration,
                                family: current.familyId,
                                file: file,
                                fields: fields,
                                source: text)
            pending[clientID] = intent
        }

        // 只在用户用原单重试且服务端确认为未创建时，才再次走写入路径。
        if intent.attempted {
            do {
                let response = try await request(base + "message-results",
                                                 body: try JSONEncoder.make().encode(intent.fields))
                return try await received(response,
                                    intent: intent)
            } catch let error as IMClientError where error.status == 404 && error.code == "MESSAGE_RESULT_NOT_FOUND" {
                try Task.checkCancellation()
            }
        }
        guard !intent.frozen,
              let room = rooms[conversationID],
              room.membershipGeneration == intent.membership,
              room.sendAdmission == intent.fields["sendAdmission"],
              !room.readOnly else {
            pending[clientID]?.frozen = true
            throw IMClientError("SEND_ADMISSION_CHANGED")
        }
        try Task.checkCancellation()
        guard current.familyId == credentials?.familyId else {
            throw IMClientError("AUTH_CONTEXT_CHANGED")
        }
        intent.attempted = true
        pending[clientID] = intent
        do {
            let response = try await request(base + "messages",
                                             body: try JSONEncoder.make().encode(intent.fields))
            return try await received(response,
                                intent: intent)
        } catch let error as IMClientError {
            if error.code == "SEND_ADMISSION_CHANGED" || error.code == "RESTORE_EPOCH_CHANGED" || error.status == 403 {
                pending[clientID]?.frozen = true
            }
            throw error
        }
    }

    func displayMessage(_ incoming: IMMessage) async throws -> IMMessage {
        guard let sealed,
              !incoming.contentUnavailable,
              !incoming.recalled,
              incoming.type == "text" else {
            return incoming
        }
        let family = credentials?.familyId
        var message = incoming
        do {
            let opened = try await sealed.open(incoming.text,
                                               conversation: incoming.conversationID,
                                               message: incoming.clientID,
                                               owner: incoming.senderID)
            message.display(opened)
        } catch {
            let problem = error as? IMSealFailure ?? .invalid
            message.display(IMSealedContent(text: problem.localizedDescription))
        }
        guard credentials?.familyId == family else {
            throw IMClientError("AUTH_CONTEXT_CHANGED")
        }
        return message
    }

    private func received(
        _ data: Data,
        intent: SendIntent
    ) async throws -> IMMessage {
        let value: IMMessage = try decode(data)
        guard value.conversationID == intent.conversationID,
              value.clientID == intent.fields["clientMsgId"],
              value.senderID == credentials?.user.id else {
            throw IMClientError("INVALID_RESPONSE")
        }
        try rememberSend(value,
                         intent: intent)
        let opened = try await displayMessage(value)
        preview(opened)
        return opened
    }

    func recall(message: IMMessage) async throws -> IMMessage {
        let body = ["requestId": Self.nonce(),
                    "expectedVersion": message.version]
        let response = try await request("messages/\(message.id)",
                                         body: try JSONEncoder.make().encode(body),
                                         method: "DELETE")
        let value: IMMessage = try decode(response)
        guard value.id == message.id, value.recalled else {
            throw IMClientError("INVALID_RESPONSE")
        }
        preview(value)
        return value
    }

    func preview(_ message: IMMessage) {
        let id = message.conversationID
        if let prior = previews[id] {
            if prior.id == message.id {
                if prior.recalled || (UInt64(prior.version) ?? 0) > (UInt64(message.version) ?? 0) {
                    return
                }
            } else if prior.createdAt > message.createdAt {
                return
            }
        }
        previews[id] = message
    }
}
