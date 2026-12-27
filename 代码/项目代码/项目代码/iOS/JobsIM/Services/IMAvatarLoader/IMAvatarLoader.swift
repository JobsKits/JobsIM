//
//  IMAvatarLoader.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import UIKit
import JobsIMCore  // 即时通讯基础模型与协议

@MainActor
enum IMAvatarLoader {

    static func image(
        _ path: String,
        namespace: IMNamespace,
        maxPixelSize: Int = 288,
        own: Bool = false
    ) async -> UIImage? {
        if own,
           let local = cachedOwnImage(path,
                                      namespace: namespace,
                                      maxPixelSize: maxPixelSize) {
            return local
        }
        guard let file = await localFile(path,
                                         namespace: namespace,
                                         own: own) else {
            return nil
        }
        defer {
            try? FileManager.default.removeItem(at: file)
        }
        return UIImage.makeAvatar(contentsOfFile: file.path,
                                  maxPixelSize: maxPixelSize)
    }

    static func cachedOwnImage(
        _ path: String,
        namespace: IMNamespace,
        maxPixelSize: Int = 288
    ) -> UIImage? {
        guard let file = ownFile(path,
                                 namespace: namespace) else {
            return nil
        }
        return UIImage.makeAvatar(contentsOfFile: file.path,
                                  maxPixelSize: maxPixelSize)
    }

    static func containsOwnFile(
        _ path: String,
        namespace: IMNamespace,
        privatePlayback: Bool = false
    ) -> Bool {
        guard let file = ownFile(path,
                                 namespace: namespace,
                                 privatePlayback: privatePlayback) else {
            return false
        }
        return FileManager.default.fileExists(atPath: file.path)
    }

    static func cacheConfirmedUpload(
        at source: URL,
        mimeType: String,
        profile: IMJSON,
        namespace: IMNamespace
    ) {
        let session = IMSession.shared
        guard profile["id"] == session.user["id"],
              let family = session.ownProfilePresentation.cacheFamily(in: namespace) else {
            return
        }
        let folder = ownDirectory(namespace: namespace,
                                  family: family)
        if mimeType == "video/mp4" {
            guard let thumbnail = assetID(in: profile["avatarThumbnailURL"].text),
                  let poster = try? uploadedVideoPoster(at: source) else {
                return
            }
            try? FileManager.default.createDirectory(at: folder,
                                                     withIntermediateDirectories: true)
            try? poster.write(to: folder.appendingPathComponent(thumbnail),
                              options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } else if ["image/jpeg",
                   "image/png",
                   "image/gif"].contains(mimeType),
                  let original = assetID(in: profile["avatarURL"].text) {
            cacheOwnFile(source,
                         at: folder.appendingPathComponent(original),
                         maxBytes: 16 * 1024 * 1024)
        }
    }

    /// 只读取视频上传包内的封面，避免为联系人头像载入整段影片。
    nonisolated static func uploadedVideoPoster(at source: URL) throws -> Data? {
        let file = try FileHandle(forReadingFrom: source)
        defer {
            try? file.close()
        }
        guard let header = try file.read(upToCount: 9),
              header.count == 9,
              let magic = String(bytes: header.prefix(5),
                                 encoding: .ascii),
              ["JIMV1",
               "JIMV2"].contains(magic) else {
            return nil
        }
        let length = header.suffix(4).reduce(0) {
            ($0 << 8) | Int($1)
        }
        let offset = magic == "JIMV2" ? 13 : 9
        guard (3...16 * 1024 * 1024).contains(length) else {
            return nil
        }
        try file.seek(toOffset: UInt64(offset))
        guard let data = try file.read(upToCount: length),
              data.count == length,
              data.starts(with: [0xff,
                                 0xd8,
                                 0xff]) else {
            return nil
        }
        return data
    }

    static func localFile(
        _ path: String,
        namespace: IMNamespace,
        video: Bool = false,
        own: Bool = false,
        privatePlayback: Bool = false,
        progress: (@MainActor @Sendable (Double?) -> Void)? = nil
    ) async -> URL? {
        let session = IMSession.shared
        let family = session.currentCredentialPair?.familyID
        guard !Task.isCancelled,
              session.namespace == namespace,
              !session.demo,
              session.api != nil,
              session.token != nil,
              let id = assetID(in: path)
        else {
            return nil
        }
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let file = video ? temporary.appendingPathExtension("mp4") : temporary
        if own,
           let cached = ownFile(path,
                                namespace: namespace,
                                privatePlayback: privatePlayback),
           (try? FileManager.default.copyItem(at: cached,
                                              to: file)) != nil {
            return file
        }
        // 他人的头像继续通过当前服务端权限读取。
        do {
            _ = try await session.authorized(synchronizationFamily: family) { api, token in
                guard !Task.isCancelled,
                      session.namespace == namespace,
                      session.currentCredentialPair?.familyID == family
                else {
                    throw CancellationError()
                }
                if video {
                    progress?(nil)
                    return try await api.downloadAvatarVideo(id,
                                                             to: file,
                                                             token: token,
                                                             privatePlayback: privatePlayback,
                                                             progress: progress ?? { _ in })
                }
                return try await api.download(id,
                                              to: file,
                                              token: token,
                                              collection: "avatars")
            }
            guard !Task.isCancelled,
                  session.namespace == namespace,
                  session.currentCredentialPair?.familyID == family
            else {
                try? FileManager.default.removeItem(at: file)
                return nil
            }
            if own,
               let cached = ownFile(path,
                                    namespace: namespace,
                                    privatePlayback: privatePlayback) {
                cacheOwnFile(file,
                             at: cached,
                             maxBytes: video ? 64 * 1024 * 1024 : 16 * 1024 * 1024)
            }
            return file
        } catch {
            try? FileManager.default.removeItem(at: file)
            return nil
        }
    }

    static func pruneOwnFiles(
        namespace: IMNamespace,
        family: String,
        keeping paths: Set<String>
    ) {
        let directory = ownDirectory(namespace: namespace,
                                     family: family)
        let ids = Set(paths.compactMap(assetID(in:)))
        let files = (try? FileManager.default.contentsOfDirectory(at: directory,
                                                                  includingPropertiesForKeys: nil)) ?? []
        for file in files where !ids.contains(file.deletingPathExtension().lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private static func ownFile(
        _ path: String,
        namespace: IMNamespace,
        privatePlayback: Bool = false
    ) -> URL? {
        let presentation = IMSession.shared.ownProfilePresentation
        guard let family = presentation.cacheFamily(in: namespace),
              let id = assetID(in: path),
              presentation.mayCache(path,
                                    in: namespace) else {
            return nil
        }
        let cached = ownDirectory(namespace: namespace,
                                  family: family).appendingPathComponent(id)
        return privatePlayback ? cached.appendingPathExtension("playback") : cached
    }

    private static func ownDirectory(
        namespace: IMNamespace,
        family: String
    ) -> URL {
        return FileManager.default.urls(for: .cachesDirectory,
                                        in: .userDomainMask)[0]
            .appendingPathComponent("Media",
                                    isDirectory: true)
            .appendingPathComponent(namespace.key,
                                    isDirectory: true)
            .appendingPathComponent("OwnAvatar",
                                    isDirectory: true)
            .appendingPathComponent(family,
                                    isDirectory: true)
    }

    private static func assetID(in path: String) -> String? {
        let prefix = "/api/avatars/"
        guard path.hasPrefix(prefix) else {
            return nil
        }
        let id = String(path.dropFirst(prefix.count))
        return id.range(of: "^[A-Za-z0-9_-]+$",
                        options: .regularExpression) == nil ? nil : id
    }

    private static func cacheOwnFile(
        _ source: URL,
        at destination: URL,
        maxBytes: Int
    ) {
        let manager = FileManager.default
        guard !manager.fileExists(atPath: destination.path) else {
            return
        }
        let directory = destination.deletingLastPathComponent()
        let staged = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension("download")
        defer {
            try? manager.removeItem(at: staged)
        }
        do {
            guard let size = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                  size > 0,
                  size <= maxBytes else {
                return
            }
            try manager.createDirectory(at: directory,
                                        withIntermediateDirectories: true)
            try manager.copyItem(at: source,
                                 to: staged)
            try manager.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                                      ofItemAtPath: staged.path)
            try manager.moveItem(at: staged,
                                 to: destination)
        } catch {
            return
        }
    }
}
