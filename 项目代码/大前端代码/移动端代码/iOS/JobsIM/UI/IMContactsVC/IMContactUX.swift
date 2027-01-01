//
//  IMContactUX.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
enum IMContactUX {

    static func confirmRemoval(
        on controller: IMBaseVC,
        action: @escaping () -> Void
    ) {
        let alert = UIAlertController.make(title: IMStrings.text("removeContact"),
                                           message: IMStrings.text("removeContactWarning"),
                                           style: .alert)
        alert.addAction(
            UIAlertAction.make(IMStrings.text("deleteAction"),
                               style: .destructive) {
                action()
            })
        // Both buttons use explicit order; UIKit's cancel style would move the safe action to the left.
        alert.addAction(
            UIAlertAction.make(IMStrings.text("accidentalSwipe")) {
            })
        IMUI.presentDialog(alert,
                           on: controller)
    }
}
