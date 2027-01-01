//
//  IMVerificationCountdown.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月26日，星期六.
//

import UIKit
import JobsByUIKit
import JobsSwiftDSL
import JobsCountdownButton

@MainActor
extension UIButton {
    var imCoolingDown: Bool {
        return jobsCountdownController?.isRunning == true
    }

    func imStartCooldown(
        retryAfter: TimeInterval? = nil,
        onFinish: @escaping @MainActor () -> Void
    ) {
        let seconds = Int(max(1, min(ceil(retryAfter ?? 60), 60)))
        byCountdown { config in
            config.mode = .down(from: seconds)
            config.clickableWhileRunning = false
            config.renderConfiguration = { seconds, base in
                var value = base
                value.attributedTitle = nil
                value.title = "\(seconds)s"
                return value
            }
            config.onFinish = { _, _ in
                Task { @MainActor in
                    onFinish()
                }
            }
        }.countdownStart()
    }
}
