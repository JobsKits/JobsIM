//
//  IMClient+Media.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation

extension IMClient {

    func download(attachmentID: String) async throws -> Data {
        guard UUID(uuidString: attachmentID) != nil else {
            throw IMClientError("INVALID_REQUEST")
        }
        return try await request("media/\(attachmentID)")
    }

    func fileContents(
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
            throw IMSealFailure.tooLarge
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
