//
//  ConsentDemo.swift
//  JobsRemoteKits
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import ConsentExample  // 与 iOS 共用本机授权逻辑

@main
struct ConsentDemo {
    static func main() {
        precondition(checkConsent(approved: false), "拒绝控制失败")
        precondition(checkConsent(approved: true), "授权、去重或撤销失败")
        print("JobsRemoteKits Swift consent OK")
    }
}
