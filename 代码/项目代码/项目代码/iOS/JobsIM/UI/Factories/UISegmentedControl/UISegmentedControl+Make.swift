//
//  UISegmentedControl+Make.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

extension UISegmentedControl {

    static func make(_ values: [String]) -> UISegmentedControl {
        let control = UISegmentedControl(items: values)
        control.selectedSegmentIndex = 0
        return control
    }
}
