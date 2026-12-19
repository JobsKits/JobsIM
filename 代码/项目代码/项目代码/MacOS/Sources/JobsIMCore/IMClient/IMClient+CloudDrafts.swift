//
//  IMClient+CloudDrafts.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import Foundation

extension IMClient {

    struct CloudDraft: Decodable,
                       Sendable {

        struct Recovery: Decodable,
                         Sendable {

            let operationId: String
            let ownedText: String
        }

        let conversationId: String
        let userId: String
        let sourceContextId: String
        let revisionEpoch: String
        let version: String
        let ownedText: String?
        let replyState: String
        let draftAdmission: String?
        let writable: Bool
        let pendingOperationId: String?
        let recovery: Recovery?
    }

    struct DraftRequest: Encodable,
                         Sendable {

        let method: String
        let body: [String: String]
    }

    private struct DraftResult: Decodable {

        let status: String
        let current: Bool
    }

    func cloudDraft(_ room: String) async throws -> CloudDraft {
        guard UUID(uuidString: room) != nil, instance?.features["cloud_drafts"] == true else {
            throw IMClientError("DRAFT_DISABLED")
        }
        let data = try await request("conversations/\(room)/draft")
        let draft: CloudDraft = try decode(data)
        let current = try session()
        guard draft.userId == current.user.id, draft.conversationId == room,
              draft.revisionEpoch == current.restoreEpoch, draft.sourceContextId == current.sourceContextId,
              UInt64(draft.version) != nil else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return draft
    }

    func writeDraft(
        _ expected: CloudDraft,
        text: String?
    ) async throws -> CloudDraft {
        let room = expected.conversationId
        let current = try await cloudDraft(room)
        guard current.version == expected.version, current.userId == expected.userId,
              current.revisionEpoch == expected.revisionEpoch,
              current.pendingOperationId == nil, draftRequests[room] == nil,
              let proof = current.draftAdmission, !proof.isEmpty,
              text == nil || (current.writable && (text?.utf8.count ?? 0) <= 16_384) else {
            throw IMClientError("DRAFT_VERSION_CONFLICT")
        }
        var body = ["requestId": Self.nonce(), "revisionEpoch": current.revisionEpoch,
                    "expectedVersion": current.version, "draftAdmission": proof]
        body["ownedText"] = text
        draftRequests[room] = DraftRequest(method: text == nil ? "DELETE" : "PUT",
                                           body: body)
        return try await finishDraft(room,
                                     checkFirst: false)
    }

    func finishDraft(
        _ room: String,
        checkFirst: Bool = true
    ) async throws -> CloudDraft {
        guard let original = draftRequests[room] else {
            throw IMClientError("INVALID_REQUEST")
        }
        let path = "conversations/\(room)/draft"
        var result: DraftResult?
        if checkFirst {
            do {
                let data = try await request(path + "-results",
                                             body: try JSONEncoder.make().encode(original))
                result = try decode(data)
            } catch let error as IMClientError where error.code == "DRAFT_OPERATION_NOT_FOUND" {
                result = nil
            }
        }
        // 仅在用户显式重试时按原版本、原授权、原请求号重发。
        if result == nil || result?.status == "prepared" {
            do {
                let data = try await request(path,
                                             body: try JSONEncoder.make().encode(original.body),
                                             method: original.method)
                result = try decode(data)
            } catch let error as IMClientError {
                if ["DRAFT_VERSION_CONFLICT", "DRAFT_ADMISSION_CHANGED", "DRAFT_OPERATION_RETIRED"].contains(error.code) {
                    draftRequests[room] = nil
                }
                throw error
            }
        }
        guard let result, ["applied", "retired"].contains(result.status) else {
            throw IMClientError("DRAFT_OPERATION_PENDING")
        }
        draftRequests[room] = nil
        guard result.status == "applied", result.current else {
            throw IMClientError("DRAFT_OPERATION_RETIRED")
        }
        return try await cloudDraft(room)
    }
}
