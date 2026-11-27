//
//  IMRootVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import GKNavigationBarSwift
import JobsByUIKit
import JobsIMCore
import JobsSwiftBaseDefines
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
final class IMRootVC: UITabBarController, UITabBarControllerDelegate {
    static let messagesTabIndex = 1
    static let contactsSymbol = "person.2"
    static let messagesSymbol = "bubble.left.and.bubble.right"

    static func installNavigationTitle(_ titleView: UIView, on controller: IMBaseVC) {
        // The custom title provides the visible and spoken text for this navigation item.
        controller.gk_navTitle = nil
        controller.gk_navTitleView = titleView
        controller.gk_navigationBar.byAccessibilityIdentifier(controller.screenTitle)
    }

    static func makeNavigationTitle(_ title: String, symbol: String, font: UIFont?) -> UIView {
        let glyph = UIImageView.jobsMake { icon in
            icon.byImage(symbol.sysImg)
                .byTintColor(IMUI.foreground)
                .byContentMode(.scaleAspectFit)
                .byUserInteractionEnabled(false)
        }
        let label = IMUI.label(title, style: .headline)
            .byNumberOfLines(1)
        if let font {
            label.byDynamicFont(font, style: .headline)
        }
        label.accessibilityTraits.insert(.header)
        let pair = UIStackView.jobsMake { stack in
            stack.byAxis(.horizontal)
                .byAlignment(.center)
                .bySpacing(7)
                .byAddArrangedSubviews([glyph, label])
        }
        glyph.snp.makeConstraints { make in
            make.height.equalTo(label.snp.height).multipliedBy(0.84)
            make.width.equalTo(glyph.snp.height).multipliedBy(1.22)
        }
        return pair
    }

    override var childForStatusBarStyle: UIViewController? {
        return selectedViewController
    }

    var preferredIndex = 0
    var restoresSettings = false
    private let namespaceKey = IMSession.shared.namespace.key
    private let language = IMStrings.effectiveLanguage
    private let fontScale = UserDefaults.standard.integer(forKey: "fontScale")
    private var avatarTask: Task<Void, Never>?
    private var messageBadgeObserver: UUID?
    private var messagesIcon: UIImage?
    private var selectedMessagesIcon: UIImage?
    private var showsMessageDot: Bool?
    private var pendingIncomingCount = 0
    private let tabSelectionAnimation = IMTabSelectionAnimation()

    var messagesBackTitle: String {
        let title = IMStrings.text("messages")
        guard pendingIncomingCount > 0 else {
            return title
        }
        return String(format: IMStrings.text("chatBackCount"),
                      locale: Locale(identifier: IMStrings.effectiveLanguage), title, pendingIncomingCount)
    }

    var representsCurrentSession: Bool {
        guard namespaceKey == IMSession.shared.namespace.key, language == IMStrings.effectiveLanguage else {
            return false
        }
        if fontScale == UserDefaults.standard.integer(forKey: "fontScale") {
            return true
        }
        // Keep the settings stack, including its presented size picker, alive during a font update.
        let navigation = selectedViewController as? UINavigationController
        return navigation?.viewControllers.contains { $0 is IMSettingsVC } == true
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        delegate = self
        let contacts = IMContactsVC()
        let conversations = IMConversationsVC()
        let personal = IMPersonalCenterVC()
        let items: [(String, String, IMBaseVC)] = [
            ("contacts", Self.contactsSymbol, contacts),
            ("messages", Self.messagesSymbol, conversations),
            ("personalCenter", "person.crop.circle", personal),
        ]
        let controllers = items.enumerated().map { index, item in
            item.2.hidesScreenHeader = item.0 == "personalCenter"
            let navigation = UINavigationController.make(item.2)
            navigation.byTabBarItem(
                UITabBarItem.make(IMStrings.text(item.0), symbol: item.1, tag: index)
                    .byTitleColor(IMUI.secondary).byTitleColor(IMUI.green, for: .selected))
            return navigation
        }
        byViewControllers(controllers)
            .bySelectedIndex(min(max(preferredIndex, 0), controllers.count - 1))
            .byTabBarTintColor(IMUI.green)
            .byTabBarBackgroundColor(IMUI.panel)
        view.byBackgroundColor(IMUI.background)
        onSelector(IMOwnProfilePresentation.didChange, selector: #selector(refreshIdentity))
        messagesIcon = controllers[Self.messagesTabIndex].tabBarItem.image
        selectedMessagesIcon = controllers[Self.messagesTabIndex].tabBarItem.selectedImage
        conversations.conversationActivityChanged = { [weak self] in
            self?.refreshMessageBadge()
        }
        messageBadgeObserver = IMSession.shared.observeSync { [weak self] in
            self?.refreshMessageBadge()
        }
        refreshIdentity()
        if restoresSettings, let navigation = selectedViewController as? UINavigationController {
            navigation.pushViewController(IMSettingsVC().byHidesBottomBarWhenPushed(true), animated: false)
        }
    }

    deinit {
        if let observation = messageBadgeObserver {
            Task { @MainActor in IMSession.shared.removeSyncObserver(observation) }
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            tabSelectionAnimation.stop()
            showsMessageDot = nil
            refreshMessageBadge()
        }
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
        guard let item = viewController.tabBarItem else {
            return
        }
        let badge = item.tag == Self.messagesTabIndex && showsMessageDot == true
            ? JobsCor.systemRed.resolvedColor(with: traitCollection) : nil
        tabSelectionAnimation.play(on: item, accent: IMUI.green.resolvedColor(with: traitCollection), badge: badge)
    }

    private func refreshMessageBadge() {
        let session = IMSession.shared
        let index = Self.messagesTabIndex
        guard namespaceKey == session.namespace.key, let controllers = viewControllers, controllers.indices.contains(index),
            let icon = messagesIcon, let item = controllers[index].tabBarItem else {
            return
        }
        pendingIncomingCount = IMConversationListState.pendingIncomingCount(in: session.namespace)
        item.accessibilityValue = pendingIncomingCount > 0
            ? String(format: IMStrings.text("chatNewMessageCount"), pendingIncomingCount) : nil
        ((controllers[index] as? UINavigationController)?.topViewController as? IMBaseVC)?.refreshTabBackTitle()
        let present = pendingIncomingCount > 0
        guard showsMessageDot != present else {
            return
        }
        showsMessageDot = present
        if present {
            item.byImage(messageDot(on: icon, tint: IMUI.secondary))
                .bySelectedImage(messageDot(on: selectedMessagesIcon ?? icon, tint: IMUI.green))
        } else {
            item.byImage(icon).bySelectedImage(selectedMessagesIcon)
        }
    }

    private func messageDot(on icon: UIImage, tint: UIColor) -> UIImage {
        let width = max(26, icon.size.width + 2)
        let height = max(26, icon.size.height + 2)
        return UIGraphicsImageRenderer.make(size: CGSize(width: width, height: height)).image { context in
            let origin = CGPoint(x: (width - icon.size.width) / 2, y: (height - icon.size.height) / 2)
            icon.withTintColor(tint.resolvedColor(with: traitCollection), renderingMode: .alwaysOriginal)
                .draw(at: origin)
            context.cgContext.setFillColor(JobsCor.systemRed.resolvedColor(with: traitCollection).cgColor)
            context.cgContext.fillEllipse(in: CGRect(x: 1, y: 1, width: 7, height: 7))
        }.withRenderingMode(.alwaysOriginal)
    }

    @objc func refreshIdentity() {
        guard representsCurrentSession, let item = viewControllers?.last?.tabBarItem else {
            return
        }
        let personalStack = viewControllers?.last as? UINavigationController
        (personalStack?.viewControllers.first as? IMPersonalCenterVC)?.refreshProfileIdentity()
        for navigation in viewControllers?.compactMap({ $0 as? UINavigationController }) ?? [] {
            (navigation.viewControllers.first as? IMContactsVC)?.refreshIdentity()
            (navigation.viewControllers.first as? IMConversationsVC)?.refreshIdentity()
        }
        refreshMessageBadge()
        let session = IMSession.shared
        let profile = session.displayedUser
        let title = profile.firstText("username", "displayName")
        item.byTitle(
            title.isEmpty ? IMStrings.text("personalCenter") : title
        )
        (personalStack?.topViewController as? IMBaseVC)?.refreshTabBackTitle()
        avatarTask?.cancel()
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let isVideo = profile["contentType"].text == "video/mp4"
        let path = isVideo ? profile["avatarThumbnailURL"].text : profile.firstText("avatarThumbnailURL", "avatarURL")
        guard !path.isEmpty else {
            item.byImage(UIImage.makeTabAvatar(UIImage.make(named: "Logo"))).bySelectedImage(item.image)
            return
        }
        let original = isVideo ? "" : profile["avatarURL"].text
        for localPath in [path, original] where !localPath.isEmpty {
            if let image = IMAvatarLoader.cachedOwnImage(localPath, namespace: namespace, maxPixelSize: 144) {
                useTabAvatar(image, on: item, path: path, namespace: namespace)
                return
            }
        }
        avatarTask = Task { [weak self] in
            let image = await IMAvatarLoader.image(path, namespace: namespace, maxPixelSize: 144, own: true)
            guard !Task.isCancelled,
                let self, self.representsCurrentSession, session.namespace == namespace,
                session.currentCredentialPair?.familyID == family,
                session.displayedUser["avatarThumbnailURL"] == profile["avatarThumbnailURL"],
                session.displayedUser["avatarURL"] == profile["avatarURL"],
                let current = self.viewControllers?.last?.tabBarItem
            else {
                return
            }
            if let image {
                self.useTabAvatar(image, on: current, path: path, namespace: namespace)
            } else {
                current.byImage(UIImage.makeTabAvatar(UIImage.make(named: "Logo"))).bySelectedImage(current.image)
            }
        }
    }

    private func useTabAvatar(_ image: UIImage, on item: UITabBarItem, path: String, namespace: IMNamespace) {
        item.byImage(UIImage.makeTabAvatar(image)).bySelectedImage(item.image)
        if let thumbnail = UIImage.makeTabAvatar(image, pointSize: 44)?.pngData() {
            IMSession.shared.rememberAccountAvatar(thumbnail, path: path, namespace: namespace)
        }
    }
}

extension UIImage {
    static func makeTabAvatar(_ image: UIImage?, pointSize: CGFloat = 28) -> UIImage? {
        guard let image = image?.images?.first ?? image, image.size.width > 0, image.size.height > 0 else {
            return nil
        }
        let renderer = UIGraphicsImageRenderer.make(size: CGSize(width: pointSize, height: pointSize))
        return renderer.image { context in
            let bounds = CGRect(x: 0, y: 0, width: pointSize, height: pointSize)
            let outline = UIBezierPath(roundedRect: bounds, cornerRadius: IMAvatarView.cornerRadius(for: pointSize))
            context.cgContext.addPath(outline.cgPath)
            context.cgContext.clip()
            let scale = max(pointSize / image.size.width, pointSize / image.size.height)
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            image.draw(
                in: CGRect(
                    x: (pointSize - size.width) / 2, y: (pointSize - size.height) / 2,
                    width: size.width, height: size.height))
        }.withRenderingMode(.alwaysOriginal)
    }
}

extension UIViewController {
    @discardableResult
    fileprivate func byTabBarItem(_ value: UITabBarItem) -> Self {
        tabBarItem = value
        return self
    }
}

extension UITabBarItem {
    @discardableResult
    fileprivate func bySelectedImage(_ value: UIImage?) -> Self {
        selectedImage = value
        return self
    }
}
