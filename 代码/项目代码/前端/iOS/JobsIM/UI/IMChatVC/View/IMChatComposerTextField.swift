//
//  IMChatComposerTextField.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import UIKit

@MainActor
final class IMChatComposerTextField: UITextField {
    private let onShake: () -> Bool

    init(onShake: @escaping () -> Bool) {
        self.onShake = onShake
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion != .motionShake || !onShake() {
            super.motionEnded(motion, with: event)
        }
    }
}
