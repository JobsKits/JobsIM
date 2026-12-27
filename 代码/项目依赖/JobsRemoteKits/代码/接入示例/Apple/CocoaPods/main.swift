//
//  main.swift
//  JobsRemoteKitsExample
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import JobsRemoteKitsExample  // 坐标示例通过本地 Pod 调用原生库

precondition(checkConsent(approved: false),
             "拒绝控制未生效")
precondition(checkConsent(approved: true),
             "授权、去重或撤销失败")
precondition(checkCoordinateMapping(),
             "坐标映射或边界校验失败")
print("JobsRemoteKits CocoaPods consent + mapping OK")
