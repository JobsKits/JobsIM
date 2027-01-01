//
//  IMConversationFilterDataSource.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import UIKit
import JXSegmentedView  // 分页分段控件

final class IMConversationFilterDataSource: JXSegmentedTitleDataSource {

    private static let reuseIdentifier = "conversationFilter"

    override func registerCellClass(in segmentedView: JXSegmentedView) {
        MainActor.assumeIsolated {
            segmentedView.collectionView.register(IMConversationFilterCell.self,
                                                  forCellWithReuseIdentifier: Self.reuseIdentifier)
        }
    }

    override func segmentedView(
        _ segmentedView: JXSegmentedView,
        cellForItemAt index: Int
    ) -> JXSegmentedBaseCell {
        return MainActor.assumeIsolated {
            let cell = segmentedView.dequeueReusableCell(withReuseIdentifier: Self.reuseIdentifier,
                                                         at: index)
            (cell as? IMConversationFilterCell)?.onActivate = { [weak segmentedView] in
                segmentedView?.selectItemAt(index: index)
            }
            return cell
        }
    }
}
