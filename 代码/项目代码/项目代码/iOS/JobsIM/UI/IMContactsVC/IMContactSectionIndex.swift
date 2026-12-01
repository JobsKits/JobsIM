//
//  IMContactSectionIndex.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import AudioToolbox
import JobsContactIndex
import UIKit

@MainActor
enum IMContactSectionIndex {

    static func make(keys: [String], selectedKey: @escaping (Int) -> Void) -> JobsContactIndexView {
        let index = JobsContactIndexView(keys: keys, selectionHandler: selectedKey)
        index.applyAvailableColor(IMUI.green, inactiveColor: IMUI.secondary,
                                  fill: IMUI.greenFill, label: .white)
        index.accessibilityIdentifier = "contacts.index"
        index.accessibilityLabel = IMStrings.text("contactsIndex")
        index.setIndicatorAccessibilityIdentifier("contacts.index.indicator")
        if let file = Bundle.main.url(forResource: "contact-index-tick", withExtension: "wav"),
           let sound = TickSound(file: file) {
            index.setTickHandler {
                AudioServicesPlaySystemSound(sound.id)
            }
        }
        return index
    }

    private final class TickSound {
        let id: SystemSoundID

        init?(file: URL) {
            var sound: SystemSoundID = 0
            guard AudioServicesCreateSystemSoundID(file as CFURL, &sound) == kAudioServicesNoError else {
                return nil
            }
            id = sound
        }

        deinit {
            AudioServicesDisposeSystemSoundID(id)
        }
    }
}
