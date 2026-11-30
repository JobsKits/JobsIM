//
//  IMMediaLoader.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import AVFoundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

import JobsIMCore
import Kingfisher

@MainActor
enum IMMediaLoader {
    static func preview(_ message: IMJSON, video: Bool, namespace: IMNamespace, localFile: URL?) async -> UIImage? {
        do {
            let file: URL
            if let localFile {
                file = localFile
            } else {
                file = try await IMMediaCache.file(message, namespace: namespace)
            }
            guard !Task.isCancelled, IMSession.shared.namespace == namespace else {
                return nil
            }
            let reduceMotion = UIAccessibility.isReduceMotionEnabled
            let render = Task.detached(priority: .utility) {
                if video {
                    return await videoPoster(file)
                }
                return imagePreview(file, reduceMotion: reduceMotion)
            }
            let preview = await withTaskCancellationHandler {
                await render.value
            } onCancel: {
                render.cancel()
            }
            return !Task.isCancelled && IMSession.shared.namespace == namespace ? preview : nil
        } catch {
            return nil
        }
    }

    private nonisolated static func imagePreview(_ file: URL, reduceMotion: Bool) -> UIImage? {
        guard !Task.isCancelled, let source = CGImageSourceCreateWithURL(file as CFURL, nil) else {
            return nil
        }
        if !reduceMotion, CGImageSourceGetCount(source) > 1,
           CGImageSourceGetType(source) as String? == UTType.gif.identifier,
           let data = try? Data(contentsOf: file, options: .mappedIfSafe) {
            return KingfisherWrapper<UIImage>.animatedImage(data: data, options: .init())
        }
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 640,
        ] as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: image)
    }

    private nonisolated static func videoPoster(_ file: URL) async -> UIImage? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset.make(url: file))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 640, height: 640)
        guard !Task.isCancelled, let frame = try? await generator.image(at: .zero) else {
            return nil
        }
        return UIImage(cgImage: frame.image)
    }
}
