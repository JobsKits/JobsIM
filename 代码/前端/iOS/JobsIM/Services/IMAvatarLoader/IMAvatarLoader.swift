//
//  IMAvatarLoader.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import JobsIMCore
import UIKit

@MainActor
enum IMAvatarLoader {
    static func image(_ path: String,
                      namespace: IMNamespace,
                      maxPixelSize: Int = 288,
                      own: Bool = false) async -> UIImage? {
        if own, let local = cachedOwnImage(path, namespace: namespace, maxPixelSize: maxPixelSize) {
            return local
        }
        guard let file = await localFile(path, namespace: namespace, own: own) else {
            return nil
        }
        defer {
            try? FileManager.default.removeItem(at: file)
        }
        return UIImage.makeAvatar(contentsOfFile: file.path, maxPixelSize: maxPixelSize)
    }

    static func cachedOwnImage(_ path: String, namespace: IMNamespace, maxPixelSize: Int = 288) -> UIImage? {
        guard let file = ownFile(path, namespace: namespace) else {
            return nil
        }
        return UIImage.makeAvatar(contentsOfFile: file.path, maxPixelSize: maxPixelSize)
    }

    static func containsOwnFile(_ path: String, namespace: IMNamespace) -> Bool {
        guard let file = ownFile(path, namespace: namespace) else {
            return false
        }
        return FileManager.default.fileExists(atPath: file.path)
    }

    static func localFile(_ path: String,
                          namespace: IMNamespace,
                          video: Bool = false,
                          own: Bool = false) async -> URL? {
        let session = IMSession.shared
        let family = session.currentCredentialPair?.familyID
        guard !Task.isCancelled, session.namespace == namespace, !session.demo,
            session.api != nil, session.token != nil,
            let id = assetID(in: path)
        else {
            return nil
        }
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let file = video ? temporary.appendingPathExtension("mp4") : temporary
        if own, let cached = ownFile(path, namespace: namespace),
           (try? FileManager.default.copyItem(at: cached, to: file)) != nil {
            return file
        }
        // 他人的头像继续通过当前服务端权限读取。
        do {
            _ = try await session.authorized(synchronizationFamily: family) { api, token in
                guard !Task.isCancelled, session.namespace == namespace,
                    session.currentCredentialPair?.familyID == family
                else {
                    throw CancellationError()
                }
                return try await api.download(id, to: file, token: token, collection: "avatars")
            }
            guard !Task.isCancelled, session.namespace == namespace,
                session.currentCredentialPair?.familyID == family
            else {
                try? FileManager.default.removeItem(at: file)
                return nil
            }
            if own, let cached = ownFile(path, namespace: namespace) {
                cacheOwnFile(file, at: cached)
            }
            return file
        } catch {
            try? FileManager.default.removeItem(at: file)
            return nil
        }
    }

    static func pruneOwnFiles(namespace: IMNamespace, family: String, keeping paths: Set<String>) {
        let directory = ownDirectory(namespace: namespace, family: family)
        let ids = Set(paths.compactMap(assetID(in:)))
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for file in files where !ids.contains(file.lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private static func ownFile(_ path: String, namespace: IMNamespace) -> URL? {
        let presentation = IMSession.shared.ownProfilePresentation
        guard let family = presentation.cacheFamily(in: namespace),
              let id = assetID(in: path), presentation.mayCache(path, in: namespace) else {
            return nil
        }
        return ownDirectory(namespace: namespace, family: family).appendingPathComponent(id)
    }

    private static func ownDirectory(namespace: IMNamespace, family: String) -> URL {
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Media", isDirectory: true)
            .appendingPathComponent(namespace.key, isDirectory: true)
            .appendingPathComponent("OwnAvatar", isDirectory: true)
            .appendingPathComponent(family, isDirectory: true)
    }

    private static func assetID(in path: String) -> String? {
        let prefix = "/api/avatars/"
        guard path.hasPrefix(prefix) else {
            return nil
        }
        let id = String(path.dropFirst(prefix.count))
        return id.range(of: "^[A-Za-z0-9_-]+$", options: .regularExpression) == nil ? nil : id
    }

    private static func cacheOwnFile(_ source: URL, at destination: URL) {
        let manager = FileManager.default
        guard !manager.fileExists(atPath: destination.path) else {
            return
        }
        do {
            try manager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            let bytes = try Data(contentsOf: source, options: [.mappedIfSafe])
            guard !bytes.isEmpty, bytes.count <= 16 * 1024 * 1024 else {
                return
            }
            try bytes.write(to: destination, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            return
        }
    }
}
