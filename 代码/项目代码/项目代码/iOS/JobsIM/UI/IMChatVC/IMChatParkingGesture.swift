//
//  IMChatParkingGesture.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月24日，星期四.
//

import UIKit
import JobsIMCore

@MainActor
final class IMChatParkingGesture: NSObject,
                                  UIGestureRecognizerDelegate {
    enum Destination {
        case chat, list, parked
    }

    static func destination(
        fraction: CGFloat,
        cancelled: Bool
    ) -> Destination {
        if cancelled || fraction < 0.25 {
            return .chat
        }
        return fraction >= 0.8 ? .parked : .list
    }

    private weak var page: IMChatVC?
    private weak var tabs: IMRootVC?
    private var insertedList: UIView?
    private var suspended = [UIGestureRecognizer]()
    private var finishing = false
    private lazy var pan = UIPanGestureRecognizer(target: self,
                                                  action: #selector(drag))

    func install(
        on page: IMChatVC,
        in tabs: IMRootVC
    ) {
        guard pan.view == nil, tabs.selectedIndex == IMRootVC.messagesTabIndex,
              let navigation = page.navigationController,
              navigation.viewControllers.dropLast().last is IMListVC else {
            return
        }
        self.page = page
        self.tabs = tabs
        pan.delegate = self
        pan.maximumNumberOfTouches = 1
        page.view.addGestureRecognizer(pan)
        var native = [navigation.interactivePopGestureRecognizer]
        if #available(iOS 26, *) {
            native.append(navigation.interactiveContentPopGestureRecognizer)
        }
        suspended = native.compactMap { $0 }.filter(\.isEnabled)
        suspended.forEach { $0.isEnabled = false }
    }

    func uninstall() {
        pan.view?.removeGestureRecognizer(pan)
        suspended.forEach { $0.isEnabled = true }
        suspended.removeAll()
        cleanUp()
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let page, page.parkableRoom != nil, !finishing,
              page.navigationController?.transitionCoordinator == nil,
              page.navigationController?.topViewController === page else {
            return false
        }
        let velocity = pan.velocity(in: page.view)
        let start = pan.location(in: page.view).x - pan.translation(in: page.view).x
        return start < 40 && velocity.x > abs(velocity.y)
    }

    @objc private func drag(_ gesture: UIPanGestureRecognizer) {
        guard let page, let tabs, !finishing, let container = page.view.superview,
              let navigation = page.navigationController, navigation.topViewController === page else {
            return
        }
        if gesture.state == .began {
            page.view.endEditing(true)
            if let list = navigation.viewControllers.dropLast().last?.view, list.superview == nil {
                list.frame = page.view.frame
                container.insertSubview(list,
                                        belowSubview: page.view)
                insertedList = list
            }
        }
        let width = max(1, container.bounds.width)
        let fraction = min(1, max(0, gesture.translation(in: container).x / width))
        let cancelled = gesture.state == .cancelled || gesture.state == .failed || page.parkableRoom == nil
        let target = Self.destination(fraction: fraction,
                                      cancelled: cancelled)
        if !cancelled, gesture.state != .ended, target != .parked {
            page.view.transform = CGAffineTransform(translationX: width * fraction,
                                                     y: 0)
            return
        }
        finishing = true
        let parked = target == .parked
        if parked, let room = page.parkableRoom {
            tabs.parkedChats.park(room)
        }
        let end = parked ? CGAffineTransform(translationX: width / 2 - 38,
                                             y: 0).scaledBy(x: 52 / width,
                                                            y: 52 / page.view.bounds.height)
            : CGAffineTransform(translationX: target == .chat ? 0 : width,
                                y: 0)
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.22,
                       delay: 0,
                       options: [.curveEaseOut, .beginFromCurrentState]) {
            page.view.transform = end
            page.view.alpha = parked ? 0.1 : 1
        } completion: { [weak self] _ in
            guard let self, finishing else {
                return
            }
            insertedList?.removeFromSuperview()
            if target != .chat, navigation.topViewController === page, tabs.representsCurrentSession {
                navigation.popViewController(animated: false)
            }
            cleanUp()
        }
    }

    private func cleanUp() {
        insertedList?.removeFromSuperview()
        insertedList = nil
        finishing = false
        page?.viewIfLoaded?.transform = .identity
        page?.viewIfLoaded?.alpha = 1
    }
}
