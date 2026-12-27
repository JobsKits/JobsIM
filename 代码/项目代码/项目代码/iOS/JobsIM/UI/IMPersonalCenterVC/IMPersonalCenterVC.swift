//
//  IMPersonalCenterVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit
import SnapKit            // 自动布局约束
import JobsIMCore         // 即时通讯基础模型与协议
import JobsByUIKit        // UIKit 控件与配置封装
import JobsSwiftDSL       // 链式配置扩展
import JobsIMTransport    // 即时通讯请求与实例信任
import JobsAvatarHistory  // 头像历史组件

@MainActor
final class IMPersonalCenterVC: IMBaseVC,
                                UITableViewDataSource,
                                UITableViewDelegate {

    static let avatarPointSize: CGFloat = 192
    private let rows: [(key: String, title: String, icon: String)] = [("profile", "myProfile", "person.text.rectangle"),
                                                                      ("saved", "mySaved", "bookmark"),
                                                                      ("settings", "settings", "gearshape"),
                                                                      ("switchAccount", "switchAccount", "arrow.left.arrow.right"),]
    private let avatarService = IMAvatarService()
    private var avatarHistory: [IMJSON] = []
    private var checkedCurrentAvatar: (localID: String?, serverID: String?)?
    private var avatarHistoryNamespace: IMNamespace?
    private var avatarHistoryFamily: String?
    private var avatarHistoryTask: Task<Void, Never>?
    private var avatarMutation: UUID?
    private var avatarTransfer: IMAvatarService.Transfer?
    private weak var collapsedAvatarView: IMAvatarView?
    private lazy var avatarHeader = JobsAvatarHistoryHeader {
        IMAvatarView.make(pointSize: Self.avatarPointSize)
    }
    private lazy var displayName = IMUI.label("",
                                              style: .title1)
    private lazy var username = IMUI.label("",
                                           style: .subheadline,
                                           color: IMUI.secondary)
        .byNumberOfLines(1)
        .byLineBreakMode(.byTruncatingTail)
    private lazy var avatarUpload = IMAvatarUploadIndicator().onTap { [weak self] _ in
        self?.confirmCancelUpload()
    }
    private lazy var usernameRow = UIStackView.jobsMake { row in
        row.byAxis(.horizontal)
            .byAlignment(.center)
            .bySpacing(7)
            .byAddArrangedSubviews([username,
                                    avatarUpload])
    }
    private lazy var table = UITableView.make(style: .insetGrouped)
        .byDelegate(self)
        .byDataSource(self)
        .byBackgroundColor(IMUI.background)
        .byShowsVerticalScrollIndicator(false)
        .byAccessibilityIdentifier("personal.list")
    private static let logoutFooterMinimum: CGFloat = 80
    private static let logoutBottomInset: CGFloat = 16
    private lazy var identityHeader = UIView()
    private lazy var logoutFooter = UIView.jobsMake {
        $0.byBackgroundColor(IMUI.background)
    }
    private lazy var logoutButton = IMUI.button(IMStrings.text("logout")) { [weak self] in
        self?.confirmLogout()
    }
        .byBackgroundColor(IMUI.signOutFill)
        .byTitleColor(.white,
                      for: .normal)
        .byCornerRadius(12)
        .byAccessibilityIdentifier("personal.logout")

    override func viewDidLoad() {
        hidesScreenHeader = true
        screenTitle = ""
        super.viewDidLoad()
        IMUI.stack(spacing: 6).byAlignment(.center)
            .byAddArrangedSubviews([displayName,
                                    usernameRow])
            .byAddTo(identityHeader) { make in
                make.top.greaterThanOrEqualToSuperview().offset(4)
                make.bottom.lessThanOrEqualToSuperview().inset(8)
                make.centerY.equalToSuperview()
                make.leading.trailing.equalToSuperview().inset(24)
            }
        avatarUpload.snp.makeConstraints { make in
            make.width.equalTo(24).priority(999)
            make.height.equalTo(24).priority(999)
        }
        table.byAddTo(content) { make in
            make.edges.equalToSuperview()
        }
        avatarHeader.configureAvatar = { [weak self] view, id in
            guard let self,
                  let avatar = view as? IMAvatarView else {
                return
            }
            self.collapsedAvatarView = avatar
            let profile = id == nil ? self.session.displayedUser : self.avatarProfile(for: id)
            avatar.show(profile,
                        loopsVideoPreview: true,
                        ownHistory: true)
        }
        avatarHeader.configureHistoryAvatar = { [weak self] view, id in
            guard let self,
                  let avatar = view as? IMAvatarView else {
                return
            }
            avatar.byBackgroundColor(IMUI.background)
            avatar.setPlaybackVisible(false)
            avatar.show(self.avatarProfile(for: id),
                        allowsVideo: true,
                        showsPlaceholder: id == nil,
                        ownHistory: true)
            avatar.byCornerRadius(0)
        }
        avatarHeader.onHistoryVisibilityChanged = { view, visible in
            (view as? IMAvatarView)?.setPlaybackVisible(visible)
        }
        avatarHeader.onEdit = { [weak self] in
            self?.chooseAvatar()
        }
        avatarHeader.onRequestDelete = { [weak self] id in
            self?.confirmAvatarDeletion(id)
        }
        avatarHeader.onSuccessfulExpansion = { [weak self] in
            self?.collapsedAvatarView?.setPlaybackVisible(false)
            IMUI.playWhoosh()
        }
        avatarHeader.onUserCollapse = { [weak self] id in
            self?.collapsedAvatarView?.setPlaybackVisible(true)
            self?.selectAvatar(id)
        }
        avatarHeader.attach(to: table)
        logoutFooter.frame.size.height = Self.logoutFooterMinimum
        logoutButton.byAddTo(logoutFooter) { make in
            make.bottom.equalToSuperview().inset(Self.logoutBottomInset)
            make.leading.trailing.equalToSuperview().inset(20)
            make.height.equalTo(48)
        }
        table.tableFooterView = logoutFooter
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let visibleHeight = table.bounds.height - table.adjustedContentInset.top - table.adjustedContentInset.bottom
        let rowsBottom = table.rect(forSection: 0).maxY
        let footerHeight = max(Self.logoutFooterMinimum,
                               visibleHeight - rowsBottom)
        if abs(footerHeight - logoutFooter.bounds.height) > 0.5 {
            logoutFooter.frame.size.height = footerHeight
            table.tableFooterView = logoutFooter
        }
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
        collapsedAvatarView?.setPlaybackVisible(!avatarHeader.isExpanded)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        collapsedAvatarView?.setPlaybackVisible(false)
        avatarHeader.setVisible(false)
        avatarHeader.resetExpansion()
    }

    private var currentAvatarID: String? {
        let path = session.displayedUser["avatarURL"].text
        guard path.hasPrefix("/api/avatars/"),
              let id = path.split(separator: "/").last else {
            return nil
        }
        return String(id)
    }

    private func avatarProfile(for id: String?) -> IMJSON {
        guard let id else {
            return .null
        }
        if let item = avatarHistory.first(where: {
            $0["id"].text == id
        }) {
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
            avatarTransfer?.cancel()
            avatarTransfer = nil
            avatarUpload.hide()
            avatarHistoryNamespace = session.namespace
            avatarHistoryFamily = session.currentCredentialPair?.familyID
            avatarHeader.resetExpansion()
        }
        avatarHeader.editActionTitle = IMStrings.text("changeAvatar")
        avatarHeader.deleteActionTitle = IMStrings.text("avatarHistoryDelete")
        updateAvatarHeader()
        displayName.byText(session.displayedUser.firstText("displayName",
                                                           "username"))
        let name = session.displayedUser["username"].text
        username.byText(name.isEmpty ? "" : "@" + name)
    }

    private var visibleCurrentAvatarID: String? {
        let localID = currentAvatarID
        if session.ownProfilePresentation.currentSelection == nil,
           let checkedCurrentAvatar,
           checkedCurrentAvatar.localID == localID {
            return checkedCurrentAvatar.serverID
        }
        return localID
    }

    private func updateAvatarHeader() {
        let currentID = visibleCurrentAvatarID
        let historyIDs = avatarHistory.map {
            $0["id"].text
        }.filter {
            $0 != currentID
        }
        let family = session.ownProfilePresentation.cacheFamily(in: session.namespace)
        let videoIDs = Set((historyIDs + (currentID.map {
            [$0]
        } ?? [])).filter { id in
            if avatarProfile(for: id)["contentType"].text == "video/mp4" {
                return true
            }
            let file = IMAvatarLocalMedia.movie(id,
                                                namespace: session.namespace,
                                                family: family)
            return file.map {
                FileManager.default.fileExists(atPath: $0.path)
            } == true
        })
        avatarHeader.setContent(currentID: currentID,
                                historyIDs: historyIDs,
                                videoIDs: videoIDs)
    }

    private func reloadAvatarHistory() {
        guard !session.demo,
              session.token != nil,
              avatarMutation == nil else {
            return
        }
        avatarHistoryTask?.cancel()
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let localID = currentAvatarID
        let service = avatarService
        avatarHistoryTask = Task { [weak self] in
            guard let records = try? await service.history(),
                  !Task.isCancelled,
                  let self,
                  self.session.namespace == namespace,
                  self.session.currentCredentialPair?.familyID == family else {
                return
            }
            self.avatarHistory = records
            let serverID = records.first {
                $0["current"] == .bool(true)
            }?["id"].text
            self.checkedCurrentAvatar = (localID, serverID)
            self.updateAvatarHeader()
            if serverID != localID,
               self.currentAvatarID == localID,
               self.session.ownProfilePresentation.currentSelection == nil {
                _ = try? await service.refreshAvatarProfile(namespace: namespace,
                                                            family: family)
            }
        }
    }

    private func confirmAvatarDeletion(_ id: String) {
        guard !session.demo,
              avatarMutation == nil else {
            return
        }
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let title = IMStrings.text("avatarHistoryDelete")
        let alert = UIAlertController.make(title: title,
                                           message: IMStrings.text("avatarHistoryDeleteConfirm"),
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        alert.addAction(UIAlertAction.make(title,
                                           style: .destructive) { [weak self] in
            guard let self,
                  self.avatarMutation == nil,
                  self.session.namespace == namespace,
                  self.session.currentCredentialPair?.familyID == family else {
                return
            }
            self.deleteAvatar(id)
        })
        present(alert,
                animated: true)
    }

    private func deleteAvatar(_ id: String) {
        mutateAvatar(id)
    }

    private func selectAvatar(_ id: String) {
        guard !session.demo,
              session.token != nil,
              avatarMutation == nil,
              id != visibleCurrentAvatarID,
              let avatar = avatarHistory.first(where: {
                  $0["id"].text == id
              }) else {
            return
        }
        mutateAvatar(id,
                     selection: avatar)
    }

    private func mutateAvatar(
        _ id: String,
        selection: IMJSON? = nil
    ) {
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
                self.avatarHistory.removeAll {
                    $0["id"].text == id
                }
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

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return rows.count
    }

    func tableView(
        _ tableView: UITableView,
        viewForHeaderInSection section: Int
    ) -> UIView? {
        return identityHeader
    }

    func tableView(
        _ tableView: UITableView,
        heightForHeaderInSection section: Int
    ) -> CGFloat {
        return UITableView.automaticDimension
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        avatarHeader.updateScroll(scrollView)
    }

    func scrollViewDidEndDragging(
        _ scrollView: UIScrollView,
        willDecelerate decelerate: Bool
    ) {
        let wasExpanded = avatarHeader.isExpanded
        avatarHeader.endPull(in: scrollView)
        if !wasExpanded && avatarHeader.isExpanded {
            reloadAvatarHistory()
        }
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let row = rows[indexPath.row]
        return IMUI.cellTheme(UITableViewCell.make(style: .default,
                                                   reuseIdentifier: nil))
            .byText(IMStrings.text(row.title))
            .byImage(UIImage.make(symbol: row.icon))
            .byImageView {
                $0.byTintColor(IMUI.green)
            }
            .byIMThemeAccessoryType(.disclosureIndicator)
            .byAccessibilityIdentifier("personal." + row.key)
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath,
                              animated: true)
        let controller: UIViewController
        switch rows[indexPath.row].key {
        /// 打开当前账号的个人资料。
        case "profile":
            controller = IMUserProfileVC(user:
            session.user)
        /// 进入收藏列表。
        case "saved":
            controller = IMListVC(kind:
            .saved)
        /// 进入设置页面。
        case "settings":
            controller = IMSettingsVC()
        /// 其余入口直接调出账号选择器。
        default:
            chooseAccount()
            return
        }
        controller.byHidesBottomBarWhenPushed(true)
        byIMPush(controller)
    }

    private func chooseAvatar() {
        guard avatarUpload.isHidden else {
            return
        }
        let transfer = IMAvatarService.Transfer()
        avatarTransfer = transfer
        avatarService.presentChooser(from: self,
                                     transfer: transfer,
                                     videoUpload: { [weak self] state in
                                         guard let self,
                                               avatarTransfer === transfer else {
                                             return
                                         }
                                         switch state {
                                         /// 头像上传准备阶段先显示不定进度。
                                         case .preparing:
                                             avatarUpload.show(nil)
                                         /// 头像上传期间按已传比例更新进度。
                                         case let .uploading(fraction):
                                             avatarUpload.show(fraction)
                                         /// 头像传输结束后清除进度和任务引用。
                                         case .finished:
                                             avatarUpload.hide()
                                             avatarTransfer = nil
                                         }
                                     }) { [weak self] in
            self?.reloadAvatarHistory()
        }
    }

    private func confirmCancelUpload() {
        guard let transfer = avatarTransfer,
              !avatarUpload.isHidden,
              presentedViewController == nil else {
            return
        }
        let alert = UIAlertController.make(title: IMStrings.text("avatarCancelQuestion"),
                                           message: nil,
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("avatarContinueUpload"),
                                           style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("avatarCancelUpload"),
                                           style: .destructive) { [weak self] in
            guard let self,
                  self.avatarTransfer === transfer else {
                return
            }
            transfer.cancel()
            self.avatarTransfer = nil
            self.avatarUpload.hide()
        })
        present(alert,
                animated: true)
    }

    private func confirmLogout(from source: UIViewController? = nil) {
        let presenter = source ?? self
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let alert = UIAlertController.make(title: IMStrings.text("logout"),
                                           message: IMStrings.text("logoutConfirmCurrent"),
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("logout"),
                                           style: .destructive) { [weak self, weak presenter] in
            guard let self,
                  self.session.namespace == namespace,
                  self.session.currentCredentialPair?.familyID == family,
                  !self.session.authentication.loggingOut else {
                return
            }
            self.perform { [weak self, weak presenter] in
                guard let self,
                      self.session.namespace == namespace else {
                    return
                }
                let wasDemo = self.session.demo
                await self.session.logout()
                if !wasDemo,
                   self.session.namespace == namespace,
                   self.session.token != nil,
                   let presenter {
                    IMUI.presentFailure(IMAPIError(status: 0,
                                                   code: "LOCAL_LOGOUT_NOT_SAVED",
                                                   message: IMStrings.text("connectionNeeded")),
                                        on: presenter)
                }
            }
        })
        presenter.present(alert,
                          animated: true)
    }

    private func chooseAccount() {
        let accounts = session.savedAccountChoices
        let namespace = session.namespace
        let sheet = IMAccountSwitchSheetVC(accounts: accounts,
                                           currentUserID: session.user["id"].text,
                                           confirmCurrentLogout: { [weak self] presenter in
                                               self?.confirmLogout(from: presenter)
                                           }) { [weak self] accountID in
            guard let self,
                  self.session.namespace == namespace else {
                return
            }
            if let accountID {
                self.perform(failureTitle: IMStrings.text("savedAccountSwitchErrorTitle",
                                                          fallback: "Could not switch accounts")) { [weak self] in
                    guard let self,
                          self.session.namespace == namespace else {
                        return
                    }
                    let window = self.viewIfLoaded?.window
                    guard try await self.session.activateSavedAccount(id: accountID),
                          let window else {
                        return
                    }
                    IMUI.showSuccessToast(IMStrings.text("accountSwitchSuccess"),
                                          in: window,
                                          identifier: "accountSwitch.success")
                }
            } else {
                self.presentAddAccount()
            }
        }
        present(sheet,
                animated: true)
    }

    private func presentAddAccount() {
        if session.demo {
            session.beginAccountSwitch()
            return
        }
        guard session.token != nil,
              !session.authentication.loggingOut,
              !session.profileMutationInProgress else {
            return
        }
        let auth = IMAuthVC()
        let navigation = UINavigationController.make(auth)
            .byModalPresentationStyle(.fullScreen)
        auth.onReturnToApp = { [weak navigation] in
            navigation?.dismiss(animated: true)
        }
        present(navigation,
                animated: true)
    }

}
