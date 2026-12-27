//
//  IMRootVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit
import SnapKit               // 自动布局约束
import GKNavigationBarSwift  // 自定义导航栏与页面转场
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMRootVC: UITabBarController,
                      UITabBarControllerDelegate,
                      UIGestureRecognizerDelegate,
                      UIPopoverPresentationControllerDelegate {

    static let messagesTabIndex = 1
    static let contactsSymbol = "person.2"
    static let messagesSymbol = "bubble.left.and.bubble.right"
    private static let personalTabIndex = 2

    static func installNavigationTitle(
        _ titleView: UIView,
        on controller: IMBaseVC
    ) {
        // The custom title provides the visible and spoken text for this navigation item.
        controller.gk_navTitle = nil
        controller.gk_navTitleView = titleView
        controller.gk_navigationBar.byAccessibilityIdentifier(controller.screenTitle)
    }

    static func makeNavigationTitle(
        _ title: String,
        symbol: String
    ) -> UIView {
        let glyph = UIImageView.jobsMake { icon in
            icon.byImage(symbol.sysImg)
                .byTintColor(IMUI.foreground)
                .byContentMode(.scaleAspectFit)
                .byUserInteractionEnabled(false)
        }
        let label = IMUI.label(title,
                               style: .headline)
            .byNumberOfLines(1)
        label.accessibilityTraits.insert(.header)
        let pair = UIStackView.jobsMake { stack in
            stack.byAxis(.horizontal)
                .byAlignment(.center)
                .bySpacing(7)
                .byAddArrangedSubviews([glyph,
                                        label])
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

    override var selectedIndex: Int {
        didSet {
            if oldValue != selectedIndex {
                updatePersonalTab()
            }
        }
    }

    lazy var parkedChats = IMParkedConversations(root: self)
    override var canBecomeFirstResponder: Bool {
        true
    }

    override func motionEnded(
        _ motion: UIEvent.EventSubtype,
        with event: UIEvent?
    ) {
        if motion == .motionShake,
           parkedChats.clearOnShake() {
            return
        }
        super.motionEnded(motion,
                          with: event)
    }

    var preferredIndex = 0
    private let namespaceKey = IMSession.shared.namespace.key
    private let language = IMStrings.effectiveLanguage
    private let fontScale = UserDefaults.standard.integer(forKey: "fontScale")
    private var avatarTask: Task<Void, Never>?
    private var personalTabName = ""
    private var personalTabAvatar: UIImage?
    private lazy var selectedPersonalTabFont = UIFont.systemFont(ofSize: 27,
                                                                 weight: .semibold)
    private lazy var personalTabPlaceholder = UIImage.makeTabAvatar(UIImage.make(named: "Logo"))
    private var messageBadgeObserver: UUID?
    private var incomingCallTask: Task<Void, Never>?
    private var presentedInvitationID: String?
    private var messageCountTask: Task<Void, Never>?
    private var messageCountRefreshRequested = false
    private var displayedBadgeRooms = [String: IMConversationListState.TabRoom]()
    private var displayedBadgeFamily: String?
    private(set) var listDismissal = IMConversationListState.ListDismissal()
    private lazy var messageHold = UILongPressGestureRecognizer.byConfig { [weak self] (gesture: UILongPressGestureRecognizer) in
        self?.showMessageActions(gesture)
    }
    private var pendingIncomingCount = 0
    private let tabSelectionAnimation = IMTabSelectionAnimation()
    private weak var messageSideButton: UIControl?
    private var chatTabSuppressed = false

    func suppressTabBarForChat() {
        chatTabSuppressed = true
        if #available(iOS 18, *) {
            setTabBarHidden(true,
                            animated: false)
        }
        tabBar.byHidden(true)
            .byAlpha(0)
            .byUserInteractionEnabled(false)
    }

    func restoreTabBarAfterChat() {
        guard chatTabSuppressed else {
            return
        }
        // UIKit must commit its navigation update before the tab bar's native container can reappear.
        DispatchQueue.main.async { [weak self] in
            guard let self,
                  self.chatTabSuppressed,
                  let navigation = self.selectedViewController as? UINavigationController,
                  let page = navigation.topViewController,
                  !(page is IMChatVC),
                  !page.hidesBottomBarWhenPushed
            else {
                return
            }
            self.chatTabSuppressed = false
            if #available(iOS 18, *) {
                self.setTabBarHidden(false,
                                     animated: false)
            }
            self.tabBar.byHidden(false)
                .byAlpha(1)
                .byUserInteractionEnabled(true)
        }
    }

    var messagesBackTitle: String {
        let title = IMStrings.text("messages")
        guard pendingIncomingCount > 0 else {
            return title
        }
        return String(format: IMStrings.text("chatBackCount"),
                      locale: Locale(identifier: IMStrings.effectiveLanguage),
                      title,
                      pendingIncomingCount)
    }

    func restoreParkedChats(from previous: IMRootVC) {
        guard previous.namespaceKey == namespaceKey else {
            return
        }
        parkedChats.restore(from: previous.parkedChats)
    }

    var representsCurrentSession: Bool {
        guard namespaceKey == IMSession.shared.namespace.key,
              language == IMStrings.effectiveLanguage else {
            return false
        }
        if fontScale == UserDefaults.standard.integer(forKey: "fontScale") {
            return true
        }
        // Keep the settings stack, including its presented size picker, alive during a font update.
        let navigation = selectedViewController as? UINavigationController
        return navigation?.viewControllers.contains {
            $0 is IMSettingsVC
        } == true
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        delegate = self
        let contacts = IMContactsVC()
        let conversations = IMConversationsVC()
        let personal = IMPersonalCenterVC()
        let items: [(String, String, IMBaseVC)] = [("contacts", Self.contactsSymbol, contacts),
                                                   ("messages", Self.messagesSymbol, conversations),
                                                   ("personalCenter", "person.crop.circle", personal),]
        let controllers = items.enumerated().map { index, item in
            item.2.hidesScreenHeader = item.0 == "personalCenter"
            let navigation = UINavigationController.make(item.2)
            navigation.byTabBarItem(
                UITabBarItem.make(IMStrings.text(item.0),
                                  symbol: item.1,
                                  tag: index)
                    .byTitleColor(IMUI.secondary)
                    .byTitleColor(IMUI.green,
                                  for: .selected))
            return navigation
        }
        byViewControllers(controllers)
            .bySelectedIndex(min(max(preferredIndex,
                                     0),
                                 controllers.count - 1))
            .byTabBarTintColor(IMUI.green)
            .byTabBarBackgroundColor(IMUI.panel)
        view.byBackgroundColor(IMUI.background)
        onNotification(IMOwnProfilePresentation.didChange,
                       queue: .main) { [weak self] _ in
            self?.refreshIdentity()
        }
        onNotification(UIApplication.didBecomeActiveNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.listenForCalls()
        }
        onNotification(UIApplication.willResignActiveNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.stopListeningForCalls()
        }
        messageHold.delegate = self
        view.jobs_addGestureRetView(messageHold)
        conversations.conversationActivityChanged = { [weak self] in
            self?.refreshMessageBadge()
        }
        messageBadgeObserver = IMSession.shared.observeSync { [weak self] in
            self?.refreshMessageBadge()
        }
        refreshIdentity()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if presentedViewController == nil,
           selectedViewController?.children.last is IMListVC {
            becomeFirstResponder()
        }
        listenForCalls()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        stopListeningForCalls()
    }

    private func stopListeningForCalls() {
        incomingCallTask?.cancel()
        incomingCallTask = nil
    }

    // 前台来电属于当前登录会话，独立于所选标签页、会话及消息同步进度。
    private func listenForCalls() {
        guard incomingCallTask == nil,
              !IMSession.shared.demo else {
            return
        }
        incomingCallTask = Task { [weak self] in
            while !Task.isCancelled,
                  self != nil {
                await self?.checkIncomingCall()
                do {
                    try await Task.sleep(for: .seconds(2))
                } catch {
                    return
                }
            }
        }
    }

    private var canPresentCall: Bool {
        return viewIfLoaded?.window?.windowScene?.activationState == .foregroundActive
            && representsCurrentSession && presentedViewController == nil && transitionCoordinator == nil
            && selectedViewController?.transitionCoordinator == nil
    }

    private func checkIncomingCall() async {
        let session = IMSession.shared
        guard canPresentCall,
              let pair = session.currentCredentialPair else {
            return
        }
        IMSystemCalls.shared.refresh()
        guard let result = try? await session.action("calls/active?audio=1",
                                                     method: "GET",
                                                     synchronizationFamily: pair.familyID),
              !Task.isCancelled,
              canPresentCall,
              session.ownsSynchronization(namespace: pair.namespace,
                                          family: pair.familyID) else {
            return
        }
        let call = result["call"]
        let id = call["id"].text
        let conversation = call["conversationId"].text
        let caller = call["callerId"].text
        guard call["direction"].text == "incoming",
              call["state"].text == "ringing",
              call["calleeId"].text == pair.userID,
              caller != pair.userID,
              UUID(uuidString: caller) != nil,
              UUID(uuidString: conversation) != nil,
              UUID(uuidString: id) != nil,
              id != presentedInvitationID,
              let mode = IMVideoCallVC.Mode(signal: call) else {
            return
        }
        if IMSystemCalls.shared.presentIfSupported(id: id,
                                                   video: mode == .video) {
            presentedInvitationID = id
            return
        }
        var peer = IMJSON.null
        if session.permitsCachedHistory(in: pair.namespace) {
            let contacts = try? session.store.list("contacts",
                                                   namespace: pair.namespace)
            peer = contacts?.first {
                $0["id"].text == caller || $0["peerId"].text == caller
            } ?? .null
        }
        guard let screen = IMVideoCallVC(conversation: conversation,
                                         mode: mode,
                                         incomingID: id,
                                         peer: peer) else {
            return
        }
        presentedInvitationID = id
        view.endEditing(true)
        present(screen,
                animated: true)
    }

    deinit {
        incomingCallTask?.cancel()
        messageCountTask?.cancel()
        if let observation = messageBadgeObserver {
            Task { @MainActor in
                IMSession.shared.removeSyncObserver(observation)
            }
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updatePersonalTab()
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            tabSelectionAnimation.stop()
            refreshMessageBadge()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        parkedChats.layout()
        updatePersonalTab()
    }

    func tabBarController(
        _ tabBarController: UITabBarController,
        didSelect viewController: UIViewController
    ) {
        parkedChats.layout()
        updatePersonalTab(selected: viewController === viewControllers?.last)
        guard let item = viewController.tabBarItem else {
            return
        }
        tabSelectionAnimation.play(on: item,
                                   accent: IMUI.green.resolvedColor(with: traitCollection))
    }

    func refreshMessageBadge() {
        let session = IMSession.shared
        guard session.namespace.key == namespaceKey,
              let items = tabBar.items,
              items.count > Self.messagesTabIndex else {
            return
        }
        let namespace = session.namespace
        let requests = IMContactRequestsVC.pendingRequesterCount(session.cachedContactRequests(namespace: namespace),
                                                                 user: session.user,
                                                                 namespace: namespace)
        items[0].badgeValue = requests == 0 ? nil : String(requests)
        let rooms = IMConversationListState.tabRooms(in: namespace)
        guard !rooms.isEmpty,
              session.personalStatesEnabled,
              IMSyncCoordinator.shared.connectionStatus == .connected else {
            messageCountTask?.cancel()
            messageCountTask = nil
            messageCountRefreshRequested = false
            displayMessageCounts(rooms,
                                 in: namespace)
            return
        }
        if messageCountTask != nil {
            messageCountRefreshRequested = true
            return
        }
        messageCountTask = Task { [weak self] in
            await Task.yield()
            guard !Task.isCancelled else {
                return
            }
            let result = try? await IMConversationListState.readTabCounts(for: rooms,
                                                                          in: namespace)
            guard !Task.isCancelled,
                  let self,
                  session.namespace == namespace else {
                return
            }
            self.messageCountTask = nil
            let currentReads = IMSyncCoordinator.shared.connectionStatus == .connected ? result?.reads : nil
            self.displayMessageCounts(IMConversationListState.tabRooms(in: namespace,
                                                                       directReads: currentReads ?? [:],
                                                                       tails: result?.tails ?? [:]),
                                      in: namespace)
            if self.messageCountRefreshRequested {
                self.messageCountRefreshRequested = false
                self.refreshMessageBadge()
            }
        }
    }

    private func displayMessageCounts(
        _ rooms: [String: IMConversationListState.TabRoom],
        in namespace: IMNamespace
    ) {
        displayedBadgeRooms = rooms
        displayedBadgeFamily = IMSession.shared.currentCredentialPair?.familyID
        let savedNotice = IMConversationListState.tabNotice(in: namespace)
        let notice = IMConversationListState.reconciledNotice(savedNotice,
                                                              rooms: rooms)
        if notice != savedNotice {
            try? IMSession.shared.store.save([notice],
                                             collection: "message-tab-notices",
                                             namespace: namespace)
        }
        let ids = Set(notice["messages"].list.map(\.text))
        var dismissal = IMConversationListState.ListDismissal(manual: notice["manual"].fields,
                                                              messages: ids)
        let count = rooms.reduce(0) { sum, entry in
            let visible = entry.value.visible(since: notice["rooms"][entry.key],
                                              dismissedIDs: ids)
            if notice["listRooms"][entry.key] == .string(entry.value.generation) {
                dismissal.incoming[entry.key] = visible
            }
            return sum + min(visible,
                             Int.max - sum)
        }
        pendingIncomingCount = count
        tabBar.items?[Self.messagesTabIndex].badgeValue = count == 0 ? nil : String(count)
        let navigation = viewControllers?[Self.messagesTabIndex] as? UINavigationController
        if dismissal != listDismissal {
            listDismissal = dismissal
            for case let list as IMListVC in navigation?.viewControllers ?? [] {
                list.refreshDismissedUnread()
            }
        }
        (navigation?.topViewController as? IMBaseVC)?.refreshTabBackTitle()
    }

    private var messageTabFrame: CGRect {
        let index = Self.messagesTabIndex
        guard let items = tabBar.items,
              items.indices.contains(index),
              let window = tabBar.window else {
            return .null
        }
        let itemFrame = items[index].accessibilityFrame
        if !itemFrame.isEmpty {
            let frame = tabBar.convert(itemFrame,
                                       from: window.screen.coordinateSpace)
            if frame.intersects(tabBar.bounds) {
                return frame
            }
        }
        let width = tabBar.bounds.width / CGFloat(items.count)
        return CGRect(x: width * CGFloat(index),
                      y: 0,
                      width: width,
                      height: tabBar.bounds.height)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        guard gestureRecognizer === messageHold else {
            return true
        }
        guard !tabBar.isHidden,
              !chatTabSuppressed,
              tabBar.alpha > 0 else {
            return false
        }
        messageSideButton = nil
        if tabBar.bounds.height > tabBar.bounds.width {
            // 侧栏标签由独立容器承载，UITabBarItem 可能没有可用的辅助功能矩形。
            guard tabBar.bounds.contains(touch.location(in: tabBar)),
                  let button = touch.view as? UIControl,
                  let group = button.superview else {
                return false
            }
            let buttons = group.subviews.compactMap {
                $0 as? UIControl
            }
                .filter {
                    !$0.isHidden
                }
                .sorted {
                    $0.frame.midY < $1.frame.midY
                }
            guard buttons.count == tabBar.items?.count,
                  buttons.indices.contains(Self.messagesTabIndex),
                  buttons[Self.messagesTabIndex] === button else {
                return false
            }
            messageSideButton = button
            return true
        }
        return messageTabFrame.contains(touch.location(in: tabBar))
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        gestureRecognizer === messageHold
    }

    private func showMessageActions(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else {
            return
        }
        presentMessageActions()
    }

    func presentMessageActions() {
        guard representsCurrentSession,
              presentedViewController == nil else {
            return
        }
        let family = IMSession.shared.currentCredentialPair?.familyID
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        IMUI.playWhoosh()
        let menu = UIViewController()
        let button = IMUI.button(IMStrings.text("messageTabDismissAll")) { [weak self, weak menu] in
            guard let self,
                  self.representsCurrentSession else {
                return
            }
            let namespace = IMSession.shared.namespace
            guard family == IMSession.shared.currentCredentialPair?.familyID,
                  self.displayedBadgeRooms.isEmpty || self.displayedBadgeFamily == family else {
                return
            }
            do {
                // 首次直读可能尚未返回，此时只消除本机已有记录，不等待网络后把新来信一并消掉。
                let rooms = self.displayedBadgeRooms.isEmpty
                    ? IMConversationListState.tabRooms(in: namespace) : self.displayedBadgeRooms
                try IMConversationListState.dismissTabRooms(rooms,
                                                            in: namespace)
                self.displayMessageCounts(rooms,
                                          in: namespace)
                menu?.dismiss(animated: true)
            } catch {
                if let menu {
                    IMUI.presentFailure(error,
                                        on: menu,
                                        title: nil)
                }
            }
        }.byAccessibilityIdentifier("messages.dismissTabBadge")
        button.byAddTo(menu.view) { make in
            make.edges.equalToSuperview()
        }
        menu.preferredContentSize = CGSize(width: max(145,
                                                      button.intrinsicContentSize.width + 28),
                                           height: 52)
        menu.modalPresentationStyle = .popover
        guard let popover = menu.popoverPresentationController else {
            return
        }
        if let messageSideButton {
            popover.sourceView = messageSideButton
            popover.sourceRect = messageSideButton.bounds
            popover.permittedArrowDirections = [.left, .right]
        } else {
            popover.sourceView = tabBar
            popover.sourceRect = messageTabFrame
            popover.permittedArrowDirections = .down
        }
        popover.delegate = self
        present(menu,
                animated: true)
    }

    func adaptivePresentationStyle(for controller: UIPresentationController) -> UIModalPresentationStyle {
        .none
    }

    func adaptivePresentationStyle(
        for controller: UIPresentationController,
        traitCollection: UITraitCollection
    ) -> UIModalPresentationStyle {
        .none
    }

    func refreshIdentity() {
        guard representsCurrentSession,
              let personalStack = viewControllers?.last as? UINavigationController else {
            return
        }
        (personalStack.viewControllers.first as? IMPersonalCenterVC)?.refreshProfileIdentity()
        for navigation in viewControllers?.compactMap({
            $0 as? UINavigationController
        }) ?? [] {
            (navigation.viewControllers.first as? IMContactsVC)?.refreshIdentity()
            (navigation.viewControllers.first as? IMConversationsVC)?.refreshIdentity()
        }
        refreshMessageBadge()
        let session = IMSession.shared
        let profile = session.displayedUser
        personalTabName = profile.firstText("username",
                                            "displayName")
        (personalStack.topViewController as? IMBaseVC)?.refreshTabBackTitle()
        avatarTask?.cancel()
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let isVideo = profile["contentType"].text == "video/mp4"
        let path = isVideo ? profile["avatarThumbnailURL"].text : profile.firstText("avatarThumbnailURL",
                                                                                    "avatarURL")
        guard !path.isEmpty else {
            personalTabAvatar = nil
            updatePersonalTab()
            return
        }
        let original = isVideo ? "" : profile["avatarURL"].text
        for localPath in [path,
                          original] where !localPath.isEmpty {
            if let image = IMAvatarLoader.cachedOwnImage(localPath,
                                                         namespace: namespace,
                                                         maxPixelSize: 144) {
                useTabAvatar(image,
                             path: path,
                             namespace: namespace)
                return
            }
        }
        updatePersonalTab()
        avatarTask = Task { [weak self] in
            let image = await IMAvatarLoader.image(path,
                                                   namespace: namespace,
                                                   maxPixelSize: 144,
                                                   own: true)
            guard !Task.isCancelled,
                  let self,
                  self.representsCurrentSession,
                  session.namespace == namespace,
                  session.currentCredentialPair?.familyID == family,
                  session.displayedUser["avatarThumbnailURL"] == profile["avatarThumbnailURL"],
                  session.displayedUser["avatarURL"] == profile["avatarURL"]
            else {
                return
            }
            if let image {
                self.useTabAvatar(image,
                                  path: path,
                                  namespace: namespace)
            } else {
                self.personalTabAvatar = nil
                self.updatePersonalTab()
            }
        }
    }

    private func updatePersonalTab(selected selection: Bool? = nil) {
        let index = Self.personalTabIndex
        guard let controllers = viewControllers,
              controllers.indices.contains(index),
              let item = controllers[index].tabBarItem else {
            return
        }
        let selected = selection ?? (selectedViewController === controllers[index])
        let name = personalTabName.isEmpty ? IMStrings.text("personalCenter") : personalTabName
        let title = selected ? IMStrings.text("personalTabMe") : name
        let image = selected ? nil : personalTabAvatar ?? personalTabPlaceholder
        let stacked = tabBar.traitCollection.horizontalSizeClass == .compact
            && tabBar.traitCollection.verticalSizeClass != .compact
        // In the stacked tab bar the icon and title normally occupy separate lines.
        let offset = selected && stacked ? UIOffset(horizontal: 0,
                                                    vertical: -3) : .zero
        guard item.title != title || item.accessibilityLabel != title || item.image != image
            || item.titlePositionAdjustment != offset else {
            return
        }
        item.titlePositionAdjustment = offset
        if selected {
            item.byTitleFont(selectedPersonalTabFont,
                             for: .selected)
        }
        item.accessibilityIdentifier = "tab.personal"
        item.accessibilityLabel = title
        item.byTitle(title)
            .byImage(image)
        tabBar.setNeedsLayout()
    }

    private func useTabAvatar(
        _ image: UIImage,
        path: String,
        namespace: IMNamespace
    ) {
        personalTabAvatar = UIImage.makeTabAvatar(image)
        updatePersonalTab()
        if let thumbnail = UIImage.makeTabAvatar(image,
                                                 pointSize: 44)?.pngData() {
            IMSession.shared.rememberAccountAvatar(thumbnail,
                                                   path: path,
                                                   namespace: namespace)
        }
    }
}

extension UIImage {

    static func makeTabAvatar(
        _ image: UIImage?,
        pointSize: CGFloat = 28
    ) -> UIImage? {
        guard let image = image?.images?.first ?? image,
              image.size.width > 0,
              image.size.height > 0 else {
            return nil
        }
        let renderer = UIGraphicsImageRenderer.make(size: CGSize(width: pointSize,
                                                                 height: pointSize))
        return renderer.image { context in
            let bounds = CGRect(x: 0,
                                y: 0,
                                width: pointSize,
                                height: pointSize)
            let outline = UIBezierPath(roundedRect: bounds,
                                       cornerRadius: IMAvatarView.cornerRadius(for: pointSize))
            context.cgContext.addPath(outline.cgPath)
            context.cgContext.clip()
            let scale = max(pointSize / image.size.width,
                            pointSize / image.size.height)
            let size = CGSize(width: image.size.width * scale,
                              height: image.size.height * scale)
            image.draw(
                in: CGRect(x: (pointSize - size.width) / 2,
                           y: (pointSize - size.height) / 2,
                           width: size.width,
                           height: size.height))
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
