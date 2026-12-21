//
//  UIColor+Make.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

extension UIColor {

    static func make(hex: UInt32) -> UIColor {
        return UIColor(hex: hex)
    }

    static func make(
        light: UInt32,
        dark: UInt32
    ) -> UIColor {
        return UIColor { traits in
            return UIColor.make(
                hex: traits.userInterfaceStyle == .dark ? dark : light
            )
        }
    }
}
