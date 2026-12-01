//
//  IMContactService.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import Foundation
import JobsIMCore
import JobsIMTransport

@MainActor
final class IMContactService {
    private let session = IMSession.shared
    private static let deletedIncomingRequests = "contact-request-deletions"

    static func hiddenIncomingRequestIDs(namespace: IMNamespace) -> Set<String> {
        let records = (try? IMSession.shared.store.list(deletedIncomingRequests, namespace: namespace)) ?? []
        return Set(records.map { $0["id"].text })
    }

    func deleteIncomingRequest(_ id: String) async throws {
        guard UUID(uuidString: id) != nil else {
            throw IMSession.SessionError.invalidInstance
        }
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        if !session.demo {
            let result = try await session.action("contacts/requests/" + id, method: "DELETE")
            guard result["deleted"] == .bool(true), result["id"].text.lowercased() == id.lowercased() else {
                throw IMSession.SessionError.invalidInstance
            }
        }
        guard session.namespace == namespace, session.currentCredentialPair?.familyID == family else {
            throw IMSession.SessionError.noInstance
        }
        // A previously fetched snapshot may still arrive after successful deletion.
        try session.store.save([.object(["id": .string(id)])], collection: Self.deletedIncomingRequests,
                               namespace: namespace)
        try session.store.remove(id, collection: "contact-requests", namespace: namespace)
    }

    func pendingRequest(to userID: String) throws -> IMJSON? {
        let key = "request:" + userID
        return try session.store.list("contact-outbox", namespace: session.namespace).first {
            $0["id"].text == key
        }
    }

    static func verificationAttachments(in request: IMJSON) -> [IMJSON] {
        let attachments = request["verificationAttachments"].list
        if !attachments.isEmpty {
            return attachments
        }
        guard request["verificationAttachmentId"] != .null || request["verificationAttachmentName"] != .null else {
            return []
        }
        return [.object([
            "id": request["verificationAttachmentId"],
            "name": request["verificationAttachmentName"],
            "contentType": request["verificationAttachmentType"],
        ])]
    }

    func perform(
        _ kind: String, userID: String, verificationText: String? = nil,
        verificationFiles: [IMContactVerificationFile] = [], profileCode: String = "",
        verificationUploadChanged: ((Bool) -> Void)? = nil
    ) async throws {
        guard ["request", "remove", "block", "unblock", "reopen"].contains(kind) else {
            try IMSyncProtocol.refuse("CONTACT_ACTION_UNSUPPORTED")
            return
        }
        if kind == "request", !userID.isEmpty,
           userID.caseInsensitiveCompare(session.user["id"].text) == .orderedSame {
            throw IMAPIError(status: 400, code: "SELF_CONTACT", message: "Cannot add yourself")
        }
        guard verificationFiles.count <= 9 else {
            throw IMAPIError(status: 400, code: "CONTACT_VERIFICATION_INVALID",
                             message: IMStrings.text("contactVerificationMediaLimit"))
        }
        if session.demo {
            let ns = session.namespace
            if kind == "remove" {
                try session.store.remove(userID, collection: "contacts", namespace: ns)
            } else if kind == "block" || kind == "unblock" {
                if let person = try session.store.list("contacts", namespace: ns).first(where: {
                    $0["id"].text == userID
                }) {
                    try session.store.save(
                        [person.setting("blockedByMe", .bool(kind == "block"))], collection: "contacts",
                        namespace: ns)
                }
            } else if kind == "request" {
                var fields: [String: IMJSON] = [
                    "id": .string(UUID().uuidString), "requesterId": session.user["id"],
                    "recipientId": .string(userID), "requester": session.user,
                    "state": .string("pending"),
                    "createdAt": .string(ISO8601DateFormatter.make().string(from: Date())),
                    "verificationText": .string(verificationText ?? ""),
                ]
                if !verificationFiles.isEmpty {
                    fields["verificationAttachments"] = .array(verificationFiles.map {
                        return .object(["name": .string($0.url.lastPathComponent), "contentType": .string($0.mime)])
                    })
                }
                try session.store.save(
                    [.object(fields)], collection: "contact-requests", namespace: ns)
            }
            return
        }
        let ns = session.namespace
        let family = session.currentCredentialPair?.familyID
        try await session.verifyRestoreEpoch()
        guard session.namespace == ns, session.currentCredentialPair?.familyID == family else {
            throw IMSession.SessionError.noInstance
        }
        let key = kind + ":" + userID
        let pending = try session.store.list("contact-outbox", namespace: ns).first {
            $0["id"].text == key
        }
        let requestID = pending?["requestId"].text ?? UUID().uuidString
        var operation = pending ?? IMJSON.object([
            "id": .string(key), "requestId": .string(requestID), "userId": .string(userID),
            "kind": .string(kind),
        ])
        if kind == "request", pending == nil, verificationText != nil || !verificationFiles.isEmpty {
            let text = (verificationText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.unicodeScalars.count <= 500 else {
                throw IMAPIError(status: 400, code: "CONTACT_VERIFICATION_INVALID",
                    message: IMStrings.text("contactVerificationHint"))
            }
            operation = operation.setting("verificationText", .string(text))
            if !verificationFiles.isEmpty {
                guard let pair = session.currentCredentialPair else {
                    throw IMSession.SessionError.noInstance
                }
                verificationUploadChanged?(true)
                defer { verificationUploadChanged?(false) }
                var attachments: [IMJSON] = []
                for file in verificationFiles {
                    let upload = try await uploadVerification(file, pair: pair)
                    guard session.namespace == ns, session.currentCredentialPair?.familyID == family else {
                        throw IMSession.SessionError.noInstance
                    }
                    attachments.append(.object([
                        "id": upload["id"], "name": upload["name"], "contentType": upload["contentType"],
                    ]))
                }
                operation = operation.setting("verificationAttachments", .array(attachments))
            }
        }
        try session.store.save([operation], collection: "contact-outbox", namespace: ns)
        let path: String
        let method: String
        switch kind {
        /// 删除联系人关系，保留合法会话历史。
        case "remove":
            path = "contacts/" + userID
            method = "DELETE"
        /// 拉黑双方消息，不删除联系人关系。
        case "block":
            path = "blocks/" + userID
            method = "PUT"
        /// 解除拉黑，重新采用服务端关系权限。
        case "unblock":
            path = "blocks/" + userID
            method = "DELETE"
        /// 兼容旧耐久请求；新界面不再暴露此开关。
        case "reopen":
            path = "contacts/" + userID + "/reopen"
            method = "POST"
        /// 创建新的好友申请。
        default:
            path = "contacts/requests"
            method = "POST"
        }
        var body: [String: IMJSON] = ["requestId": .string(requestID)]
        if kind == "request" {
            body["userId"] = .string(userID)
            if !profileCode.isEmpty {
                body["profileCode"] = .string(profileCode)
            }
            if operation["verificationText"] != .null {
                body["verificationText"] = operation["verificationText"]
            }
            let ids = Self.verificationAttachments(in: operation).map { $0["id"] }
            if ids.count > 1 {
                body["verificationAttachmentIds"] = .array(ids)
            } else if let id = ids.first {
                body["verificationAttachmentId"] = id
            }
        }
        do {
            _ = try await session.action(path, method: method, body: body)
            guard session.namespace == ns, session.currentCredentialPair?.familyID == family else {
                return
            }
            try session.store.remove(key, collection: "contact-outbox", namespace: ns)
        } catch {
            if session.namespace == ns, session.currentCredentialPair?.familyID == family,
                let failure = error as? IMAPIError, [400, 403, 404, 409, 410].contains(failure.status) {
                try session.store.save(
                    [operation.setting("failureCode", .string(failure.code))], collection: "contact-history",
                    namespace: ns)
                try session.store.remove(key, collection: "contact-outbox", namespace: ns)
            }
            throw error
        }
    }

    private func uploadVerification(_ file: IMContactVerificationFile, pair: IMCredentialPair) async throws -> IMJSON {
        let upload = try await session.authorized(synchronizationFamily: pair.familyID) { api, token in
            return try await api.upload(
                file.url, mimeType: file.mime, token: token, path: "media/contact-verification",
                form: [
                    "requestId": file.id, "userId": pair.userID, "deviceId": pair.deviceID,
                    "familyId": pair.familyID, "restoreEpoch": pair.restoreEpoch,
                    "name": file.url.lastPathComponent, "size": String(file.size), "sha256": file.digest,
                ])
        }
        guard upload["protocol"].text == "stable-upload-v1", upload["uploadState"].text == "committed",
            upload["requestId"].text == file.id, UUID(uuidString: upload["id"].text) != nil,
            upload["sha256"].text.lowercased() == file.digest, upload["size"].text == String(file.size)
        else {
            throw IMSession.SessionError.invalidInstance
        }
        await IMContactVerificationPoster.publish(for: file, objectID: upload["id"].text,
                                                  in: session, family: pair.familyID)
        return upload
    }
}
