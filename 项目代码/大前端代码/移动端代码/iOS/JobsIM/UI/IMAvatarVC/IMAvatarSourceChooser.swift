//
//  IMAvatarSourceChooser.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import UIKit
import ImageIO
import PhotosUI
import AVFoundation
import UniformTypeIdentifiers
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftTools        // 通用应用工具
import JobsPhotoSourceSheet  // 媒体来源选择面板

@MainActor
enum IMAvatarSourceChooser {

    static func present(
        from presenter: UIViewController,
        transfer: IMAvatarService.Transfer,
        videoPreparation: (@MainActor @Sendable () -> Void)? = nil,
        videoPreparationFailed: (@MainActor @Sendable () -> Void)? = nil,
        onImage: @escaping @MainActor @Sendable (Data, UTType, URL?) -> Void
    ) {
        guard presenter.presentedViewController == nil else {
            return
        }
        JobsPhotoSourceSheet.present(from: presenter,
                                     albumTitle: IMStrings.text("contactVerificationPhotoLibrary"),
                                     cameraTitle: IMStrings.text("composerCamera"),
                                     cancelTitle: IMStrings.text("cancel"),
                                     accessibilityIdentifierPrefix: "avatar.source",
                                     onAlbum: { [weak presenter] in
                                         guard let presenter else {
                                             return
                                         }
                                         PermissionCenter.ensure(.photoLibraryReadWrite,
                                                                 from: presenter) { [weak presenter] in
                                             guard let presenter,
                                                   presenter.viewIfLoaded?.window != nil,
                                                   presenter.presentedViewController == nil else {
                                                 return
                                             }
                                             showAlbum(from: presenter,
                                                       transfer: transfer,
                                                       videoPreparation: videoPreparation,
                                                       videoPreparationFailed: videoPreparationFailed,
                                                       onImage: onImage)
                                         }
                                     },
                                     onCamera: { [weak presenter] in
                                         guard let presenter,
                                               presenter.viewIfLoaded?.window != nil else {
                                             return
                                         }
                                         guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
                                             IMUI.alert(presenter,
                                                        message: IMStrings.text("avatarCameraUnavailable"))
                                             return
                                         }
                                         MediaPickerService.pickFromCamera(from: presenter) { [weak presenter] image in
                                             guard let presenter else {
                                                 return
                                             }
                                             if let bytes = cameraImage(image) {
                                                 onImage(bytes,
                                                         .jpeg,
                                                         nil)
                                             } else {
                                                 IMUI.alert(presenter,
                                                            message: IMStrings.text("avatarFormats"))
                                             }
                                         }
                                     })
    }

    private static func showAlbum(
        from presenter: UIViewController,
        transfer: IMAvatarService.Transfer,
        videoPreparation: (@MainActor @Sendable () -> Void)?,
        videoPreparationFailed: (@MainActor @Sendable () -> Void)?,
        onImage: @escaping @MainActor @Sendable (Data, UTType, URL?) -> Void
    ) {
        let configuration = PHPickerConfiguration(photoLibrary: .shared())
            .bySelectionLimit(1)
            .byFilter(.any(of: [.images,
                                .videos]))
            .byPreferredAssetRepresentationMode(.current)
        let picker = PHPickerViewController(configuration: configuration)
            .byTarget(presenter)
            .didFinishPicking { [weak presenter] _, picker, results in
                picker.dismiss(animated: true) { [weak presenter] in
                    guard let presenter,
                          let provider = results.first?.itemProvider else {
                        return
                    }
                    let identifiers = provider.registeredTypeIdentifiers
                    let preferred = identifiers.first {
                        UTType($0)?.conforms(to: .gif) == true
                    }
                        ?? identifiers.first { identifier in
                            guard let type = UTType(identifier) else {
                                return false
                            }
                            return type.conforms(to: .image) || type.conforms(to: .movie)
                        }
                    guard let preferred else {
                        IMUI.alert(presenter,
                                   message: IMStrings.text("avatarFormats"))
                        return
                    }
                    let selectedVideo = UTType(preferred)?.conforms(to: .movie) == true
                    if selectedVideo {
                        videoPreparation?()
                    }
                    transfer.fileLoad = provider.loadFileRepresentation(forTypeIdentifier: preferred) { [weak presenter] url, _ in
                        if selectedVideo {
                            let movie = url.flatMap {
                                stageVideo($0)
                            }
                            Task { @MainActor [weak presenter] in
                                guard !transfer.cancelled else {
                                    if let movie {
                                        try? FileManager.default.removeItem(at: movie)
                                    }
                                    return
                                }
                                transfer.encoding = Task { @MainActor [weak presenter] in
                                    defer {
                                        transfer.encoding = nil
                                    }
                                    let encoded: Data?
                                    if let movie {
                                        encoded = await IMAvatarVideoWorker.shared.encode(movie)
                                    } else {
                                        encoded = nil
                                    }
                                    if !transfer.cancelled,
                                       let encoded,
                                       presenter != nil {
                                        onImage(encoded,
                                                .mpeg4Movie,
                                                movie)
                                    } else {
                                        videoPreparationFailed?()
                                        if let movie {
                                            try? FileManager.default.removeItem(at: movie)
                                        }
                                        if !transfer.cancelled,
                                           let presenter,
                                           presenter.viewIfLoaded?.window != nil {
                                            IMUI.alert(presenter,
                                                       message: IMStrings.text("avatarVideoLimit"))
                                        }
                                    }
                                }
                            }
                            return
                        }
                        let image = url.flatMap {
                            readAlbumImage($0)
                        }
                        Task { @MainActor [weak presenter] in
                            guard let presenter,
                                  presenter.viewIfLoaded?.window != nil else {
                                return
                            }
                            if let (bytes, type) = image {
                                onImage(bytes,
                                        type,
                                        nil)
                            } else {
                                IMUI.alert(presenter,
                                           message: IMStrings.text("avatarFormats"))
                            }
                        }
                    }
                }
            }
        presenter.present(picker,
                          animated: true)
    }

    private nonisolated static func stageVideo(_ url: URL) -> URL? {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(url.pathExtension)
        do {
            try FileManager.default.copyItem(at: url,
                                             to: file)
            return file
        } catch {
            return nil
        }
    }

    private nonisolated static func readAlbumImage(_ url: URL) -> (Data, UTType)? {
        let noCache = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL,
                                                      noCache),
              let identifier = CGImageSourceGetType(source),
              let type = UTType(identifier as String) else {
            return nil
        }
        let limit = 2 * 1024 * 1024
        if [.gif,
            .png,
            .jpeg].contains(type),
           let count = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
           (1...limit).contains(count),
           let bytes = try? Data(contentsOf: url),
           !bytes.isEmpty,
           bytes.count <= limit {
            return (bytes, type)
        }
        // Preserve GIF animation, and use a bounded JPEG for large still images or HEIC.
        guard type != .gif,
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source,
                                                                  0,
                                                                  [
                                                                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                    kCGImageSourceCreateThumbnailWithTransform: true,
                                                                    kCGImageSourceThumbnailMaxPixelSize: 1400,
                                                                  ] as CFDictionary) else {
            return nil
        }
        let data = NSMutableData()
        guard let encoder = CGImageDestinationCreateWithData(data,
                                                             UTType.jpeg.identifier as CFString,
                                                             1,
                                                             nil) else {
            return nil
        }
        CGImageDestinationAddImage(encoder,
                                   thumbnail,
                                   [kCGImageDestinationLossyCompressionQuality: 0.78] as CFDictionary)
        guard CGImageDestinationFinalize(encoder),
              (1...limit).contains(data.length) else {
            return nil
        }
        return (data as Data, .jpeg)
    }

    private static func cameraImage(_ image: UIImage) -> Data? {
        let edge = max(image.size.width,
                       image.size.height)
        guard edge > 0 else {
            return nil
        }
        let factor = min(1,
                         460 / edge)
        let size = CGSize(width: image.size.width * factor,
                          height: image.size.height * factor)
        let scaled = UIGraphicsImageRenderer.make(size: size)
            .image { _ in
                image.draw(in: CGRect(origin: .zero,
                                      size: size))
            }
        guard let bytes = scaled.jpegData(compressionQuality: 0.82),
              !bytes.isEmpty,
              bytes.count <= 2 * 1024 * 1024 else {
            return nil
        }
        return bytes
    }
}

extension AVURLAsset {

    static func make(url: URL) -> AVURLAsset {
        AVURLAsset(url: url)
    }
}
