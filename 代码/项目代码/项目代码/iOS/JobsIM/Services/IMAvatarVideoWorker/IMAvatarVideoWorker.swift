//
//  IMAvatarVideoWorker.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月29日，星期日.
//

import ImageIO
import Foundation
import AVFoundation
import UniformTypeIdentifiers
import JobsByUIKit  // UIKit 控件与配置封装

actor IMAvatarVideoWorker {

    static let shared = IMAvatarVideoWorker()

    private var exports: [URL: AVAssetExportSession] = [:]

    private func cancelExport(to target: URL) {
        exports[target]?.cancelExport()
    }

    func stageUpload(
        _ bytes: Data,
        to target: URL,
        originalMovie: URL?,
        originalTarget: URL?
    ) throws {
        try Task.checkCancellation()
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try bytes.write(to: target,
                        options: .atomic)
        do {
            if let originalMovie,
               let originalTarget {
                try IMAvatarLocalMedia.keepOriginal(originalMovie,
                                                    at: originalTarget)
            }
        } catch {
            try? FileManager.default.removeItem(at: target)
            throw error
        }
    }

    func encode(_ url: URL) async -> Data? {
        let target = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        let audibleTarget = target.deletingPathExtension().appendingPathExtension("playback.mp4")
        defer {
            try? FileManager.default.removeItem(at: target)
            try? FileManager.default.removeItem(at: audibleTarget)
        }
        do {
            try Task.checkCancellation()
            let source = AVURLAsset.make(url: url)
            let duration = try await source.load(.duration)
            guard duration.seconds.isFinite,
                  duration.seconds > 0,
                  duration.seconds <= 60,
                  let track = try await source.loadTracks(withMediaType: .video).first else {
                return nil
            }
            guard await exportAvatarMovie(track,
                                          audio: nil,
                                          duration: duration,
                                          to: target) else {
                return nil
            }
            let movie = try Data(contentsOf: target,
                                 options: .mappedIfSafe)
            let playback: Data?
            if let audio = try await source.loadTracks(withMediaType: .audio).first {
                guard await exportAvatarMovie(track,
                                              audio: audio,
                                              duration: duration,
                                              to: audibleTarget) else {
                    return nil
                }
                playback = try Data(contentsOf: audibleTarget,
                                    options: .mappedIfSafe)
            } else {
                playback = nil
            }
            let frame = AVAssetImageGenerator.make(asset: AVURLAsset.make(url: target))
            frame.appliesPreferredTrackTransform = true
            frame.maximumSize = CGSize(width: 512,
                                       height: 512)
            let (image, _) = try await frame.image(at: .zero)
            let poster = NSMutableData()
            guard let encoder = CGImageDestinationCreateWithData(poster,
                                                                 UTType.jpeg.identifier as CFString,
                                                                 1,
                                                                 nil) else {
                return nil
            }
            CGImageDestinationAddImage(encoder,
                                       image,
                                       [kCGImageDestinationLossyCompressionQuality: 0.78] as CFDictionary)
            guard CGImageDestinationFinalize(encoder) else {
                return nil
            }
            let header = playback == nil ? "JIMV1" : "JIMV2"
            var bundle = Data(header.utf8)
            guard bundle.count + 8 + poster.length + movie.count + (playback?.count ?? 0) <= 64 * 1024 * 1024 else {
                return nil
            }
            var posterLength = UInt32(poster.length).bigEndian
            withUnsafeBytes(of: &posterLength) {
                bundle.append(contentsOf: $0)
            }
            if playback != nil {
                var silentLength = UInt32(movie.count).bigEndian
                withUnsafeBytes(of: &silentLength) {
                    bundle.append(contentsOf: $0)
                }
            }
            bundle.append(poster as Data)
            bundle.append(movie)
            if let playback {
                bundle.append(playback)
            }
            return bundle
        } catch {
            return nil
        }
    }

    private func exportAvatarMovie(
        _ video: AVAssetTrack,
        audio: AVAssetTrack?,
        duration: CMTime,
        to target: URL
    ) async -> Bool {
        do {
            let composition = AVMutableComposition.jobsMake { _ in }
            guard let picture = composition.addMutableTrack(withMediaType: .video,
                                                            preferredTrackID: kCMPersistentTrackID_Invalid) else {
                return false
            }
            let fullRange = CMTimeRange(start: .zero,
                                        duration: duration)
            let videoRange = CMTimeRangeGetIntersection(fullRange,
                                                        otherRange: try await video.load(.timeRange))
            try picture.insertTimeRange(videoRange,
                                        of: video,
                                        at: videoRange.start)
            picture.preferredTransform = try await video.load(.preferredTransform)
            if let audio {
                guard let soundtrack = composition.addMutableTrack(withMediaType: .audio,
                                                                   preferredTrackID: kCMPersistentTrackID_Invalid) else {
                    return false
                }
                let audioRange = CMTimeRangeGetIntersection(fullRange,
                                                            otherRange: try await audio.load(.timeRange))
                try soundtrack.insertTimeRange(audioRange,
                                               of: audio,
                                               at: audioRange.start)
            }
            guard let exporter = AVAssetExportSession.make(asset: composition,
                                                           preset: AVAssetExportPreset640x480) else {
                return false
            }
            exporter.outputFileType = .mp4
            exporter.outputURL = target
            exporter.shouldOptimizeForNetworkUse = true
            try Task.checkCancellation()
            exports[target] = exporter
            defer {
                exports[target] = nil
            }
            await withTaskCancellationHandler {
                await exporter.export()
            } onCancel: {
                Task {
                    await self.cancelExport(to: target)
                }
            }
            return exporter.status == .completed
        } catch {
            return false
        }
    }
}

private extension AVAssetExportSession {

    static func make(
        asset: AVAsset,
        preset: String
    ) -> AVAssetExportSession? {
        AVAssetExportSession(asset: asset,
                             presetName: preset)
    }
}

extension AVAssetImageGenerator {

    static func make(asset: AVAsset) -> AVAssetImageGenerator {
        AVAssetImageGenerator(asset: asset)
    }
}
