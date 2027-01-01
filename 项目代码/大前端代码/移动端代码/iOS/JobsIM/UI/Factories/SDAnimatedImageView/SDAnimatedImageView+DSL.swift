//
//  SDAnimatedImageView+DSL.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月12日，星期六.
//

import SDWebImage  // 图片加载与动图解码

extension SDAnimatedImageView {

    @discardableResult
    func byMaxBufferSize(_ size: UInt) -> Self {
        maxBufferSize = size
        return self
    }
}
