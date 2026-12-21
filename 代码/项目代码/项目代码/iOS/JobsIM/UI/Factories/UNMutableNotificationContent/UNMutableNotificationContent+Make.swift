//
//  UNMutableNotificationContent+Make.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月12日，星期六.
//

import UserNotifications

extension UNMutableNotificationContent {

    static func make(
        title: String,
        body: String,
        userInfo: [AnyHashable: Any]
    ) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.userInfo = userInfo
        return content
    }
}
