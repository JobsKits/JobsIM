//
//  AVAudioRecorder+Make.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import AVFoundation

extension AVAudioRecorder {

    static func make(url: URL) throws -> AVAudioRecorder {
        return try AVAudioRecorder(url: url,
                                   settings: voiceSettings)
    }

    static var voiceSettings: [String: Any] {
        return [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]
    }
}
