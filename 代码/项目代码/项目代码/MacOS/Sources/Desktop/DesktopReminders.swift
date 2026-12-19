//
//  DesktopReminders.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import AppKit
import Observation
import UserNotifications

@MainActor
@Observable
final class DesktopReminders {

    private(set) var enabled = false
    private(set) var preview = false
    private(set) var denied = false
    private var scope = ""

    func configure(
        instance: IMBootstrap,
        user: IMUser
    ) {
        scope = "reminders.\(instance.deploymentID).\(instance.restoreEpoch).\(user.id)"
        enabled = UserDefaults.standard.bool(forKey: scope + ".enabled")
        preview = enabled && UserDefaults.standard.bool(forKey: scope + ".preview")
    }

    func enable(_ value: Bool) async throws {
        guard !scope.isEmpty else {
            return
        }
        let current = scope
        if value {
            let approved = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            guard approved, current == scope else {
                denied = true
                return
            }
        } else {
            setPreview(false)
        }
        denied = false
        enabled = value
        UserDefaults.standard.set(value,
                                  forKey: scope + ".enabled")
    }

    func setPreview(_ value: Bool) {
        guard enabled, !scope.isEmpty else {
            return
        }
        preview = value
        UserDefaults.standard.set(value,
                                  forKey: scope + ".preview")
        if !value {
            clear()
        }
    }

    func show(_ message: IMMessage) {
        guard enabled, !NSApp.isActive, !scope.isEmpty else {
            return
        }
        let content = UNMutableNotificationContent.make()
        content.title = "JobsIM"
        let language = UserDefaults.standard.string(forKey: "language") ?? "system"
        let bundle = Bundle.main.path(forResource: language,
                                     ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
        let fallback = bundle.localizedString(forKey: "notificationMessage",
                                              value: nil,
                                              table: nil)
        content.body = preview && !message.text.isEmpty ? String(message.text.prefix(120)) : fallback
        content.sound = .default
        let request = UNNotificationRequest(identifier: message.id,
                                            content: content,
                                            trigger: nil)
        UNUserNotificationCenter.current().add(request,
                                               withCompletionHandler: nil)
    }

    private func clear() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    func stop() {
        if enabled {
            clear()
        }
        enabled = false
        scope = ""
    }
}

private extension UNMutableNotificationContent {

    static func make() -> UNMutableNotificationContent {
        return UNMutableNotificationContent()
    }
}
