//
//  IMAccountSwitchSheetVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月29日，星期日.
//

import UIKit

import JobsByUIKit
import JobsIMCore
import JobsSwiftDSL
import SnapKit

@MainActor
final class IMAccountSwitchSheetVC: UIViewController, UITableViewDataSource, UITableViewDelegate,
                                          UIGestureRecognizerDelegate {
    private static let rowHeight: CGFloat = 64
    private static let inset: CGFloat = 8
    private var accounts: [IMJSON]
    private let currentUserID: String
    private let namespace = IMSession.shared.namespace
    private let family = IMSession.shared.currentCredentialPair?.familyID
    private let choose: (String?) -> Void
    private var remainingScrollAtPanStart: CGFloat = 0
    private lazy var dismissPan = UIPanGestureRecognizer.byConfig { [weak self] (gesture: UIPanGestureRecognizer) in
        self?.handleDismissPan(gesture)
    }
    private lazy var removalSwipe = UISwipeGestureRecognizer.byConfig { [weak self] (gesture: UISwipeGestureRecognizer) in
        guard let self, let row = self.table.indexPathForRow(at: gesture.location(in: self.table)),
              self.accounts.indices.contains(row.row) else {
            return
        }
        _ = self.confirmRemoval(self.accounts[row.row])
    }.byDirection(.right)
    private var rowContentHeight: CGFloat {
        return CGFloat(accounts.count + 1) * Self.rowHeight
    }
    private lazy var table = UITableView.make(style: .plain)
        .byDataSource(self)
        .byDelegate(self)
        .byRowHeight(Self.rowHeight)
        .byBounces(false)
        .byScrollEnabled(false)
        .byBackgroundColor(IMUI.panel)
        .byAccessibilityIdentifier("accountSwitch.accounts")

    init(accounts: [IMJSON], currentUserID: String, choose: @escaping (String?) -> Void) {
        self.accounts = accounts
        self.currentUserID = currentUserID
        self.choose = choose
        super.init(nibName: nil, bundle: nil)
        byModalPresentationStyle(.pageSheet)
        sheetPresentationController?.detents = [.custom { [weak self] context in
            let window = self?.presentingViewController?.viewIfLoaded?.window
            let screenHeight = window?.bounds.height ?? context.maximumDetentValue
            let bottomInset = window?.safeAreaInsets.bottom ?? 0
            let contentHeight = (self?.rowContentHeight ?? 0) + Self.inset * 2
            return min(contentHeight, context.maximumDetentValue, max(1, screenHeight / 2 - bottomInset))
        }]
        sheetPresentationController?.prefersScrollingExpandsWhenScrolledToEdge = false
        sheetPresentationController?.prefersEdgeAttachedInCompactHeight = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.byBackgroundColor(IMUI.panel)
        table.byAddTo(view) { [unowned self] make in
            make.edges.equalTo(self.view.safeAreaLayoutGuide).inset(Self.inset)
        }
        dismissPan.delegate = self
        table.addGestureRecognizer(dismissPan)
        removalSwipe.delegate = self
        table.jobs_addGestureRetView(removalSwipe)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let available = table.bounds.height - table.adjustedContentInset.top - table.adjustedContentInset.bottom
        let needsScroll = rowContentHeight > available + 1
        if table.isScrollEnabled != needsScroll {
            table.byScrollEnabled(needsScroll)
        }
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === dismissPan else {
            return true
        }
        let velocity = dismissPan.velocity(in: view)
        return velocity.y > abs(velocity.x)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return (gestureRecognizer === dismissPan || gestureRecognizer === removalSwipe)
            && otherGestureRecognizer === table.panGestureRecognizer
    }

    private func handleDismissPan(_ gesture: UIPanGestureRecognizer) {
        let distanceToTop = table.contentOffset.y + table.adjustedContentInset.top
        let translation = gesture.translation(in: view).y
        switch gesture.state {
        case .began:
            remainingScrollAtPanStart = distanceToTop > 1 ? distanceToTop + translation : 0
        case .ended:
            let pull = translation - remainingScrollAtPanStart
            guard !isBeingDismissed, distanceToTop <= 1,
                  pull >= 36 || (pull >= 12 && gesture.velocity(in: view).y >= 500)
            else {
                return
            }
            dismiss(animated: true)
        default:
            break
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return accounts.count + 1
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = IMUI.cellTheme(UITableViewCell.make(style: .default, reuseIdentifier: nil))
        guard indexPath.row < accounts.count else {
            return cell
                .byText(IMStrings.text("addAccount"))
                .byAccessibilityIdentifier("accountSwitch.add")
        }
        let account = accounts[indexPath.row]
        let userID = account["userId"].text
        let name = account.firstText("username", "displayName")
        let image = Data(base64Encoded: account["localAccountAvatar"].text).flatMap {
            UIImage.make(data: $0)
        }
        cell.byText(name)
            .byImage(UIImage.makeTabAvatar(image ?? UIImage.make(named: "Logo"), pointSize: 44))
            .byIMThemeAccessoryType(.none)
            .byAccessibilityIdentifier("accountSwitch." + userID)
        cell.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: IMStrings.text("deleteAction")) { [weak self] _ in
                return self?.confirmRemoval(account) ?? false
            },
        ]
        if userID == currentUserID {
            loadVisibleAvatar(for: account, into: cell)
        }
        return cell
    }

    private func loadVisibleAvatar(for account: IMJSON, into cell: UITableViewCell) {
        let path = account.firstText("avatarThumbnailURL", "avatarURL")
        guard !path.isEmpty else {
            return
        }
        let owner = namespace
        Task { [weak cell] in
            guard let image = await IMAvatarLoader.image(path, namespace: owner, maxPixelSize: 144),
                IMSession.shared.namespace == owner, let cell
            else {
                return
            }
            cell.byImage(UIImage.makeTabAvatar(image, pointSize: 44))
        }
    }

    private func confirmRemoval(_ account: IMJSON) -> Bool {
        let session = IMSession.shared
        guard !session.demo, session.namespace == namespace, session.currentCredentialPair?.familyID == family,
              presentedViewController == nil,
              !isBeingDismissed, viewIfLoaded?.window != nil else {
            return false
        }
        let name = account.firstText("username", "displayName")
        let dialog = IMRemoveSavedAccountConfirmationVC(accountName: name) { [weak self] in
            guard let self, session.namespace == self.namespace,
                  session.currentCredentialPair?.familyID == self.family else {
                return
            }
            do {
                try session.authentication.hideSavedAccount(userID: account["userId"].text)
                self.accounts.removeAll { $0["userId"] == account["userId"] }
                self.table.byReloadData()
                self.sheetPresentationController?.animateChanges {
                    self.sheetPresentationController?.invalidateDetents()
                }
            } catch {
                IMUI.alert(self, message: error.localizedDescription)
            }
        }
        present(dialog, animated: true)
        return true
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.row < accounts.count {
            let account = accounts[indexPath.row]
            if account["userId"].text == currentUserID {
                dismiss(animated: true)
            } else {
                dismiss(animated: true) { [choose] in
                    choose(account["id"].text)
                }
            }
        } else {
            dismiss(animated: true) { [choose] in
                choose(nil)
            }
        }
    }
}
