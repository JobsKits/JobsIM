//
//  IMMediaLoader.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import UIKit
import ImageIO
import AVFoundation
import UniformTypeIdentifiers
import Kingfisher  // 网络图片下载与缓存
import JobsIMCore  // 即时通讯基础模型与协议

@MainActor
enum IMMediaLoader {
    static func preview(
        _ message: IMJSON,
        video: Bool,
        namespace: IMNamespace,
        localFile: URL?,
        session: IMSession = .shared
    ) async -> UIImage? {
        let family = session.currentCredentialPair?.familyID
        do {
            if video, !IMForwardService.isForward(message) {
                if let poster = try? IMMediaCache.outgoingVideoPoster(message,
                                                                     namespace: namespace,
                                                                     session: session),
                   let image = UIImage(data: poster) {
                    return image
                }
                if localFile == nil, let data = try await IMMediaCache.videoPoster(message,
                                                                                  namespace: namespace,
                                                                                  session: session),
                   !Task.isCancelled, session.namespace == namespace, session.currentCredentialPair?.familyID == family,
                   let image = UIImage(data: data) {
                    return image
                }
            }
            let file: URL
            if let localFile {
                file = localFile
            } else {
                file = try await IMMediaCache.file(message,
                                                   namespace: namespace)
            }
            guard !Task.isCancelled, session.namespace == namespace,
                  session.currentCredentialPair?.familyID == family else {
                return nil
            }
            let reduceMotion = UIAccessibility.isReduceMotionEnabled
            let render = Task.detached(priority: .utility) {
                if video {
                    return await videoPoster(file)
                }
                return imagePreview(file,
                                    reduceMotion: reduceMotion)
            }
            let preview = await withTaskCancellationHandler {
                await render.value
            } onCancel: {
                render.cancel()
            }
            return !Task.isCancelled && session.namespace == namespace &&
                session.currentCredentialPair?.familyID == family ? preview : nil
        } catch {
            return nil
        }
    }

    private nonisolated static func imagePreview(
        _ file: URL,
        reduceMotion: Bool
    ) -> UIImage? {
        guard !Task.isCancelled, let source = CGImageSourceCreateWithURL(file as CFURL,
                                                                         nil) else {
            return nil
        }
        if !reduceMotion, CGImageSourceGetCount(source) > 1,
           CGImageSourceGetType(source) as String? == UTType.gif.identifier,
           let data = try? Data(contentsOf: file,
                                options: .mappedIfSafe) {
            return KingfisherWrapper<UIImage>.animatedImage(data: data,
                                                            options: .init())
        }
        guard let image = CGImageSourceCreateThumbnailAtIndex(source,
                                                              0,
                                                              [
                                                                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                  kCGImageSourceCreateThumbnailWithTransform: true,
                                                                  kCGImageSourceThumbnailMaxPixelSize: 640,
                                                              ] as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: image)
    }

    nonisolated static func videoPoster(
        _ file: URL,
        maximumSide: CGFloat = 640
    ) async -> UIImage? {
        let asset = AVURLAsset.make(url: file)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maximumSide,
                                       height: maximumSide)
        guard !Task.isCancelled else {
            return nil
        }
        let tracks = try? await asset.loadTracks(withMediaType: .video)
        let range = try? await tracks?.first?.load(.timeRange)
        let start = range?.start ?? .zero
        let firstTime = start.isNumeric ? start : .zero
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        if let frame = try? await generator.image(at: firstTime), !Task.isCancelled {
            return UIImage(cgImage: frame.image)
        }
        generator.requestedTimeToleranceAfter = .positiveInfinity
        guard !Task.isCancelled, let frame = try? await generator.image(at: firstTime), !Task.isCancelled else {
            return nil
        }
        return UIImage(cgImage: frame.image)
    }
}
