//
//  IMChatParkingGesture.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月24日，星期四.
//

import UIKit
import JobsIMCore  // 即时通讯基础模型与协议

@MainActor
final class IMChatParkingGesture: NSObject,
                                  UIGestureRecognizerDelegate {

    enum Destination {

        case chat, list, parked
    }

    static func progress(
        translation: CGFloat,
        width: CGFloat
    ) -> CGFloat {
        return min(1,
                   max(0,
                       translation / max(1,
                                         width)))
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
    private var preview: UIView?
    private var insertedList: UIView?
    private var overlay: UIView?
    private var suspended = [UIGestureRecognizer]()
    private var finishing = false
    private lazy var pan = UIPanGestureRecognizer(target: self,
                                                  action: #selector(drag))

    func install(
        on page: IMChatVC,
        in tabs: IMRootVC
    ) {
        guard pan.view == nil,
              let navigation = page.navigationController,
              navigation === tabs.selectedViewController,
              let previous = navigation.viewControllers.dropLast().last,
              previous is IMListVC || previous is IMContactsVC else {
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
        suspended = native.compactMap {
            $0
        }.filter(\.isEnabled)
        suspended.forEach {
            $0.isEnabled = false
        }
    }

    func uninstall() {
        pan.view?.removeGestureRecognizer(pan)
        suspended.forEach {
            $0.isEnabled = true
        }
        suspended.removeAll()
        cleanUp()
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let page,
              page.parkableRoom != nil,
              !finishing,
              page.navigationController?.transitionCoordinator == nil,
              page.navigationController?.topViewController === page else {
            return false
        }
        let velocity = pan.velocity(in: page.view)
        let start = pan.location(in: page.view).x - pan.translation(in: page.view).x
        return start < 40 && velocity.x > abs(velocity.y)
    }

    @objc private func drag(_ gesture: UIPanGestureRecognizer) {
        guard let page,
              let tabs,
              !finishing,
              let container = page.view.superview,
              let navigation = page.navigationController,
              navigation.topViewController === page else {
            return
        }
        if gesture.state == .began {
            page.view.endEditing(true)
            // UIKit owns the controller frame. Move a temporary snapshot so a cancelled
            // drag cannot leave a translated frame after a keyboard or navigation layout.
            guard let image = page.view.snapshotView(afterScreenUpdates: false),
                  let list = navigation.viewControllers.dropLast().last?.view else {
                return
            }
            let cover = UIView(frame: page.view.frame)
            cover.isUserInteractionEnabled = false
            cover.clipsToBounds = true
            cover.backgroundColor = IMUI.background
            if list.superview == nil {
                list.frame = cover.bounds
                cover.addSubview(list)
                insertedList = list
            } else if let previous = list.snapshotView(afterScreenUpdates: false) {
                previous.frame = cover.bounds
                cover.addSubview(previous)
            }
            image.frame = cover.bounds
            cover.addSubview(image)
            container.insertSubview(cover,
                                    aboveSubview: page.view)
            preview = image
            overlay = cover
        }
        guard let preview,
              let overlay else {
            return
        }
        let width = max(1,
                        overlay.bounds.width)
        let fraction = Self.progress(translation: gesture.translation(in: container).x,
                                     width: width)
        let cancelled = gesture.state == .cancelled || gesture.state == .failed || page.parkableRoom == nil
        let target = Self.destination(fraction: fraction,
                                      cancelled: cancelled)
        if !cancelled,
           gesture.state != .ended,
           target != .parked {
            preview.transform = CGAffineTransform(translationX: width * fraction,
                                                  y: 0)
            return
        }
        finishing = true
        let parked = target == .parked
        if parked,
           let room = page.parkableRoom {
            tabs.parkedChats.park(room)
        }
        let end: CGAffineTransform
        if parked {
            let dock = tabs.parkedChats.center(in: overlay)
            end = CGAffineTransform(translationX: dock.x - overlay.bounds.midX,
                                    y: dock.y - overlay.bounds.midY)
                .scaledBy(x: 52 / width,
                          y: 52 / max(1,
                                      overlay.bounds.height))
        } else {
            end = CGAffineTransform(translationX: target == .chat ? 0 : width,
                                    y: 0)
        }
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.22,
                       delay: 0,
                       options: [.curveEaseOut, .beginFromCurrentState]) {
            preview.transform = end
            preview.alpha = parked ? 0.1 : 1
        } completion: { [weak self] _ in
            guard let self,
                  finishing,
                  self.overlay === overlay else {
                return
            }
            insertedList?.removeFromSuperview()
            if target != .chat,
               navigation.topViewController === page,
               tabs.representsCurrentSession {
                navigation.popViewController(animated: false)
            }
            cleanUp()
        }
    }

    private func cleanUp() {
        insertedList?.removeFromSuperview()
        insertedList = nil
        finishing = false
        overlay?.removeFromSuperview()
        overlay = nil
        preview = nil
    }
}
