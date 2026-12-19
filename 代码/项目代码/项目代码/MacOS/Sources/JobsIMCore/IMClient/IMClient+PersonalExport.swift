//
//  IMClient+PersonalExport.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import Foundation

extension IMClient {

    struct ExportJob: Decodable,
                      Sendable {

        let id: String
        let restoreEpoch: String
        let state: String
        let cleanupState: String
        let expiresAt: Date

        var downloadable: Bool {
            return state == "ready" && cleanupState == "published" && expiresAt > Date()
        }
    }

    private struct ExportView: Decodable {

        let job: ExportJob
        let scope: String
        let format: String
    }

    struct ExportRequest: Codable,
                          Sendable,
                          Identifiable {

        let id: String
        var jobID: String?
        var cancellationID: String?
    }

    private func exportJob(
        _ data: Data,
        expected: String?
    ) throws -> ExportJob {
        let view: ExportView = try decode(data)
        let job = view.job
        guard view.scope == "personal_current", view.format == "zip",
              UUID(uuidString: job.id) != nil,
              expected == nil || expected == job.id,
              job.restoreEpoch == (try session().restoreEpoch),
              ["requested", "building", "ready", "cancelled", "expired", "failed"].contains(job.state) else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return job
    }

    func personalExport(
        _ receipt: ExportRequest,
        create: Bool = false,
        cancel: Bool = false
    ) async throws -> ExportJob {
        guard UUID(uuidString: receipt.id) != nil else {
            throw IMClientError("INVALID_REQUEST")
        }
        let data: Data
        if let jobID = receipt.jobID {
            guard UUID(uuidString: jobID) != nil else {
                throw IMClientError("INVALID_REQUEST")
            }
            let path = "me/data-exports/" + jobID
            if cancel {
                guard let nonce = receipt.cancellationID, UUID(uuidString: nonce) != nil else {
                    throw IMClientError("INVALID_REQUEST")
                }
                data = try await request(path + "/cancel",
                                         body: try JSONEncoder.make().encode(["requestId": nonce]))
            } else {
                data = try await request(path)
            }
        } else {
            let fields = ["requestId": receipt.id, "restoreEpoch": try session().restoreEpoch]
            let body = try JSONEncoder.make().encode(fields)
            do {
                data = try await request("me/data-export-results",
                                         body: body)
            } catch let error as IMClientError where create && error.code == "EXPORT_OPERATION_NOT_FOUND" {
                guard instance?.features["chat_export"] == true else {
                    throw IMClientError("EXPORT_DISABLED")
                }
                data = try await request("me/data-exports",
                                         body: body)
            }
        }
        return try exportJob(data,
                             expected: receipt.jobID)
    }

    func downloadExport(_ receipt: ExportRequest) async throws -> Data {
        struct Ticket: Decodable {

            let format: String
            let expiresAt: Date
            let downloadToken: String
        }

        guard instance?.features["chat_export"] == true, receipt.jobID != nil,
              receipt.cancellationID == nil else {
            throw IMClientError("EXPORT_DISABLED")
        }
        let job = try await personalExport(receipt)
        guard job.downloadable else {
            throw IMClientError("EXPORT_NOT_READY")
        }
        let data = try await request("me/data-exports/\(job.id)/download-ticket",
                                     body: Data("{}".utf8))
        let ticket: Ticket = try decode(data)
        guard ticket.format == "zip", ticket.expiresAt > Date(), ticket.expiresAt <= job.expiresAt else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return try await downloadArchive(id: job.id,
                                         ticket: ticket.downloadToken)
    }
}
