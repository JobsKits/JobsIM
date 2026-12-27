//
//  IMIncomingContactRequestMedia.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月30日，星期一.
//

import UIKit
import UniformTypeIdentifiers
import JobsIMCore  // 即时通讯基础模型与协议

struct IMIncomingContactRequestMedia: Sendable {

    let id: String
    let type: UTType

    var isVideo: Bool {
        return type.conforms(to: .movie) || type.conforms(to: .video)
    }

    var isGIF: Bool {
        return type.conforms(to: .gif)
    }

    @MainActor
    static func attachments(in request: IMJSON) -> [Self] {
        var seen = Set<String>()
        return IMContactService.verificationAttachments(in: request).prefix(9).compactMap { entry in
            let id = entry["id"].text.lowercased()
            guard UUID(uuidString: id) != nil,
                  seen.insert(id).inserted else {
                return nil
            }
            let mime = entry["contentType"].text
            let suffix = URL(fileURLWithPath: entry["name"].text).pathExtension
            let declared = UTType(mimeType: mime)
            let type: UTType
            if let declared,
               declared.conforms(to: .image) || declared.conforms(to: .movie) || declared.conforms(to: .video) {
                type = declared
            } else {
                type = UTType(filenameExtension: suffix) ?? .jpeg
            }
            return Self(id: id,
                        type: type)
        }
    }

    @MainActor
    func download(
        in session: IMSession,
        namespace: IMNamespace,
        family: String
    ) async throws -> URL {
        guard session.ownsSynchronization(namespace: namespace,
                                          family: family),
              !Task.isCancelled else {
            throw IMSession.SessionError.noInstance
        }
        let fallback = isVideo ? "mp4" : "jpg"
        let suffix = type.preferredFilenameExtension ?? fallback
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(suffix)
        do {
            _ = try await session.authorized(synchronizationFamily: family) { api, token in
                if isVideo {
                    return try await api.downloadContactVerificationVideo(id,
                                                                          to: file,
                                                                          token: token)
                }
                return try await api.download(id,
                                              to: file,
                                              token: token,
                                              collection: "media/contact-verification")
            }
            try Task.checkCancellation()
            guard session.ownsSynchronization(namespace: namespace,
                                              family: family) else {
                throw IMSession.SessionError.noInstance
            }
            try FileManager.default.setAttributes([.posixPermissions: 0o600, .protectionKey: FileProtectionType.complete],
                                                  ofItemAtPath: file.path)
            return file
        } catch {
            try? FileManager.default.removeItem(at: file)
            throw error
        }
    }

    func thumbnail(at file: URL) async -> UIImage? {
        guard isVideo else {
            return await IMContactRequestMediaItem.photo(at: file,
                                                         maxPixelSize: 360)
        }
        return await IMContactVerificationPoster.firstFrame(at: file)
    }
}
