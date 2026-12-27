//
//  UIContextMenuConfiguration+Make.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit

extension UIContextMenuConfiguration {

    static func make(
        identifier: (any NSCopying)? = nil,
        actions: @escaping UIContextMenuActionProvider
    ) -> UIContextMenuConfiguration {
        return UIContextMenuConfiguration(identifier: identifier,
                                          previewProvider: nil,
                                          actionProvider: actions)
    }
}
