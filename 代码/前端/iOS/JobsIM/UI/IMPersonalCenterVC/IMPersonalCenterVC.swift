//
//  IMPersonalCenterVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import JobsAvatarHistory
import JobsByUIKit
import JobsIMCore
import JobsIMTransport
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
final class IMPersonalCenterVC: IMBaseVC, UITableViewDataSource, UITableViewDelegate {
    private let rows = ["profile", "saved", "settings", "switchAccount"]
    private let avatarService = IMAvatarService()
    private var avatarHistory: [IMJSON] = []
    private var checkedCurrentAvatar: (localID: String?, serverID: String?)?
    private var avatarHistoryNamespace: IMNamespace?
    private var avatarHistoryFamily: String?
    private var avatarHistoryTask: Task<Void, Never>?
    private var avatarMutation: UUID?
    private lazy var avatarHeader = JobsAvatarHistoryHeader {
        IMAvatarView.make(pointSize: 192)
    }
    private lazy var displayName = IMUI.label("", style: .title1)
    private lazy var username = IMUI.label("", style: .subheadline, color: IMUI.secondary)
    private lazy var table = UITableView.make(style: .insetGrouped)
        .byDelegate(self).byDataSource(self).byBackgroundColor(IMUI.background)
        .byAccessibilityIdentifier("personal.list")
    private lazy var identityHeader = UIView()
    private lazy var logoutButton = IMUI.button(IMStrings.text("logout")) { [weak self] in
        self?.confirmLogout()
    }
        .byBackgroundColor(UIColor(red: 0.67, green: 0.12, blue: 0.17, alpha: 1))
        .byTitleColor(.white, for: .normal)
        .byCornerRadius(12)
        .byAccessibilityIdentifier("personal.logout")

    override func viewDidLoad() {
        hidesScreenHeader = true
        screenTitle = ""
        super.viewDidLoad()
        IMUI.stack(spacing: 6).byAlignment(.center)
            .byAddArrangedSubviews([displayName, username])
            .byAddTo(identityHeader) { make in
                make.top.greaterThanOrEqualToSuperview().offset(4)
                make.bottom.lessThanOrEqualToSuperview().inset(8)
                make.centerY.equalToSuperview()
                make.leading.trailing.equalToSuperview().inset(24)
            }
        table.byAddTo(content) { make in
            make.edges.equalToSuperview()
        }
        avatarHeader.configureAvatar = { [weak self] view, _ in
            guard let self, let avatar = view as? IMAvatarView else {
                return
            }
            avatar.show(self.session.displayedUser)
        }
        avatarHeader.configureHistoryAvatar = { [weak self] view, id in
            guard let self, let avatar = view as? IMAvatarView else {
                return
            }
            avatar.byCornerRadius(0)
            avatar.byBackgroundColor(IMUI.background)
            avatar.show(self.avatarProfile(for: id), allowsVideo: true, showsPlaceholder: id == nil, ownHistory: true)
        }
        avatarHeader.onHistoryVisibilityChanged = { view, visible in
            (view as? IMAvatarView)?.setPlaybackVisible(visible)
        }
        avatarHeader.onEdit = { [weak self] in self?.chooseAvatar() }
        avatarHeader.onRequestDelete = { [weak self] id in self?.confirmAvatarDeletion(id) }
        avatarHeader.onUserCollapse = { [weak self] id in self?.selectAvatar(id) }
        avatarHeader.attach(to: table)
        let footer = UIView()
        footer.frame.size.height = 72
        footer.byBackgroundColor(IMUI.background)
        logoutButton.byAddTo(footer) { make in
            make.top.equalToSuperview().offset(8)
            make.leading.trailing.equalToSuperview().inset(20)
            make.height.equalTo(48)
        }
        table.tableFooterView = footer
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshProfileIdentity()
        table.byReloadData()
        reloadAvatarHistory()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        avatarHeader.setVisible(true)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        avatarHeader.setVisible(false)
        avatarHeader.resetExpansion()
    }

    private var currentAvatarID: String? {
        let path = session.displayedUser["avatarURL"].text
        guard path.hasPrefix("/api/avatars/"), let id = path.split(separator: "/").last else {
            return nil
        }
        return String(id)
    }

    private func avatarProfile(for id: String?) -> IMJSON {
        guard let id else {
            return .null
        }
        if let item = avatarHistory.first(where: { $0["id"].text == id }) {
            return item
        }
        return id == currentAvatarID ? session.displayedUser : .null
    }

    func refreshProfileIdentity() {
        guard isViewLoaded else {
            return
        }
        if avatarHistoryNamespace != session.namespace || avatarHistoryFamily != session.currentCredentialPair?.familyID {
            avatarHistoryTask?.cancel()
            avatarHistory = session.ownProfilePresentation.history()
            checkedCurrentAvatar = nil
            avatarMutation = nil
            avatarHistoryNamespace = session.namespace
            avatarHistoryFamily = session.currentCredentialPair?.familyID
            avatarHeader.resetExpansion()
        }
        avatarHeader.editActionTitle = IMStrings.text("changeAvatar")
        avatarHeader.deleteActionTitle = IMStrings.text("avatarHistoryDelete")
        updateAvatarHeader()
        displayName.byText(session.displayedUser.firstText("displayName", "username"))
        let name = session.displayedUser["username"].text
        username.byText(name.isEmpty ? "" : "@" + name)
    }

    private var visibleCurrentAvatarID: String? {
        let localID = currentAvatarID
        if session.ownProfilePresentation.currentSelection == nil,
           let checkedCurrentAvatar, checkedCurrentAvatar.localID == localID {
            return checkedCurrentAvatar.serverID
        }
        return localID
    }

    private func updateAvatarHeader() {
        let currentID = visibleCurrentAvatarID
        let historyIDs = avatarHistory.map { $0["id"].text }.filter { $0 != currentID }
        avatarHeader.setContent(currentID: currentID, historyIDs: historyIDs)
    }

    private func reloadAvatarHistory() {
        guard !session.demo, session.token != nil, avatarMutation == nil else {
            return
        }
        avatarHistoryTask?.cancel()
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let localID = currentAvatarID
        let service = avatarService
        avatarHistoryTask = Task { [weak self] in
            guard let records = try? await service.history(), !Task.isCancelled,
                  let self, self.session.namespace == namespace, self.session.currentCredentialPair?.familyID == family else {
                return
            }
            self.avatarHistory = records
            let serverID = records.first { $0["current"] == .bool(true) }?["id"].text
            self.checkedCurrentAvatar = (localID, serverID)
            self.updateAvatarHeader()
            if serverID != localID, self.currentAvatarID == localID,
               self.session.ownProfilePresentation.currentSelection == nil {
                _ = try? await service.refreshAvatarProfile(namespace: namespace, family: family)
            }
        }
    }

    private func confirmAvatarDeletion(_ id: String) {
        guard !session.demo, avatarMutation == nil else {
            return
        }
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let title = IMStrings.text("avatarHistoryDelete")
        let alert = UIAlertController.make(title: title, message: IMStrings.text("avatarHistoryDeleteConfirm"), style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(UIAlertAction.make(title, style: .destructive) { [weak self] in
            guard let self, self.avatarMutation == nil, self.session.namespace == namespace,
                  self.session.currentCredentialPair?.familyID == family else {
                return
            }
            self.deleteAvatar(id)
        })
        present(alert, animated: true)
    }

    private func deleteAvatar(_ id: String) {
        mutateAvatar(id)
    }

    private func selectAvatar(_ id: String) {
        guard !session.demo, session.token != nil, avatarMutation == nil, id != visibleCurrentAvatarID,
              let avatar = avatarHistory.first(where: { $0["id"].text == id }) else {
            return
        }
        mutateAvatar(id, selection: avatar)
    }

    private func mutateAvatar(_ id: String, selection: IMJSON? = nil) {
        let mutation = UUID()
        avatarMutation = mutation
        avatarHistoryTask?.cancel()
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                if self.avatarMutation == mutation {
                    self.avatarMutation = nil
                    self.reloadAvatarHistory()
                }
            }
            do {
                if let selection {
                    try await self.avatarService.selectHistoryEntry(selection)
                } else {
                    try await self.avatarService.deleteHistoryEntry(id)
                }
            } catch is CancellationError {
                return
            }
            guard self.avatarMutation == mutation else {
                return
            }
            if selection == nil {
                self.avatarHistory.removeAll { $0["id"].text == id }
            }
            self.checkedCurrentAvatar = nil
            self.refreshProfileIdentity()
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard isViewLoaded,
              traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) else {
            return
        }
        table.byReloadData()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return rows.count
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        return identityHeader
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return UITableView.automaticDimension
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        avatarHeader.updateScroll(scrollView)
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        let wasExpanded = avatarHeader.isExpanded
        avatarHeader.endPull(in: scrollView)
        if !wasExpanded && avatarHeader.isExpanded {
            reloadAvatarHistory()
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let row = rows[indexPath.row]
        let title = ["profile": "myProfile", "saved": "mySaved"][row] ?? row
        return IMUI.cellTheme(UITableViewCell.make(style: .default, reuseIdentifier: nil))
            .byText(IMStrings.text(title))
            .byIMThemeAccessoryType(.disclosureIndicator)
            .byAccessibilityIdentifier("personal." + row)
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let controller: UIViewController
        switch rows[indexPath.row] {
        case "profile":
            controller = IMUserProfileVC(user:
            session.user)
        case "saved":
            controller = IMListVC(kind:
            .saved)
        case "settings":
            controller = IMSettingsVC()
        default:
            chooseAccount()
            return
        }
        controller.byHidesBottomBarWhenPushed(true)
        navigationController?.pushViewController(controller, animated: true)
    }

    private func chooseAvatar() {
        avatarService.presentChooser(from: self) { [weak self] in
            self?.reloadAvatarHistory()
        }
    }

    private func confirmLogout() {
        let alert = UIAlertController.make(title: IMStrings.text("logout"), message: IMStrings.text("logoutConfirmCurrent"),
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("logout"), style: .destructive) { [weak self] in
            guard let self else {
                return
            }
            if self.session.isDemonstrationEnvironment {
                self.session.leaveDemonstrationEnvironment()
                return
            }
            self.perform { [weak self] in
                guard let self else {
                    return
                }
                let wasDemo = self.session.demo
                await self.session.logout()
                if !wasDemo && self.session.token != nil {
                    throw IMAPIError(status: 0, code: "LOCAL_LOGOUT_NOT_SAVED", message: IMStrings.text("connectionNeeded"))
                }
            }
        })
        present(alert, animated: true)
    }

    private func chooseAccount() {
        let accounts = session.savedAccountChoices
        let namespace = session.namespace
        let sheet = IMAccountSwitchSheetVC(accounts: accounts, currentUserID: session.user["id"].text) {
            [weak self] accountID in
            guard let self, self.session.namespace == namespace else {
                return
            }
            if let accountID {
                self.perform { [weak self] in
                    guard let self, self.session.namespace == namespace else {
                        return
                    }
                    try await self.session.activateSavedAccount(id: accountID)
                }
            } else {
                self.session.beginAccountSwitch()
            }
        }
        present(sheet, animated: true)
    }
}

@MainActor
private final class IMAccountSwitchSheetVC: UIViewController, UITableViewDataSource, UITableViewDelegate,
                                          UIGestureRecognizerDelegate {
    private static let rowHeight: CGFloat = 64
    private static let inset: CGFloat = 8
    private let accounts: [IMJSON]
    private let currentUserID: String
    private let namespace = IMSession.shared.namespace
    private let choose: (String?) -> Void
    private var remainingScrollAtPanStart: CGFloat = 0
    private lazy var dismissPan = UIPanGestureRecognizer.byConfig { [weak self] (gesture: UIPanGestureRecognizer) in
        self?.handleDismissPan(gesture)
    }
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
        let contentHeight = rowContentHeight + Self.inset * 2
        sheetPresentationController?.detents = [.custom { [weak self] context in
            let window = self?.presentingViewController?.viewIfLoaded?.window
            let screenHeight = window?.bounds.height ?? context.maximumDetentValue
            let bottomInset = window?.safeAreaInsets.bottom ?? 0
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
        return gestureRecognizer === dismissPan && otherGestureRecognizer === table.panGestureRecognizer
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
