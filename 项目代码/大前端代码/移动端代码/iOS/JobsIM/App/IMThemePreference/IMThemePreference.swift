//
//  IMThemePreference.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月12日，星期六.
//

import UIKit
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
enum IMThemePreference: String {

    case system, light, dark

    static let didChange = Notification.Name("JobsIM.themePreferenceDidChange")
    private static let defaultsKey = "theme"

    static var current: Self {
        let saved = UserDefaults.standard.string(forKey: defaultsKey)
        return saved.flatMap(Self.init(rawValue:)) ?? .system
    }

    /// 共享组件只有在主包声明可用模式后，才会随选择刷新已绑定的颜色。
    static func configureSharedComponents() {
        do {
            try JobsThemeCenter.shared.configure(resource: "IMThemeModes")
        } catch {
            assertionFailure("JobsIM theme configuration: \(error)")
        }
    }

    var next: Self {
        switch self {
        /// 从跟随系统进入白天模式。
        case .system:
            return .light
        /// 白天切换为黑夜。
        case .light:
            return .dark
        /// 完成循环，恢复跟随系统。
        case .dark:
            return .system
        }
    }

    func select() {
        guard self != Self.current else {
            return
        }
        UserDefaults.standard.set(rawValue,
                                  forKey: Self.defaultsKey)
        for scene in UIApplication.shared.connectedScenes {
            if let window = (scene.delegate as? SceneDelegate)?.window {
                apply(to: window)
            }
        }
        notifyChange()
    }

    func apply(to window: UIWindow) {
        let center = JobsThemeCenter.shared
        let systemStyle = window.windowScene?.traitCollection.userInterfaceStyle ?? .unspecified
        switch self {
        /// 先交付场景的真实外观，再解除手动覆盖。
        case .system:
            center.updateSystemAppearance(systemStyle)
            center.setMode(.system)
            window.overrideUserInterfaceStyle = .unspecified
        /// 窗口与共享组件使用白天外观。
        case .light:
            center.setMode(.light)
            window.overrideUserInterfaceStyle = .light
        /// 窗口与共享组件使用黑夜外观。
        case .dark:
            center.setMode(.dark)
            window.overrideUserInterfaceStyle = .dark
        }
    }

    static func systemAppearanceChanged(in scene: UIWindowScene) {
        guard current == .system else {
            return
        }
        JobsThemeCenter.shared.updateSystemAppearance(scene.traitCollection.userInterfaceStyle)
        Self.system.notifyChange()
    }

    private func notifyChange() {
        NSObject.post(Self.didChange.rawValue,
                      userInfo: ["theme": rawValue])
    }
}
