//
//  IMChatPhotoSelection.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月30日，星期一.
//

import ImageIO
import Foundation
import UniformTypeIdentifiers
import JobsIMTransport  // 即时通讯请求与实例信任

struct IMChatPhotoSelection: Sendable {

    let file: URL
    let directory: URL
    let messageType: String

    static func preferredType(_ identifiers: [String]) -> UTType? {
        let types = identifiers.compactMap {
            UTType($0)
        }
        return types.first {
            $0 == .gif
        }
            ?? types.first {
                $0.conforms(to: .image) || $0.conforms(to: .movie)
            }
    }

    static func stage(
        _ source: URL,
        type: UTType,
        suggestedName: String?
    ) throws -> Self {
        let isVideo = type.conforms(to: .movie)
        let attributes = try source.resourceValues(forKeys: [.isRegularFileKey,
                                                             .fileSizeKey])
        guard attributes.isRegularFile == true,
              let size = attributes.fileSize,
              size > 0,
              isVideo || size <= 20 * 1024 * 1024 else {
            throw IMAPIError(status: 413,
                             code: "MEDIA_LIMIT",
                             message: "Image ≤ 20 MiB")
        }
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString,
                                                                          isDirectory: true)
        try manager.createDirectory(at: directory,
                                    withIntermediateDirectories: true)
        do {
            let name = URL(fileURLWithPath: suggestedName ?? source.lastPathComponent)
                .deletingPathExtension().lastPathComponent
            let base = (name.isEmpty || name == "." || name == "..")
                ? (isVideo ? "video" : "image")
                : String(decoding: name.utf8.prefix(160),
                         as: UTF8.self)
            let file: URL
            if isVideo {
                let movieExtension = UTType(filenameExtension: source.pathExtension)?.conforms(to: .movie) == true
                    ? source.pathExtension : type.preferredFilenameExtension ?? "mov"
                file = directory.appendingPathComponent(base).appendingPathExtension(movieExtension)
                try manager.copyItem(at: source,
                                     to: file)
            } else {
                file = try stageImage(source,
                                      in: directory,
                                      name: base)
            }
            return Self(file: file,
                        directory: directory,
                        messageType: isVideo ? "video" : "image")
        } catch {
            try? manager.removeItem(at: directory)
            throw error
        }
    }

    private static func stageImage(
        _ source: URL,
        in directory: URL,
        name: String
    ) throws -> URL {
        guard let image = CGImageSourceCreateWithURL(source as CFURL,
                                                     nil),
              let type = CGImageSourceGetType(image).flatMap({
                  UTType($0 as String)
              })
        else {
            throw CocoaError(.fileReadCorruptFile)
        }
        if [.gif,
            .png,
            .jpeg,
            .webP].contains(type),
           let ext = type.preferredFilenameExtension {
            let destination = directory.appendingPathComponent(name).appendingPathExtension(ext)
            try FileManager.default.copyItem(at: source,
                                             to: destination)
            return destination
        }
        guard CGImageSourceGetCount(image) == 1,
              let still = CGImageSourceCreateThumbnailAtIndex(image,
                                                              0,
                                                              [
                                                                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                  kCGImageSourceCreateThumbnailWithTransform: true,
                                                                  kCGImageSourceThumbnailMaxPixelSize: 4096,
                                                              ] as CFDictionary)
        else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let destination = directory.appendingPathComponent(name).appendingPathExtension("jpg")
        guard let jpeg = CGImageDestinationCreateWithURL(destination as CFURL,
                                                         UTType.jpeg.identifier as CFString,
                                                         1,
                                                         nil)
        else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(jpeg,
                                   still,
                                   [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(jpeg) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return destination
    }
}
