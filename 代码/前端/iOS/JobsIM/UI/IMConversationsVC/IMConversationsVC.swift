//
//  IMConversationsVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import GKNavigationBarSwift
import JobsByUIKit
import JobsSwiftDSL
import UIKit

@MainActor
final class IMConversationsVC: IMListVC {
    private var invitationPolling: Task<Void, Never>?
    private lazy var messagesNavigationTitle = IMRootVC.makeNavigationTitle(
        screenTitle, symbol: IMRootVC.messagesSymbol, font: gk_navTitleFont)
    private lazy var invitationInboxButton = IMUI.button(IMStrings.text("groupInvitationInbox")) { [weak self] in
        self?.showInvitations()
    }
        .byImage(UIImage.make(symbol: "envelope"))
        .byImagePlacement(.leading, padding: 8)
        .byTintColor(IMUI.green)
        .byAccessibilityIdentifier("messages.groupInvitations")
        .byHidden(true)

    override var messageListAction: UIButton? { invitationInboxButton }

    init() {
        super.init(kind: .conversations)
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        IMRootVC.installNavigationTitle(messagesNavigationTitle, on: self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        invitationPolling?.cancel()
        invitationPolling = Task { [weak self] in
            while !Task.isCancelled {
                if UIApplication.shared.applicationState == .active, let self, !self.session.demo {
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
        guard !session.demo, session.currentCredentialPair != nil else {
            return
        }
        navigationController?.pushViewController(IMGroupInvitationInboxVC(link: link).byHidesBottomBarWhenPushed(true), animated: true)
    }
}
