//
//  SceneDelegate.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import JobsByUIKit      // UIKit 控件与配置封装
import JobsSwiftDSL     // 链式配置扩展
import JobsSwiftSplash  // 启动页与开屏

@MainActor
final class SceneDelegate: UIResponder,
                           UIWindowSceneDelegate {

    var window: UIWindow?
    private var didShowLaunchSplash = false
    private weak var launchSplash: JobsSplashVC?
    #if DEBUG
        private var debugDeploymentWatch: Task<Void, Never>?
    #endif

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let scene = scene as? UIWindowScene, let app = UIApplication.shared.delegate as? AppDelegate
        else {
            return
        }
        let window = UIWindow.make(scene: scene)
        self.window = window
        app.window = window
        IMThemePreference.current.apply(to: window)
        if #available(iOS 17.0, *) {
            scene.registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (scene: UIWindowScene, _: UITraitCollection) in
                IMThemePreference.systemAppearanceChanged(in: scene)
            }
        }
        app.showRoot()
        window.byMakeKeyAndVisible()
        openGroupInvitation(connectionOptions.urlContexts)
        showLaunchSplash(for: app)
    }

    func windowScene(
        _ windowScene: UIWindowScene,
        didUpdate previousCoordinateSpace: UICoordinateSpace,
        interfaceOrientation previousInterfaceOrientation: UIInterfaceOrientation,
        traitCollection previousTraitCollection: UITraitCollection
    ) {
        if #unavailable(iOS 17.0),
           previousTraitCollection.userInterfaceStyle != windowScene.traitCollection.userInterfaceStyle {
            IMThemePreference.systemAppearanceChanged(in: windowScene)
        }
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        #if DEBUG
            debugDeploymentWatch?.cancel()
            debugDeploymentWatch = Task {
                while !Task.isCancelled {
                    if await IMSession.shared.applyDebugDeploymentHandoff() {
                        IMSyncCoordinator.shared.start()
                    }
                    do {
                        try await Task.sleep(for: .seconds(3))
                    } catch {
                        return
                    }
                }
            }
        #endif
        IMPresence.shared.setActive(true)
        IMSession.shared.ownProfilePresentation.loadAfterAuthentication()
        IMProfileQRCodeCache.shared.setActive(true)
        IMSyncCoordinator.shared.start()
        if launchSplash?.parent == nil {
            (UIApplication.shared.delegate as? AppDelegate)?.checkServerConfiguration()
        }
    }
    func sceneWillResignActive(_ scene: UIScene) {
        #if DEBUG
            debugDeploymentWatch?.cancel()
            debugDeploymentWatch = nil
        #endif
        IMPresence.shared.setActive(false)
        IMProfileQRCodeCache.shared.setActive(false)
        IMSyncCoordinator.shared.pause()
    }

    func scene(
        _ scene: UIScene,
        openURLContexts contexts: Set<UIOpenURLContext>
    ) {
        openGroupInvitation(contexts)
    }

    private func showLaunchSplash(for app: AppDelegate) {
        guard !didShowLaunchSplash, let root = window?.rootViewController else {
            return
        }
        didShowLaunchSplash = true
        let configuration = JobsSplashConfiguration(content: .localImage(name: "LaunchSunrise"))
            .byPreferredLocalImage(IMLaunchSplashCache.currentImage(in: IMSession.shared))
            .byCountdownSeconds(2)
            .bySkipButtonVisible(false)
            .byContentMode(.scaleAspectFill)
            .byTapAction(.none)
            .byShakeAction(.none)
            .byLanguage(.code(IMStrings.effectiveLanguage))
            .bySkip { [weak self, weak app] _ in
                // 开屏组件在回调结束后才移除遮罩。
                Task { @MainActor in
                    if self?.window?.windowScene?.activationState == .foregroundActive {
                        app?.checkServerConfiguration()
                    }
                }
            }
        let splash = JobsSplashPresenter.show(over: root,
                                              configuration: configuration)
        launchSplash = splash
        splash.view.accessibilityViewIsModal = true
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
