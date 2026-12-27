//
//  IMContactVerificationFile.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import ImageIO
import CryptoKit
import Foundation
import UniformTypeIdentifiers

struct IMContactVerificationFile: Sendable {

    let id: String
    let folder: URL
    let url: URL
    let mime: String
    let size: Int
    let digest: String

    nonisolated static func stage(
        from source: URL,
        identifier: String
    ) throws -> Self {
        guard let type = UTType(identifier),
              type.conforms(to: .image) || type.conforms(to: .movie),
              let mime = type.preferredMIMEType
        else {
            throw CocoaError(.fileReadUnsupportedScheme)
        }
        let limit = (type.conforms(to: .movie) ? 64 : 20) * 1024 * 1024
        let properties = try source.resourceValues(forKeys: [.isRegularFileKey,
                                                             .isSymbolicLinkKey,
                                                             .fileSizeKey])
        guard properties.isRegularFile == true,
              properties.isSymbolicLink != true,
              let size = properties.fileSize,
              (1...limit).contains(size)
        else {
            throw CocoaError(.fileReadTooLarge)
        }
        let id = UUID().uuidString
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(id,
                                                                                   isDirectory: true)
        try FileManager.default.createDirectory(at: folder,
                                                withIntermediateDirectories: false,
                                                attributes: [.posixPermissions: 0o700])
        let convertPhoto = type.conforms(to: .image)
            && !["image/jpeg",
                 "image/png",
                 "image/gif",
                 "image/webp"].contains(mime)
        let basename = source.deletingPathExtension().lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
        let filename = convertPhoto ? (basename.isEmpty ? "photo" : basename) + ".jpg" : source.lastPathComponent
        let file = folder.appendingPathComponent(filename)
        do {
            if convertPhoto {
                try stageJPEG(from: source,
                              to: file)
            } else {
                try FileManager.default.copyItem(at: source,
                                                 to: file)
            }
            try FileManager.default.setAttributes([.posixPermissions: 0o600, .protectionKey: FileProtectionType.complete],
                                                  ofItemAtPath: file.path)
            guard let stagedSize = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                  (1...limit).contains(stagedSize)
            else {
                throw CocoaError(.fileReadTooLarge)
            }
            let digest = SHA256.hash(data: try Data(contentsOf: file,
                                                    options: .mappedIfSafe))
                .map {
                    String(format: "%02x",
                           $0)
                }
                .joined()
            return Self(id: id,
                        folder: folder,
                        url: file,
                        mime: convertPhoto ? "image/jpeg" : mime,
                        size: stagedSize,
                        digest: digest)
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    private nonisolated static func stageJPEG(
        from source: URL,
        to destination: URL
    ) throws {
        // Some photo-library representations are HEIC, which the shared uploader does not currently accept.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 4096,
        ]
        guard let input = CGImageSourceCreateWithURL(source as CFURL,
                                                     nil),
              let image = CGImageSourceCreateThumbnailAtIndex(input,
                                                              0,
                                                              options as CFDictionary),
              let output = CGImageDestinationCreateWithURL(destination as CFURL,
                                                           UTType.jpeg.identifier as CFString,
                                                           1,
                                                           nil)
        else {
            throw CocoaError(.fileReadCorruptFile)
        }
        CGImageDestinationAddImage(output,
                                   image,
                                   [kCGImageDestinationLossyCompressionQuality: 0.86] as CFDictionary)
        guard CGImageDestinationFinalize(output) else {
            throw CocoaError(.fileWriteUnknown)
        }
    }

    nonisolated func remove() {
        try? FileManager.default.removeItem(at: folder)
    }
}
