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
import JobsIMTransport  // 原上传查单与稳定上传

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
        let limit = type == "audio" ? 8 : type == "image" ? 20 : 64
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
                  size <= UInt64(limit * 1024 * 1024) else {
                throw CocoaError(.fileReadTooLarge)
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

    /// 上传前向服务器核对原资格，不能把新的准入替换到旧原件上。
    func verifyAttachmentAdmission(
        _ message: IMJSON,
        namespace expected: IMNamespace,
        family: String
    ) async throws {
        try validateDurableSender(message,
                                  namespace: expected,
                                  family: family,
                                  submitting: true)
        let conversation = message["conversationId"].text
        guard UUID(uuidString: conversation) != nil else {
            throw SessionError.invalidInstance
        }
        let current = try await action("conversations/" + conversation,
                                       method: "GET",
                                       synchronizationFamily: family)
        try validateDurableSender(message,
                                  namespace: expected,
                                  family: family,
                                  submitting: true)
        guard current["id"] == message["conversationId"],
              current["readOnly"] != .bool(true),
              current["sendAdmission"] == message["sendAdmission"] else {
            throw IMAPIError(status: 409,
                             code: "SEND_ADMISSION_CHANGED",
                             message: IMStrings.text("sendAdmissionPaused"))
        }
    }

    func transferAttachment(
        _ original: IMJSON,
        namespace expected: IMNamespace,
        family: String,
        publish: Bool,
        explicitRetry: Bool
    ) async throws -> IMJSON {
        let manifest = original["attachmentManifest"]
        let requestID = manifest["requestId"].text
        guard expected.sourceContextID == "personal",
              manifest["userId"].text == expected.account,
              manifest["deviceId"].text == expected.deviceID,
              manifest["familyId"].text == family,
              manifest["restoreEpoch"].text == expected.restoreEpoch,
              original["text"] == manifest["name"],
              original["originFamilyId"].text == family,
              original["clientMsgId"].text != requestID,
              UUID(uuidString: requestID) != nil,
              original["attachmentId"] == .null else {
            throw SessionError.invalidInstance
        }
        func check() throws {
            try validateDurableSender(original,
                                      namespace: expected,
                                      family: family,
                                      submitting: publish)
        }
        try check()
        let caps = try await action("media/capabilities",
                                    method: "GET",
                                    synchronizationFamily: family)
        try check()
        guard caps["supported"] == .bool(true),
              caps["protocol"] == .string("stable-upload-v1"),
              caps["resultPath"] == .string("/api/media/upload-results"),
              caps["maxBytes"].text == "67108864",
              caps["maxRequestBytes"].text == "68157440" else {
            throw IMAPIError(status: 409,
                             code: "UPLOAD_CAPABILITY_REQUIRED",
                             message: IMStrings.text("sendAdmissionPaused"))
        }
        func record(_ value: IMJSON) throws -> IMJSON {
            try check()
            let committed = try IMDurableAttachment.committed(value,
                                                              original: original)
            return try store.recordAttachmentResult(original,
                                                    namespace: expected,
                                                    reference: value["id"].text,
                                                    committed: committed,
                                                    publish: publish && committed)
        }
        do {
            let result = try await action("media/upload-results",
                                          body: manifest.fields,
                                          synchronizationFamily: family)
            let updated = try record(result)
            if !publish || !updated["attachmentId"].text.isEmpty || !explicitRetry {
                return updated
            }
        } catch let error as IMAPIError where error.status == 404 && error.code == "UPLOAD_NOT_FOUND" {
            try check()
            guard publish else {
                return original
            }
        }
        try await verifyAttachmentAdmission(original,
                                            namespace: expected,
                                            family: family)
        let owner = store
        let data = try await Task.detached(priority: .utility) {
            let bytes = try owner.attachmentSource(original,
                                                   namespace: expected)
            guard IMDurableAttachment.digest(bytes) == manifest["sha256"].text,
                  String(bytes.count) == manifest["size"].text else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return bytes
        }.value
        try check()
        let result = try await authorized(synchronizationFamily: family) { api, token in
            try check()
            try self.store.markPossibleUpload(original,
                                              namespace: expected,
                                              explicitRetry: explicitRetry)
            return try await api.uploadOriginal(data,
                                                mimeType: original["attachmentMime"].text,
                                                token: token,
                                                manifest: manifest.fields.mapValues(\.text))
        }
        return try record(result)
    }
}
