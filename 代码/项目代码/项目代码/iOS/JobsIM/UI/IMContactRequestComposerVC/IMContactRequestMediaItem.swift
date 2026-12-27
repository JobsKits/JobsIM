//
//  IMContactRequestMediaItem.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import UIKit
import ImageIO
import AVFoundation
import JobsMediaGrid  // 媒体网格与预览

struct IMContactRequestMediaItem: Sendable {

    let file: IMContactVerificationFile
    let thumbnail: UIImage?

    var isVideo: Bool {
        return file.mime.hasPrefix("video/")
    }

    var gridPlaceholder: JobsMediaGridItem? {
        return IMContactRequestGridMedia.placeholder(id: file.id,
                                                     isVideo: isVideo,
                                                     isAnimated: file.mime == "image/gif")
    }

    static func make(_ file: IMContactVerificationFile) async -> Self {
        let thumbnail: UIImage?
        if file.mime.hasPrefix("video/") {
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: file.url))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 360,
                                           height: 360)
            let result = try? await generator.image(at: .zero)
            thumbnail = result.map {
                UIImage(cgImage: $0.image)
            }
        } else {
            thumbnail = await photo(at: file.url,
                                    maxPixelSize: 360)
        }
        return Self(file: file,
                    thumbnail: thumbnail)
    }

    static func photo(
        at url: URL,
        maxPixelSize: Int
    ) async -> UIImage? {
        return await Task.detached(priority: .userInitiated) {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            ]
            guard let source = CGImageSourceCreateWithURL(url as CFURL,
                                                          nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source,
                                                                  0,
                                                                  options as CFDictionary) else {
                return nil as UIImage?
            }
            return UIImage(cgImage: image)
        }.value
    }
}

enum IMContactRequestGridMedia {

    static func placeholder(
        id: String,
        isVideo: Bool,
        isAnimated: Bool
    ) -> JobsMediaGridItem? {
        guard let id = UUID(uuidString: id) else {
            return nil
        }
        let type: JobsMediaGridItem.MediaType
        if isVideo {
            type = .video
        } else if isAnimated {
            type = .animatedImage
        } else {
            type = .image
        }
        return JobsMediaGridItem(id: id,
                                 kind: .deferred(type))
    }

    static func resolve(
        _ item: JobsMediaGridItem,
        at url: URL,
        deletingWhenFinished: Bool = false
    ) async throws -> JobsMediaGridItem {
        if item.kind.mediaType == .video {
            let ready = deletingWhenFinished
                ? JobsMediaGridItem.takingOwnershipOfVideo(at: url,
                                                           id: item.id)
                : JobsMediaGridItem(id: item.id,
                                    kind: .video(url))
            try Task.checkCancellation()
            return ready
        }

        let ready = try await Task.detached(priority: .userInitiated) {
            defer {
                if deletingWhenFinished {
                    try? FileManager.default.removeItem(at: url)
                }
            }
            let bytes = try Data(contentsOf: url,
                                 options: .mappedIfSafe)
            let source = CGImageSourceCreateWithData(bytes as CFData,
                                                     nil)
            let animated = item.kind.mediaType == .animatedImage || source.map {
                CGImageSourceGetCount($0) > 1
            } == true
            return JobsMediaGridItem(id: item.id,
                                     kind: animated ? .animatedImage(bytes) : .image(bytes))
        }.value
        try Task.checkCancellation()
        return ready
    }
}
