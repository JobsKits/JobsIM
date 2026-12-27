//
//  IMLaunchSplashCache.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月29日，星期日.
//

import UIKit
import ImageIO
import CryptoKit
import JobsIMCore       // 即时通讯基础模型与协议
import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
enum IMLaunchSplashCache {

    private nonisolated static let imageLimit = 3 * 1024 * 1024
    private static var refreshTask: Task<Void, Never>?
    private static var refreshFile: URL?

    static func currentImage(in session: IMSession) -> UIImage? {
        guard let file = cacheFile(in: session) else {
            return nil
        }
        return UIImage(contentsOfFile: file.path)
    }

    static func refresh(in session: IMSession) {
        guard let file = cacheFile(in: session),
              let api = session.api,
              let deployment = UUID(uuidString: session.deployment),
              refreshFile != file
        else {
            return
        }
        refreshTask?.cancel()
        refreshFile = file
        refreshTask = Task {
            let work = Task.detached(priority: .utility) {
                try await fetch(using: api,
                                deployment: deployment,
                                file: file)
            }
            await withTaskCancellationHandler {
                _ = await work.result
            } onCancel: {
                work.cancel()
            }
            if !Task.isCancelled {
                refreshFile = nil
                refreshTask = nil
            }
        }
    }

    private static func cacheFile(in session: IMSession) -> URL? {
        guard !session.demo,
              let address = session.baseURL,
              address.scheme == "https",
              let deployment = UUID(uuidString: session.deployment),
              let caches = FileManager.default.urls(for: .cachesDirectory,
                                                    in: .userDomainMask).first
        else {
            return nil
        }
        let fingerprint = UserDefaults.standard.string(forKey: "instanceTrustFingerprint") ?? "system"
        let scope = Data([deployment.uuidString,
                          address.absoluteString,
                          fingerprint].joined(separator: "\n").utf8)
        return caches.appendingPathComponent("JobsIMLaunchSplash",
                                             isDirectory: true)
            .appendingPathComponent(digest(scope))
    }

    private nonisolated static func fetch(
        using api: IMAPIClient,
        deployment: UUID,
        file: URL
    ) async throws {
        let cached = try? Data(contentsOf: file,
                               options: .mappedIfSafe)
        let known = cached.flatMap {
            validImage($0) ? digest($0) : nil
        }
        let response = try await api.launchSplash(knownDigest: known)
        guard UUID(uuidString: response["deploymentId"].text) == deployment,
              case let .object(fields) = response,
              let image = fields["image"],
              response["unchanged"] != .bool(true)
        else {
            return
        }
        try Task.checkCancellation()
        if image == .null {
            if FileManager.default.fileExists(atPath: file.path) {
                try FileManager.default.removeItem(at: file)
            }
            return
        }
        let encoded = image["data"].text
        guard encoded.utf8.count <= imageLimit / 3 * 4,
              let data = Data(base64Encoded: encoded),
              digest(data) == image["sha256"].text,
              validImage(data,
                         contentType: image["contentType"].text)
        else {
            return
        }
        try Task.checkCancellation()
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try data.write(to: file,
                       options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    nonisolated static func validImage(
        _ data: Data,
        contentType: String? = nil
    ) -> Bool {
        guard !data.isEmpty,
              data.count <= imageLimit,
              let source = CGImageSourceCreateWithData(data as CFData,
                                                       nil),
              let type = CGImageSourceGetType(source) as String?,
              ["public.jpeg",
               "public.png"].contains(type),
              contentType.map({
                  $0 == (type == "public.jpeg" ? "image/jpeg" : "image/png")
              }) ?? true
        else {
            return false
        }
        // ImageIO can decode a partial file and report it complete after filling in missing pixels.
        let finalMarker: [UInt8] = type == "public.jpeg"
            ? [0xff,
               0xd9]
            : [0,
               0,
               0,
               0,
               0x49,
               0x45,
               0x4e,
               0x44,
               0xae,
               0x42,
               0x60,
               0x82]
        guard data.suffix(finalMarker.count).elementsEqual(finalMarker),
              let size = CGImageSourceCopyPropertiesAtIndex(source,
                                                            0,
                                                            nil) as? [CFString: Any],
              let width = size[kCGImagePropertyPixelWidth] as? Int,
              let height = size[kCGImagePropertyPixelHeight] as? Int,
              (1...5000).contains(width),
              (1...5000).contains(height),
              width * height <= 12_000_000,
              CGImageSourceGetCount(source) == 1,
              CGImageSourceCreateImageAtIndex(source,
                                              0,
                                              [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) != nil
        else {
            return false
        }
        return CGImageSourceGetStatusAtIndex(source,
                                             0) == .statusComplete && CGImageSourceGetStatus(source) == .statusComplete
    }

    private nonisolated static func digest(_ bytes: Data) -> String {
        SHA256.hash(data: bytes).map {
            String(format: "%02x",
                   $0)
        }.joined()
    }
}
