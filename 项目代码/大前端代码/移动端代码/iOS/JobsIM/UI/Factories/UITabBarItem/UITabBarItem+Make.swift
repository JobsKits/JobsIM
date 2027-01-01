//
//  UITabBarItem+Make.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

extension UITabBarItem {

    static func make(
        _ title: String,
        symbol: String,
        tag: Int
    ) -> UITabBarItem {
        UITabBarItem(title: title,
                     image: symbol.sysImg,
                     tag: tag)
    }
}
