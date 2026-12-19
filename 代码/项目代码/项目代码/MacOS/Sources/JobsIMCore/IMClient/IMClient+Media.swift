//
//  IMClient+Media.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import CryptoKit
import Foundation

extension IMClient {

    private struct MediaCapability: Decodable {

        let `protocol`: String
        let supported: Bool
        let resultPath: String
        let maxBytes: String
    }

    private struct MediaReceipt: Decodable {

        let `protocol`: String
        let requestId: String
        let uploadState: String
        let id: String
        let name: String?
        let sha256: String?
        let size: Int?

        func validate(_ fields: [String: String]) throws -> String? {
            guard self.protocol == "stable-upload-v1",
                  requestId == fields["requestId"],
                  UUID(uuidString: id) != nil else {
                throw IMClientError("INVALID_RESPONSE")
            }
            if uploadState == "prepared" {
                return nil
            }
            guard uploadState == "committed",
                  name == fields["name"],
                  sha256 == fields["sha256"],
                  let size,
                  String(size) == fields["size"] else {
                throw IMClientError("INVALID_RESPONSE")
            }
            return id
        }
    }

    func download(attachmentID: String) async throws -> Data {
        guard UUID(uuidString: attachmentID) != nil else {
            throw IMClientError("INVALID_REQUEST")
        }
        return try await request("media/\(attachmentID)")
    }

    func upload(
        file: URL,
        clientID: String,
        current: Session
    ) async throws -> String {
        guard instance?.features["media"] == true else {
            throw IMClientError("UNSUPPORTED_FEATURE")
        }
        let data = try await request("media/capabilities")
        let capability: MediaCapability = try decode(data)
        guard capability.supported,
              capability.protocol == "stable-upload-v1",
              capability.resultPath == "/api/media/upload-results",
              let limit = Int(capability.maxBytes),
              limit > 0 else {
            throw IMClientError("UNSUPPORTED_FEATURE")
        }
        let previous = pending[clientID]?.upload
        if let previous {
            do {
                let data = try await request("media/upload-results",
                                             body: try JSONEncoder.make().encode(previous))
                let receipt: MediaReceipt = try decode(data)
                if let id = try receipt.validate(previous) {
                    return id
                }
            } catch let error as IMClientError where error.status == 404 && error.code == "UPLOAD_NOT_FOUND" {
                try Task.checkCancellation()
            }
        }

        let name = file.lastPathComponent
        guard !name.isEmpty,
              name.utf8.count <= 255,
              name.rangeOfCharacter(from: .controlCharacters) == nil,
              name.rangeOfCharacter(from: CharacterSet(charactersIn: "/\\\"")) == nil else {
            throw IMClientError("FILE_UNAVAILABLE")
        }
        let payload = try fileContents(file,
                                       limit: min(limit,
                                                  64 * 1_024 * 1_024))
        let digest = SHA256.hash(data: payload).map { byte in
            return String(format: "%02x",
                          byte)
        }.joined()
        let fields = ["requestId": previous?["requestId"] ?? Self.nonce(),
                      "userId": current.user.id,
                      "deviceId": current.deviceId,
                      "familyId": current.familyId,
                      "restoreEpoch": current.restoreEpoch,
                      "name": name,
                      "size": String(payload.count),
                      "sha256": digest]
        if let previous, fields != previous {
            throw IMClientError("FILE_CHANGED")
        }
        pending[clientID]?.upload = fields
        let boundary = "JobsIM-" + Self.nonce()
        var body = Data()
        for (key, value) in fields {
            body.append(contentsOf: "--\(boundary)\r\n".utf8)
            body.append(contentsOf: "Content-Disposition: form-data; name=\"\(key)\"\r\n\r\n".utf8)
            body.append(contentsOf: "\(value)\r\n".utf8)
        }
        body.append(contentsOf: "--\(boundary)\r\n".utf8)
        body.append(contentsOf: "Content-Disposition: form-data; name=\"file\"; filename=\"\(name)\"\r\n".utf8)
        body.append(contentsOf: "Content-Type: application/octet-stream\r\n\r\n".utf8)
        body.append(payload)
        body.append(contentsOf: "\r\n--\(boundary)--\r\n".utf8)
        try Task.checkCancellation()
        let response = try await request("media",
                                         body: body,
                                         contentType: "multipart/form-data; boundary=\(boundary)")
        let receipt: MediaReceipt = try decode(response)
        guard let id = try receipt.validate(fields) else {
            throw IMClientError("REQUEST_IN_PROGRESS")
        }
        return id
    }

    private func fileContents(
        _ file: URL,
        limit: Int
    ) throws -> Data {
        let scoped = file.startAccessingSecurityScopedResource()
        defer {
            if scoped {
                file.stopAccessingSecurityScopedResource()
            }
        }
        guard let attrs = try? file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
              attrs.isRegularFile == true,
              let size = attrs.fileSize else {
            throw IMClientError("FILE_UNAVAILABLE")
        }
        guard size <= limit else {
            throw IMClientError("FILE_TOO_LARGE")
        }
        guard let handle = try? FileHandle.make(readingFrom: file) else {
            throw IMClientError("FILE_UNAVAILABLE")
        }
        defer {
            try? handle.close()
        }
        let bytes = try handle.read(upToCount: limit + 1) ?? Data()
        guard bytes.count == size else {
            throw IMClientError("FILE_CHANGED")
        }
        return bytes
    }
}
