//
//  CoordinateExample.swift
//  JobsRemoteKitsExample
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import JobsRemoteKits  // 复用原生坐标换算

/// 400 点的视图映射到 800 像素的共享画面，越界输入必须被拒绝。
public func checkCoordinateMapping() -> Bool {
    let point = RemoteSession.pixel(offset: 300,
                                    extent: 400,
                                    pixels: 800)
    let outside = RemoteSession.pixel(offset: 401,
                                      extent: 400,
                                      pixels: 800)
    return point == 600 && outside == nil
}
