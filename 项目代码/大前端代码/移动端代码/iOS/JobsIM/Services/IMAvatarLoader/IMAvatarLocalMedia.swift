//
//  IMAvatarLocalMedia.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import ImageIO
import Foundation
import AVFoundation
import UniformTypeIdentifiers
import JobsIMCore  // 即时通讯基础模型与协议

enum IMAvatarLocalMedia {

    static var directory: URL {
        return FileManager.default.urls(for: .applicationSupportDirectory,
                                        in: .userDomainMask)[0]
            .appendingPathComponent("AvatarOperations",
                                    isDirectory: true)
    }

    static func movie(
        _ id: String,
        namespace: IMNamespace,
        family: String?
    ) -> URL? {
        return item(id,
                    namespace: namespace,
                    family: family,
                    extension: "mov")
    }

    static func preview(
        _ id: String,
        namespace: IMNamespace,
        family: String?
    ) -> URL? {
        return item(id,
                    namespace: namespace,
                    family: family,
                    extension: "gif")
    }

    private static func item(
        _ id: String,
        namespace: IMNamespace,
        family: String?,
        extension suffix: String
    ) -> URL? {
        guard let family,
              UUID(uuidString: family) != nil,
              UUID(uuidString: id) != nil else {
            return nil
        }
        return directory.appendingPathComponent(namespace.key + "-local-avatar-" + family + "-" + id)
            .appendingPathExtension(suffix)
    }

    static func keepOriginal(
        _ source: URL,
        at target: URL
    ) throws {
        let manager = FileManager.default
        try manager.createDirectory(at: directory,
                                    withIntermediateDirectories: true)
        try manager.setAttributes([.protectionKey: FileProtectionType.complete],
                                  ofItemAtPath: source.path)
        var protected = source
        var resources = URLResourceValues()
        resources.isExcludedFromBackup = true
        try protected.setResourceValues(resources)
        try manager.moveItem(at: source,
                             to: target)
    }

    static func remove(
        _ id: String,
        namespace: IMNamespace,
        family: String?
    ) {
        let assets = [movie(id,
                            namespace: namespace,
                            family: family),
                      preview(id,
                              namespace: namespace,
                              family: family)]
        for file in assets.compactMap({
            $0
        }) {
            try? FileManager.default.removeItem(at: file)
        }
    }
}

actor IMAvatarGIFRenderer {

    static let shared = IMAvatarGIFRenderer()

    func render(
        movie: URL,
        to destination: URL
    ) async -> Bool {
        do {
            let asset = AVURLAsset(url: movie)
            let duration = try await asset.load(.duration).seconds
            guard duration.isFinite,
                  duration > 0 else {
                return false
            }
            let delay = max(0.04,
                            min(duration,
                                3) / 18)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 220,
                                           height: 220)
            generator.requestedTimeToleranceBefore = .zero
            generator.requestedTimeToleranceAfter = CMTime(seconds: delay,
                                                           preferredTimescale: 600)
            var frames: [CGImage] = []
            for index in 0..<18 {
                let seconds = Double(index) * delay
                guard seconds < duration,
                      !Task.isCancelled else {
                    break
                }
                if let frame = try? await generator.image(at: CMTime(seconds: seconds,
                                                                     preferredTimescale: 600)) {
                    frames.append(frame.image)
                }
            }
            guard !Task.isCancelled,
                  frames.count > 1 else {
                return false
            }
            let bytes = NSMutableData()
            guard let encoder = CGImageDestinationCreateWithData(bytes,
                                                                 UTType.gif.identifier as CFString,
                                                                 frames.count,
                                                                 nil) else {
                return false
            }
            CGImageDestinationSetProperties(encoder,
                                            [kCGImagePropertyGIFDictionary: [
                                                kCGImagePropertyGIFLoopCount: 0,
                                            ]] as CFDictionary)
            let properties = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary
            for frame in frames {
                CGImageDestinationAddImage(encoder,
                                           frame,
                                           properties)
            }
            guard CGImageDestinationFinalize(encoder),
                  !Task.isCancelled else {
                return false
            }
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try (bytes as Data).write(to: destination,
                                      options: [.atomic, .completeFileProtection])
            var cached = destination
            var resources = URLResourceValues()
            resources.isExcludedFromBackup = true
            try? cached.setResourceValues(resources)
            return true
        } catch {
            return false
        }
    }
}
