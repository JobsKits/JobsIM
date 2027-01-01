//
//  IMGroupVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsIMTransport       // 即时通讯请求与实例信任
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMGroupVC: IMBaseVC,
                       UITableViewDataSource,
                       UITableViewDelegate {

    private let onSearch: (([IMJSON]) -> Void)?
    private var conversation: IMJSON
    private let boundNamespace = IMSession.shared.namespace
    private let boundFamily = IMSession.shared.currentCredentialPair?.familyID
    private var members: [IMJSON] = []
    private var administratorPreview: [IMJSON] = []
    private var previewTask: Task<Void, Never>?
    private static let previewLimit = 4
    private var governance: IMJSON = .null
    private var hasPendingGovernance = false
    private var exiting = false
    private var memberCursor = ""
    private let groups = IMGroupGovernanceService()
    private var announcement: IMJSON = .null
    private var announcementEnabled = false
    private var announcementRoleProtected = false
    private var announcementPending = false
    private let announcements = IMAnnouncementService()
    private var isOwner: Bool {
        return conversation["ownerId"] == session.user["id"] && conversation["kind"].text == "group"
            && conversation["readOnly"] != .bool(true)
    }
    private var canDissolve: Bool {
        return !session.demo && isOwner && governance["role"].text == "owner"
            && governance["state"].text == "active" && !hasPendingGovernance
    }
    private var canShowLeave: Bool {
        return !session.demo && conversation["kind"].text == "group"
            && conversation["state"].text != "dissolved"
            && ((try? IMSyncProtocol.counter(conversation["membershipGeneration"])) ?? 0) > 0
    }
    private var hasActiveMembership: Bool {
        return !session.demo && governance["state"].text == "active"
            && conversation["readOnly"] != .bool(true) && !hasPendingGovernance
    }
    private var isManager: Bool {
        return hasActiveMembership && ["owner",
                                       "admin"].contains(governance["role"].text)
    }
    private var canAddMembers: Bool {
        return hasActiveMembership && permits(governance["policy"]["invitePermission"].text,
                                              fallback: "owner")
    }
    private var permissionActions: [String] {
        guard hasActiveMembership else {
            return []
        }
        var keys = isManager ? ["groupRenamePermission"] : []
        if isOwner {
            keys += ["groupInvitePermission",
                     "groupManageAdmins",
                     "transferOwner"]
        }
        return keys
    }
    private var actions: [String] {
        var keys: [String] = []
        if onSearch != nil {
            keys.append("searchChat")
        }
        if hasActiveMembership && permits(governance["policy"]["renamePermission"].text,
                                          fallback: "members") {
            keys.append("rename")
        }
        if announcementEnabled {
            keys.append("announcement")
            if isOwner && announcementRoleProtected && !announcement["version"].text.isEmpty
                && announcement["state"].text != "empty"
                && !announcementPending {
                keys.append("clearAnnouncement")
            }
            if announcementPending {
                keys.append("reconcileOriginal")
            }
        }
        if conversation["kind"].text == "group" && !session.demo {
            keys.append("groupGovernance")
        }
        return keys + ["report"]
    }
    private var exitActions: [String] {
        return (canShowLeave ? ["leave"] : []) + (canDissolve ? ["dissolveGroup"] : [])
    }
    private lazy var table = UITableView.make(style: .insetGrouped)
        .byRegisterCellOnID(CellCls: IMGroupRosterCell.self,
                            ID: "group.roster")
        .byDelegate(self)
        .byDataSource(self)
        .byBackgroundColor(IMUI.background)
    private var conversationName: String {
        return conversation.groupDisplayTitle ?? conversation["title"].text
    }

    init(
        conversation: IMJSON,
        onSearch: (([IMJSON]) -> Void)? = nil
    ) {
        self.conversation = conversation
        self.onSearch = onSearch
        super.init(nibName: nil,
                   bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = conversationName
        super.viewDidLoad()
        table.rowHeight = UITableView.automaticDimension
        table.estimatedRowHeight = 94
        table.byAddTo(content) { make in
            make.edges.equalToSuperview()
        }
        table.byEmptyButtonProvider { [weak self] in
            IMUI.emptyButton {
                self?.table.pullDownStart()
            }
        }
        IMUI.installPullRefresh(on: table) { [weak self] in
            self?.requestReload()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        requestReload()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        previewTask?.cancel()
    }

    override func syncProjectionChanged() {
        guard session.namespace == boundNamespace,
              let pair = session.currentCredentialPair,
              pair.familyID == boundFamily,
              pair.permitsCachedHistory(at: Date()),
              let rows = try? session.store.list("conversations",
                                                 namespace: boundNamespace),
              let value = rows.first(where: {
                  $0["id"] == conversation["id"]
              }),
              value["kind"].text == "group",
              let title = value.groupDisplayTitle,
              title != screenTitle else {
            return
        }
        screenTitle = title
        gk_navTitle = title
    }

    private func permits(
        _ value: String,
        fallback: String
    ) -> Bool {
        let role = governance["role"].text
        let permission = value.isEmpty ? fallback : value
        return permission == "members" || role == "owner" || (permission == "admins" && role == "admin")
    }

    private func requestReload() {
        Task {
            await reload()
        }
    }
    private func reload() async {
        let namespace = session.namespace
        previewTask?.cancel()
        defer {
            table.pullDownStop()
        }
        if !session.demo {
            do {
                let value = try await IMMessageListService().conversation(conversation["id"].text)
                guard session.namespace == namespace else {
                    return
                }
                conversation = value
                if !conversationName.isEmpty,
                   screenTitle != conversationName {
                    screenTitle = conversationName
                    gk_navTitle = screenTitle
                }
            } catch {
                if let denied = error as? IMAPIError,
                   [401,
                    403,
                    404].contains(denied.status) {
                    conversation = conversation.setting("readOnly",
                                                        .bool(true))
                        .setting("membershipGeneration",
                                 .null)
                    members = []
                }
            }
            let capabilities = try? await session.action("capabilities",
                                                         method: "GET")
            guard session.namespace == namespace else {
                return
            }
            announcementEnabled =
                capabilities?["features"]["announcements"] == .bool(true)
                && conversation["kind"].text == "group"
            announcementRoleProtected = capabilities?["features"]["role_admission"] == .bool(true)
            if announcementEnabled {
                announcementPending = (try? announcements.pending(conversation["id"].text)) != nil
                if announcementPending {
                    _ = try? await announcements.checkOriginal(conversation["id"].text)
                }
                announcement = (try? await announcements.load(conversation["id"].text)) ?? .null
                announcementPending = (try? announcements.pending(conversation["id"].text)) != nil
            } else {
                announcement = .null
            }
        }
        if session.demo {
            members = await session.list("conversations/\(conversation["id"].text)/members")
        } else {
            if conversation["kind"].text == "group" {
                governance = (try? await groups.load(conversation["id"].text)) ?? .null
                hasPendingGovernance = (try? groups.pending(conversation["id"].text)) != nil
            }
            let page = try? await groups.read(conversation["id"].text,
                                              suffix: "members?limit=50")
            guard session.namespace == namespace else {
                return
            }
            members = page?["items"].list ?? []
            memberCursor = page?["nextCursor"].text ?? ""
        }
        guard session.namespace == namespace,
              session.currentCredentialPair?.familyID == boundFamily else {
            return
        }
        refreshAdministratorPreview()
        table.reloadData()
        table.byReloadEmptyViewAuto()
    }

    private func refreshAdministratorPreview() {
        previewTask?.cancel()
        administratorPreview = []
        guard permissionActions.contains("groupManageAdmins") else {
            return
        }
        administratorPreview = Array(members.lazy.filter {
            $0["role"].text == "admin"
        }.prefix(Self.previewLimit))
        guard !memberCursor.isEmpty,
              administratorPreview.count < Self.previewLimit else {
            return
        }
        // The visible roster is paged. Resolve only the missing faces without expanding that roster.
        let id = conversation["id"].text
        let start = memberCursor
        previewTask = Task { [weak self] in
            var cursor = start
            while let self,
                  !Task.isCancelled,
                  !cursor.isEmpty,
                  administratorPreview.count < Self.previewLimit,
                  session.namespace == boundNamespace,
                  session.currentCredentialPair?.familyID == boundFamily {
                guard let page = try? await groups.read(id,
                                                        suffix: "members?limit=50&after=" + cursor),
                      !Task.isCancelled,
                      session.namespace == boundNamespace,
                      session.currentCredentialPair?.familyID == boundFamily,
                      let row = permissionActions.firstIndex(of: "groupManageAdmins") else {
                    return
                }
                let next = page["nextCursor"].text
                guard next.isEmpty || next > cursor else {
                    return
                }
                cursor = next
                let remaining = Self.previewLimit - administratorPreview.count
                let additional = page["items"].list.lazy.filter {
                    $0["role"].text == "admin"
                }.prefix(remaining)
                if !additional.isEmpty {
                    administratorPreview += additional
                    let path = IndexPath(row: row,
                                         section: 2)
                    if let cell = table.cellForRow(at: path) {
                        showAdministrators(in: cell)
                    }
                }
            }
        }
    }

    private func showAdministrators(in cell: UITableViewCell) {
        guard !administratorPreview.isEmpty else {
            return
        }
        let side: CGFloat = 30
        let step: CGFloat = 20
        let width = side + step * CGFloat(administratorPreview.count - 1)
        let stack = UIView.jobsMake { view in
            view.byFrame(CGRect(x: 0,
                                y: 0,
                                width: width,
                                height: side))
                .byUserInteractionEnabled(false)
                .byAccessibilityIdentifier("group.admins.preview")
        }
        for (index, member) in administratorPreview.enumerated() {
            let avatar = IMAvatarView.make(pointSize: side)
            avatar.show(member,
                        showsContactInitial: true)
            avatar.byBorderWidth(1.5)
                .byBorderColor(IMUI.panel)
                .byIsAccessibilityElement(false)
                .byAddTo(stack) { make in
                    make.leading.equalToSuperview().offset(step * CGFloat(index))
                    make.centerY.equalToSuperview()
                    make.width.height.equalTo(side)
                }
        }
        cell.byAccessoryView(stack)
        cell.accessibilityValue = administratorPreview.map {
            $0.firstText("displayName",
                         "username")
        }.joined(separator: ", ")
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        return 4
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        switch section {
        /// 根据成员是否可见及是否还有下一页确定成员区行数。
        case 0:
            return members.isEmpty && !canAddMembers ? 0 : (memberCursor.isEmpty ? 1 : 2)
        /// 每项群操作占一行。
        case 1:
            return actions.count
        /// 每项权限设置占一行。
        case 2:
            return permissionActions.count
        /// 按退出相关操作的数量展示行。
        default:
            return exitActions.count
        }
    }

    func tableView(
        _ tableView: UITableView,
        titleForHeaderInSection section: Int
    ) -> String? {
        switch section {
        /// 有成员或允许添加成员时展示成员区标题。
        case 0:
            return members.isEmpty && !canAddMembers ? nil : IMStrings.text("members")
        /// 存在可配置的权限时展示权限区标题。
        case 2:
            return permissionActions.isEmpty ? nil : IMStrings.text("groupPermissionSettings")
        /// 其他分区省略标题。
        default:
            return nil
        }
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        if indexPath.section == 0 && indexPath.row == 0 {
            let cell = tableView.dequeueReusableCell(withIdentifier: "group.roster",
                                                     for: indexPath) as! IMGroupRosterCell
            let remove: (() -> Void)? = isManager && members.contains {
                canRemove($0)
            }
                ? { [weak self] in
                    self?.showMemberPicker("removeMember")
                } : nil
            let add: (() -> Void)? = canAddMembers ? { [weak self] in
                self?.showMemberPicker("addMember")
            } : nil
            cell.configure(members: members,
                           ownerID: conversation["ownerId"].text,
                           open: { [weak self] in
                               self?.showMemberProfile($0)
                           },
                           remove: remove,
                           add: add)
            return cell
        }
        let key: String
        switch indexPath.section {
        /// 成员区的附加行用于加载更多成员。
        case 0:
            key = "loadMore"
        /// 按行读取群操作的显示项。
        case 1:
            key = actions[indexPath.row]
        /// 按行读取群权限的显示项。
        case 2:
            key = permissionActions[indexPath.row]
        /// 按行读取退出相关的显示项。
        default:
            key = exitActions[indexPath.row]
        }
        let cell = IMUI.cellTheme(UITableViewCell.make(style: .subtitle,
                                                       reuseIdentifier: nil))
            .byText(IMStrings.text(key == "leave" ? "groupLeaveChat" : key))
            .byAccessibilityIdentifier("group.settings." + key)
        if indexPath.section == 2,
           let field = policyField(key) {
            let value = governance["policy"][field].text
            cell.bySecondaryText(IMStrings.text(permissionLabel(value.isEmpty ? defaultPermission(field) : value)))
        } else if key == "groupManageAdmins" {
            showAdministrators(in: cell)
        } else if key == "report" {
            cell.byImage(IMReportComposerVC.makePoliceIcon(pointSize: 20))
        } else if key == "leave" || key == "dissolveGroup" {
            cell.bySelectionStyle(exiting ? .none : .default)
            // The list uses a content configuration. Changing textLabel alone leaves the themed foreground in place.
            var label = UIListContentConfiguration.cell()
            label.text = IMStrings.text(key == "leave" ? "groupLeaveChat" : key)
            label.textProperties.font = IMUI.font(.body)
            label.textProperties.color = IMUI.destructiveText
            if key == "leave" {
                label.textProperties.alignment = .center
                label.textProperties.color = IMUI.leaveGroupText
                cell.byIMThemeBackground(normal: .white,
                                         selected: IMUI.leaveGroupSelection)
            }
            cell.automaticallyUpdatesContentConfiguration = false
            cell.contentConfiguration = label
        }
        return cell
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath,
                              animated: true)
        let path = "conversations/" + conversation["id"].text
        let key: String
        switch indexPath.section {
        /// 点击成员区的附加行时加载下一页。
        case 0:
            key = "loadMore"
        /// 取出用户选中的群操作。
        case 1:
            key = actions[indexPath.row]
        /// 取出用户选中的权限设置。
        case 2:
            key = permissionActions[indexPath.row]
        /// 取出用户选中的退出操作。
        default:
            key = exitActions[indexPath.row]
        }
        if key == "searchChat" {
            onSearch?(members)
        } else if key == "groupGovernance" {
            let namespace = session.namespace
            byIMPush(IMGroupGovernanceVC(conversation: conversation["id"].text,
                                         onDissolved: { [weak self] in
                                             self?.returnToList(namespace: namespace)
                                         }))
        } else if key == "loadMore" {
            let cursor = memberCursor
            let namespace = session.namespace
            perform { [weak self] in
                guard let self,
                      !cursor.isEmpty else {
                    return
                }
                let page = try await groups.read(conversation["id"].text,
                                                 suffix: "members?limit=50&after=" + cursor)
                guard session.namespace == namespace,
                      memberCursor == cursor else {
                    return
                }
                members += page["items"].list
                memberCursor = page["nextCursor"].text
                refreshAdministratorPreview()
                table.reloadData()
            }
        } else if key == "rename" {
            rename(path: path)
        } else if let field = policyField(key) {
            choosePermission(field,
                             titleKey: key,
                             anchor: tableView.cellForRow(at: indexPath))
        } else if key == "groupManageAdmins" || key == "transferOwner" {
            showMemberPicker(key)
        } else if key == "announcement" {
            showAnnouncement()
        } else if key == "clearAnnouncement" {
            let version = announcement["version"].text
            IMUI.confirm(self,
                         title: IMStrings.text("clearAnnouncement"),
                         message: conversationName) { [weak self] in
                self?.perform { [weak self] in
                    guard let self else {
                        return
                    }
                    _ = try await self.announcements.clear(self.conversation["id"].text,
                                                           expectedVersion: version)
                    await self.reload()
                }
            }
        } else if key == "reconcileOriginal" {
            perform { [weak self] in
                guard let self else {
                    return
                }
                _ = try await self.announcements.checkOriginal(self.conversation["id"].text)
                await self.reload()
            }
        } else if key == "report" {
            IMReportVC.present(on: self,
                               type: "conversation",
                               id: conversation["id"].text)
        } else if key == "leave" {
            confirmMembershipChange(dissolving: false)
        } else if key == "dissolveGroup" {
            confirmMembershipChange(dissolving: true)
        }
    }

    private func rename(path: String) {
        guard hasActiveMembership,
              permits(governance["policy"]["renamePermission"].text,
                      fallback: "members"),
              let pair = session.currentCredentialPair else {
            return
        }
        IMUI.prompt(self,
                    title: IMStrings.text("rename"),
                    value: screenTitle) { [weak self] name in
            self?.perform { [weak self] in
                guard let self,
                      session.ownsSynchronization(namespace: pair.namespace,
                                                  family: pair.familyID) else {
                    return
                }
                _ = try await session.action(path,
                                             method: "PATCH",
                                             body: ["title": .string(name)],
                                             synchronizationFamily: pair.familyID)
                await reload()
            }
        }
    }

    private func policyField(_ key: String) -> String? {
        switch key {
        /// 将群名称修改权限映射到服务端字段。
        case "groupRenamePermission":
            return "renamePermission"
        /// 将邀请入群权限映射到服务端字段。
        case "groupInvitePermission":
            return "invitePermission"
        /// 其他操作没有对应的权限字段。
        default:
            return nil
        }
    }

    private func defaultPermission(_ field: String) -> String {
        return field == "renamePermission" ? "members" : "owner"
    }

    private func permissionLabel(_ value: String) -> String {
        switch value {
        /// 显示全体群成员可操作。
        case "members":
            return "groupPermissionMembers"
        /// 显示管理员可操作。
        case "admins":
            return "groupPermissionAdmins"
        /// 其余权限值按仅群主可操作展示。
        default:
            return "groupPermissionOwner"
        }
    }

    private func choosePermission(
        _ field: String,
        titleKey: String,
        anchor: UIView?
    ) {
        guard let pair = session.currentCredentialPair,
              field == "renamePermission" ? isManager : isOwner && hasActiveMembership else {
            return
        }
        let snapshot = governance
        let saved = snapshot["policy"][field].text
        let selected = saved.isEmpty ? defaultPermission(field) : saved
        let alert = UIAlertController.make(title: IMStrings.text(titleKey),
                                           message: nil,
                                           style: .actionSheet)
        for permission in ["members",
                           "admins",
                           "owner"] {
            let option = UIAlertAction.make(IMStrings.text(permissionLabel(permission))) { [weak self] in
                self?.perform { [weak self] in
                    guard let self,
                          session.ownsSynchronization(namespace: pair.namespace,
                                                      family: pair.familyID) else {
                        return
                    }
                    let id = conversation["id"].text
                    if field == "renamePermission" {
                        _ = try await groups.setRenamePermission(id,
                                                                 observed: snapshot,
                                                                 permission: permission)
                    } else {
                        _ = try await groups.setInvitePermission(id,
                                                                 observed: snapshot,
                                                                 permission: permission)
                    }
                    await reload()
                }
            }
            option.isEnabled = selected != permission
            alert.addAction(option)
        }
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        alert.popoverPresentationController?.sourceView = anchor ?? view
        IMUI.presentDialog(alert,
                           on: self)
    }

    private func showMemberProfile(_ person: IMJSON) {
        guard UUID(uuidString: person["id"].text) != nil else {
            return
        }
        let profile = IMUserProfileVC(user: person)
        profile.hidesBottomBarWhenPushed = true
        byIMPush(profile)
    }

    private func canRemove(_ person: IMJSON) -> Bool {
        return person["id"] != session.user["id"] && person["id"] != conversation["ownerId"]
            && person["role"].text != "owner" && (isOwner || person["role"].text == "member")
    }

    private func loadAllMembers(_ id: String) async throws -> [IMJSON] {
        var cursor = ""
        var result: [IMJSON] = []
        repeat {
            let suffix = "members?limit=50" + (cursor.isEmpty ? "" : "&after=" + cursor)
            let page = try await groups.read(id,
                                             suffix: suffix)
            let next = page["nextCursor"].text
            guard next.isEmpty || next != cursor else {
                throw IMSession.SessionError.invalidInstance
            }
            cursor = next
            result += page["items"].list
        } while !cursor.isEmpty
        return result
    }

    private func showMemberPicker(_ key: String) {
        guard presentedViewController == nil,
              hasActiveMembership,
              let pair = session.currentCredentialPair,
              canOpenMemberPicker(key) else {
            return
        }
        perform { [weak self] in
            guard let self else {
                return
            }
            let id = conversation["id"].text
            let current = try await loadAllMembers(id)
            let people: [IMJSON]
            if key == "addMember" {
                let memberIDs = Set(current.map {
                    $0["id"].text
                })
                let contacts = await session.contactsSnapshot()
                people = contacts.filter {
                    !memberIDs.contains($0["id"].text) && $0["id"].text != pair.userID
                }
            } else {
                people = current.filter {
                    canRemove($0)
                }
            }
            guard session.ownsSynchronization(namespace: pair.namespace,
                                              family: pair.familyID),
                  navigationController?.topViewController === self,
                  presentedViewController == nil else {
                return
            }
            let picker = IMGroupMemberSelectionVC(titleKey: key,
                                                  people: people) { [weak self] person in
                self?.chooseMember(person,
                                   for: key)
            }
            let navigation = UINavigationController.make(picker)
                .byModalPresentationStyle(.pageSheet)
            present(navigation,
                    animated: true)
        }
    }

    private func chooseMember(
        _ person: IMJSON,
        for key: String
    ) {
        guard hasActiveMembership,
              let pair = session.currentCredentialPair,
              UUID(uuidString: person["id"].text) != nil,
              canOpenMemberPicker(key),
              key == "addMember" || canRemove(person) else {
            return
        }
        let snapshot = governance
        let id = conversation["id"].text
        let memberID = person["id"].text
        let role = person["role"].text == "admin" ? "member" : "admin"
        let action: () -> Void = { [weak self] in
            self?.perform { [weak self] in
                guard let self,
                      session.ownsSynchronization(namespace: pair.namespace,
                                                  family: pair.familyID) else {
                    return
                }
                let path = "conversations/" + id + "/members"
                switch key {
                /// 提交所选用户的入群请求。
                case "addMember":
                    let response = try await session.action(path,
                                                            body: ["userId": person["id"]],
                                                            synchronizationFamily: pair.familyID)
                    if response["status"].text == "invited",
                       session.ownsSynchronization(namespace: pair.namespace,
                                                   family: pair.familyID),
                       let window = viewIfLoaded?.window {
                        let notice = String(format: IMStrings.text("groupInvitationPendingLine"),
                                            person.firstText("displayName",
                                                             "username"))
                        IMUI.showSuccessToast(notice,
                                              in: window,
                                              identifier: "group.memberPicker.invited")
                    }
                /// 附带成员代次移除用户，避免误删重新入群的成员。
                case "removeMember":
                    let removal = path + "/" + memberID + "?membershipGeneration=" + person["membershipGeneration"].text
                    _ = try await session.action(removal,
                                                 method: "DELETE",
                                                 synchronizationFamily: pair.familyID)
                /// 根据群信息快照更新成员的管理员角色。
                case "groupManageAdmins":
                    _ = try await groups.change(id,
                                                observed: snapshot,
                                                action: "role",
                                                changes: ["role": .string(role)],
                                                target: person)
                /// 以所选成员为目标转让群主身份。
                default:
                    _ = try await groups.change(id,
                                                observed: snapshot,
                                                action: "transfer",
                                                target: person)
                }
                await reload()
            }
        }
        if key == "addMember" {
            action()
        } else {
            let title = key == "groupManageAdmins" ? (role == "admin" ? "makeAdmin" : "makeMember") : key
            IMUI.confirm(self,
                         title: IMStrings.text(title),
                         message: person.firstText("displayName",
                                                   "username")) {
                action()
            }
        }
    }

    private func canOpenMemberPicker(_ key: String) -> Bool {
        switch key {
        /// 邀请成员遵循当前群的邀请权限。
        case "addMember":
            return canAddMembers
        /// 移除成员需要群管理权限。
        case "removeMember":
            return isManager
        /// 其余成员管理操作仅限群主。
        default:
            return isOwner
        }
    }

    private func confirmMembershipChange(dissolving: Bool) {
        let id = conversation["id"].text
        guard !exiting,
              presentedViewController == nil,
              let pair = session.currentCredentialPair,
              UUID(uuidString: id) != nil,
              (dissolving ? canDissolve : canShowLeave) else {
            return
        }
        if !dissolving,
           conversation["ownerId"] == session.user["id"] {
            IMUI.alert(self,
                       title: IMStrings.text("leave"),
                       message: IMStrings.text("groupOwnerLeaveHelp"))
            return
        }
        let observed = governance
        let membership = conversation["membershipGeneration"].text
        let key = dissolving ? "dissolveGroup" : "leave"
        let title = IMStrings.text(dissolving ? key : "groupLeaveChat")
        let message = dissolving ? IMStrings.text("groupDissolveHelp") : screenTitle
        let dialog = IMGroupExitConfirmationVC(title: title,
                                               prompt: message,
                                               confirmTitle: IMStrings.text(dissolving ? key : "groupExitAction")) { [weak self] in
            guard let self,
                  !self.exiting,
                  self.session.ownsSynchronization(namespace: pair.namespace,
                                                   family: pair.familyID) else {
                return
            }
            self.exiting = true
            self.perform {
                defer {
                    self.exiting = false
                }
                do {
                    if dissolving {
                        _ = try await self.groups.change(id,
                                                         observed: observed,
                                                         action: "dissolve")
                    } else {
                        let path = "conversations/\(id)/members/\(pair.userID)?membershipGeneration=\(membership)"
                        let response = try await self.session.authorized(synchronizationFamily: pair.familyID) { api, token in
                            return try await api.request(path,
                                                         method: "DELETE",
                                                         token: token)
                        }
                        guard response["status"] == .string("left"),
                              response["membershipGeneration"].text == membership else {
                            throw IMSession.SessionError.invalidInstance
                        }
                    }
                } catch {
                    await self.reload()
                    throw error
                }
                guard self.session.ownsSynchronization(namespace: pair.namespace,
                                                       family: pair.familyID) else {
                    return
                }
                self.returnToList(namespace: pair.namespace)
            }
        }
        IMUI.presentDialog(dialog,
                           on: self)
    }

    private func returnToList(namespace: IMNamespace) {
        guard session.namespace == namespace,
              let navigation = navigationController,
              navigation.viewControllers.contains(self) else {
            return
        }
        navigation.popToRootViewController(animated: true)
        Task { [session] in
            guard session.namespace == namespace else {
                return
            }
            await session.synchronizeAuthoritatively()
        }
    }

    private func showAnnouncement() {
        perform { [weak self] in
            guard let self else {
                return
            }
            let namespace = self.session.namespace
            let value = try await self.announcements.load(self.conversation["id"].text)
            guard self.session.namespace == namespace else {
                return
            }
            let active = value["state"].text == "active"
            let stateKey =
                value["state"].text == "expired"
                ? "announcementExpired"
                : value["state"].text == "empty" ? "announcementEmpty" : "announcementUnavailable"
            let preview = active ? try await self.announcements.preview(value) : IMStrings.text(stateKey)
            guard self.session.namespace == namespace,
                  self.viewIfLoaded?.window != nil else {
                return
            }
            self.announcement = value
            let dialog = UIAlertController.make(title: IMStrings.text("announcement"),
                                                message: preview,
                                                style: .alert)
            if active {
                dialog.addAction(
                    UIAlertAction.make(IMStrings.text("openSource")) { [weak self] in
                        self?.perform { [weak self] in
                            guard let self else {
                                return
                            }
                            let source = try await IMMessageListService().locate(value["message"])
                            guard self.session.namespace == namespace,
                                  source.message.firstText("contentVersion",
                                                           "version")
                                    == value["sourceVersion"].text,
                                  source.message["deleted"] != .bool(true),
                                  source.message["contentUnavailable"] != .bool(true)
                            else {
                                throw IMSession.SessionError.invalidInstance
                            }
                            self.byIMPush(IMChatVC(conversation: source.conversation,
                                                   focusMessageID: source.message["id"].text))
                        }
                    })
            }
            dialog.addAction(UIAlertAction.make(IMStrings.text("done"),
                                                style: .cancel) {})
            self.present(dialog,
                         animated: true)
        }
    }
}
