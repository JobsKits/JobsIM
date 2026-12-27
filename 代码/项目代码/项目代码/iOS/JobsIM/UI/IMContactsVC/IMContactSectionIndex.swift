//
//  IMContactSectionIndex.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import Foundation
import AudioToolbox
import JobsSwiftDSL  // 链式配置扩展

@MainActor
enum IMContactSectionIndex {

    static func make(
        keys: [String],
        selectedKey: @escaping (Int) -> Void
    ) -> IMContactIndexView {
        let sound = Bundle.main.url(forResource: "contact-index-tick",
                                    withExtension: "wav")
            .flatMap {
                TickSound(file: $0)
            }
        return IMContactIndexView(keys: keys,
                                  selectionHandler: selectedKey) {
            if let sound {
                AudioServicesPlaySystemSound(sound.id)
            }
        }
        .byAccessibilityIdentifier("contacts.index")
            .byAccessibilityLabel(IMStrings.text("contactsIndex"))
    }

    private final class TickSound {

        let id: SystemSoundID

        init?(file: URL) {
            var sound: SystemSoundID = 0
            guard AudioServicesCreateSystemSoundID(file as CFURL,
                                                   &sound) == kAudioServicesNoError else {
                return nil
            }
            id = sound
        }

        deinit {
            AudioServicesDisposeSystemSoundID(id)
        }
    }
}
