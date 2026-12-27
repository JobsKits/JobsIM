//
//  IMChatRecordingRecorder.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月29日，星期日.
//

import AVFoundation

final class IMChatRecordingRecorder: AVAudioRecorder,
                                     @unchecked Sendable {

    private let lock = NSRecursiveLock()
    private let meterQueue = DispatchQueue(label: "JobsIM.ChatRecordingMeter",
                                           qos: .utility)
    private let onSample: @MainActor @Sendable (TimeInterval?, CGFloat) -> Void
    private var ticker: DispatchSourceTimer?

    init(
        url: URL,
        onSample: @escaping @MainActor @Sendable (TimeInterval?, CGFloat) -> Void
    ) throws {
        self.onSample = onSample
        try super.init(url: url,
                       settings: AVAudioRecorder.voiceSettings)
        isMeteringEnabled = true
    }

    override func record() -> Bool {
        lock.lock()
        defer {
            lock.unlock()
        }
        guard super.record() else {
            return false
        }
        if ticker == nil {
            let timer = DispatchSource.makeTimerSource(queue: meterQueue)
            timer.schedule(deadline: .now() + .milliseconds(75),
                           repeating: .milliseconds(75),
                           leeway: .milliseconds(10))
            timer.setEventHandler { [weak self] in
                self?.publishMeter()
            }
            ticker = timer
            timer.resume()
        }
        return true
    }

    override var currentTime: TimeInterval {
        lock.lock()
        defer {
            lock.unlock()
        }
        return super.currentTime
    }

    override func stop() {
        lock.lock()
        defer {
            lock.unlock()
        }
        ticker?.cancel()
        ticker = nil
        super.stop()
    }

    private func publishMeter() {
        // The playback coordinator controls the recorder lifetime on a different queue.
        lock.lock()
        guard ticker != nil else {
            lock.unlock()
            return
        }
        guard isRecording else {
            ticker?.cancel()
            ticker = nil
            lock.unlock()
            Task { @MainActor [onSample] in
                onSample(nil,
                         0)
            }
            return
        }
        updateMeters()
        let seconds = super.currentTime
        let amplitude = CGFloat(min(1,
                                    max(0,
                                        (averagePower(forChannel: 0) + 55) / 55)))
        lock.unlock()
        Task { @MainActor [onSample] in
            onSample(seconds,
                     amplitude)
        }
    }
}
