//
//  IMNavigationBar.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月25日，星期五.
//

import UIKit
import GKNavigationBarSwift  // 自定义导航栏

@available(iOS 27.1, *)
final class IMNavigationBar: GKNavigationBar {

    override var frame: CGRect {
        get {
            return super.frame
        }
        set {
            var proposed = newValue
            // GK 取四边最大安全距离。系统侧栏的宽度不能再计入顶部，写入前校正以免反复布局。
            if let host = superview,
               host.traitCollection.verticalBarEdge != .unspecified,
               !gk_nonFullScreen {
                proposed.size.height = max(host.safeAreaInsets.top,
                                           8) + UIDevice.navBarHeight()
            }
            super.frame = proposed
        }
    }
}
