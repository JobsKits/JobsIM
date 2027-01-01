//
//  IMDurableAttachment.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月25日，星期五.
//

import CryptoKit
import Foundation
import JobsIMCore       // 即时通讯协议
import JobsIMStorage    // 附件原件与消息原单
import JobsIMTransport  // 请求错误类型

struct IMDurableAttachment: Sendable {

    let bytes: Data
    let manifest: IMJSON
    let mime: String

    static func prepare(
        _ file: URL,
        type: String,
        mime: String,
        namespace: IMNamespace,
        family: String,
        requestID: String = UUID().uuidString.lowercased()
    ) async throws -> Self {
        let name = file.lastPathComponent.precomposedStringWithCanonicalMapping.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !namespace.demo,
              namespace.sourceContextID == "personal",
              UUID(uuidString: namespace.deviceID) != nil,
              UUID(uuidString: family) != nil,
              UUID(uuidString: namespace.account) != nil,
              UUID(uuidString: requestID) != nil,
              !name.isEmpty,
              name != ".",
              name != "..",
              name.utf8.count <= 255,
              !name.contains("\""),
              !name.contains("\\"),
              !name.contains("/"),
              name.rangeOfCharacter(from: .controlCharacters) == nil else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        return try await Task.detached(priority: .utility) {
            let handle = try FileHandle(forReadingFrom: file)
            defer {
                try? handle.close()
            }
            let size = try handle.seekToEnd()
            guard size > 0,
                  size <= 262_144 else {
                throw IMSealFailure.tooLarge
            }
            try handle.seek(toOffset: 0)
            guard let data = try handle.read(upToCount: Int(size) + 1),
                  data.count == Int(size) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let original: IMJSON = .object([
                "requestId": .string(requestID), "userId": .string(namespace.account),
                "deviceId": .string(namespace.deviceID), "familyId": .string(family),
                "restoreEpoch": .string(namespace.restoreEpoch), "name": .string(name),
                "size": .string(String(data.count)), "sha256": .string(digest(data))
            ])
            return Self(bytes: data,
                        manifest: original,
                        mime: mime)
        }.value
    }

    static func digest(_ data: Data) -> String {
        return SHA256.hash(data: data).map {
            String(format: "%02x",
                   $0)
        }.joined()
    }

    static func committed(
        _ result: IMJSON,
        original: IMJSON
    ) throws -> Bool {
        let manifest = original["attachmentManifest"]
        let id = result["id"].text
        guard result["protocol"] == .string("stable-upload-v1"),
              result["requestId"] == manifest["requestId"],
              let uuid = UUID(uuidString: id),
              id == uuid.uuidString.lowercased() else {
            throw IMLocalStore.StoreError.invalidIdentity
        }
        if result["uploadState"] == .string("prepared") {
            return false
        }
        let mime = result["contentType"].text
        let type = original["type"].text
        guard result["uploadState"] == .string("committed"),
              result["url"] == .string("/api/media/" + id),
              result["name"] == manifest["name"],
              result["sha256"] == manifest["sha256"],
              case .number = result["size"],
              result["size"].text == manifest["size"].text,
              mime.range(of: #"^[a-zA-Z0-9.+-]+/[a-zA-Z0-9.+-]+(?:; charset=[a-zA-Z0-9._-]+)?$"#,
                         options: .regularExpression) != nil,
              type == "file" || mime.hasPrefix(type + "/") else {
            throw IMLocalStore.StoreError.invalidIdentity
        }
        return true
    }
}

extension IMSession {

    /// 传输前再核对原账号、会话家族、设备和准入。查询原单不自动转成写请求。
    func validateDurableSender(
        _ message: IMJSON,
        namespace expected: IMNamespace,
        family: String?,
        submitting: Bool
    ) throws {
        try Task.checkCancellation()
        guard namespace == expected,
              currentCredentialPair?.familyID == family,
              !demo,
              family != nil || (credentialPair == nil && token != nil),
              message["originFamilyId"].text.isEmpty || message["originFamilyId"].text == family,
              !submitting || maySubmitAfterSync else {
            throw SessionError.noInstance
        }
        if submitting {
            guard message["restoreEpoch"].text == restoreEpoch,
                  !message["sendAdmission"].text.isEmpty,
                  message["senderId"].text == expected.account,
                  try store.originalOutbox(clientID: message["clientMsgId"].text,
                                           namespace: expected,
                                           pendingOnly: true) == message else {
                throw SessionError.invalidInstance
            }
            let admission = try admissionSnapshot(message["conversationId"].text)
            guard admission == message["sendAdmission"].text else {
                throw IMAPIError(status: 409,
                                 code: "SEND_ADMISSION_CHANGED",
                                 message: IMStrings.text("sendAdmissionPaused"))
            }
        }
    }
}
