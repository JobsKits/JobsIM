//
//  IMDevicesVC.swift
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
final class IMDevicesVC: IMBaseVC,
                         UITableViewDataSource,
                         UITableViewDelegate {

    private let boundNamespace = IMSession.shared.namespace
    private var devices: [IMJSON] = []
    private var currentID = ""
    private var expandedDevices: Set<String> = []
    private var revokingDevices: Set<String> = []
    private var loading = false
    private var revision = 0
    private lazy var table = UITableView.make(style: .insetGrouped)
        .byDelegate(self)
        .byDataSource(self)
        .byBackgroundColor(IMUI.background)
        .byRowHeight(UITableView.automaticDimension)
        .byEstimatedRowHeight(54)
        .bySectionHeaderHeight(UITableView.automaticDimension)
        .byEstimatedSectionHeaderHeight(56)
    private lazy var emptyState = IMUI.emptyButton { [weak self] in
        self?.table.pullDownStart()
    }.byHidden(true)
    private lazy var fractionalDate = ISO8601DateFormatter.make(options: [.withInternetDateTime, .withFractionalSeconds])
    private lazy var wholeDate = ISO8601DateFormatter.make()

    override func viewDidLoad() {
        screenTitle = IMStrings.text("devices")
        super.viewDidLoad()
        // Collapsed device sections still contain a real header but contribute no data rows.
        table.byEmptyAutoDisabled(true)
        table.byAddTo(content) { make in
            make.edges.equalToSuperview()
        }
        emptyState.byAddTo(content) { make in
            make.center.equalToSuperview()
            make.leading.greaterThanOrEqualToSuperview().inset(20)
            make.trailing.lessThanOrEqualToSuperview().inset(20)
        }
        IMUI.installPullRefresh(on: table) { [weak self] in
            self?.requestReload()
        }
        requestReload()
    }
    private func requestReload() {
        guard !loading else {
            return
        }
        loading = true
        let snapshotRevision = revision
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.loading = false
                self.table.pullDownStop()
                self.emptyState.byHidden(!self.devices.isEmpty)
            }
            let result = try await self.session.action("auth/sessions",
                                                       method: "GET")
            let activeDevice: String
            if result["currentDeviceId"].text.isEmpty {
                let context = try await self.session.action("auth/context",
                                                            method: "GET")
                activeDevice = context["deviceId"].text
            } else {
                activeDevice = result["currentDeviceId"].text
            }
            guard self.session.namespace == self.boundNamespace,
                  self.revision == snapshotRevision else {
                return
            }
            self.currentID = activeDevice
            var seen: Set<String> = []
            self.devices = result["items"].list.filter {
                let id = $0.firstText("deviceId",
                                      "id")
                return UUID(uuidString: id) != nil && seen.insert(id).inserted
            }
            self.expandedDevices.formIntersection(seen)
            self.table.byReloadData()
        }
    }
    func numberOfSections(in tableView: UITableView) -> Int {
        return devices.count
    }

    func tableView(
        _ tableView: UITableView,
        viewForHeaderInSection section: Int
    ) -> UIView? {
        let item = devices[section]
        let id = item.firstText("deviceId",
                                "id")
        let title = displayDeviceTitle(item)
        let expanded = expandedDevices.contains(id)
        let tint = IMCollapsibleHeader.tint(expanded: expanded)
        let current = id == currentID
        let subtitle = current ? IMStrings.text("currentDevice") : String(id.suffix(8))
        return UIButton.sys().byConfiguration(
                UIButton.Configuration.plain().byBaseForegroundColor(tint)
                    .byImagePlacement(.trailing)
                    .byImagePadding(12)
                    .byContentInsets(NSDirectionalEdgeInsets(top: 9,
                                                             leading: 12,
                                                             bottom: 9,
                                                             trailing: 12)))
            .byContentHorizontalAlignment(.leading)
            .byTitle(title)
            .bySubTitle(subtitle)
            .byImage(UIImage.make(symbol: expanded ? "chevron.up" : "chevron.down"))
            .byTitleFont(IMUI.font(IMCollapsibleHeader.titleStyle))
            .bySubTitleFont(IMUI.font(.footnote))
            .byTitleColor(tint)
            .byTintColor(tint)
            .bySubTitleColor(IMUI.secondary)
            .byAccessibilityIdentifier("device.section." + id)
            .byAccessibilityLabel(title + ", " + subtitle + ", "
                + IMStrings.text(expanded ? "deviceCollapse" : "deviceExpand"))
            .onTap { [weak self] _ in
                self?.toggleSection(id)
            }
    }

    private func toggleSection(_ id: String) {
        guard let section = devices.firstIndex(where: {
            $0.firstText("deviceId",
                         "id") == id
        }) else {
            return
        }
        if !expandedDevices.insert(id).inserted {
            expandedDevices.remove(id)
        }
        table.byReloadSections(IndexSet(integer: section),
                               with: UIAccessibility.isReduceMotionEnabled ? .none : .automatic)
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        let item = devices[section]
        let id = item.firstText("deviceId",
                                "id")
        guard expandedDevices.contains(id) else {
            return 0
        }
        return details(for: item).count + (currentID.isEmpty || id == currentID ? 0 : 1)
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let item = devices[indexPath.section]
        let id = item.firstText("deviceId",
                                "id")
        let rows = details(for: item)
        if indexPath.row == rows.count {
            return IMUI.cellTheme(UITableViewCell.make(style: .default,
                                                       reuseIdentifier: nil))
                .byText(IMStrings.text("revokeDevice"))
                .byTitleCor(JobsCor.systemRed)
                .byAccessibilityIdentifier("device.revoke." + id)
        }
        let detail = rows[indexPath.row]
        return IMUI.cellTheme(UITableViewCell.make(style: .subtitle,
                                                   reuseIdentifier: nil))
            .byText(IMStrings.text(detail.key))
            .bySecondaryText(detail.value)
            .byDetailTitleNumberOfLines(0)
            .bySelectionStyle(.none)
            .byAccessibilityIdentifier("device.detail." + id + "." + detail.key)
    }

    private func details(for item: IMJSON) -> [(key: String, value: String)] {
        return [("deviceIdentifier", item.firstText("deviceId",
                                                    "id")),
                ("deviceLoginTime", dateText(item["createdAt"].text)),
                ("deviceExpiryTime", dateText(item["expiresAt"].text)),].filter {
                    !$0.1.isEmpty
                }
    }

    private func dateText(_ time: String) -> String {
        guard let date = fractionalDate.date(from: time) ?? wholeDate.date(from: time) else {
            return time
        }
        let locale = IMStrings.languagePreference == "system" ? Locale.current : Locale(identifier: IMStrings.effectiveLanguage)
        return date.formatted(Date.FormatStyle(date: .abbreviated,
                                               time: .shortened).locale(locale))
    }

    private func displayDeviceTitle(_ item: IMJSON) -> String {
        let title = item.firstText("name",
                                   "deviceName",
                                   "deviceId",
                                   "id")
        let label = title.split(whereSeparator: \.isWhitespace).last?.lowercased()
        if item["platform"].text.lowercased() == "ios" || label == "ios" {
            return "iOS"
        }
        return title
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath,
                              animated: true)
        let item = devices[indexPath.section]
        let id = item.firstText("deviceId",
                                "id")
        guard indexPath.row == details(for: item).count,
              !currentID.isEmpty,
              id != currentID,
              !revokingDevices.contains(id)
        else {
            return
        }
        IMUI.confirm(self,
                     title: IMStrings.text("revokeDevice"),
                     message: displayDeviceTitle(item)
                         + "\n" + IMStrings.text("deviceRevokeRequiresSignIn")) { [weak self] in
            self?.revokeDevice(id)
        }
    }

    private func revokeDevice(_ id: String) {
        guard session.namespace == boundNamespace,
              !currentID.isEmpty,
              id != currentID,
              revokingDevices.insert(id).inserted else {
            return
        }
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.revokingDevices.remove(id)
            }
            _ = try await self.session.action("auth/sessions/" + id,
                                              method: "DELETE")
            guard self.session.namespace == self.boundNamespace else {
                return
            }
            self.revision += 1
            self.devices.removeAll {
                $0.firstText("deviceId",
                             "id") == id
            }
            self.expandedDevices.remove(id)
            self.table.byReloadData()
            self.emptyState.byHidden(!self.devices.isEmpty)
        }
    }
}
