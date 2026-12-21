//
//  QLPreviewController+Make.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import QuickLook
import JobsSwiftDSL  // 链式配置扩展

extension QLPreviewController {
    @MainActor
    static func make(dataSource: QLPreviewControllerDataSource) -> QLPreviewController {
        return QLPreviewController.jobsMake {
            controller in
            controller.dataSource = dataSource
        }
    }
}
