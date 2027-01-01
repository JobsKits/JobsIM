//
//  IMReportVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMReportVC: IMBaseVC,
                        UITableViewDataSource,
                        UITableViewDelegate {

    private var items: [IMJSON] = []
    private let boundNamespace = IMSession.shared.namespace
    private lazy var table = UITableView.make(style: .insetGrouped)
        .byDataSource(self)
        .byDelegate(self)
        .byBackgroundColor(IMUI.background)
    static func present(
        on controller: IMBaseVC,
        type: String,
        id: String
    ) {
        controller.byIMPush(IMReportComposerVC(targetType: type,
                                               targetID: id,
                                               targetUserID: type == "user" ? id : nil))
    }
    override func viewDidLoad() {
        hidesBottomBarWhenPushed = true
        screenTitle = IMStrings.text("myReports")
        super.viewDidLoad()
        table.byAddTo(content) { make in
            make.edges.equalToSuperview()
        }
        table.byEmptyButtonProvider { [weak self] in
            IMUI.emptyButton {
                self?.table.pullDownStart()
            }
        }
        IMUI.installPullRefresh(on: table) { [weak self] in
            self?.reload()
        }
        reload()
    }
    private func reload() {
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.table.pullDownStop()
            }
            guard self.session.namespace == self.boundNamespace else {
                return
            }
            self.items = await self.session.list("reports")
            guard self.session.namespace == self.boundNamespace else {
                return
            }
            self.items += self.session.pendingComposedReports.map {
                $0.setting("composedIntent",
                           .bool(true))
            }
            self.items += try self.session.store.list("report-outbox",
                                                      namespace: self.session.namespace).map
            {
                                                          $0.setting("state",
                                                                     .string("unknown"))
                                                      }
            self.table.reloadData()
            self.table.byReloadEmptyViewAuto()
        }
    }
    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return items.count
    }
    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let item = items[indexPath.row]
        let cell = UITableViewCell.make(style: .subtitle,
                                        reuseIdentifier: nil)
            .byText(item["reason"].text)
            .bySecondaryText(
                [IMStrings.text(
                        [
                            "message": "reportMessage", "user": "reportUser",
                            "conversation": "reportConversation",
                        ][item["targetType"].text] ?? "report"),
                 IMStrings.text(item["state"].text),
                 item["id"].text,].joined(
                    separator: " · "))
        IMUI.cellTheme(cell)
        return cell
    }
    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath,
                              animated: true)
        let item = items[indexPath.row]
        guard session.namespace == boundNamespace else {
            return
        }
        if item["composedIntent"] == .bool(true) {
            IMUI.confirm(self,
                         title: IMStrings.text("retryOriginalReport"),
                         message: item["reason"].text) { [weak self] in
                self?.perform {
                    guard let self,
                          self.session.namespace == self.boundNamespace else {
                        return
                    }
                    _ = try await self.session.resumeReport(id: item["id"].text)
                    self.reload()
                }
            }
            return
        }
        guard item["state"].text == "unknown" else {
            return
        }
        perform { [weak self] in
            try await IMReportService().retry(item)
            self?.reload()
        }
    }
}
