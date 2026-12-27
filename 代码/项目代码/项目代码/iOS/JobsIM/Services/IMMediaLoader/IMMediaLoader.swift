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

/// 同一时刻只为屏内保留少量网络与解码任务。原件打开、下载和播放不进入此池。
@MainActor
final class IMPreviewRequests {

    struct Key: Hashable {

        let session: ObjectIdentifier
        let namespace: String
        let family: String?
        let authority: ObjectIdentifier?
        private let legacyScope: UUID?
        let projection: [String]
        let local: URL?
        let video: Bool
        let staticOnly: Bool

        @MainActor
        init(
            _ message: IMJSON,
            namespace: IMNamespace,
            session: IMSession,
            local: URL?,
            video: Bool,
            staticOnly: Bool
        ) {
            self.session = ObjectIdentifier(session)
            self.namespace = namespace.key
            family = session.currentCredentialPair?.familyID
            authority = session.api.map(ObjectIdentifier.init)
            legacyScope = family == nil && !session.demo ? UUID() : nil
            projection = ["conversationId",
                          "id",
                          "senderId",
                          "clientMsgId",
                          "attachmentId",
                          "attachmentURL",
                          "contentVersion",
                          "version",
                          "type",
                          "qualificationId",
                          "forwardProjectionGeneration",
                          "forwarded",
                          "forwardAdmission",
                          "localVideoUpload",
                          "restoreEpoch"].map { key in
                              if case .bool(let value) = message[key] {
                                  return String(value)
                              }
                              return message[key].text
                          }
            self.local = local
            self.video = video
            self.staticOnly = staticOnly
        }
    }

    private final class Job {

        let operation: @MainActor () async -> UIImage?
        var listeners = [UUID: CheckedContinuation<UIImage?, Never>]()
        var task: Task<Void, Never>?

        init(_ operation: @escaping @MainActor () async -> UIImage?) {
            self.operation = operation
        }
    }

    private var jobs = [Key: Job]()
    private var waiting = [Key]()
    private var running = 0
    private let limit = 3
    var subscriberCount: Int {
        return jobs.values.reduce(0) {
            $0 + $1.listeners.count
        }
    }

    func request(
        _ key: Key,
        operation: @escaping @MainActor () async -> UIImage?
    ) async -> UIImage? {
        let ticket = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { reply in
                guard !Task.isCancelled else {
                    reply.resume(returning: nil)
                    return
                }
                if let job = jobs[key] {
                    job.listeners[ticket] = reply
                    return
                }
                let job = Job(operation)
                job.listeners[ticket] = reply
                jobs[key] = job
                waiting.append(key)
                startNext()
            }
        } onCancel: {
            Task { @MainActor in
                self.unsubscribe(ticket,
                                 key: key)
            }
        }
    }

    private func startNext() {
        while running < limit,
              let key = waiting.first {
            waiting.removeFirst()
            guard let job = jobs[key] else {
                continue
            }
            running += 1
            job.task = Task {
                let image = Task.isCancelled ? nil : await job.operation()
                running -= 1
                // 取消后同一气泡可能已经重新入屏，旧任务不能向新订阅者回填。
                if jobs[key] === job {
                    jobs.removeValue(forKey: key)
                    for reply in job.listeners.values {
                        reply.resume(returning: image)
                    }
                }
                job.listeners.removeAll()
                job.task = nil
                startNext()
            }
        }
    }

    private func unsubscribe(
        _ ticket: UUID,
        key: Key
    ) {
        guard let job = jobs[key],
              let reply = job.listeners.removeValue(forKey: ticket) else {
            return
        }
        reply.resume(returning: nil)
        if job.listeners.isEmpty {
            jobs.removeValue(forKey: key)
            waiting.removeAll {
                $0 == key
            }
            job.task?.cancel()
        }
    }

    func cancelAll() {
        waiting.removeAll()
        for job in jobs.values {
            job.task?.cancel()
            for reply in job.listeners.values {
                reply.resume(returning: nil)
            }
            job.listeners.removeAll()
        }
        jobs.removeAll()
    }
}

/// 每个动画控件使用独立的 ImageIO 解码器，按需取帧，避免先解码整张原尺寸 GIF。
private struct IMPreviewFrames: ImageFrameSource {

    let data: Data?
    let frameCount: Int
    private let source: CGImageSource

    init?(_ bytes: Data) {
        guard let source = CGImageSourceCreateWithData(bytes as CFData,
                                                       [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        data = bytes
        self.source = source
        frameCount = CGImageSourceGetCount(source)
    }

    func copy() -> Self {
        if let data,
           let frames = Self(data) {
            return frames
        }
        return self
    }

    func frame(
        at index: Int,
        maxSize: CGSize?
    ) -> CGImage? {
        guard (0..<frameCount).contains(index) else {
            return nil
        }
        let side = min(360,
                       max(maxSize?.width ?? 360,
                           maxSize?.height ?? 360))
        return CGImageSourceCreateThumbnailAtIndex(source,
                                                   index,
                                                   [
                                                      kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                      kCGImageSourceCreateThumbnailWithTransform: true,
                                                      kCGImageSourceShouldCache: false,
                                                      kCGImageSourceThumbnailMaxPixelSize: max(1,
                                                                                               Int(side))
                                                  ] as CFDictionary)
    }

    func duration(at index: Int) -> TimeInterval {
        guard (0..<frameCount).contains(index),
              let properties = CGImageSourceCopyPropertiesAtIndex(source,
                                                                  index,
                                                                  nil) as? [CFString: Any],
              let gif = properties[kCGImagePropertyGIFDictionary] as? [CFString: Any] else {
            return 0.1
        }
        let delay = gif[kCGImagePropertyGIFUnclampedDelayTime] ?? gif[kCGImagePropertyGIFDelayTime]
        return max(0.02,
                   (delay as? NSNumber)?.doubleValue ?? 0.1)
    }
}

@MainActor
enum IMMediaLoader {

    private static let previews = IMPreviewRequests()
    private static var reducedUntil: TimeInterval = 0

    static func trimPreviews() {
        reducedUntil = ProcessInfo.processInfo.systemUptime + 30
        previews.cancelAll()
    }

    static func preview(
        _ message: IMJSON,
        video: Bool,
        namespace: IMNamespace,
        localFile: URL?,
        session: IMSession = .shared
    ) async -> UIImage? {
        guard !Task.isCancelled,
              session.namespace == namespace,
              message["deleted"] != .bool(true),
              message["contentUnavailable"] != .bool(true),
              message["forwardUnavailable"] != .bool(true),
              message["forwardProjectionUnknown"] != .bool(true),
              message["status"].text != "frozen" else {
            return nil
        }
        let reduced = UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.systemUptime < reducedUntil
        let key = IMPreviewRequests.Key(message,
                                        namespace: namespace,
                                        session: session,
                                        local: localFile,
                                        video: video,
                                        staticOnly: reduced)
        let legacyToken = key.family == nil ? session.token : nil
        func stillAuthorized() -> Bool {
            return !Task.isCancelled && session.namespace == namespace
                && session.currentCredentialPair?.familyID == key.family
                && (key.family != nil || legacyToken == session.token)
                && session.api.map(ObjectIdentifier.init) == key.authority
        }
        let image = await previews.request(key) {
            guard stillAuthorized() else {
                return nil
            }
            return await load(message,
                              video: video,
                              namespace: namespace,
                              localFile: localFile,
                              session: session,
                              reduceMotion: reduced)
        }
        guard image != nil,
              stillAuthorized(),
              IMMediaCache.permitsPreview(message,
                                          namespace: namespace,
                                          session: session) else {
            return nil
        }
        return image
    }

    private static func load(
        _ message: IMJSON,
        video: Bool,
        namespace: IMNamespace,
        localFile: URL?,
        session: IMSession,
        reduceMotion: Bool
    ) async -> UIImage? {
        let family = session.currentCredentialPair?.familyID
        do {
            if video,
               !IMForwardService.isForward(message) {
                if let poster = try? IMMediaCache.outgoingVideoPoster(message,
                                                                      namespace: namespace,
                                                                      session: session),
                   let image = UIImage(data: poster) {
                    return image
                }
                if localFile == nil,
                   let data = try await IMMediaCache.videoPoster(message,
                                                                 namespace: namespace,
                                                                 session: session),
                   !Task.isCancelled,
                   session.namespace == namespace,
                   session.currentCredentialPair?.familyID == family,
                   let image = UIImage(data: data) {
                    return image
                }
            }
            let file: URL
            if let localFile {
                file = localFile
            } else {
                file = try await IMMediaCache.file(message,
                                                   namespace: namespace,
                                                   preview: true,
                                                   session: session)
            }
            defer {
                if localFile == nil,
                   IMForwardService.isForward(message) {
                    try? FileManager.default.removeItem(at: file)
                }
            }
            guard !Task.isCancelled,
                  session.namespace == namespace,
                  session.currentCredentialPair?.familyID == family else {
                return nil
            }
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

    nonisolated static func imagePreview(
        _ file: URL,
        reduceMotion: Bool
    ) -> UIImage? {
        guard !Task.isCancelled,
              let source = CGImageSourceCreateWithURL(file as CFURL,
                                                      nil) else {
            return nil
        }
        if !reduceMotion,
           CGImageSourceGetCount(source) > 1,
           CGImageSourceGetType(source) as String? == UTType.gif.identifier,
           CGImageSourceGetCount(source) <= 1200,
           let bytes = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
           bytes <= 20 * 1024 * 1024,
           let data = try? Data(contentsOf: file,
                                options: .mappedIfSafe),
           let frames = IMPreviewFrames(data) {
            return KingfisherWrapper<UIImage>.animatedImage(source: frames,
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
        if let frame = try? await generator.image(at: firstTime),
           !Task.isCancelled {
            return UIImage(cgImage: frame.image)
        }
        generator.requestedTimeToleranceAfter = .positiveInfinity
        guard !Task.isCancelled,
              let frame = try? await generator.image(at: firstTime),
              !Task.isCancelled else {
            return nil
        }
        return UIImage(cgImage: frame.image)
    }
}
