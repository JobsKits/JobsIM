//
//  IMAvatarSourceChooser.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import AVFoundation
import ImageIO
import JobsByUIKit
import JobsSwiftDSL
import JobsSwiftTools
import PhotosUI
import UIKit
import UniformTypeIdentifiers

@MainActor
enum IMAvatarSourceChooser {
    static func present(from presenter: UIViewController,
                        onImage: @escaping @MainActor @Sendable (Data, UTType) -> Void) {
        guard presenter.presentedViewController == nil else {
            return
        }
        let sheet = IMAvatarSourceSheetVC(pickFromAlbum: { [weak presenter] in
            guard let presenter else {
                return
            }
            PermissionCenter.ensure(.photoLibraryReadWrite, from: presenter) { [weak presenter] in
                guard let presenter, presenter.viewIfLoaded?.window != nil,
                      presenter.presentedViewController == nil else {
                    return
                }
                showAlbum(from: presenter, onImage: onImage)
            }
        }, takePhoto: { [weak presenter] in
            guard let presenter, presenter.viewIfLoaded?.window != nil else {
                return
            }
            guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
                IMUI.alert(presenter, message: IMStrings.text("avatarCameraUnavailable"))
                return
            }
            MediaPickerService.pickFromCamera(from: presenter) { [weak presenter] image in
                guard let presenter else {
                    return
                }
                if let bytes = cameraImage(image) {
                    onImage(bytes, .jpeg)
                } else {
                    IMUI.alert(presenter, message: IMStrings.text("avatarFormats"))
                }
            }
        })
        presenter.present(sheet, animated: true)
    }

    private static func showAlbum(from presenter: UIViewController,
                                  onImage: @escaping @MainActor @Sendable (Data, UTType) -> Void) {
        let configuration = PHPickerConfiguration(photoLibrary: .shared())
            .bySelectionLimit(1)
            .byFilter(.any(of: [.images, .videos]))
            .byPreferredAssetRepresentationMode(.current)
        let picker = PHPickerViewController(configuration: configuration)
            .byTarget(presenter)
            .didFinishPicking { [weak presenter] _, picker, results in
                picker.dismiss(animated: true) { [weak presenter] in
                    guard let presenter, let provider = results.first?.itemProvider else {
                        return
                    }
                    let identifiers = provider.registeredTypeIdentifiers
                    let preferred = identifiers.first { UTType($0)?.conforms(to: .gif) == true }
                        ?? identifiers.first { identifier in
                            guard let type = UTType(identifier) else { return false }
                            return type.conforms(to: .image) || type.conforms(to: .movie)
                        }
                    guard let preferred else {
                        IMUI.alert(presenter, message: IMStrings.text("avatarFormats"))
                        return
                    }
                    provider.loadFileRepresentation(forTypeIdentifier: preferred) { url, _ in
                        if UTType(preferred)?.conforms(to: .movie) == true {
                            let movie = url.flatMap { stageVideo($0) }
                            Task { @MainActor [weak presenter] in
                                let encoded: Data?
                                if let movie {
                                    encoded = await encodeSilentVideo(movie)
                                    try? FileManager.default.removeItem(at: movie)
                                } else {
                                    encoded = nil
                                }
                                guard let presenter, presenter.viewIfLoaded?.window != nil else {
                                    return
                                }
                                if let encoded {
                                    onImage(encoded, .mpeg4Movie)
                                } else {
                                    IMUI.alert(presenter, message: IMStrings.text("avatarVideoLimit"))
                                }
                            }
                            return
                        }
                        let image = url.flatMap { readAlbumImage($0) }
                        Task { @MainActor [weak presenter] in
                            guard let presenter, presenter.viewIfLoaded?.window != nil else {
                                return
                            }
                            if let (bytes, type) = image {
                                onImage(bytes, type)
                            } else {
                                IMUI.alert(presenter, message: IMStrings.text("avatarFormats"))
                            }
                        }
                    }
                }
            }
        presenter.present(picker, animated: true)
    }

    private nonisolated static func stageVideo(_ url: URL) -> URL? {
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              (1...100 * 1024 * 1024).contains(size) else {
            return nil
        }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(url.pathExtension)
        do {
            try FileManager.default.copyItem(at: url, to: file)
            return file
        } catch {
            return nil
        }
    }

    private static func encodeSilentVideo(_ url: URL) async -> Data? {
        let target = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        defer {
            try? FileManager.default.removeItem(at: target)
        }
        do {
            let source = AVURLAsset.make(url: url)
            let duration = try await source.load(.duration)
            guard duration.seconds.isFinite, (0.1...10).contains(duration.seconds),
                  let track = try await source.loadTracks(withMediaType: .video).first else {
                return nil
            }
            let composition = AVMutableComposition.jobsMake { _ in }
            guard let destination = composition.addMutableTrack(withMediaType: .video,
                                                               preferredTrackID: kCMPersistentTrackID_Invalid) else {
                return nil
            }
            try destination.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: track, at: .zero)
            destination.preferredTransform = try await track.load(.preferredTransform)
            guard let exporter = AVAssetExportSession.make(asset: composition, preset: AVAssetExportPreset640x480) else {
                return nil
            }
            exporter.outputFileType = .mp4
            exporter.outputURL = target
            exporter.shouldOptimizeForNetworkUse = true
            await exporter.export()
            guard exporter.status == .completed,
                  let size = try? target.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                  (1...2 * 1024 * 1024).contains(size) else {
                return nil
            }
            let movie = try Data(contentsOf: target)
            let frame = AVAssetImageGenerator.make(asset: AVURLAsset.make(url: target))
            frame.appliesPreferredTrackTransform = true
            frame.maximumSize = CGSize(width: 512, height: 512)
            let (image, _) = try await frame.image(at: .zero)
            let poster = NSMutableData()
            guard let encoder = CGImageDestinationCreateWithData(poster, UTType.jpeg.identifier as CFString, 1, nil) else {
                return nil
            }
            CGImageDestinationAddImage(encoder, image, [kCGImageDestinationLossyCompressionQuality: 0.78] as CFDictionary)
            guard CGImageDestinationFinalize(encoder), poster.length + movie.count + 9 <= 2 * 1024 * 1024 else {
                return nil
            }
            var bundle = Data("JIMV1".utf8)
            var length = UInt32(poster.length).bigEndian
            withUnsafeBytes(of: &length) { bundle.append(contentsOf: $0) }
            bundle.append(poster as Data)
            bundle.append(movie)
            return bundle
        } catch {
            return nil
        }
    }

    private nonisolated static func readAlbumImage(_ url: URL) -> (Data, UTType)? {
        let noCache = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, noCache),
              let identifier = CGImageSourceGetType(source),
              let type = UTType(identifier as String) else {
            return nil
        }
        let limit = 2 * 1024 * 1024
        if [.gif, .png, .jpeg].contains(type),
           let count = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
           (1...limit).contains(count),
           let bytes = try? Data(contentsOf: url), !bytes.isEmpty, bytes.count <= limit {
            return (bytes, type)
        }
        // Preserve GIF animation, and use a bounded JPEG for large still images or HEIC.
        guard type != .gif,
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1400,
              ] as CFDictionary) else {
            return nil
        }
        let data = NSMutableData()
        guard let encoder = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(encoder, thumbnail, [kCGImageDestinationLossyCompressionQuality: 0.78] as CFDictionary)
        guard CGImageDestinationFinalize(encoder), (1...limit).contains(data.length) else {
            return nil
        }
        return (data as Data, .jpeg)
    }

    private static func cameraImage(_ image: UIImage) -> Data? {
        let edge = max(image.size.width, image.size.height)
        guard edge > 0 else {
            return nil
        }
        let factor = min(1, 460 / edge)
        let size = CGSize(width: image.size.width * factor, height: image.size.height * factor)
        let scaled = UIGraphicsImageRenderer.make(size: size).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let bytes = scaled.jpegData(compressionQuality: 0.82),
              !bytes.isEmpty, bytes.count <= 2 * 1024 * 1024 else {
            return nil
        }
        return bytes
    }
}

private extension AVURLAsset {
    static func make(url: URL) -> AVURLAsset {
        AVURLAsset(url: url)
    }
}

private extension AVAssetExportSession {
    static func make(asset: AVAsset, preset: String) -> AVAssetExportSession? {
        AVAssetExportSession(asset: asset, presetName: preset)
    }
}

private extension AVAssetImageGenerator {
    static func make(asset: AVAsset) -> AVAssetImageGenerator {
        AVAssetImageGenerator(asset: asset)
    }
}
