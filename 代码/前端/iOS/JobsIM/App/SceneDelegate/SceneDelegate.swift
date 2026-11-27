//
//  SceneDelegate.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit

import JobsByUIKit
import JobsSwiftDSL

@MainActor
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(
        _ scene: UIScene, willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let scene = scene as? UIWindowScene, let app = UIApplication.shared.delegate as? AppDelegate
        else {
            return
        }
        let window = UIWindow.make(scene: scene)
        self.window = window
        app.window = window
        app.showRoot()
        window.byMakeKeyAndVisible()
        // 首次显示会在窗口中安装根视图，之后再将浮标置于最上层。
        app.refreshDemoOverlay()
        openGroupInvitation(connectionOptions.urlContexts)
    }
    func sceneDidBecomeActive(_ scene: UIScene) {
        IMSyncCoordinator.shared.start()
        (UIApplication.shared.delegate as? AppDelegate)?.checkServerConfiguration()
    }
    func sceneWillResignActive(_ scene: UIScene) {
        IMSyncCoordinator.shared.pause()
    }

    func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
        openGroupInvitation(contexts)
    }

    private func openGroupInvitation(_ contexts: Set<UIOpenURLContext>) {
        guard let link = contexts.map(\.url).first(where: { IMGroupInviteConfirmation.inviteID(in: $0) != nil }),
              let tabs = window?.rootViewController as? IMRootVC,
              let navigation = tabs.viewControllers?[IMRootVC.messagesTabIndex] as? UINavigationController,
              let messages = navigation.viewControllers.first as? IMConversationsVC
        else {
            return
        }
        tabs.selectedIndex = IMRootVC.messagesTabIndex
        messages.showInvitations(link: link)
    }

}
