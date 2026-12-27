//
//  IMParkedConversations.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月24日，星期四.
//

import UIKit
import SnapKit       // 自动布局约束
import JobsIMCore    // 即时通讯基础模型与协议
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

/// The root belongs to one sign-in. Keep references only, never a chat controller or message text.
@MainActor
final class IMParkedConversations: NSObject,
                                   UITableViewDataSource,
                                   UITableViewDelegate {

    struct Entry: Equatable {

        let id: String
        let generation: String
    }

    private weak var root: IMRootVC?
    private let family = IMSession.shared.currentCredentialPair?.familyID
    private var entries = [Entry]()
    private var menuRows = [IMJSON]()
    private let button = UIButton.sys()
    private let countBadge = IMUnreadCountBadge()
    private var dockRight = true
    private var verticalPosition: CGFloat = 0.5
    private var dragOrigin: CGPoint?
    private static let diameter: CGFloat = 52
    private let backdrop = UIControl()
    private let table = UITableView()
    private let panel = UIVisualEffectView(effect: UIBlurEffect(style: .systemThickMaterial))

    init(root: IMRootVC) {
        self.root = root
        super.init()
        button.accessibilityIdentifier = "chat.parked"
        button.backgroundColor = IMUI.green
        button.tintColor = .white
        button.layer.cornerRadius = 26
        button.layer.shadowOpacity = 0.22
        button.layer.shadowRadius = 8
        button.layer.shadowOffset = CGSize(width: 0,
                                           height: 3)
        button.setImage(UIImage(systemName: "bubble.left.and.bubble.right.fill"),
                        for: .normal)
        button.clipsToBounds = false
        countBadge.accessibilityIdentifier = "chat.parked.count"
        countBadge.adjustsFontSizeToFitWidth = true
        countBadge.minimumScaleFactor = 0.65
        button.addSubview(countBadge)
        let pan = UIPanGestureRecognizer(target: self,
                                         action: #selector(dragButton))
        pan.maximumNumberOfTouches = 1
        button.addGestureRecognizer(pan)
        button.addTarget(self,
                         action: #selector(open),
                         for: .touchUpInside)
        button.addGestureRecognizer(UILongPressGestureRecognizer(target: self,
                                                                 action: #selector(longPress)))
        backdrop.backgroundColor = UIColor.black.withAlphaComponent(0.16)
        backdrop.addTarget(self,
                           action: #selector(close),
                           for: .touchUpInside)
        panel.layer.cornerRadius = 18
        panel.layer.cornerCurve = .continuous
        panel.clipsToBounds = true
        table.backgroundColor = .clear
        table.accessibilityIdentifier = "chat.parked.list"
        table.register(IMParkedRoomCell.self,
                       forCellReuseIdentifier: "parked")
        table.rowHeight = 56
        table.dataSource = self
        table.delegate = self
        panel.contentView.addSubview(table)
        backdrop.addSubview(panel)
        backdrop.accessibilityViewIsModal = true
    }

    private var current: Bool {
        return root?.representsCurrentSession == true && family == IMSession.shared.currentCredentialPair?.familyID
    }

    // Store a relative height so rotations and changes to the safe area keep the same dock.
    private func travel(in view: UIView) -> CGRect {
        let safe = view.safeAreaLayoutGuide.layoutFrame
        let navigation = root?.selectedViewController as? UINavigationController
        let contacts = navigation?.topViewController as? IMContactsVC
        let rightInset = contacts?.floatingButtonInset ?? 0
        let margin = Self.diameter / 2 + 12
        let top = safe.minY + margin
        // 侧栏已由窗口安全区避让，只有横向底栏会缩短纵向拖动范围。
        var bottom = safe.maxY - margin
        if let bar = root?.tabBar,
           bar.bounds.width > bar.bounds.height {
            let frame = bar.convert(bar.bounds,
                                    to: view)
            if frame.intersects(safe) {
                bottom = min(bottom,
                             frame.minY - margin)
            }
        }
        return CGRect(x: safe.minX + margin,
                      y: top,
                      width: max(0,
                                 safe.width - 2 * margin - rightInset),
                      height: max(0,
                                  bottom - top))
    }

    func center(in container: UIView) -> CGPoint {
        return button.convert(CGPoint(x: button.bounds.midX,
                                      y: button.bounds.midY),
                              to: container)
    }

    @objc private func dragButton(_ gesture: UIPanGestureRecognizer) {
        guard let view = button.superview,
              current else {
            return
        }
        if gesture.state == .began {
            dragOrigin = button.center
        }
        guard let origin = dragOrigin else {
            return
        }
        let limits = travel(in: view)
        let delta = gesture.translation(in: view)
        let point = CGPoint(x: min(limits.maxX,
                                   max(limits.minX,
                                       origin.x + delta.x)),
                            y: min(limits.maxY,
                                   max(limits.minY,
                                       origin.y + delta.y)))
        switch gesture.state {
        /// 拖动过程中让悬浮按钮跟随手指。
        case .began, .changed:
            button.center = point
            return
        /// 松手时按横向位置选择吸附边，并记录相对高度。
        case .ended:
            dockRight = point.x >= limits.midX
            verticalPosition = (point.y - limits.minY) / max(1,
                                                             limits.height)
        /// 其他状态沿用原停靠位置。
        default:
            break
        }
        dragOrigin = nil
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.22,
                       delay: 0,
                       options: [.curveEaseOut, .beginFromCurrentState, .allowUserInteraction]) {
            self.layout()
        }
    }

    func layout() {
        guard let view = root?.viewIfLoaded,
              !entries.isEmpty else {
            return
        }
        guard current else {
            _ = clear()
            return
        }
        let safe = view.safeAreaLayoutGuide.layoutFrame
        let limits = travel(in: view)
        if dragOrigin == nil {
            button.bounds.size = CGSize(width: Self.diameter,
                                        height: Self.diameter)
            button.center = CGPoint(x: dockRight ? limits.maxX : limits.minX,
                                    y: limits.minY + limits.height * verticalPosition)
        }
        let height = min(28,
                         max(22,
                             countBadge.intrinsicContentSize.height))
        let width = min(46,
                        max(height,
                            countBadge.intrinsicContentSize.width))
        countBadge.frame = CGRect(x: Self.diameter + 5 - width,
                                  y: -5,
                                  width: width,
                                  height: height)
        view.bringSubviewToFront(button)
        if backdrop.superview != nil {
            view.bringSubviewToFront(backdrop)
            backdrop.frame = view.bounds
            let height = min(CGFloat(menuRows.count) * table.rowHeight,
                             safe.height * 0.67)
            let width = max(0,
                            min(310,
                                safe.width - 40))
            panel.frame = CGRect(x: dockRight ? safe.maxX - width - 16 : safe.minX + 16,
                                 y: min(safe.maxY - height,
                                        max(safe.minY,
                                            button.center.y - height / 2)),
                                 width: width,
                                 height: height)
            table.frame = panel.bounds
        }
    }

    /// 切换语言重建标签页时只接续同一登录的会话引用和停靠位置，文案由新页面重新生成。
    func restore(from previous: IMParkedConversations) {
        guard current,
              family == previous.family,
              !previous.entries.isEmpty else {
            return
        }
        entries = previous.entries
        dockRight = previous.dockRight
        verticalPosition = previous.verticalPosition
        update()
    }

    func park(_ room: IMJSON) {
        guard current else {
            return
        }
        let id = room["id"].text
        entries.removeAll {
            $0.id == id
        }
        entries.insert(Entry(id: id,
                             generation: room["membershipGeneration"].text),
                       at: 0)
        update()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    func remove(_ id: String) {
        guard entries.contains(where: {
            $0.id == id
        }) else {
            return
        }
        entries.removeAll {
            $0.id == id
        }
        update()
    }

    func clearOnShake() -> Bool {
        guard current,
              clear() else {
            return false
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        return true
    }

    func clear() -> Bool {
        guard !entries.isEmpty else {
            return false
        }
        entries.removeAll()
        update()
        return true
    }

    private func update() {
        close()
        guard !entries.isEmpty,
              let root else {
            dragOrigin = nil
            button.removeFromSuperview()
            return
        }
        if button.superview == nil {
            root.view.addSubview(button)
        }
        button.accessibilityLabel = IMStrings.text("parkedChats")
        button.accessibilityValue = String(entries.count)
        countBadge.show(count: entries.count > 1 ? entries.count : 0)
        countBadge.accessibilityLabel = nil
        layout()
    }

    private func rooms() -> [IMJSON] {
        guard current else {
            return []
        }
        let snapshot = IMSession.shared.cachedConversationSnapshot()
        return entries.compactMap { entry in
            snapshot.first {
                $0["id"].text == entry.id && $0["membershipGeneration"].text == entry.generation
                    && $0["state"].text != "dissolved"
            }
        }
    }

    @objc private func longPress(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began {
            showList()
        }
    }

    @objc private func open() {
        if entries.count == 1,
           let entry = entries.first {
            resume(entry.id)
        } else {
            showList()
        }
    }

    private func showList() {
        guard let root,
              current else {
            return
        }
        let session = IMSession.shared
        let contacts = session.parkedContactProfiles()
        menuRows = rooms().map { room in
            guard room["kind"].text == "direct" else {
                return room
            }
            let peer = room["peer"]
            let ids = [peer["id"].text,
                       room["peerId"].text] + room["memberIds"].list.map(\.text)
            let profile = ids.lazy.compactMap {
                contacts[$0.lowercased()]
            }.first ?? peer
            return room.setting("peer",
                                profile)
        }
        guard !menuRows.isEmpty else {
            _ = clear()
            return
        }
        button.isHidden = true
        root.view.addSubview(backdrop)
        layout()
        table.reloadData()
        if !UIAccessibility.isReduceMotionEnabled {
            panel.transform = CGAffineTransform(scaleX: 0.88,
                                                y: 0.88)
            UIView.animate(withDuration: 0.23,
                           delay: 0,
                           usingSpringWithDamping: 0.8,
                           initialSpringVelocity: 0) {
                self.panel.transform = .identity
            }
        }
        UIAccessibility.post(notification: .screenChanged,
                             argument: table)
    }

    @objc private func close() {
        backdrop.removeFromSuperview()
        button.isHidden = false
        menuRows.removeAll()
    }

    private func resume(_ id: String) {
        close()
        guard let root,
              current,
              root.presentedViewController == nil,
              let navigation = root.viewControllers?[IMRootVC.messagesTabIndex] as? UINavigationController,
              navigation.transitionCoordinator == nil,
              let list = navigation.viewControllers.first else {
            return
        }
        guard let room = rooms().first(where: {
            $0["id"].text == id
        }) else {
            remove(id)
            return
        }
        root.selectedIndex = IMRootVC.messagesTabIndex
        navigation.popToRootViewController(animated: false)
        list.byIMPush(IMChatVC(conversation: room))
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return menuRows.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: "parked",
                                                       for: indexPath) as? IMParkedRoomCell else {
            return UITableViewCell()
        }
        cell.configure(menuRows[indexPath.row])
        return cell
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        resume(menuRows[indexPath.row]["id"].text)
    }

    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        let id = menuRows[indexPath.row]["id"].text
        let action = UIContextualAction(style: .destructive,
                                        title: IMStrings.text("unparkChat")) { [weak self] _, _, done in
            self?.remove(id)
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [action])
    }
}

@MainActor
private final class IMParkedRoomCell: UITableViewCell {

    private lazy var portrait = IMAvatarView.make(pointSize: 38)
    private lazy var name = IMUI.label("",
                                       style: .body).byNumberOfLines(1)

    override init(
        style: UITableViewCell.CellStyle,
        reuseIdentifier: String?
    ) {
        super.init(style: style,
                   reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        portrait.byAddTo(contentView) { make in
            make.leading.equalToSuperview().inset(14)
            make.centerY.equalToSuperview()
            make.width.height.equalTo(38)
        }
        name.byAddTo(contentView) { [unowned self] make in
            make.leading.equalTo(self.portrait.snp.trailing).offset(10)
            make.centerY.equalToSuperview()
            make.trailing.equalToSuperview().inset(14)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    func configure(_ room: IMJSON) {
        let direct = room["kind"].text == "direct"
        let title = IMChatVC.displayTitle(conversation: room,
                                          members: [],
                                          currentUserID: IMSession.shared.user["id"].text)
        name.byText(title)
        accessibilityIdentifier = "chat.parked.room." + room["id"].text
        accessibilityLabel = title
        let profile = direct && room["peer"] != .null ? room["peer"] : room
        portrait.accessibilityIdentifier = "chat.parked.avatar." + room["id"].text
        portrait.show(profile,
                      showsContactInitial: direct)
    }
}
