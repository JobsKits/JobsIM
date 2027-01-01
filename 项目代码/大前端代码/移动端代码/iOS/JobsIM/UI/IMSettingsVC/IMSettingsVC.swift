//
//  IMSettingsVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import UserNotifications
import SnapKit               // 自动布局约束
import GKNavigationBarSwift  // 自定义导航栏与页面转场
import JobsToast             // 短时提示
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMSettingsVC: IMBaseVC,
                          UITableViewDataSource,
                          UITableViewDelegate {

    enum Scope {

        case general, data, account

        var titleKey: String {
            switch self {
            /// 应用级设置和工具分组。
            case .general:
                return "settings"
            /// 本人数据的导出和迁移。
            case .data:
                return "settingsDataTools"
            /// 本人身份的恢复、密码和注销。
            case .account:
                return "settingsAccountSecurity"
            }
        }
    }

    private enum PrivacyPreference: String,
                                    CaseIterable {

        case usernameSearchAllowed, joinGroup

        func read() async throws -> Bool {
            switch self {
            /// 从目录服务读取允许通过用户名接洽的状态。
            case .usernameSearchAllowed:
                return try await IMProfileDiscoveryService().usernameSearchAllowed()
            /// 从会话服务读取进群前的主动确认要求。
            case .joinGroup:
                return try await IMGroupInviteConfirmation.get()
            }
        }

        func write(_ enabled: Bool) async throws -> Bool {
            switch self {
            /// 只应用服务器已确认的用户名搜索偏好。
            case .usernameSearchAllowed:
                return try await IMProfileDiscoveryService().setUsernameSearchAllowed(enabled)
            /// 只应用服务器已确认的群邀请偏好。
            case .joinGroup:
                return try await IMGroupInviteConfirmation.set(enabled)
            }
        }
    }

    static let themePreferenceDidChange = IMThemePreference.didChange
    private let onConnectionChanged: (() -> Void)?
    private let scope: Scope
    private var collapsedGroups: Set<String> = []
    private var privacyValues: [PrivacyPreference: Bool] = [:]
    private var privacyRequests: [PrivacyPreference: Task<Void, Never>] = [:]
    private var changingPrivacy = Set<PrivacyPreference>()
    private var changingNotifications = false
    private var locationEnabled: Bool?
    private var locationRequest: Task<Void, Never>?
    private var changingLocation = false
    #if DEBUG
        private var dataResetFamily: String?
        private var dataResetAvailability: Task<Void, Never>?
        private var resettingData = false
    #endif
    private var sections: [(title: String, rows: [String])] = []
    private var notificationNoticeTask: Task<Void, Never>?
    private var notificationNoticeID = UUID()
    private lazy var notificationNotice = UIView.jobsMake {
        $0.byBackgroundColor(IMUI.greenFill)
            .byCornerRadius(12)
            .byHidden(true)
            .byUserInteractionEnabled(false)
            .byAccessibilityIdentifier("settings.notificationNotice")
    }
    private lazy var notificationNoticeText = IMUI.label("",
                                                         style: .subheadline,
                                                         color: JobsCor.white)
        .byNumberOfLines(0)
    private let icons = [
        "theme": "circle.lefthalf.filled", "language": "globe", "font": "textformat.size",
        "notifications": "bell", "notificationPreview": "eye", "devices": "laptopcomputer.and.iphone",
        "settingsDataTools": "externaldrive", "settingsAccountSecurity": "lock.shield", "cloudDraft": "doc.text",
        "usernameSearchAllowed": "magnifyingglass",
        "recoveryCodes": "key", "passwordChange": "lock.rotation", "accountDeletion": "person.crop.circle.badge.minus",
        "joinGroup": "person.2", "dataExport": "square.and.arrow.up", "personalMigration": "arrow.left.arrow.right",
        "receiptTitle": "doc.text", "backup": "externaldrive", "myReports": "flag", "shareLocation": "location",
        "connection": "network", "settingsServerAddress": "network",
        "crashReports": "waveform.path.ecg.rectangle", "debugDataReset": "externaldrive.badge.minus",
    ]
    private lazy var table = UITableView.make(style: .insetGrouped)
        .byDelegate(self)
        .byDataSource(self)
        .byBackgroundColor(IMUI.background)
        .byEstimatedSectionHeaderHeight(0)
        .byAccessibilityIdentifier("settings.list")

    init(
        scope: Scope = .general,
        onConnectionChanged: (() -> Void)? = nil
    ) {
        self.scope = scope
        self.onConnectionChanged = onConnectionChanged
        super.init(nibName: nil,
                   bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text(scope.titleKey)
        super.viewDidLoad()
        table.byAddTo(content) { [unowned self] make in
            make.top.leading.trailing.equalToSuperview()
            make.bottom.equalTo(self.view.snp.bottom)
        }
        notificationNotice.byAddTo(view) { [unowned self] make in
            make.top.equalTo(self.view.safeAreaLayoutGuide.snp.top).offset(8)
            make.leading.trailing.equalToSuperview().inset(16)
        }
        notificationNoticeText.byAddTo(notificationNotice) { make in
            make.edges.equalToSuperview().inset(12)
        }
        onNotification(IMStrings.languageDidChange.rawValue,
                       queue: .main) { [weak self] _ in
            self?.reloadLocalization()
        }
        onNotification(IMSession.serverConfigurationDidChange.rawValue,
                       queue: .main) { [weak self] _ in
            self?.reloadRows()
        }
        onNotification(Self.themePreferenceDidChange.rawValue,
                       queue: .main) { [weak self] _ in
            self?.refreshTheme()
        }
        reloadRows()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadRows()
        if scope == .general {
            refreshLocation()
            refreshPrivacyPreferences()
            refreshNotificationAuthorization()
            #if DEBUG
                refreshDataResetAvailability()
            #endif
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        guard scope == .general,
              isMovingFromParent,
              let root = tabBarController as? IMRootVC else {
            return
        }
        let refreshHome: @MainActor @Sendable () -> Void = { [weak root] in
            if root?.representsCurrentSession == false {
                IMSession.shared.changed?()
            }
        }
        if let transitionCoordinator {
            transitionCoordinator.animate(alongsideTransition: nil) { context in
                if !context.isCancelled {
                    refreshHome()
                }
            }
        } else {
            DispatchQueue.main.async(execute: refreshHome)
        }
    }

    override func syncProjectionChanged() {
        reloadRows()
    }

    private func refreshTheme() {
        table.byReloadData()
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        let group = sections[section]
        return collapsedGroups.contains(group.title) ? 0 : group.rows.count
    }

    func tableView(
        _ tableView: UITableView,
        viewForHeaderInSection section: Int
    ) -> UIView? {
        guard scope == .general else {
            return nil
        }
        let group = sections[section].title
        let header = IMCollapsibleHeader.make(title: IMStrings.text(group),
                                              identifier: "settings.group." + group,
                                              expanded: !collapsedGroups.contains(group)) { [weak self] in
            self?.toggleGroup(group)
        }
        return header.button
    }

    func tableView(
        _ tableView: UITableView,
        heightForHeaderInSection section: Int
    ) -> CGFloat {
        guard scope == .general else {
            return 12
        }
        return IMCollapsibleHeader.height(title: IMStrings.text(sections[section].title),
                                          width: tableView.bounds.width)
    }

    private func toggleGroup(_ group: String) {
        guard let index = sections.firstIndex(where: {
            $0.title == group
        }) else {
            return
        }
        if !collapsedGroups.insert(group).inserted {
            collapsedGroups.remove(group)
        }
        table.reloadSections(IndexSet(integer: index),
                             with: UIAccessibility.isReduceMotionEnabled ? .none : .automatic)
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let key = sections[indexPath.section].rows[indexPath.row]
        let isLocation = key == "shareLocation"
        let isDeploymentServer = key == "settingsServerAddress" && !session.demo && session.token == nil
        let privacy = PrivacyPreference(rawValue: key)
        let isNotification = key == "notifications" || key == "notificationPreview"
        let cell = UITableViewCell.make(style: isLocation || isDeploymentServer ? .subtitle : .value1,
                                        reuseIdentifier: nil)
        var detail = ""
        if isDeploymentServer {
            detail = IMAuthSettingsVC.initialServerAddress(for: session)
        } else if key == "connection" || key == "settingsServerAddress" {
            detail = session.demo ? "" : session.baseURL?.absoluteString ?? ""
        } else if key == "theme" {
            detail = IMStrings.text(IMThemePreference.current.rawValue)
        } else if key == "language" {
            detail = IMStrings.languageName
        } else if key == "font" {
            let value = UserDefaults.standard.integer(forKey: "fontScale")
            detail = IMStrings.text(value == 4 ? "large" : value == -2 ? "small" : "standard")
        } else if key == "notifications" {
            detail = IMStrings.text(IMNotifications.shared.enabled(namespace: session.namespace) ? "on" : "off")
        } else if key == "notificationPreview" {
            detail = IMStrings.text(UserDefaults.standard.bool(forKey: notificationPreviewKey) ? "on" : "off")
        } else if isLocation {
            detail = IMStrings.text("shareLocationHint")
        }
        #if DEBUG
            if key == "debugDataReset",
               resettingData {
                detail = IMStrings.text("debugDataResetInProgress")
            }
        #endif
        let destructive = key == "accountDeletion" || key == "debugDataReset"
        let titleKey = isDeploymentServer ? "settingsServerDeploymentSource"
            : ["theme": "settingsTheme", "language": "settingsLanguage"][key] ?? key
        let label = IMStrings.text(titleKey)
        IMUI.cellTheme(cell)
            .byText(label)
            .bySecondaryText(detail)
            .byIMThemeAccessoryType(isLocation || isNotification || privacy != nil || key == "theme"
                ? .none : .disclosureIndicator)
            .byAccessibilityIdentifier("settings." + key)
        if let symbol = isDeploymentServer ? "desktopcomputer.and.arrow.down" : icons[key] {
            cell.byImage(UIImage.make(symbol: symbol))
                .byImageView {
                    $0.byTintColor(destructive ? IMAccountDeletionVC.destructiveColor : IMUI.green)
                }
        }
        if destructive {
            cell.textLabel?.byTextColor(IMAccountDeletionVC.destructiveColor)
        }
        #if DEBUG
            if key == "debugDataReset" {
                cell.accessibilityTraits.insert(.button)
                if resettingData {
                    cell.accessibilityTraits.insert(.notEnabled)
                    cell.bySelectionStyle(.none)
                }
            }
        #endif
        if key == "theme" || key == "language" || isNotification {
            cell.accessibilityLabel = label
            cell.accessibilityValue = detail
            cell.accessibilityTraits.insert(.button)
        }
        if isDeploymentServer {
            cell.textLabel?.byNumberOfLines(0)
            cell.detailTextLabel?.byNumberOfLines(0)
            cell.accessibilityLabel = label
            cell.accessibilityValue = detail.isEmpty ? nil : detail
            cell.accessibilityTraits.insert(.button)
        }
        if isLocation {
            cell.detailTextLabel?.byNumberOfLines(0)
            cell.bySelectionStyle(.none)
                .byAccessoryView(makeLocationSwitch())
        }
        if let privacy {
            cell.bySelectionStyle(.none)
                .byAccessoryView(makePrivacySwitch(privacy))
        }
        return cell
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath,
                              animated: true)
        let key = sections[indexPath.section].rows[indexPath.row]
        if key == "theme" {
            advanceTheme()
        } else if key == "language" {
            byIMPush(IMLanguageSettingsVC())
        } else if key == "shareLocation" || PrivacyPreference(rawValue: key) != nil {
            return
        } else if key == "font" {
            showFontSizes()
        } else if key == "settingsDataTools" {
            byIMPush(IMSettingsVC(scope: .data))
        } else if key == "settingsAccountSecurity" {
            byIMPush(IMSettingsVC(scope: .account))
        } else if key == "cloudDraft" {
            byIMPush(IMCloudDraftsVC())
        } else if key == "connection" || key == "settingsServerAddress" {
            openConnectionSettings()
        } else if key == "notifications" {
            changeNotifications()
        } else if key == "notificationPreview" {
            let enabled = !UserDefaults.standard.bool(forKey: notificationPreviewKey)
            UserDefaults.standard.set(enabled,
                                      forKey: notificationPreviewKey)
            reloadRows()
            showNotificationNotice(notificationStatus("notificationPreview",
                                                      enabled: enabled))
        } else if key == "crashReports" {
            #if DEBUG
                if IMCrashDiagnostics.shared.reports().isEmpty {
                    JobsToast.show(text: IMStrings.text("crashReportsEmpty"),
                                   in: view.window,
                                   config: JobsToast.Config().byDuration(1.6)
                                       .byBackgroundColor(IMUI.greenFill))
                    return
                }
                present(IMCrashDiagnosticsVC.makeSheet(),
                        animated: true)
            #endif
        } else if key == "debugDataReset" {
            #if DEBUG
                confirmDataReset()
            #endif
        } else if key == "myReports" {
            byIMPush(IMReportVC())
        } else if key == "passwordChange" {
            guard !session.demo,
                  let pair = session.currentCredentialPair else {
                IMUI.alert(self,
                           message: IMStrings.text("connectionNeeded"))
                return
            }
            byIMPush(IMPasswordChangeVC(username: pair.username))
        } else if key == "accountDeletion" {
            guard !session.demo,
                  let pair = session.currentCredentialPair else {
                IMUI.alert(self,
                           message: IMStrings.text("connectionNeeded"))
                return
            }
            byIMPush(IMAccountDeletionVC(username: pair.username))
        } else if key == "dataExport" {
            guard !session.demo,
                  session.currentCredentialPair != nil else {
                IMUI.alert(self,
                           message: IMStrings.text("connectionNeeded"))
                return
            }
            byIMPush(IMDataExportVC())
        } else if key == "personalMigration" {
            guard !session.demo,
                  session.currentCredentialPair != nil else {
                IMUI.alert(self,
                           message: IMStrings.text("connectionNeeded"))
                return
            }
            byIMPush(IMMigrationVC())
        } else if key == "receiptTitle" {
            guard !session.demo,
                  session.currentCredentialPair != nil else {
                IMUI.alert(self,
                           message: IMStrings.text("connectionNeeded"))
                return
            }
            byIMPush(IMReceiptVC())
        } else if key == "backup" {
            exportHistory()
        } else if key == "recoveryCodes" {
            let explanation = IMRecoveryMaterialsIntroVC { [weak self] in
                self?.byIMPush(IMRecoveryMaterialsVC())
            }
            present(explanation,
                    animated: true)
        } else if key == "devices" {
            byIMPush(IMDevicesVC())
        } else {
            IMUI.prompt(self,
                        title: IMStrings.text(key),
                        value: session.user["displayName"].text) { [weak self] value in
                self?.perform {
                    guard let self else {
                        return
                    }
                    let ns = self.session.namespace
                    let user = try await self.session.action("me",
                                                             method: "PATCH",
                                                             body: ["displayName": .string(value)])
                    guard self.session.namespace == ns else {
                        return
                    }
                    self.session.user =
                        self.session.demo ? self.session.user.setting("displayName",
                                                                      .string(value)) : user
                    if !self.session.demo {
                        UserDefaults.standard.set(try JSONEncoder.make()
                            .encode(user),
                                                  forKey: "user:" + self.session.profile)
                    }
                    self.table.reloadData()
                }
            }
        }
    }

    private func reloadRows() {
        if scope == .data {
            var rows = ["dataExport",
                        "personalMigration",
                        "backup"]
            if session.personalStatesEnabled,
               let drafts = try? IMPersonalStateService().retainedDraftConversationIDs(),
               !drafts.isEmpty {
                rows.append("cloudDraft")
            }
            sections = [(scope.titleKey, rows)]
            table.byReloadData()
            return
        }
        if scope == .account {
            sections = [(scope.titleKey, ["recoveryCodes",
                                          "passwordChange",
                                          "accountDeletion"])]
            table.byReloadData()
            return
        }
        let needsConnection = session.serverConfigurationNeedsAttention
        let signedIn = session.demo || session.token != nil
        var basic = ["theme",
                     "language",
                     "font"]
        if signedIn {
            basic += ["notifications",
                      "notificationPreview"]
        }
        sections = [("settingsBasic", basic)]
        if signedIn {
            sections += [("settingsPrivacyGroup", ["shareLocation",
                                                   "usernameSearchAllowed",
                                                   "joinGroup"]),
                         ("settingsAccountGroup", ["devices",
                                                   "settingsAccountSecurity",
                                                   "myReports"]),
                         ("settingsStorageGroup", ["settingsDataTools"])]
        }
        if needsConnection && !signedIn {
            sections.append(("authSettings", ["connection"]))
        }
        #if DEBUG
            var debugRows: [String] = signedIn ? [] : ["settingsServerAddress"]
            if needsConnection && signedIn {
                debugRows.append("connection")
            }
            if signedIn && !needsConnection {
                debugRows.append("settingsServerAddress")
            }
            if signedIn {
                debugRows.append("receiptTitle")
            }
            if let dataResetFamily,
               dataResetFamily == session.currentCredentialPair?.familyID {
                debugRows.append("debugDataReset")
            }
            debugRows.append("crashReports")
            sections.append(("settingsDebug", debugRows))
        #endif
        table.byReloadData()
    }

    #if DEBUG
        private func refreshDataResetAvailability() {
            dataResetAvailability?.cancel()
            dataResetFamily = nil
            reloadRows()
            guard let family = session.currentCredentialPair?.familyID else {
                return
            }
            dataResetAvailability = Task { [weak self, session] in
                guard await IMDebugDataResetService.available(in: session),
                      !Task.isCancelled,
                      session.currentCredentialPair?.familyID == family else {
                    return
                }
                self?.dataResetFamily = family
                self?.reloadRows()
            }
        }

        private func confirmDataReset() {
            guard !resettingData,
                  let dataResetFamily,
                  dataResetFamily == session.currentCredentialPair?.familyID,
                  let address = session.baseURL?.absoluteString else {
                return
            }
            let message = address + "\n\n" + IMStrings.text("debugDataResetWarning")
            let dialog = UIAlertController.make(title: IMStrings.text("debugDataReset"),
                                                message: message,
                                                style: .alert)
                .byAddTextField { field in
                    field.byPlaceholder(IMStrings.text("debugDataResetAuthorizationCode"))
                        .bySecureTextEntry(true)
                        .byAutocapitalizationType(.none)
                        .byAutocorrectionType(.no)
                }
                .byAddTextField { field in
                    field.byPlaceholder("YES")
                        .byAutocapitalizationType(.none)
                        .byAutocorrectionType(.no)
                }
            dialog.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                                style: .cancel) {})
            let confirm = UIAlertAction.make(IMStrings.text("debugDataReset"),
                                             style: .destructive) { [weak self, weak dialog] in
                guard let self,
                      let fields = dialog?.textFields,
                      fields.count == 2,
                      let code = fields[0].text,
                      !code.isEmpty,
                      let phrase = fields[1].text,
                      phrase == "YES",
                      self.session.currentCredentialPair?.familyID == dataResetFamily else {
                    return
                }
                fields[0].byText("")
                self.runDataReset(confirmation: phrase,
                                  code: code)
            }
                .byEnabled(false)
            for field in dialog.textFields ?? [] {
                field.byAddAction(for: .editingChanged) { [weak dialog, weak confirm] _ in
                    guard let fields = dialog?.textFields,
                          fields.count == 2 else {
                        return
                    }
                    confirm?.byEnabled(fields[0].text?.isEmpty == false && fields[1].text == "YES")
                }
            }
            dialog.addAction(confirm)
            IMUI.presentDialog(dialog,
                               on: self)
        }

        private func runDataReset(
            confirmation: String,
            code: String
        ) {
            resettingData = true
            reloadRows()
            Task {
                defer {
                    resettingData = false
                    reloadRows()
                }
                do {
                    try await IMDebugDataResetService.execute(confirmation: confirmation,
                                                              code: code,
                                                              in: session)
                } catch {
                    IMUI.alert(self,
                               message: error.localizedDescription)
                }
            }
        }
    #endif

    private func makePrivacySwitch(_ preference: PrivacyPreference) -> UISwitch {
        let value = privacyValues[preference]
        return UISwitch.jobsMake { control in
            control.byOn(value == true)
                .byOnTintColor(IMUI.greenFill)
                .byEnabled(value != nil && !changingPrivacy.contains(preference))
                .byAccessibilityLabel(IMStrings.text(preference.rawValue))
                .byAccessibilityIdentifier("settings.switch." + preference.rawValue)
                .byAddAction(for: .valueChanged) { [weak self] sender in
                    self?.changePrivacy(preference,
                                        enabled: sender.isOn)
                }
        }
    }

    private func refreshPrivacyPreferences() {
        let family = session.currentCredentialPair?.familyID
        guard session.demo || family != nil else {
            return
        }
        let namespace = session.namespace
        let available: [PrivacyPreference] = session.demo ? [.usernameSearchAllowed] : PrivacyPreference.allCases
        for preference in available where !changingPrivacy.contains(preference) {
            privacyRequests[preference]?.cancel()
            privacyRequests[preference] = Task { [weak self] in
                let value = try? await preference.read()
                guard let self,
                      !Task.isCancelled,
                      self.session.namespace == namespace,
                      self.session.currentCredentialPair?.familyID == family else {
                    return
                }
                self.privacyValues[preference] = value
                self.reloadRows()
            }
        }
    }

    private func changePrivacy(
        _ preference: PrivacyPreference,
        enabled: Bool
    ) {
        let family = session.currentCredentialPair?.familyID
        guard (session.demo && preference == .usernameSearchAllowed || family != nil),
              changingPrivacy.insert(preference).inserted else {
            return
        }
        let namespace = session.namespace
        privacyRequests[preference]?.cancel()
        reloadRows()
        privacyRequests[preference] = Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.changingPrivacy.remove(preference)
                self.reloadRows()
            }
            do {
                let value = try await preference.write(enabled)
                guard self.session.namespace == namespace,
                      self.session.currentCredentialPair?.familyID == family else {
                    return
                }
                self.privacyValues[preference] = value
            } catch {
                guard self.session.namespace == namespace,
                      self.session.currentCredentialPair?.familyID == family,
                      self.viewIfLoaded?.window != nil else {
                    return
                }
                IMUI.alert(self,
                           message: error.localizedDescription)
            }
        }
    }

    private func makeLocationSwitch() -> UISwitch {
        return UISwitch.jobsMake { control in
            control.byOn(locationEnabled == true)
                .byOnTintColor(IMUI.greenFill)
                .byEnabled(!changingLocation)
                .byAccessibilityLabel(IMStrings.text("shareLocation"))
                .byAccessibilityIdentifier("settings.locationSwitch")
                .byAddAction(for: .valueChanged) { [weak self] sender in
                    self?.changeLocation(sender.isOn)
                }
        }
    }

    private func refreshLocation() {
        guard !session.demo,
              session.token != nil,
              !changingLocation else {
            return
        }
        locationRequest?.cancel()
        locationRequest = Task { [weak self] in
            guard let enabled = try? await IMLocationService().ownLocationEnabled(),
                  !Task.isCancelled else {
                return
            }
            self?.locationEnabled = enabled
            self?.reloadRows()
        }
    }

    private func changeLocation(_ enabled: Bool) {
        guard !changingLocation else {
            return
        }
        locationRequest?.cancel()
        changingLocation = true
        reloadRows()
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        locationRequest = Task { [weak self] in
            do {
                try await IMLocationService().setSharing(enabled)
                guard let self,
                      self.session.namespace == namespace,
                      self.session.currentCredentialPair?.familyID == family else {
                    return
                }
                self.locationEnabled = enabled
            } catch {
                guard let self,
                      self.session.namespace == namespace,
                      self.session.currentCredentialPair?.familyID == family else {
                    return
                }
                if !(error is CancellationError),
                   self.viewIfLoaded?.window != nil {
                    IMUI.alert(self,
                               message: error.localizedDescription)
                }
            }
            self?.changingLocation = false
            self?.reloadRows()
        }
    }

    private func reloadLocalization() {
        screenTitle = IMStrings.text(scope.titleKey)
        gk_navTitle = screenTitle
        reloadRows()
    }

    private func advanceTheme() {
        IMThemePreference.current.next.select()
    }

    private func openConnectionSettings() {
        let controller = IMAuthSettingsVC { [weak self] in
            self?.connectionChanged()
        }
        byIMPush(controller)
    }

    private func connectionChanged() {
        onConnectionChanged?()
        reloadRows()
    }

    private func showFontSizes() {
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let usesCloudPreferences = session.personalStatesEnabled
        let sheet = IMFontSizeSheetVC(allowsRetry: usesCloudPreferences) { [weak self] preset in
            guard let self,
                  self.session.namespace == namespace,
                  self.session.currentCredentialPair?.familyID == family else {
                throw IMSession.SessionError.noInstance
            }
            if usesCloudPreferences {
                if let preset {
                    try await self.session.setFontPreference(preset)
                } else {
                    try await self.session.retryPersonalState("me/preferences")
                }
            } else if let preset,
                      let scale = IMFontSizeSheetVC.presets.first(where: {
                          $0.key == preset
                      })?.scale {
                UserDefaults.standard.set(scale,
                                          forKey: "fontScale")
            }
            self.reloadRows()
        }
        present(sheet,
                animated: true)
    }

    private var notificationPreviewKey: String {
        return "notificationPreview:" + session.namespace.key
    }

    private func refreshNotificationAuthorization() {
        let namespace = session.namespace
        guard !session.demo,
              IMNotifications.shared.enabled(namespace: namespace) else {
            return
        }
        Task { [weak self] in
            let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            guard let self,
                  self.session.namespace == namespace,
                  !self.changingNotifications,
                  status == .denied || status == .notDetermined else {
                return
            }
            UserDefaults.standard.set(false,
                                      forKey: "notifications:" + namespace.key)
            self.reloadRows()
        }
    }

    private func changeNotifications() {
        guard !changingNotifications else {
            return
        }
        changingNotifications = true
        let namespace = session.namespace
        let enabled = !IMNotifications.shared.enabled(namespace: namespace)
        Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.changingNotifications = false
            }
            do {
                if enabled,
                   !self.session.demo {
                    try await IMNotifications.shared.request(namespace: namespace,
                                                             withoutPrompt: true)
                } else {
                    UserDefaults.standard.set(enabled,
                                              forKey: "notifications:" + namespace.key)
                    if !enabled {
                        IMNotifications.shared.clearAll(namespace: namespace)
                    }
                }
            } catch {
                guard self.session.namespace == namespace else {
                    return
                }
                self.showNotificationNotice(self.notificationStatus("notifications",
                                                                    enabled: false))
                return
            }
            guard self.session.namespace == namespace else {
                return
            }
            self.reloadRows()
            let actualValue = IMNotifications.shared.enabled(namespace: namespace)
            self.showNotificationNotice(self.notificationStatus("notifications",
                                                                enabled: actualValue))
        }
    }

    private func notificationStatus(
        _ key: String,
        enabled: Bool
    ) -> String {
        return IMStrings.text(key) + " · " + IMStrings.text(enabled ? "on" : "off")
    }

    private func showNotificationNotice(_ message: String) {
        guard view.window != nil else {
            return
        }
        notificationNoticeTask?.cancel()
        let noticeID = UUID()
        notificationNoticeID = noticeID
        notificationNoticeText.byText(message)
        notificationNotice.byHidden(false)
        view.byLayoutIfNeeded()
        let offset = CGAffineTransform(translationX: 0,
                                       y: -(notificationNotice.bounds.height + 8))
        let animate = !UIAccessibility.isReduceMotionEnabled
        if animate {
            notificationNotice.byTransform(offset)
                .byAlpha(0)
            UIView.jobsAnimateWithOptions(0.23,
                                          options: [.curveEaseOut, .beginFromCurrentState]) {
                self.notificationNotice.byTransform(.identity)
                    .byAlpha(1)
            }
        } else {
            notificationNotice.byTransform(.identity)
                .byAlpha(1)
        }
        UIAccessibility.post(notification: .announcement,
                             argument: message)
        notificationNoticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard let self,
                  !Task.isCancelled,
                  self.notificationNoticeID == noticeID else {
                return
            }
            if animate {
                UIView.jobsAnimateWithOptions(0.18,
                                              options: [.curveEaseIn, .beginFromCurrentState]) {
                    self.notificationNotice.byTransform(offset)
                        .byAlpha(0)
                } completion: { [weak self] _ in
                    guard let self,
                          self.notificationNoticeID == noticeID else {
                        return
                    }
                    self.notificationNotice.byHidden(true)
                }
            } else {
                self.notificationNotice.byHidden(true)
            }
        }
    }

    private func exportHistory() {
        perform { [weak self] in
            guard let self else {
                return
            }
            let data = try IMHistoryExport.data(store: self.session.store,
                                                namespace: self.session.namespace)
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(
                "JobsIM-history-" + self.session.namespace.key + "-" + UUID().uuidString + ".json")
            try data.write(to: file,
                           options: [.atomic, .completeFileProtection])
            let controller = UIActivityViewController.make([file])
            controller.completionWithItemsHandler = { _, _, _, _ in
                try? FileManager.default.removeItem(at: file)
            }
            controller.popoverPresentationController?.sourceView = self.view
            self.present(controller,
                         animated: true)
        }
    }
}
