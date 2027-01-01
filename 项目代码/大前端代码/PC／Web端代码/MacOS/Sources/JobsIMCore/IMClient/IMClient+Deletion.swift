//
//  IMClient+Deletion.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import Foundation

extension IMClient {

    struct Deletion: Codable,
                     Sendable,
                     Equatable {

        let requestId: String
        let userId: String
        let username: String
        let deviceId: String
        let familyId: String
        let restoreEpoch: String
        var status = "unknown"
        var deletionId: String?
        var requestVersion: String?
        var cancelUntil: Date?
        var cancelRequestId: String?
        var awaitingCancellation = false
        var checkedAbsent: Bool?

        var final: Bool {
            return ["cancelled", "retired", "completed"].contains(status)
        }

        var cancellable: Bool {
            return status == "requested" && (cancelUntil ?? .distantPast) > Date() && !awaitingCancellation
        }

        func belongs(to account: Session?) -> Bool {
            return account?.user.id == userId && account?.user.username == username &&
                account?.deviceId == deviceId && account?.familyId == familyId &&
                account?.restoreEpoch == restoreEpoch
        }
    }

    private struct DeletionReply: Decodable {

        let requestId: String
        let restoreEpoch: String
        let status: String
        let deletionId: String
        let requestVersion: String
        let cancelUntil: Date?
        let cancelRequestId: String
        let requiresNewLogin: Bool
    }

    private struct RightsProof: Decodable {

        let proof: String
        let deletionId: String
        let restoreEpoch: String
        let requestVersion: String
        let expiresAt: Date
        let purpose: String
    }

    func deletion(username: String) throws -> Deletion? {
        let scope = try loginScope().deletionKey(username: username)
        guard let data = UserDefaults.standard.data(forKey: scope) else {
            return nil
        }
        let decoder = JSONDecoder.make()
        decoder.dateDecodingStrategy = .deferredToDate
        let ticket = try decoder.decode(Deletion.self,
                                        from: data)
        guard ticket.username == username, ticket.restoreEpoch == instance?.restoreEpoch,
              UUID(uuidString: ticket.requestId) != nil, UUID(uuidString: ticket.deviceId) != nil else {
            throw IMClientError("INVALID_ACCOUNT_RECEIPT")
        }
        return ticket
    }

    // 先保留原请求绑定，再提交。任何本地记录都不含密码、恢复码或短时证明。
    private func rememberDeletion(_ ticket: Deletion) throws {
        let scope = try loginScope().deletionKey(username: ticket.username)
        UserDefaults.standard.set(try JSONEncoder.make().encode(ticket),
                                  forKey: scope)
    }

    func prepareDeletion() throws -> Deletion {
        let account = try session()
        guard instance?.features["own_account_deletion"] == true else {
            throw IMClientError("DELETION_UNAVAILABLE")
        }
        if let previous = try deletion(username: account.user.username), !previous.final {
            if previous.belongs(to: account) {
                return previous
            }
            guard previous.checkedAbsent == true else {
                throw IMClientError("DELETION_CHECK_REQUIRED")
            }
        }
        let ticket = Deletion(requestId: Self.nonce(),
                              userId: account.user.id,
                              username: account.user.username,
                              deviceId: account.deviceId,
                              familyId: account.familyId,
                              restoreEpoch: account.restoreEpoch)
        try rememberDeletion(ticket)
        return ticket
    }

    private func validateDeletion(
        _ original: Deletion,
        data: Data,
        cancelled: Bool = false
    ) throws -> Deletion {
        let reply: DeletionReply = try decode(data)
        guard try deletion(username: original.username) == original,
              reply.requestId == original.requestId, reply.restoreEpoch == original.restoreEpoch,
              UUID(uuidString: reply.deletionId) != nil,
              original.deletionId == nil || original.deletionId == reply.deletionId,
              let version = UInt64(reply.requestVersion), version > 0,
              version >= (UInt64(original.requestVersion ?? "0") ?? 0),
              ["pending", "requested", "cancel_pending", "processing", "completed", "cancelled", "retired"].contains(reply.status),
              !original.final || reply.status == original.status,
              !cancelled || (original.cancelRequestId == reply.cancelRequestId && ["cancel_pending", "cancelled"].contains(reply.status)),
              reply.cancelRequestId.isEmpty || original.cancelRequestId == nil || reply.cancelRequestId == original.cancelRequestId,
              reply.requiresNewLogin else {
            throw IMClientError("INVALID_ACCOUNT_RECEIPT")
        }
        var next = original
        next.checkedAbsent = nil
        next.deletionId = reply.deletionId
        next.requestVersion = reply.requestVersion
        next.status = reply.status
        next.cancelUntil = reply.cancelUntil
        if !reply.cancelRequestId.isEmpty {
            next.cancelRequestId = reply.cancelRequestId
        }
        if reply.status != "requested" || (reply.cancelRequestId.isEmpty && reply.requestVersion == original.requestVersion) {
            next.awaitingCancellation = false
        }
        try rememberDeletion(next)
        return next
    }

    func verifyDeletion(
        _ original: Deletion,
        password: String,
        otp: String = "",
        submit: Bool = false
    ) async throws -> Deletion {
        guard try deletion(username: original.username) == original,
              !password.isEmpty, password.utf8.count <= 512,
              credentials == nil || original.belongs(to: credentials) else {
            throw IMClientError("INVALID_ACCOUNT_RECEIPT")
        }
        var body = ["username": original.username, "requestId": original.requestId,
                    "deviceId": original.deviceId, "restoreEpoch": original.restoreEpoch,
                    "password": password.precomposedStringWithCanonicalMapping]
        let data: Data
        do {
            data = try await deletionProofRequest("auth/deletion-results",
                                                  body: body)
        } catch let error as IMClientError where error.code == "ACCOUNT_DELETION_NOT_FOUND" {
            // 登录页只核对旧操作。仅原设备原登录态可首次申请。
            guard submit, original.status == "unknown", original.belongs(to: credentials),
                  instance?.features["own_account_deletion"] == true else {
                if !submit, original.status == "unknown",
                   try deletion(username: original.username) == original {
                    var checked = original
                    checked.checkedAbsent = true
                    try rememberDeletion(checked)
                }
                throw error
            }
            body["otp"] = otp
            var sending = original
            sending.checkedAbsent = nil
            try rememberDeletion(sending)
            let response = try await request("auth/deletion-requests",
                                             body: try JSONEncoder.make().encode(body))
            return try validateDeletion(sending,
                                        data: response)
        }
        let known = try validateDeletion(original,
                                         data: data)
        guard submit, known.status == "pending",
              instance?.features["own_account_deletion"] == true else {
            return known
        }
        let resumed = try await deletionProofRequest("auth/deletion-requests",
                                                     body: body)
        return try validateDeletion(known,
                                    data: resumed)
    }

    func deletionRights(
        _ original: Deletion,
        credential: String,
        recoveryCode: Bool = false,
        otp: String = "",
        cancel: Bool
    ) async throws -> Deletion {
        guard try deletion(username: original.username) == original,
              credentials == nil, !credential.isEmpty,
              credential.utf8.count <= (recoveryCode ? 128 : 512),
              let id = original.deletionId, let version = original.requestVersion,
              !cancel || original.cancellable else {
            throw IMClientError("DELETION_CHECK_REQUIRED")
        }
        let purpose = cancel ? "cancel" : "query"
        var body = ["username": original.username, "deletionId": id,
                    "requestVersion": version, "purpose": purpose]
        if recoveryCode {
            body["recoveryCode"] = credential.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            body["password"] = credential.precomposedStringWithCanonicalMapping
            body["otp"] = otp
        }
        let data = try await deletionProofRequest("auth/data-rights/proofs",
                                                 body: body)
        let proof: RightsProof = try decode(data)
        guard proof.deletionId == id, proof.restoreEpoch == original.restoreEpoch,
              proof.purpose == purpose, proof.expiresAt > Date(),
              proof.expiresAt.timeIntervalSinceNow <= 330,
              (32...128).contains(proof.proof.utf8.count),
              (UInt64(proof.requestVersion) ?? 0) >= (UInt64(version) ?? 1),
              try deletion(username: original.username) == original else {
            throw IMClientError("INVALID_ACCOUNT_RECEIPT")
        }
        var row = original
        var payload = ["proof": proof.proof]
        if cancel {
            guard row.cancellable, proof.requestVersion == version else {
                throw IMClientError("DELETION_CHECK_REQUIRED")
            }
            row.cancelRequestId = row.cancelRequestId ?? Self.nonce()
            row.awaitingCancellation = true
            try rememberDeletion(row)
            payload["requestId"] = row.cancelRequestId
        }
        let reply = try await deletionProofRequest("auth/data-rights/" + purpose,
                                                   body: payload)
        return try validateDeletion(row,
                                    data: reply,
                                    cancelled: cancel)
    }
}
