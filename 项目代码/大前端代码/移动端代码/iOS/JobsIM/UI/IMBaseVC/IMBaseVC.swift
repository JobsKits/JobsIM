//
//  IMBaseVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import SnapKit               // 自动布局约束
import GKNavigationBarSwift  // 自定义导航栏与页面转场
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsInheritance       // 页面和控件基类
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
class IMBaseVC: BaseVC {

    let session = IMSession.shared
    var screenTitle = "JobsIM"
    var hidesScreenHeader = false
    var usesConversationAppearance: Bool {
        false
    }
    var hidesNavigationSeparator: Bool {
        false
    }
    var preferredBackTitle: String? {
        nil
    }
    var rightActions: [UIButton] = []
    private var syncObservation: UUID?
    private weak var tabBackButton: UIButton?
    lazy var content = UIView.jobsMake { container in
        container.byBackgroundColor(usesConversationAppearance ? IMUI.conversationCanvas : IMUI.background)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        if #available(iOS 27.1, *),
           !hidesScreenHeader {
            // 先让 GK 初始化导航项和生命周期，再通过公开入口替换承载栏。
            let original = gk_navigationBar
            let bar = IMNavigationBar()
            bar.viewController = self
            original.items = nil
            original.removeFromSuperview()
            view.addSubview(bar)
            gk_navigationBar = bar
            bar.items = [gk_navigationItem]
        }
        view.byBackgroundColor(usesConversationAppearance ? IMUI.conversationCanvas : IMUI.background)
        let root = navigationController?.viewControllers.first === self
        let leftButton = root ? UIButton.sys().byHidden(true) : makeTabBackButton()
        jobsSetupGKNav(title: screenTitle,
                       leftButton: leftButton,
                       rightButtons: rightActions)
        applyNavigationAppearance()
        onNotification(IMStrings.languageDidChange.rawValue,
                       queue: .main) { [weak self] _ in
            self?.localizeBackButton()
        }
        gk_navigationBar.byHidden(hidesScreenHeader)
        content.byAddTo(view) { [unowned self] make in
            if self.hidesScreenHeader {
                make.top.equalTo(self.view.safeAreaLayoutGuide.snp.top)
            } else {
                make.top.equalTo(self.gk_navigationBar.snp.bottom)
            }
            make.left.right.bottom.equalTo(view.safeAreaLayoutGuide)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        applyNavigationAppearance()
        if let syncObservation {
            session.removeSyncObserver(syncObservation)
        }
        syncObservation = session.observeSync { [weak self] in
            self?.syncProjectionChanged()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // The template reapplies its default GK palette here; the app's effective appearance wins last.
        applyNavigationAppearance()
        if navigationController?.viewControllers.first === self {
            (tabBarController as? IMRootVC)?.restoreTabBarAfterChat()
        }
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        return traitCollection.userInterfaceStyle == .dark ? .lightContent : .darkContent
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if presentedViewController == nil,
           let syncObservation {
            session.removeSyncObserver(syncObservation)
            self.syncObservation = nil
        }
    }

    func syncProjectionChanged() {
    }

    func applyNavigationAppearance() {
        if navigationController?.viewControllers.first === self {
            gk_navLeftBarButtonItem = nil
        }
        localizeBackButton()
        byIMNavigationAppearance(hidesHeader: hidesScreenHeader,
                                 conversation: usesConversationAppearance,
                                 hidesSeparator: hidesNavigationSeparator)
    }

    private func localizeBackButton() {
        if tabBackButton != nil {
            refreshTabBackTitle()
            return
        }
        guard let back = gk_navLeftBarButtonItem?.customView as? UIButton else {
            return
        }
        let title = IMStrings.text("back")
        back.byTitle(title)
            .byAccessibilityLabel(title)
        back.sizeToFit()
        back.superview?.setNeedsLayout()
    }

    private var tabBackTitle: String? {
        guard let navigation = navigationController,
              let tabs = navigation.tabBarController as? IMRootVC,
              let tabIndex = tabs.viewControllers?.firstIndex(where: {
                  $0 === navigation
              }),
              let pageIndex = navigation.viewControllers.firstIndex(where: {
                  $0 === self
              }),
              pageIndex > 0
        else {
            return nil
        }
        if let preferredBackTitle {
            return preferredBackTitle
        }
        if tabIndex == IMRootVC.messagesTabIndex,
           self is IMChatVC {
            return tabs.messagesBackTitle
        }
        if navigation.viewControllers.first is IMPersonalCenterVC {
            return IMStrings.text("personalCenter")
        }
        return pageIndex == 1 ? navigation.tabBarItem.title : nil
    }

    private func makeTabBackButton() -> UIButton? {
        guard let title = tabBackTitle else {
            return nil
        }
        let button = UIButton.sys().byTitle(title)
            .byTitleFont(IMUI.font(.subheadline))
            .byImage(UIImage.make(symbol: "chevron.backward"))
            .byImagePlacement(.leading,
                              padding: 4)
            .byAccessibilityLabel(title)
            .byAccessibilityIdentifier("tab.back")
            .onTap { [weak self] _ in
                self?.byIMPop()
            }
        tabBackButton = button
        button.titleLabel?.lineBreakMode = .byTruncatingTail
        button.snp.makeConstraints { make in
            make.width.lessThanOrEqualTo(156)
            make.height.equalTo(44)
        }
        button.sizeToFit()
        return button
    }

    func refreshTabBackTitle() {
        guard let button = tabBackButton,
              let title = tabBackTitle,
              button.currentTitle != title else {
            return
        }
        button.byTitle(title)
            .byAccessibilityLabel(title)
        button.sizeToFit()
        button.superview?.setNeedsLayout()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyNavigationAppearance()
    }

    func perform(_ work: @escaping @MainActor () async throws -> Void) {
        perform(failureTitle: nil,
                work)
    }

    func perform(
        failureTitle: String?,
        _ work: @escaping @MainActor () async throws -> Void
    ) {
        Task { [weak self] in
            do {
                try await work()
            } catch {
                guard let self,
                      !Task.isCancelled,
                      !(error is CancellationError) else {
                    return
                }
                IMUI.presentFailure(error,
                                    on: self,
                                    title: failureTitle)
            }
        }
    }
}
