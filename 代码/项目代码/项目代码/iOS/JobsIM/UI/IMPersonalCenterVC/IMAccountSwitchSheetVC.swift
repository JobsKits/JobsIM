//
//  IMAccountSwitchSheetVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月29日，星期日.
//

import UIKit
import SnapKit       // 自动布局约束
import JobsIMCore    // 即时通讯基础模型与协议
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMAccountSwitchSheetVC: UIViewController,
                                    UITableViewDataSource,
                                    UITableViewDelegate,
                                    UIGestureRecognizerDelegate {

    private static let rowHeight: CGFloat = 64
    private static let inset: CGFloat = 8
    private var accounts: [IMJSON]
    private let currentUserID: String
    private let namespace = IMSession.shared.namespace
    private let family = IMSession.shared.currentCredentialPair?.familyID
    private let choose: (String?) -> Void
    private let confirmCurrentLogout: (UIViewController) -> Void
    private var remainingScrollAtPanStart: CGFloat = 0
    private var removalDrag: (account: IMJSON, cell: UITableViewCell)?
    private lazy var dismissPan = UIPanGestureRecognizer.byConfig { [weak self] (gesture: UIPanGestureRecognizer) in
        self?.handleDismissPan(gesture)
    }
        .byDelegate(self)
    private lazy var removalPan = UIPanGestureRecognizer.byConfig { [weak self] (gesture: UIPanGestureRecognizer) in
        self?.handleRemovalPan(gesture)
    }
        .byDelegate(self)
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
        .jobs_addGestureRetView(dismissPan)
        .jobs_addGestureRetView(removalPan)

    init(
        accounts: [IMJSON],
        currentUserID: String,
        confirmCurrentLogout: @escaping (UIViewController) -> Void,
        choose: @escaping (String?) -> Void
    ) {
        self.accounts = accounts
        self.currentUserID = currentUserID
        self.confirmCurrentLogout = confirmCurrentLogout
        self.choose = choose
        super.init(nibName: nil,
                   bundle: nil)
        byModalPresentationStyle(.pageSheet)
        sheetPresentationController?.detents = [.custom { [weak self] context in
            let window = self?.presentingViewController?.viewIfLoaded?.window
            let screenHeight = window?.bounds.height ?? context.maximumDetentValue
            let bottomInset = window?.safeAreaInsets.bottom ?? 0
            let contentHeight = (self?.rowContentHeight ?? 0) + Self.inset * 2
            return min(contentHeight,
                       context.maximumDetentValue,
                       max(1,
                           screenHeight / 2 - bottomInset))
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
        table.panGestureRecognizer.require(toFail: removalPan)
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
        if gestureRecognizer === removalPan {
            let velocity = removalPan.velocity(in: table)
            let location = removalPan.location(in: table)
            let translation = removalPan.translation(in: table)
            let start = CGPoint(x: location.x - translation.x,
                                y: location.y - translation.y)
            guard abs(velocity.x) > abs(velocity.y),
                  presentedViewController == nil,
                  !isBeingDismissed,
                  let row = table.indexPathForRow(at: start),
                  accounts.indices.contains(row.row),
                  let cell = table.cellForRow(at: row) else {
                return false
            }
            // Consume rightward drags so the table cannot treat them as account taps.
            removalDrag = velocity.x < 0 ? (accounts[row.row], cell) : nil
            return true
        }
        let velocity = dismissPan.velocity(in: view)
        return velocity.y > abs(velocity.x)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        return gestureRecognizer === dismissPan && otherGestureRecognizer === table.panGestureRecognizer
    }

    private func handleDismissPan(_ gesture: UIPanGestureRecognizer) {
        let distanceToTop = table.contentOffset.y + table.adjustedContentInset.top
        let translation = gesture.translation(in: view).y
        switch gesture.state {
        /// 记住按下时距离列表顶部的位置。
        case .began:
            remainingScrollAtPanStart = distanceToTop > 1 ? distanceToTop + translation : 0
        /// 列表拉回顶部后，继续向下拉才关闭弹层。
        case .ended:
            let pull = translation - remainingScrollAtPanStart
            guard !isBeingDismissed,
                  distanceToTop <= 1,
                  pull >= 36 || (pull >= 12 && gesture.velocity(in: view).y >= 500)
            else {
                return
            }
            dismiss(animated: true)
        /// 中途保留系统滚动反馈。
        default:
            break
        }
    }

    private func handleRemovalPan(_ gesture: UIPanGestureRecognizer) {
        guard let drag = removalDrag else {
            return
        }
        let distance = min(drag.cell.bounds.width,
                           max(0,
                               -gesture.translation(in: table).x))
        switch gesture.state {
        /// 整行随手指向左移动。
        case .began, .changed:
            drag.cell.byTransform(CGAffineTransform(translationX: -distance,
                                                    y: 0))
        /// 松手达到阈值才打开确认。
        case .ended:
            resetRemovalDrag(drag.cell)
            let threshold = min(96,
                                max(64,
                                    drag.cell.bounds.width * 0.24))
            if distance >= threshold {
                _ = confirmRemoval(drag.account,
                                   cell: drag.cell)
            }
        /// 手势被打断时直接复位。
        case .cancelled, .failed:
            resetRemovalDrag(drag.cell)
        /// 手势尚未开始。
        default:
            break
        }
    }

    private func resetRemovalDrag(_ cell: UITableViewCell) {
        removalDrag = nil
        let duration = UIAccessibility.isReduceMotionEnabled ? 0.0 : 0.18
        UIView.animate(withDuration: duration,
                       delay: 0,
                       options: [.beginFromCurrentState, .allowUserInteraction]) {
            cell.byTransform(.identity)
        }
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return accounts.count + 1
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = IMUI.cellTheme(UITableViewCell.make(style: .default,
                                                       reuseIdentifier: nil))
        guard indexPath.row < accounts.count else {
            return cell.byText(IMStrings.text("addAccount"))
                .byAccessibilityIdentifier("accountSwitch.add")
        }
        let account = accounts[indexPath.row]
        let userID = account["userId"].text
        let name = account.firstText("username",
                                     "displayName")
        let image = Data(base64Encoded: account["localAccountAvatar"].text).flatMap {
            UIImage.make(data: $0)
        }
        let actionTitle = userID == currentUserID ? "logout" : "deleteAction"
        let removeAction = UIAccessibilityCustomAction(name: IMStrings.text(actionTitle)) { [weak self, weak cell] _ in
            return self?.confirmRemoval(account,
                                        cell: cell) ?? false
        }
        cell.byText(name)
            .byImage(UIImage.makeTabAvatar(image ?? UIImage.make(named: "Logo"),
                                           pointSize: 44))
            .byIMThemeAccessoryType(.none)
            .byAccessibilityIdentifier("accountSwitch." + userID)
            .byAccessibilityCustomActions([removeAction])
        if userID == currentUserID {
            loadVisibleAvatar(for: account,
                              into: cell)
        }
        return cell
    }

    private func loadVisibleAvatar(
        for account: IMJSON,
        into cell: UITableViewCell
    ) {
        let path = account.firstText("avatarThumbnailURL",
                                     "avatarURL")
        guard !path.isEmpty else {
            return
        }
        let owner = namespace
        Task { [weak cell] in
            guard let image = await IMAvatarLoader.image(path,
                                                         namespace: owner,
                                                         maxPixelSize: 144),
                  IMSession.shared.namespace == owner,
                  let cell
            else {
                return
            }
            cell.byImage(UIImage.makeTabAvatar(image,
                                               pointSize: 44))
        }
    }

    private func confirmRemoval(
        _ account: IMJSON,
        cell: UITableViewCell?
    ) -> Bool {
        let session = IMSession.shared
        guard !session.demo,
              session.namespace == namespace,
              session.currentCredentialPair?.familyID == family,
              presentedViewController == nil,
              !isBeingDismissed,
              viewIfLoaded?.window != nil else {
            return false
        }
        if account["userId"].text == currentUserID {
            confirmCurrentLogout(self)
            return true
        }
        let name = account.firstText("username",
                                     "displayName")
        let avatar = (cell?.contentConfiguration as? UIListContentConfiguration)?.image
        let dialog = IMRemoveSavedAccountConfirmationVC(accountName: name,
                                                        avatar: avatar) { [weak self] in
            guard let self,
                  session.namespace == self.namespace,
                  session.currentCredentialPair?.familyID == self.family else {
                return
            }
            do {
                try session.authentication.hideSavedAccount(userID: account["userId"].text)
                self.accounts.removeAll {
                    $0["userId"] == account["userId"]
                }
                self.table.byReloadData()
                self.sheetPresentationController?.animateChanges {
                    self.sheetPresentationController?.invalidateDetents()
                }
            } catch {
                IMUI.alert(self,
                           message: error.localizedDescription)
            }
        }
        present(dialog,
                animated: true)
        return true
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath,
                              animated: true)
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
