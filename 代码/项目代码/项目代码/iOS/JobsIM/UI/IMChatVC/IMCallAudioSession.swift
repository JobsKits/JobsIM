//
//  IMCallAudioSession.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月17日，星期四.
//

import AVFoundation
import WebKit

@MainActor
final class IMCallAudioSession: NSObject {
    private let audio = AVAudioSession.sharedInstance()
    // 来电、挂断和系统中断共用一条串行队列，切换设备时不阻塞页面转场。
    private static let queue = DispatchQueue(label: "JobsIM.call.audio",
                                             qos: .userInitiated)
    private var previous: (AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions)?
    private var video = false

    // 系统维护授权结果。拒绝和受限状态不重复弹窗，撤权后不复用旧决定。
    static func authorize(
        _ type: WKMediaCaptureType,
        status: (AVMediaType) -> AVAuthorizationStatus = { AVCaptureDevice.authorizationStatus(for: $0) },
        request: @MainActor (AVMediaType) async -> Bool = { await AVCaptureDevice.requestAccess(for: $0) }
    ) async -> Bool {
        let devices: [AVMediaType]
        switch type {
        case .microphone:
            devices = [.audio]
        case .camera:
            devices = [.video]
        case .cameraAndMicrophone:
            devices = [.audio, .video]
        @unknown default:
            return false
        }
        for device in devices {
            switch status(device) {
            case .authorized:
                continue
            case .notDetermined:
                guard await request(device) else {
                    return false
                }
            default:
                return false
            }
        }
        return true
    }

    func start(video: Bool) async throws {
        guard previous == nil else {
            return
        }
        previous = (audio.category, audio.mode, audio.categoryOptions)
        self.video = video
        do {
            try await activate()
            guard previous != nil else {
                throw CancellationError()
            }
        } catch {
            stop()
            throw error
        }
        let center = NotificationCenter.default
        center.addObserver(self,
                           selector: #selector(resumeAfterReset),
                           name: AVAudioSession.mediaServicesWereResetNotification,
                           object: audio)
        if #available(iOS 27.0, *) {
            center.addObserver(self,
                               selector: #selector(resumeIfRecommended(_:)),
                               name: AVAudioSession.resumptionRecommendationNotification,
                               object: audio)
        } else {
            center.addObserver(self,
                               selector: #selector(interruption(_:)),
                               name: AVAudioSession.interruptionNotification,
                               object: audio)
        }
    }

    private func activate() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            Self.queue.async { [video] in
                let session = AVAudioSession.sharedInstance()
                do {
                    #if targetEnvironment(simulator)
                        // 麦克风由 Mac 端采集，模拟器本身只播放对方的声音。
                        try session.setCategory(.playback,
                                                mode: .default)
                    #else
                        var options: AVAudioSession.CategoryOptions = [.allowBluetoothHFP]
                        if video {
                            options.insert(.defaultToSpeaker)
                        }
                        try session.setCategory(.playAndRecord,
                                                mode: video ? .videoChat : .voiceChat,
                                                options: options)
                    #endif
                    try session.setActive(true)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    @objc private nonisolated func resumeAfterReset() {
        Task { @MainActor [weak self] in
            guard let self, self.previous != nil else {
                return
            }
            try? await self.activate()
        }
    }

    @available(iOS 27.0, *)
    @objc private nonisolated func resumeIfRecommended(_ notification: Notification) {
        if let context = notification.userInfo?[AVAudioSession.resumptionContextKey] as? AVAudioSession.ResumptionContext,
           context.recommendation == .shouldResume {
            resumeAfterReset()
        }
    }

    @available(iOS, introduced: 16.0, obsoleted: 27.0)
    @objc private nonisolated func interruption(_ notification: Notification) {
        guard let kind = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              AVAudioSession.InterruptionType(rawValue: kind) == .ended,
              let flags = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt,
              AVAudioSession.InterruptionOptions(rawValue: flags).contains(.shouldResume) else {
            return
        }
        resumeAfterReset()
    }

    func stop() {
        guard let previous else {
            return
        }
        self.previous = nil
        NotificationCenter.default.removeObserver(self)
        Self.queue.async {
            let session = AVAudioSession.sharedInstance()
            try? session.setActive(false,
                                   options: .notifyOthersOnDeactivation)
            try? session.setCategory(previous.0,
                                     mode: previous.1,
                                     options: previous.2)
        }
    }
}
