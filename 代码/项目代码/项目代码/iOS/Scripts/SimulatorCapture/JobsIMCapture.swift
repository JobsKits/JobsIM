//
//  JobsIMCapture.swift
//  JobsIMCapture
//
//  Created by Jobs on 2026年12月17日，星期四.
//

import Foundation
import AVFoundation
import CoreAudio
import CoreImage
import Accelerate
import Darwin

private enum Track: String {
    case audio
    case video

    var media: AVMediaType {
        return self == .audio ? .audio : .video
    }

    var permission: String {
        switch AVCaptureDevice.authorizationStatus(for: media) {
        case .notDetermined:
            return "notDetermined"
        case .restricted:
            return "restricted"
        case .denied:
            return "denied"
        case .authorized:
            return "authorized"
        @unknown default:
            return "unknown"
        }
    }

    // 设备名称和 UID 仅在本进程匹配，探测结果不暴露用户的设备标识。
    func devices() -> [AVCaptureDevice] {
        let types: [AVCaptureDevice.DeviceType] = self == .audio ? [.microphone, .external] : [.builtInWideAngleCamera, .external]
        let all = AVCaptureDevice.DiscoverySession(deviceTypes: types,
                                                   mediaType: media,
                                                   position: .unspecified).devices
        let local = all.filter { device in
            let transport = UInt32(bitPattern: device.transportType)
            return device.isConnected && !device.isSuspended && !device.isContinuityCamera
                && transport != kAudioDeviceTransportTypeContinuityCaptureWired
                && transport != kAudioDeviceTransportTypeContinuityCaptureWireless
        }
        let preferred: AVCaptureDevice?
        if self == .audio {
            let uid = AVCaptureDevice.default(for: .audio)?.uniqueID
            preferred = local.first { $0.uniqueID == uid }
                ?? local.first { UInt32(bitPattern: $0.transportType) == kAudioDeviceTransportTypeBuiltIn }
        } else {
            preferred = local.first { $0.deviceType == .builtInWideAngleCamera && $0.position == .front }
                ?? local.first { $0.deviceType == .builtInWideAngleCamera }
        }
        guard let preferred else {
            return local
        }
        return [preferred] + local.filter { $0.uniqueID != preferred.uniqueID }
    }

    func probe() -> [String: Any] {
        let available = devices()
        return ["authorization": permission, "available": available.count]
    }
}

private enum CaptureFailure: Error {
    case format
    case conversion
    case device
}

// 转换器跨缓冲区保留滤波状态。当前 Mac 架构的原生有符号整型为小端。
private final class PCM {
    private let converter: AVAudioConverter
    private let output: AVAudioPCMBuffer

    init(
        source: AVAudioFormat,
        capacity: AVAudioFrameCount
    ) throws {
        guard (8_000...384_000).contains(source.sampleRate), (1...32).contains(source.channelCount),
              let format = AVAudioFormat(commonFormat: .pcmFormatInt16,
                                         sampleRate: 24_000,
                                         channels: 1,
                                         interleaved: true),
              let converter = AVAudioConverter(from: source,
                                               to: format),
              let output = AVAudioPCMBuffer(pcmFormat: format,
                                            frameCapacity: AVAudioFrameCount(ceil(Double(capacity) * 24_000 / source.sampleRate)) + 128) else {
            throw CaptureFailure.format
        }
        converter.primeMethod = .none
        if source.channelCount > 2 {
            converter.channelMap = [0]
        } else {
            converter.downmix = source.channelCount == 2
        }
        self.converter = converter
        self.output = output
    }

    func convert(_ input: AVAudioPCMBuffer) throws -> Data {
        output.frameLength = 0
        var consumed = false
        var error: NSError?
        let status = converter.convert(to: output,
                                       error: &error) { _, state in
            if consumed {
                state.pointee = .noDataNow
                return nil
            }
            consumed = true
            state.pointee = .haveData
            return input
        }
        guard status != .error, error == nil, let samples = output.int16ChannelData?[0] else {
            throw CaptureFailure.conversion
        }
        return Data(bytes: samples,
                    count: Int(output.frameLength) * MemoryLayout<Int16>.size)
    }

    static func selfTest() throws {
        for rate in [44_100, 48_000] {
            let frames = AVAudioFrameCount(rate / 100)
            guard let format = AVAudioFormat(standardFormatWithSampleRate: Double(rate),
                                             channels: rate == 44_100 ? 2 : 1),
                  let buffer = AVAudioPCMBuffer(pcmFormat: format,
                                                frameCapacity: frames),
                  let channels = buffer.floatChannelData else {
                throw CaptureFailure.format
            }
            let pcm = try PCM(source: format,
                              capacity: frames)
            buffer.frameLength = frames
            var bytes = Data()
            for n in 0..<100 {
                for index in 0..<Int(frames) {
                    let t = Double(n * Int(frames) + index) / Double(rate)
                    for channel in 0..<Int(format.channelCount) {
                        channels[channel][index] = Float(0.5 * sin(2 * .pi * 440 * t))
                    }
                }
                bytes.append(try pcm.convert(buffer))
            }
            let samples = bytes.withUnsafeBytes { raw in
                raw.bindMemory(to: Int16.self).map { Int16(littleEndian: $0) }
            }
            let crossings = zip(samples, samples.dropFirst()).filter { $0 <= 0 && $1 > 0 }.count
            guard abs(samples.count - 24_000) < 64, abs(crossings - 440) <= 2,
                  (15_000...18_000).contains(samples.max() ?? 0),
                  (-18_000 ... -15_000).contains(samples.min() ?? 0) else {
                throw CaptureFailure.conversion
            }
        }
    }
}

// 每一路通话独立跟踪峰值。使用已组好的 20 ms 帧，在采集线程之外处理。
private final class FeedbackControl {
    private struct Peak {
        let hertz: Double
        let share: Double
    }

    private struct Notch {
        // 半功率带宽约 76 Hz。中心频率跟随实际峰值，滤波状态跨帧保留。
        private static let radius = exp(-Double.pi * 76 / 24_000)
        private var x1 = 0.0, x2 = 0.0
        private var y1 = 0.0, y2 = 0.0
        private var mix = 0.0
        private var hits = 0
        private var missed = 0
        private var engaged = false
        private var hertz: Double
        private(set) var ringing = false

        init(_ peak: Peak) {
            hertz = peak.hertz
        }

        func matches(_ peak: Peak) -> Bool {
            return abs(peak.hertz - hertz) <= (engaged ? 12 : 5)
        }

        var expired: Bool {
            return mix == 0 && missed > (hits >= 3 ? 10 : 0)
        }

        mutating func apply(
            _ peak: Peak?,
            samples: inout [Double]
        ) {
            if let peak {
                hertz += 0.8 * (peak.hertz - hertz)
                hits += 1
                missed = 0
                // 强烈单音确认更快，接近人声频带时要求更长的稳定时间。
                let needed = hertz < 1_000 ? 7 : (peak.share > 0.65 ? 3 : 6)
                engaged = engaged || hits >= needed
                ringing = engaged && peak.share > 0.7
            } else {
                missed += 1
                ringing = false
            }
            let cosine = 2 * cos(2 * Double.pi * hertz / 24_000)
            let r = Self.radius
            // 保持 300 ms，随后淡出，避免短暂消声后立即再起振。
            let step = engaged && missed <= 15 ? 1.0 / 120 : -1.0 / 1_200
            for i in samples.indices {
                let x = samples[i]
                let y = r * (x - cosine * x1 + x2 + cosine * y1 - r * y2)
                x2 = x1
                x1 = x
                y2 = y1
                y1 = y
                mix = min(1, max(0, mix + step))
                samples[i] = x + mix * (y - x)
            }
        }
    }

    private static let frames = 480
    private static let bins = 1_024
    private static let window = (0..<frames).map { i in
        return 0.5 - 0.5 * cos(2 * Double.pi * Double(i) / Double(frames))
    }
    private let transform: vDSP.DiscreteFourierTransform<Double>
    private let zeros = [Double](repeating: 0, count: bins)
    private var input = [Double](repeating: 0, count: bins)
    private var real = [Double](repeating: 0, count: bins)
    private var imaginary = [Double](repeating: 0, count: bins)
    private var power = [Double](repeating: 0, count: bins / 2)
    private var samples = [Double](repeating: 0, count: frames)
    private var notches: [Notch] = []
    private var gain = 1.0
    private var hold = 0
    private var attenuation = 1.0

    init() throws {
        transform = try vDSP.DiscreteFourierTransform(count: Self.bins,
                                                       direction: .forward,
                                                       transformType: .complexComplex,
                                                       ofType: Double.self)
    }

    func process(_ packet: Data) -> Data {
        guard packet.count == Self.frames * MemoryLayout<Int16>.size else {
            return packet
        }
        var result = packet
        result.withUnsafeMutableBytes { raw in
            let pcm = raw.bindMemory(to: Int16.self)
            for i in samples.indices {
                samples[i] = Double(Int16(littleEndian: pcm[i]))
            }
            var peaks = detect()
            for i in notches.indices {
                let match = peaks.firstIndex { notches[i].matches($0) }
                notches[i].apply(match.map { peaks.remove(at: $0) },
                                 samples: &samples)
            }
            notches.removeAll { $0.expired }
            for peak in peaks where notches.count < 4 {
                var notch = Notch(peak)
                notch.apply(peak,
                            samples: &samples)
                notches.append(notch)
            }

            // 手机外放不在 Mac 系统回声消除的参考信号里。强窄带声持续时
            // 暂时降低整个上行增益，防止新频率在陷波两侧反复起振。
            hold = notches.contains(where: \.ringing) ? 22 : max(0, hold - 1)
            let maximum = samples.reduce(1.0) { max($0, abs($1)) }
            gain = min(1, gain + 0.04, 24_576 / maximum)
            for i in samples.indices {
                attenuation = hold > 0 ? max(0.25, attenuation - 1.0 / 240) : min(1, attenuation + 1.0 / 24_000)
                pcm[i] = Int16((gain * attenuation * samples[i]).rounded()).littleEndian
            }
        }
        return result
    }

    private func detect() -> [Peak] {
        var energy = 0.0
        for i in samples.indices {
            input[i] = samples[i] * Self.window[i]
            energy += input[i] * input[i]
        }
        // 低于约 -44 dBFS 的底噪不建立新的陷波。
        guard energy > 0.375 * Double(Self.frames) * 200 * 200 else {
            return []
        }
        transform.transform(inputReal: input,
                            inputImaginary: zeros,
                            outputReal: &real,
                            outputImaginary: &imaginary)
        for i in power.indices {
            power[i] = real[i] * real[i] + imaginary[i] * imaginary[i]
        }
        var peaks: [Peak] = []
        for i in 16..<(power.count - 4) {
            // 汉宁窗下估算单音占整帧的能量比，排除宽带摩擦音及不孤立的峰。
            let share = 3 * power[i] / (Double(Self.frames) * energy)
            guard share > 0.16, power[i] > power[i - 1], power[i] >= power[i + 1],
                  max(power[i - 4], power[i + 4]) < power[i] * 0.08 else {
                continue
            }
            let hz = frequency(i)
            guard hz >= 1_000 || share > (hz < 600 ? 0.8 : 0.45) else {
                continue
            }
            if share < 0.55, isHarmonic(hz,
                                        power: power[i]) {
                continue
            }
            peaks.append(Peak(hertz: hz,
                              share: share))
        }
        return Array(peaks.sorted { $0.share > $1.share }.prefix(2))
    }

    private func frequency(_ i: Int) -> Double {
        // 对数谱抛物线插值，避免中心频率被取整到最近的频点。
        let left = log(max(1, power[i - 1]))
        let center = log(max(1, power[i]))
        let right = log(max(1, power[i + 1]))
        let curvature = left - 2 * center + right
        let offset = curvature < -1e-8 ? 0.5 * (left - right) / curvature : 0
        return (Double(i) + offset) * 24_000 / Double(Self.bins)
    }

    private func isHarmonic(
        _ hz: Double,
        power level: Double
    ) -> Bool {
        for i in 3...20 where power[i] > level * 0.10 && power[i] > power[i - 1] && power[i] >= power[i + 1] {
            let pitch = frequency(i)
            let order = (hz / pitch).rounded()
            if order >= 2, abs(hz - order * pitch) < 18 {
                return true
            }
        }
        return false
    }

    static func selfTest() throws {
        let control = try FeedbackControl()
        var interference = 0.0
        var residual = 0.0
        for frame in 0..<72 {
            var packet = [Int16]()
            var reference = [Int16]()
            for i in 0..<frames {
                let t = Double(frame * frames + i) / 24_000
                let phase = 2 * Double.pi * t
                // 模拟基频和元音谐波，混入一路缓慢漂移和一路稳定的啸叫。
                let voice = sin(205 * phase) + 0.75 * sin(410 * phase)
                    + 0.8 * sin(1_230 * phase) + 0.5 * sin(2_050 * phase)
                let speech = frame < 10 ? 6_000 * voice : (frame < 45 ? 2_000 * voice : 0)
                let whistle = sin((2_761.7 + 35 * t) * phase) + sin(5_147.2 * phase)
                let noise = (10..<45).contains(frame) || frame >= 70 ? 8_000 * whistle : 0
                packet.append(Int16((speech + noise).rounded()).littleEndian)
                reference.append(Int16(speech.rounded()))
                if (20..<45).contains(frame) {
                    interference += noise * noise
                }
            }
            let bytes = packet.withUnsafeBytes { Data($0) }
            let filtered = control.process(bytes)
            // 纯人声谐波、短促提示音和释放后的开头应保留原样。
            if frame < 12 || frame >= 70 {
                guard bytes == filtered else {
                    throw CaptureFailure.conversion
                }
            }
            if (20..<45).contains(frame) {
                filtered.withUnsafeBytes { raw in
                    for (sample, target) in zip(raw.bindMemory(to: Int16.self), reference) {
                        let difference = Double(Int16(littleEndian: sample)) - Double(target)
                        residual += difference * difference
                    }
                }
            }
        }
        // 包括人声失真在内的总残差，至少比原始干扰低 20 dB。
        guard residual < interference * 0.01 else {
            throw CaptureFailure.conversion
        }
        try testSpeakerFeedback(hertz: 487.5)
        try testSpeakerFeedback(hertz: 2_417)
    }

    // 模拟手机外放经空气返回 Mac 麦克风。仅在共振频带增益大于一，
    // 开头注入短音，之后全部来自 160 ms 前的实际输出。
    private static func testSpeakerFeedback(hertz: Double) throws {
        let control = try FeedbackControl()
        let delay = 8
        let angle = 2 * Double.pi * hertz / 24_000
        let alpha = sin(angle) / 20
        var x1 = 0.0, x2 = 0.0
        var y1 = 0.0, y2 = 0.0
        var loop = Array(repeating: Array(repeating: Int16(0),
                                          count: frames),
                         count: delay)
        var latePeak = 0
        for frame in 0..<180 {
            let slot = frame % delay
            var input = loop[slot]
            for i in input.indices {
                let source = frame < 4 ? 1_600 * sin(angle * Double(frame * frames + i)) : 0
                let x = Double(input[i])
                let y = (alpha * (x - x2) + 2 * cos(angle) * y1 - (1 - alpha) * y2) / (1 + alpha)
                x2 = x1
                x1 = x
                y2 = y1
                y1 = y
                let sample = source + 1.42 * y
                input[i] = Int16(clamping: Int(sample.rounded()))
            }
            let packet = input.withUnsafeBytes { Data($0) }
            loop[slot] = control.process(packet).withUnsafeBytes { raw in
                return Array(raw.bindMemory(to: Int16.self))
            }
            if frame >= 80 {
                for sample in loop[slot] {
                    latePeak = max(latePeak, abs(Int(sample)))
                }
            }
        }
        guard latePeak < 400 else {
            throw CaptureFailure.conversion
        }
    }
}

// 音频回调只把一段输入复制进空闲槽。转换、编码和写管道由串行队列完成。
private final class AudioInput: @unchecked Sendable {
    private let slots: [AVAudioPCMBuffer]
    private let free: DispatchSemaphore
    private var index = 0
    private var reader = 0
    private let available: DispatchSourceUserDataAdd
    private let pcm: PCM
    private let feedback: FeedbackControl
    private var pending = Data()
    private weak var capture: Capture?

    init(
        format: AVAudioFormat,
        capture: Capture
    ) throws {
        let capacity: AVAudioFrameCount = 8192
        pcm = try PCM(source: format,
                      capacity: capacity)
        feedback = try FeedbackControl()
        slots = try (0..<8).map { _ in
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format,
                                                frameCapacity: capacity) else {
                throw CaptureFailure.format
            }
            return buffer
        }
        free = DispatchSemaphore(value: slots.count)
        self.capture = capture
        available = DispatchSource.makeUserDataAddSource(queue: capture.queue)
        available.setEventHandler { [weak self] in
            self?.drain()
        }
        available.resume()
    }

    func copy(
        _ source: UnsafePointer<AudioBufferList>,
        frames: AVAudioFrameCount
    ) -> OSStatus {
        guard frames > 0, let capture, free.wait(timeout: .now()) == .success else {
            return noErr
        }
        let slot = index
        let buffer = slots[slot]
        let incoming = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: source))
        guard frames <= buffer.frameCapacity else {
            free.signal()
            capture.interrupt()
            return kAudio_ParamError
        }
        // mutableAudioBufferList 在取值时才刷新字节数，必须先更新当前帧长。
        buffer.frameLength = frames
        let target = UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList)
        guard incoming.count == target.count else {
            free.signal()
            capture.interrupt()
            return kAudio_ParamError
        }
        for i in incoming.indices {
            guard let from = incoming[i].mData, let to = target[i].mData,
                  incoming[i].mDataByteSize >= target[i].mDataByteSize else {
                free.signal()
                capture.interrupt()
                return kAudio_ParamError
            }
            memcpy(to,
                   from,
                   Int(target[i].mDataByteSize))
        }
        index = (index + 1) % slots.count
        available.add(data: 1)
        return noErr
    }

    private func drain() {
        guard let capture else {
            return
        }
        for _ in 0..<available.data {
            defer {
                reader = (reader + 1) % slots.count
                free.signal()
            }
            do {
                pending.append(try pcm.convert(slots[reader]))
                // 24 kHz × 20 ms × 两字节。
                while pending.count >= 960 {
                    capture.emit(feedback.process(pending.prefix(960)),
                                 track: .audio)
                    pending.removeFirst(960)
                }
            } catch {
                capture.finish("audio_conversion_failed")
            }
        }
    }
}

private final class Capture: NSObject,
                             AVCaptureVideoDataOutputSampleBufferDelegate,
                             @unchecked Sendable {
    let queue = DispatchQueue(label: "JobsIMCapture.media",
                              qos: .userInitiated,
                              autoreleaseFrequency: .workItem)
    private let tracks: [Track]
    private let encoding = DispatchQueue(label: "JobsIMCapture.jpeg",
                                         qos: .userInitiated,
                                         autoreleaseFrequency: .workItem)
    private let videoSlot = DispatchSemaphore(value: 1)
    private var observers: [NSObjectProtocol] = []
    private var engine: AVAudioEngine?
    private var camera: AVCaptureSession?
    private lazy var context = CIContext(options: [.cacheIntermediates: false])
    private lazy var color = CGColorSpaceCreateDeviceRGB()
    private var lastTime = -Double.infinity
    private var lastPacket: [Track: ContinuousClock.Instant] = [:]
    private var initial: [Track: Data] = [:]
    private var ready = false
    private var watchdog: DispatchSourceTimer?

    init(track: Track) {
        tracks = track == .audio ? [.audio] : [.audio, .video]
    }

    func run(pipeTest: Bool = false) -> Never {
        if pipeTest {
            sendFixture()
        } else {
            var input = pollfd(fd: STDIN_FILENO,
                               events: Int16(POLLIN),
                               revents: 0)
            var first: UInt8 = 0
            if poll(&input, 1, 0) > 0, Darwin.read(STDIN_FILENO, &first, 1) <= 0 {
                exit(0)
            }
        }
        // 主进程关闭写端后，哪怕授权弹窗尚未返回也立即退出。
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            var byte: UInt8 = 0
            while true {
                let count = Darwin.read(STDIN_FILENO, &byte, 1)
                if count == 0 || (count < 0 && errno != EINTR) {
                    // 设备驱动可能阻塞启动或关闭。父进程已挂断时不保留孤立的采集进程。
                    DispatchQueue.global().asyncAfter(deadline: .now() + 1) {
                        _exit(0)
                    }
                    queue.async {
                        self.finish(nil)
                    }
                    return
                }
            }
        }
        if !pipeTest {
            queue.async {
                self.authorize(.audio)
            }
        }
        dispatchMain()
    }

    private func authorize(_ track: Track) {
        let key = track == .audio ? "NSMicrophoneUsageDescription" : "NSCameraUsageDescription"
        guard let usage = Bundle.main.object(forInfoDictionaryKey: key) as? String, !usage.isEmpty else {
            finish("usage_description_missing")
        }
        switch AVCaptureDevice.authorizationStatus(for: track.media) {
        case .authorized:
            authorized(track)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: track.media) { granted in
                self.queue.async {
                    guard granted else {
                        self.finish(track.rawValue + "_permission_denied")
                    }
                    self.authorized(track)
                }
            }
        default:
            finish(track.rawValue + "_permission_denied")
        }
    }

    private func authorized(_ track: Track) {
        if track == .audio, tracks.contains(.video) {
            authorize(.video)
            return
        }
        // 视频通话两项权限全部通过才打开设备，摄像头启动时不积压声音。
        var devices: [Track: AVCaptureDevice] = [:]
        for kind in tracks.reversed() {
            guard let device = kind.devices().first else {
                finish(kind.rawValue + "_unavailable")
            }
            devices[kind] = device
            observe(AVCaptureDevice.wasDisconnectedNotification,
                    object: device)
        }
        for kind in tracks.reversed() {
            guard let device = devices[kind] else {
                finish(kind.rawValue + "_unavailable")
            }
            do {
                if kind == .audio {
                    try openAudio(device)
                } else {
                    try openVideo(device)
                }
            } catch {
                finish(kind.rawValue + "_open_failed")
            }
        }
        let opened = ContinuousClock.now
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 1,
                       repeating: 1)
        timer.setEventHandler { [weak self] in
            guard let self else {
                return
            }
            for (kind, device) in devices {
                let packet = self.lastPacket[kind]
                let expiry: Duration = packet == nil ? .seconds(8) : .seconds(4)
                if (packet ?? opened).duration(to: .now) >= expiry
                    || !device.isConnected || device.isSuspended || kind.permission != "authorized" {
                    self.finish(kind.rawValue + "_interrupted")
                }
            }
        }
        watchdog = timer
        timer.resume()
    }

    private func openAudio(_ device: AVCaptureDevice) throws {
        let engine = AVAudioEngine()
        let input = engine.inputNode
        if AVCaptureDevice.default(for: .audio)?.uniqueID == device.uniqueID {
            // 路由支持时消除扬声器回声，尽量不压低其他进程播放的通话声音。
            try? input.setVoiceProcessingEnabled(true)
            if input.isVoiceProcessingEnabled {
                // 保留系统回声消除，避免自动增益把另一台设备的扬声器回声持续抬高。
                input.isVoiceProcessingAGCEnabled = false
                input.voiceProcessingOtherAudioDuckingConfiguration = .init(enableAdvancedDucking: false,
                                                                            duckingLevel: .min)
            }
        } else {
            // 默认麦克风是连续互通设备时，只切换当前引擎的输入。
            var query = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyTranslateUIDToDevice,
                                                   mScope: kAudioObjectPropertyScopeGlobal,
                                                   mElement: kAudioObjectPropertyElementMain)
            var uid = device.uniqueID as CFString
            var id = AudioDeviceID(kAudioObjectUnknown)
            var size = UInt32(MemoryLayout.size(ofValue: id))
            let status = withUnsafePointer(to: &uid) { pointer in
                AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject),
                                           &query,
                                           UInt32(MemoryLayout<CFString>.size),
                                           pointer,
                                           &size,
                                           &id)
            }
            guard status == noErr, id != kAudioObjectUnknown else {
                throw CaptureFailure.device
            }
            try input.auAudioUnit.setDeviceID(id)
        }
        let format = input.outputFormat(forBus: 0)
        let source = try AudioInput(format: format,
                                    capture: self)
        let sink = AVAudioSinkNode { _, frames, list in
            return source.copy(list,
                               frames: frames)
        }
        engine.attach(sink)
        engine.connect(input,
                       to: sink,
                       format: format)
        self.engine = engine
        engine.prepare()
        try engine.start()
        observe(.AVAudioEngineConfigurationChange,
                object: engine)
    }

    private func openVideo(_ device: AVCaptureDevice) throws {
        let session = AVCaptureSession()
        let input = try AVCaptureDeviceInput(device: device)
        let output = AVCaptureVideoDataOutput()
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self,
                                       queue: encoding)
        guard session.canAddInput(input) else {
            throw CaptureFailure.device
        }
        session.addInput(input)
        if session.canSetSessionPreset(.vga640x480) {
            session.sessionPreset = .vga640x480
        } else if session.canSetSessionPreset(.medium) {
            session.sessionPreset = .medium
        }
        guard session.canAddOutput(output) else {
            throw CaptureFailure.device
        }
        session.addOutput(output)
        if let connection = output.connection(with: .video) {
            let rotation = AVCaptureDevice.RotationCoordinator(device: device,
                                                               previewLayer: nil)
            let angle = rotation.videoRotationAngleForHorizonLevelCapture
            if connection.isVideoRotationAngleSupported(angle) {
                connection.videoRotationAngle = angle
            }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = false
            }
        }
        camera = session
        for name in [AVCaptureSession.runtimeErrorNotification, AVCaptureSession.wasInterruptedNotification,
                     AVCaptureSession.didStopRunningNotification] {
            observe(name,
                    object: session)
        }
        session.startRunning()
        guard session.isRunning else {
            throw CaptureFailure.device
        }
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let now = sampleBuffer.presentationTimeStamp.seconds
        guard now - lastTime >= 0.062, let pixels = sampleBuffer.imageBuffer,
              videoSlot.wait(timeout: .now()) == .success else {
            return
        }
        lastTime = now
        let image = CIImage(cvPixelBuffer: pixels)
        let scale = min(1, 640 / max(image.extent.width, image.extent.height))
        let scaled = image.transformed(by: CGAffineTransform(scaleX: scale,
                                                            y: scale))
        guard let jpeg = context.jpegRepresentation(of: scaled,
                                                    colorSpace: color,
                                                    options: [CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.68]) else {
            videoSlot.signal()
            interrupt()
            return
        }
        queue.async {
            self.emit(jpeg,
                      track: .video)
            self.videoSlot.signal()
        }
    }

    private func observe(
        _ name: Notification.Name,
        object: AnyObject
    ) {
        let observer = NotificationCenter.default.addObserver(forName: name,
                                                              object: object,
                                                              queue: nil) { [weak self] _ in
            self?.interrupt()
        }
        observers.append(observer)
    }

    func interrupt() {
        queue.async {
            self.finish("device_interrupted")
        }
    }

    func emit(
        _ bytes: Data,
        track: Track
    ) {
        lastPacket[track] = .now
        if ready {
            line("{\"\(track.rawValue)\":\"\(bytes.base64EncodedString())\"}")
            return
        }
        initial[track] = bytes
        guard initial.count == tracks.count else {
            return
        }
        ready = true
        line(#"{"ok":true}"#)
        for kind in tracks {
            if let packet = initial.removeValue(forKey: kind) {
                line("{\"\(kind.rawValue)\":\"\(packet.base64EncodedString())\"}")
            }
        }
    }

    // 仅供独立测试入口检查管道和解码，不查询或请求设备权限。
    private func sendFixture() {
        let samples = (0..<480).map { n in
            Int16(8192 * sin(2 * .pi * 400 * Double(n) / 24_000)).littleEndian
        }
        let image = CIImage(color: .blue).cropped(to: CGRect(x: 0,
                                                              y: 0,
                                                              width: 640,
                                                              height: 480))
        guard let jpg = context.jpegRepresentation(of: image,
                                                   colorSpace: color) else {
            finish("fixture_failed")
        }
        let data = samples.withUnsafeBytes { Data($0) }
        emit(data,
             track: .audio)
        let audioOnly = !tracks.contains(.video)
        if !audioOnly {
            emit(jpg,
                 track: .video)
        }
        #if JOBS_IM_CAPTURE_BROKER
            // 让隔离模拟器可以在协商结束后测量音轨频率和画面像素。
            if socketOutput {
                let timer = DispatchSource.makeTimerSource(queue: queue)
                timer.schedule(deadline: .now() + .milliseconds(20),
                               repeating: .milliseconds(20))
                var tick = 0
                timer.setEventHandler { [weak self] in
                    tick += 1
                    if tick > (audioOnly ? 4500 : 500) {
                        self?.finish(nil)
                        return
                    }
                    self?.emit(data,
                               track: .audio)
                    if !audioOnly, tick.isMultiple(of: 5) {
                        self?.emit(jpg,
                                   track: .video)
                    }
                }
                watchdog = timer
                timer.resume()
            }
        #endif
    }

    func finish(_ error: String?) -> Never {
        watchdog?.cancel()
        observers.forEach(NotificationCenter.default.removeObserver)
        engine?.stop()
        camera?.stopRunning()
        if let error {
            line("{\"error\":\"\(error)\"}")
        }
        exit(error == nil ? 0 : 1)
    }
}

private let socketOutput: Bool = {
    var info = stat()
    guard fstat(STDOUT_FILENO, &info) == 0, (info.st_mode & S_IFMT) == S_IFSOCK else {
        return false
    }
    var timeout = timeval(tv_sec: 0,
                          tv_usec: 100_000)
    guard setsockopt(STDOUT_FILENO,
                     SOL_SOCKET,
                     SO_SNDTIMEO,
                     &timeout,
                     socklen_t(MemoryLayout<timeval>.size)) == 0 else {
        exit(1)
    }
    return true
}()

private func line(_ text: String) {
    // 管道无人消费时限制等待时间，避免关停与设备中断被堵在写操作之后。
    let deadline = ContinuousClock.now.advanced(by: .milliseconds(750))
    Data((text + "\n").utf8).withUnsafeBytes { bytes in
        guard let base = bytes.baseAddress else {
            exit(1)
        }
        var offset = 0
        while offset < bytes.count {
            // 同一套接字还用于阻塞读取 stdin，非阻塞只作用于本次写入。
            let cursor = base.advanced(by: offset)
            let remaining = bytes.count - offset
            let count = socketOutput
                ? Darwin.send(STDOUT_FILENO, cursor, remaining, MSG_DONTWAIT)
                : Darwin.write(STDOUT_FILENO, cursor, remaining)
            if count > 0 {
                offset += count
                continue
            }
            guard count < 0, errno == EINTR || errno == EAGAIN, ContinuousClock.now < deadline else {
                exit(1)
            }
            var output = pollfd(fd: STDOUT_FILENO,
                                events: Int16(POLLOUT),
                                revents: 0)
            _ = poll(&output, 1, 25)
        }
    }
}

@main
private enum JobsIMCapture {
    static func main() {
        signal(SIGPIPE, SIG_IGN)
        #if JOBS_IM_CAPTURE_BROKER
            if CommandLine.arguments.count == 1 || CommandLine.arguments.dropFirst().elementsEqual(["--serve"]) {
                SimulatorBroker.run()
            }
        #endif
        var info = stat()
        if fstat(STDOUT_FILENO, &info) == 0, (info.st_mode & S_IFMT) == S_IFIFO {
            let flags = fcntl(STDOUT_FILENO, F_GETFL)
            guard flags >= 0, fcntl(STDOUT_FILENO, F_SETFL, flags | O_NONBLOCK) == 0 else {
                exit(1)
            }
        }
        guard CommandLine.arguments.count == 2 else {
            line(#"{"error":"invalid_arguments"}"#)
            exit(2)
        }
        let mode = CommandLine.arguments[1]
        switch mode {
        case "--probe":
            let result = ["audio": Track.audio.probe(), "video": Track.video.probe()]
            guard let json = try? JSONSerialization.data(withJSONObject: result,
                                                         options: .sortedKeys) else {
                line(#"{"error":"probe_failed"}"#)
                exit(1)
            }
            line(String(decoding: json,
                        as: UTF8.self))
        case "--pipe-test-audio":
            Capture(track: .audio).run(pipeTest: true)
        case "--pipe-test":
            Capture(track: .video).run(pipeTest: true)
        case "--self-test":
            do {
                try PCM.selfTest()
                try FeedbackControl.selfTest()
                line(#"{"ok":true,"sampleRate":24000,"channels":1,"format":"s16le"}"#)
            } catch {
                line(#"{"error":"pcm_self_test_failed"}"#)
                exit(1)
            }
        default:
            guard let track = Track(rawValue: mode) else {
                line(#"{"error":"invalid_arguments"}"#)
                exit(2)
            }
            Capture(track: track).run()
        }
    }
}
