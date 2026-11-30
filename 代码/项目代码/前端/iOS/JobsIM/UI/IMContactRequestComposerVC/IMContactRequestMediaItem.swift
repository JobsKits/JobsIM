//
//  IMContactRequestMediaItem.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import AVFoundation
import ImageIO
import UIKit

struct IMContactRequestMediaItem: Sendable {
    let file: IMContactVerificationFile
    let thumbnail: UIImage?

    var isVideo: Bool {
        return file.mime.hasPrefix("video/")
    }

    static func make(_ file: IMContactVerificationFile) async -> Self {
        let thumbnail: UIImage?
        if file.mime.hasPrefix("video/") {
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: file.url))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 360, height: 360)
            let result = try? await generator.image(at: .zero)
            thumbnail = result.map { UIImage(cgImage: $0.image) }
        } else {
            thumbnail = await photo(at: file.url, maxPixelSize: 360)
        }
        return Self(file: file, thumbnail: thumbnail)
    }

    static func photo(at url: URL, maxPixelSize: Int) async -> UIImage? {
        return await Task.detached(priority: .userInitiated) {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            ]
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
                return nil as UIImage?
            }
            return UIImage(cgImage: image)
        }.value
    }
}
