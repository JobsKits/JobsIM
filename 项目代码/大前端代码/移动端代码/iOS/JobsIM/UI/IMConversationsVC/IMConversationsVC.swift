//
//  IMConversationsVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit
import SnapKit               // 自动布局约束
import GKNavigationBarSwift  // 自定义导航栏与页面转场
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMConversationsVC: IMListVC {

    private var invitationPolling: Task<Void, Never>?
    private lazy var connectionNote = IMUI.label("",
                                                 style: .caption1,
                                                 color: IMUI.secondary)
        .byNumberOfLines(1)
        .byAccessibilityIdentifier("messages.connectionStatus")
        .byHidden(true)
    private lazy var connectionRetry = UIButton.sys().byTitle(IMStrings.text("messagesConnectionRetry"))
        .byTitleFont(IMUI.font(.caption1))
        .byContentInsets(.zero)
        .byTitleColor(IMUI.green)
        .byAccessibilityIdentifier("messages.retryConnection")
        .byHidden(true)
        .onTap { _ in
            IMSyncCoordinator.shared.retryConnection()
        }
    private lazy var connectionSubtitle = IMUI.stack(spacing: 0)
        .byAddArrangedSubviews([connectionNote.byTextAlignment(.center),
                                connectionRetry])
        .byHidden(true)
    private lazy var messagesNavigationTitle = IMRootVC.makeNavigationTitle(screenTitle,
                                                                            symbol: IMRootVC.messagesSymbol)
    private lazy var invitationInboxButton = IMUI.button(IMStrings.text("groupInvitationInbox")) { [weak self] in
        self?.showInvitations()
    }
        .byImage(UIImage.make(symbol: "envelope"))
        .byImagePlacement(.leading,
                          padding: 8)
        .byTintColor(IMUI.green)
        .byAccessibilityIdentifier("messages.groupInvitations")
        .byHidden(true)
    private lazy var editItem: UIBarButtonItem = {
        let item = UIBarButtonItem.make(image: UIImage.make(symbol: "checklist"))
            .onTap { [weak self] _ in
                self?.setBatchEditing(true)
            }
        item.accessibilityLabel = IMStrings.text("edit")
        item.accessibilityIdentifier = "messages.batchEdit"
        return item
    }()
    private lazy var doneItem = batchActionItem(title: "done",
                                                identifier: "messages.batchDone",
                                                background: IMUI.selection,
                                                foreground: IMUI.foreground) { [weak self] in
        self?.setBatchEditing(false)
    }
    private lazy var deleteItem = batchActionItem(title: "deleteAction",
                                                  identifier: "messages.batchDelete",
                                                  background: IMUI.conversationDeleteFill,
                                                  foreground: .white) { [weak self] in
        self?.confirmBatchConversationDeletion()
    }

    override var messageListSubtitle: UIView? {
        connectionSubtitle
    }
    override var messageListAction: UIButton? {
        invitationInboxButton
    }

    init() {
        super.init(kind: .conversations)
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        IMRootVC.installNavigationTitle(messagesNavigationTitle,
                                        on: self)
        connectionRetry.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(44).priority(999)
        }
        onNotification(IMSyncCoordinator.connectionStatusDidChange.rawValue,
                       queue: .main) { [weak self] _ in
            self?.updateConnectionStatus()
        }
        updateConnectionStatus()
    }

    override func applyNavigationAppearance() {
        super.applyNavigationAppearance()
        batchSelectionDidChange()
    }

    override func batchSelectionDidChange() {
        let left: UIBarButtonItem? = isBatchEditing ? doneItem : (hasEditableConversations ? editItem : nil)
        let right = isBatchEditing && hasBatchSelection ? deleteItem : nil
        if gk_navLeftBarButtonItem !== left {
            gk_navLeftBarButtonItem = left
        }
        if gk_navRightBarButtonItem !== right {
            gk_navRightBarButtonItem = right
        }
        left?.tintColor = IMUI.foreground
        (left?.customView?.subviews.first as? UIButton)?.byTitleColor(IMUI.foreground)
        (right?.customView?.subviews.first as? UIButton)?.byTitleColor(.white)
    }

    private func batchActionItem(
        title: String,
        identifier: String,
        background: UIColor,
        foreground: UIColor,
        action: @escaping () -> Void
    ) -> UIBarButtonItem {
        let button = IMUI.button(IMStrings.text(title),
                                 action: action)
            .byContentInsets(NSDirectionalEdgeInsets(top: 0,
                                                     leading: 10,
                                                     bottom: 0,
                                                     trailing: 10))
            .byBackgroundColor(background)
            .byTitleColor(foreground)
            .byAccessibilityIdentifier(identifier)
        let wrapper = UIView.jobsMake { _ in }
        button.byAddTo(wrapper) { make in
            make.edges.equalToSuperview()
        }
        wrapper.snp.makeConstraints { make in
            make.height.equalTo(44)
            make.width.equalTo(max(44,
                                   button.intrinsicContentSize.width))
        }
        let item = UIBarButtonItem.make(customView: wrapper)
        if #available(iOS 26, *) {
            item.hidesSharedBackground = true
        }
        return item
    }

    private func updateConnectionStatus() {
        // Demo has no transport and keeps the normal single-line navigation title.
        renderConnectionStatus(session.demo ? .connected : IMSyncCoordinator.shared.connectionStatus)
    }

    func renderConnectionStatus(_ status: IMSyncCoordinator.ConnectionStatus) {
        connectionNote.byText(IMStrings.text(status.titleKey ?? "chatConnecting"))
            .byHidden(status != .connecting && status != .catchingUp)
        connectionRetry.byHidden(status != .failed)
        connectionSubtitle.byHidden(status == .connected)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateConnectionStatus()
        invitationPolling?.cancel()
        invitationPolling = Task { [weak self] in
            while !Task.isCancelled {
                if UIApplication.shared.applicationState == .active,
                   let self,
                   !self.session.demo {
                    let items = try? await IMGroupInviteConfirmation.inbox()
                    if !Task.isCancelled {
                        self.invitationInboxButton.byHidden(items?.isEmpty != false)
                    }
                }
                do {
                    try await Task.sleep(for: .seconds(12))
                } catch {
                    return
                }
            }
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        invitationPolling?.cancel()
        invitationPolling = nil
    }

    func showInvitations(link: URL? = nil) {
        guard !session.demo,
              session.currentCredentialPair != nil else {
            return
        }
        byIMPush(IMGroupInvitationInboxVC(link: link).byHidesBottomBarWhenPushed(true))
    }
}
