//
//  IMConversationFilterCell.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import UIKit
import JXSegmentedView  // 分页分段控件

final class IMConversationFilterCell: JXSegmentedTitleCell {

    var onActivate: (() -> Void)?

    override func reloadData(
        itemModel: JXSegmentedBaseItemModel,
        selectedType: JXSegmentedViewItemSelectedType
    ) {
        super.reloadData(itemModel: itemModel,
                         selectedType: selectedType)
        isAccessibilityElement = true
        titleLabel.isAccessibilityElement = false
        accessibilityIdentifier = "messages.filter.\(itemModel.index)"
        accessibilityLabel = (itemModel as? JXSegmentedTitleItemModel)?.title
        accessibilityTraits = itemModel.isSelected ? [.button, .selected] : .button
    }

    override func accessibilityActivate() -> Bool {
        guard let onActivate else {
            return super.accessibilityActivate()
        }
        onActivate()
        return true
    }
}
