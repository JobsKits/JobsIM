//
//  FSPopoverView+DSL.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月12日，星期六.
//

import UIKit
import FSPopoverView  // 锚定弹出视图

extension FSPopoverView {

    @discardableResult
    func byDataSource(_ source: FSPopoverViewDataSource?) -> Self {
        dataSource = source
        return self
    }

    @discardableResult
    func byAutosetsArrowDirection(_ enabled: Bool) -> Self {
        autosetsArrowDirection = enabled
        return self
    }

    @discardableResult
    func byArrowDirection(_ direction: FSPopoverView.ArrowDirection) -> Self {
        arrowDirection = direction
        return self
    }

    @discardableResult
    func byArrowSize(_ size: CGSize) -> Self {
        arrowSize = size
        return self
    }

    @discardableResult
    func byShowsArrow(_ visible: Bool) -> Self {
        showsArrow = visible
        return self
    }

    @discardableResult
    func byShowsDimBackground(_ visible: Bool) -> Self {
        showsDimBackground = visible
        return self
    }

    @discardableResult
    func byPopoverCornerRadius(_ radius: CGFloat) -> Self {
        cornerRadius = radius
        return self
    }
}
