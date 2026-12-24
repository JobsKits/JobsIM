//
//  IMParkedConversations.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月24日，星期四.
//

import UIKit
import JobsIMCore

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
    private let button = UIButton(type: .system)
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
        button.titleLabel?.font = .preferredFont(forTextStyle: .caption1)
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

    func layout() {
        guard let view = root?.viewIfLoaded, !entries.isEmpty else {
            return
        }
        guard current else {
            _ = clear()
            return
        }
        let safe = view.safeAreaLayoutGuide.layoutFrame
        button.frame = CGRect(x: safe.maxX - 64,
                              y: safe.midY - 26,
                              width: 52,
                              height: 52)
        view.bringSubviewToFront(button)
        if backdrop.superview != nil {
            view.bringSubviewToFront(backdrop)
            backdrop.frame = view.bounds
            let height = min(CGFloat(menuRows.count) * table.rowHeight, safe.height * 0.67)
            let width = min(310, safe.width - 40)
            panel.frame = CGRect(x: safe.maxX - width - 16,
                                 y: safe.midY - height / 2,
                                 width: width,
                                 height: height)
            table.frame = panel.bounds
        }
    }

    func park(_ room: IMJSON) {
        guard current else {
            return
        }
        let id = room["id"].text
        entries.removeAll { $0.id == id }
        entries.insert(Entry(id: id,
                             generation: room["membershipGeneration"].text),
                       at: 0)
        update()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    func remove(_ id: String) {
        guard entries.contains(where: { $0.id == id }) else {
            return
        }
        entries.removeAll { $0.id == id }
        update()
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
        guard !entries.isEmpty, let root else {
            button.removeFromSuperview()
            return
        }
        if button.superview == nil {
            root.view.addSubview(button)
        }
        button.accessibilityLabel = IMStrings.text("parkedChats")
        button.accessibilityValue = String(entries.count)
        button.setTitle(entries.count > 1 ? " \(entries.count)" : nil,
                        for: .normal)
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
        if entries.count == 1, let entry = entries.first {
            resume(entry.id)
        } else {
            showList()
        }
    }

    private func showList() {
        guard let root, current else {
            return
        }
        menuRows = rooms()
        guard !menuRows.isEmpty else {
            _ = clear()
            return
        }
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
        menuRows.removeAll()
    }

    private func resume(_ id: String) {
        close()
        guard let root, current, root.presentedViewController == nil,
              let navigation = root.viewControllers?[IMRootVC.messagesTabIndex] as? UINavigationController,
              navigation.transitionCoordinator == nil,
              let list = navigation.viewControllers.first else {
            return
        }
        guard let room = rooms().first(where: { $0["id"].text == id }) else {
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
        let cell = tableView.dequeueReusableCell(withIdentifier: "parked")
            ?? UITableViewCell(style: .default,
                               reuseIdentifier: "parked")
        let room = menuRows[indexPath.row]
        var content = cell.defaultContentConfiguration()
        content.text = IMChatVC.displayTitle(conversation: room,
                                             members: [],
                                             currentUserID: IMSession.shared.user["id"].text)
        content.image = UIImage(systemName: room["kind"].text == "group" ? "person.3.fill" : "person.fill")
        content.imageProperties.tintColor = IMUI.green
        cell.contentConfiguration = content
        cell.backgroundColor = .clear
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
