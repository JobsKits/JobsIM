//
//  IMClient+AccountSecurity.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import Foundation

extension IMClient {

    struct PasswordResult: Decodable,
                           Sendable {

        let requestId: String
        let restoreEpoch: String
        let status: String
        let requiresNewLogin: Bool
    }

    func changePassword(
        current: String,
        replacement: String,
        otp: String,
        requestID: String,
        checking: Bool
    ) async throws -> PasswordResult {
        let account = try session()
        let body = ["username": account.user.username,
                    "deviceId": account.deviceId,
                    "restoreEpoch": account.restoreEpoch,
                    "currentPassword": current.precomposedStringWithCanonicalMapping,
                    "newPassword": replacement.precomposedStringWithCanonicalMapping,
                    "otp": checking ? "" : otp,
                    "requestId": requestID]
        let data = try await request(checking ? "auth/password-change-results" : "auth/password-change",
                                     body: try JSONEncoder.make().encode(body))
        let result: PasswordResult = try decode(data)
        guard result.requestId == requestID, result.restoreEpoch == account.restoreEpoch,
              ["changed", "pending", "retired"].contains(result.status) else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return result
    }

    func recoveryCodes(requestID: String) async throws -> [String] {
        struct Batch: Decodable {

            let codes: [String]
            let batchId: String
        }

        let original = try session()
        guard let password = try await LoginHistory.shared.password(in: loginScope(),
                                                                    username: original.user.username,
                                                                    userID: original.user.id),
              original.familyId == credentials?.familyId else {
            throw IMClientError("PASSWORD_NOT_SAVED")
        }
        let body = ["password": password, "requestId": requestID]
        let data = try await request("auth/recovery-codes",
                                     body: try JSONEncoder.make().encode(body))
        let result: Batch = try decode(data)
        guard !result.codes.isEmpty, !result.batchId.isEmpty else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return result.codes
    }
}
