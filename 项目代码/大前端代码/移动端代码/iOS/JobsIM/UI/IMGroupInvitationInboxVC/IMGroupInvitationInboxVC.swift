//
//  IMGroupInvitationInboxVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import UIKit
import SnapKit       // 自动布局约束
import JobsIMCore    // 即时通讯基础模型与协议
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMGroupInvitationInboxVC: IMBaseVC,
                                      UITableViewDataSource,
                                      UITableViewDelegate {

    private var invitations: [IMJSON] = []
    private var suggestedLink: URL?
    private var loadTask: Task<Void, Never>?
    private lazy var table = UITableView.make(style: .insetGrouped)
        .byDataSource(self)
        .byDelegate(self)
        .byBackgroundColor(IMUI.background)
        .byAccessibilityIdentifier("groupInvitations.list")

    init(link: URL? = nil) {
        suggestedLink = link
        super.init(nibName: nil,
                   bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("groupInvitationInbox")
        super.viewDidLoad()
        table.byAddTo(content) { make in
            make.edges.equalToSuperview()
        }
        table.byEmptyButtonProvider { [weak self] in
            IMUI.emptyButton {
                self?.load()
            }
        }
        IMUI.installPullRefresh(on: table) { [weak self] in
            self?.load()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        load()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        loadTask?.cancel()
    }

    private func load() {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.table.pullDownStop()
            }
            do {
                let items = try await IMGroupInviteConfirmation.inbox()
                guard !Task.isCancelled else {
                    return
                }
                self.invitations = items
                self.table.byReloadData()
                    .byReloadEmptyViewAuto()
                if let link = self.suggestedLink {
                    self.suggestedLink = nil
                    if let item = items.first(where: {
                        $0["id"].text == IMGroupInviteConfirmation.inviteID(in: link)
                    }) {
                        self.offerJoin(item,
                                       target: link)
                    } else {
                        IMUI.alert(self,
                                   message: IMStrings.text("groupInvitationUnavailable"))
                    }
                }
            } catch {
                if !Task.isCancelled && self.suggestedLink != nil {
                    IMUI.alert(self,
                               message: error.localizedDescription)
                }
            }
        }
    }

    private func offerJoin(
        _ item: IMJSON,
        target: URL
    ) {
        IMUI.confirm(self,
                     title: IMStrings.text("groupInvitationJoin"),
                     message: item["title"].text) { [weak self] in
            self?.perform { [weak self] in
                guard let self else {
                    return
                }
                let conversation = try await IMGroupInviteConfirmation.accept(target)
                guard let navigation = self.navigationController,
                      let index = navigation.viewControllers.firstIndex(of: self) else {
                    return
                }
                let chat = IMChatVC(conversation: conversation)
                navigation.setViewControllers(Array(navigation.viewControllers.prefix(index)) + [chat],
                                              animated: true)
            }
        }
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return invitations.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let item = invitations[indexPath.row]
        return IMUI.cellTheme(UITableViewCell.make(style: .subtitle,
                                                   reuseIdentifier: nil))
            .byText(item["title"].text)
            .bySecondaryText(IMStrings.text("groupInvitationJoin"))
            .byIMThemeAccessoryType(.disclosureIndicator)
            .byAccessibilityIdentifier("groupInvitation." + item["id"].text)
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath,
                              animated: true)
        let item = invitations[indexPath.row]
        if let url = URL(string: item["link"].text) {
            offerJoin(item,
                      target: url)
        }
    }
}
