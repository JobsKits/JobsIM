//
//  UIContextualAction+Make.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftBaseDefines  // 基础常量与系统工具

extension UIContextualAction {
    @MainActor
    static func makeContactRemoval(_ action: @escaping (@escaping (Bool) -> Void) -> Void)
        -> UIContextualAction
    {
        return UIContextualAction(style: .destructive,
                                  title: IMStrings.text("deleteAction")) {
            _, _, completion in
            action(completion)
        }
    }

    @MainActor
    static func makeContactTrash(_ action: @escaping (@escaping (Bool) -> Void) -> Void) -> UIContextualAction {
        let item = UIContextualAction(style: .destructive,
                                      title: nil) { _, _, completion in
            action(completion)
        }
        let title = IMStrings.text("deleteAction")
        let icon = "trash".sysImg(pointSize: 22,
                                  weight: .semibold)
            .withTintColor(JobsCor.systemRed,
                           renderingMode: .alwaysOriginal)
        icon.accessibilityLabel = title
        item.accessibilityLabel = title
        item.image = icon
        item.backgroundColor = JobsCor.clear
        return item
    }

    @MainActor
    static func makeConversationAction(
        title: String,
        image: UIImage?,
        color: UIColor,
        destructive: Bool = false,
        action: @escaping () -> Void
    ) -> UIContextualAction {
        let item = UIContextualAction(style: destructive ? .destructive : .normal,
                                      title: title) {
            _, _, completion in
            action()
            completion(true)
        }
        item.image = image
        item.backgroundColor = color
        return item
    }
}
