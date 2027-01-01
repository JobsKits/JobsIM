//
//  IMUserProfileVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit
import SnapKit               // 自动布局约束
import BRPickerViewSwift     // 滚轮选择器与日期面板
import GKNavigationBarSwift  // 自定义导航栏与页面转场
import JobsToast             // 短时提示
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsIMTransport       // 即时通讯请求与实例信任
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMUserProfileVC: IMBaseVC,
                             UITextViewDelegate,
                             UITableViewDataSource,
                             UITableViewDelegate {

    private static let formLeadingInset: CGFloat = 16
    private var signatureEditorHeight: CGFloat {
        max(132,
            IMUI.font(.body).lineHeight * 3 + 24)
    }
    private enum Row: Equatable {

        case avatar, username, nickname, qrCodes, signature, uid, registered, birthday, address
        case contactHeading(IMProfileContactKind)
        case contactValue(IMProfileContactKind, String)
    }

    private enum Section {

        case identity, introduction, details, contacts

        var heading: String? {
            switch self {
            /// Identity remains visible and has no toggle.
            case .identity:
                return nil
            /// Signature and its character count.
            case .introduction:
                return "profileIntroductionSection"
            /// Account details and optional personal information.
            case .details:
                return "profileDetailsSection"
            /// Email addresses and telephone numbers.
            case .contacts:
                return "profileContactSection"
            }
        }

        var symbol: String? {
            switch self {
            /// 身份区不另配图标。
            case .identity:
                return nil
            /// 个人介绍区使用编辑图标。
            case .introduction:
                return "square.and.pencil"
            /// 详细资料区使用个人信息卡图标。
            case .details:
                return "person.text.rectangle"
            /// 联系方式区使用电话图标。
            case .contacts:
                return "phone"
            }
        }
    }

    private let observedUserID: String
    private let showsAvatarEditor: Bool
    private let avatarService = IMAvatarService()
    private lazy var contactService = IMProfileContactDetailsService()
    private let namespace = IMSession.shared.namespace
    private let credentialFamily = IMSession.shared.currentCredentialPair?.familyID
    private var profile: IMJSON
    private var editingRevision = UUID()
    private var formBaseline: [String: IMJSON]?
    private var restoredDraft = false
    private var keyboardBottom: Constraint?
    private var keyboardFrame: CGRect?
    private var restingScrollOffset: CGPoint?
    private weak var profileNavigation: UINavigationController?
    private var unavailable = false
    private var contactDetails = IMProfileContactDetails()
    private var contactReload: Task<Void, Never>?
    private var profileSave: Task<Void, Never>?
    private var pendingInlineSaves: [String: IMJSON] = [:]
    private var addressLookup: Task<Void, Never>?
    private var addressLookupID: UUID?
    private var addressAwaitingSave = false
    private var editableField: String?
    private let draftCollection = "profile-editing-draft"
    private struct FormSection: Equatable {

        let id: Section
        let rows: [Row]
    }
    private var sections: [FormSection] = []
    private var collapsedSections = Set<Section>()
    private lazy var table = UITableView.make(style: .insetGrouped)
        .byDataSource(self)
        .byDelegate(self)
        .byBackgroundColor(IMUI.background)
        .bySeparatorColor(IMUI.separator)
        .byRowHeight(UITableView.automaticDimension)
        .byEstimatedRowHeight(52)
        .byKeyboardDismissMode(.interactive)
        .byAccessibilityIdentifier("profile.table")
    private lazy var username = IMUI.field(IMStrings.text("username"))
        .byAccessibilityIdentifier("profile.username")
        .byAddAction(for: .editingChanged) { [weak self] _ in
            self?.usernameChanged()
        }
    private lazy var address = IMUI.field(IMStrings.text("profileAddress"))
        .byAccessibilityIdentifier("profile.address")
        .byTextContentType(.fullStreetAddress)
        .byAddAction(for: .editingChanged) { [weak self] _ in
            self?.addressChanged()
        }
        .byAddAction(for: [.editingDidBegin, .editingDidEnd]) { [weak self] _ in
            self?.refreshSaveAction()
        }
    private lazy var addressSpinner = UIActivityIndicatorView.jobsMake {
        $0.byColor(IMUI.green)
            .byFrame(CGRect(x: 0,
                            y: 0,
                            width: 40,
                            height: 28))
            .byAccessibilityIdentifier("profile.address.loading")
    }
    private var nickname = ""
    private var birthday = ""
    private var birthdayPicker: BRDatePicker?
    private lazy var copyUsernameButton = UIButton.sys().byImage("document.on.document".sysImg(pointSize: 17),
                                                                 for: .normal)
        .byTintColor(IMUI.green)
        .byAccessibilityLabel(IMStrings.text("profileCopyUsername"))
        .byAccessibilityIdentifier("profile.copyUsername")
        .onTap { [weak self] _ in
            self?.copyUsername()
        }
    private var signatureSectionHeader: IMCollapsibleHeader?
    private lazy var saveProfileButton = UIButton.sys().byTitle(IMStrings.text("save"),
                                                                for: .normal)
        .byTitleColor(IMUI.green,
                      for: .normal)
        .onTap { [weak self] _ in
            self?.saveProfileField()
        }
    private lazy var locateAddressButton = UIButton.sys().byImage("location.fill".sysImg(pointSize: 18))
        .byTintColor(IMUI.green)
        .byAccessibilityLabel(IMStrings.text("profileLocateAddress"))
        .byAccessibilityIdentifier("profile.address.locate")
        .onTap { [weak self] _ in
            self?.locateAddress()
        }
    private lazy var signature = UITextView.jobsMake {
        $0.byFont(IMUI.font(.body))
            .byTextColor(IMUI.foreground)
            .byBackgroundColor(IMUI.panel)
            .byTextContainerInset(UIEdgeInsets(top: 12,
                                               left: Self.formLeadingInset,
                                               bottom: 12,
                                               right: Self.formLeadingInset))
            .byCornerRadius(12)
            .byDelegate(self)
            .byAccessibilityIdentifier("profile.signature")
            .byAccessibilityLabel(IMStrings.text("profileSignature"))
        $0.textContainer.lineFragmentPadding = 0
    }
    private lazy var signaturePlaceholder = IMUI.label(IMStrings.text("profileSignaturePlaceholder"),
                                                       style: .body,
                                                       color: IMUI.secondary)
        .byUserInteractionEnabled(false)
    private lazy var editorAvatar = IMAvatarView.make(pointSize: 42)
        .byUserInteractionEnabled(false)
    private lazy var dismissKeyboardTap = UITapGestureRecognizer.byConfig { [weak self] (gesture: UITapGestureRecognizer) in
        guard let self,
              let current = self.editableInputs.first(where: {
                  $0.isFirstResponder
              }),
              !self.editableInputs.contains(where: {
                  $0.bounds.contains(gesture.location(in: $0))
              }) else {
            return
        }
        DispatchQueue.main.async { [weak self, weak current] in
            if current?.isFirstResponder == true {
                self?.view.byEndEditing(true)
            }
        }
    }
        .byCancelsTouchesInView(false)
    private var editableInputs: [UIView] {
        return [username,
                signature,
                address]
    }
    private lazy var status = IMUI.label("",
                                         style: .footnote,
                                         color: IMUI.secondary)
        .byNumberOfLines(0)
    private lazy var statusHeader = UIView.jobsMake { container in
        container.frame.size.height = 48
        status.byAddTo(container) { make in
            make.centerY.equalToSuperview()
            make.leading.trailing.equalToSuperview().inset(24)
        }
    }
    private lazy var usernameRow = {
        let prefix = IMUI.label("@",
                                style: .body,
                                color: IMUI.foreground)
        let icon = formIcon("person.text.rectangle")
        copyUsernameButton.snp.makeConstraints { make in
            make.width.height.equalTo(44)
        }
        let name = IMUI.stack(spacing: 0).byAxis(.horizontal)
            .byAlignment(.center)
            .byAddArrangedSubviews([prefix,
                                    username])
        return IMUI.stack(spacing: 8).byAxis(.horizontal)
            .byAlignment(.center)
            .byAddArrangedSubviews([icon,
                                    name,
                                    copyUsernameButton])
    }()
    private lazy var signatureRow: UIView = {
        let body = UIView.jobsMake { _ in }
        signature.byAddTo(body) { make in
            make.edges.equalToSuperview()
            make.height.equalTo(self.signatureEditorHeight)
        }
        signaturePlaceholder.byAddTo(body) { make in
            make.top.equalToSuperview().offset(12)
            make.leading.trailing.equalToSuperview().inset(Self.formLeadingInset)
        }
        return body
    }()
    private lazy var addressRow: UIStackView = {
        locateAddressButton.snp.makeConstraints { make in
            make.width.height.equalTo(44)
        }
        return IMUI.stack(spacing: 8)
            .byAxis(.horizontal)
            .byAlignment(.center)
            .byAddArrangedSubviews([formIcon("mappin.and.ellipse"),
                                    address,
                                    locateAddressButton])
    }()
    private var hasCurrentContext: Bool {
        return session.namespace == namespace && session.currentCredentialPair?.familyID == credentialFamily
    }
    private var isCurrentUser: Bool {
        return observedUserID == session.user["id"].text && !observedUserID.isEmpty
    }

    init(
        user: IMJSON,
        showsAvatarEditor: Bool = false
    ) {
        profile = user
        observedUserID = user["id"].text
        self.showsAvatarEditor = showsAvatarEditor
        super.init(nibName: nil,
                   bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text(isCurrentUser ? "myProfile" : "profile")
        super.viewDidLoad()
        table.byAddTo(content) { [unowned self] make in
            make.top.leading.trailing.equalToSuperview()
            self.keyboardBottom = make.bottom.equalToSuperview().constraint
        }
        address.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(44)
        }
        view.jobs_addGestureRetView(dismissKeyboardTap)
        onNotification(IMOwnProfilePresentation.didChange,
                       queue: .main) { [weak self] _ in
            self?.displayedProfileChanged()
        }
        observeKeyboard()
        if isCurrentUser,
           hasCurrentContext {
            profile = session.displayedUser
            contactDetails = contactService.cached()
        }
        render()
        if isCurrentUser,
           hasCurrentContext,
           let saved = try? session.store.list(draftCollection,
                                               namespace: namespace).first,
           saved["familyId"].text == (credentialFamily ?? "") {
            let baseline = IMProfileEdit.fields(profile)
            showFields(baseline.merging(IMProfileEdit.intentChanges(saved)) { _, edit in
                edit
            })
            restoredDraft = true
        }
    }

    private func formIcon(_ symbol: String) -> UIImageView {
        let image = UIImageView.jobsMake {
            $0.byImage(UIImage.make(symbol: symbol))
                .byTintColor(IMUI.green)
                .byContentMode(.scaleAspectFit)
        }
        image.snp.makeConstraints { make in
            make.size.equalTo(20)
        }
        return image
    }

    private func showStatus(_ key: String?) {
        status.byText(key.map(IMStrings.text))
        let header = key == nil ? nil : statusHeader
        if table.tableHeaderView !== header {
            table.byTableHeaderView(header)
        }
    }

    private func updateRows() {
        var identity: [Row] = [.username,
                               .nickname]
        if isCurrentUser {
            identity.append(.qrCodes)
            if showsAvatarEditor {
                identity.insert(.avatar,
                                at: 0)
            }
        }
        var facts: [Row] = [.uid,
                            .registered]
        if isCurrentUser || !profile["birthday"].text.isEmpty {
            facts.append(.birthday)
        }
        if isCurrentUser || !profile["address"].text.isEmpty {
            facts.append(.address)
        }
        let contacts: [Row] = IMProfileContactKind.allCases.flatMap { kind -> [Row] in
            let values = contactValues(for: kind)
            if isCurrentUser {
                return [.contactHeading(kind)] + values.map {
                    .contactValue(kind,
                                  $0)
                }
            }
            return values.map {
                .contactValue(kind,
                              $0)
            }
        }
        var current = [FormSection(id: .identity,
                                   rows: identity)]
        if isCurrentUser || !profile["signature"].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            current.append(FormSection(id: .introduction,
                                       rows: [.signature]))
        } else {
            signatureSectionHeader = nil
        }
        current.append(FormSection(id: .details,
                                   rows: facts))
        if !contacts.isEmpty {
            current.append(FormSection(id: .contacts,
                                       rows: contacts))
        }
        if sections != current {
            let contactsOnly = sections.last?.id == .contacts && current.last?.id == .contacts
                && sections.dropLast() == current.dropLast()
            sections = current
            if contactsOnly {
                table.reloadSections(IndexSet(integer: current.count - 1),
                                     with: .none)
            } else {
                table.byReloadData()
            }
        } else {
            refreshVisibleRows(isCurrentUser ? [.nickname,
                                                .birthday,
                                                .registered] : [.nickname,
                                                                .birthday,
                                                                .registered,
                                                                .address])
        }
    }

    private func refreshVisibleRows(_ selection: [Row]) {
        var visible: [IndexPath] = []
        for (section, group) in sections.enumerated() where sectionIsExpanded(section) {
            for (index, row) in group.rows.enumerated() where selection.contains(row) {
                let path = IndexPath(row: index,
                                     section: section)
                if table.cellForRow(at: path) != nil {
                    visible.append(path)
                }
            }
        }
        if !visible.isEmpty {
            table.reloadRows(at: visible,
                             with: .none)
        }
    }

    private var registeredAt: String {
        return IMSyncProtocol.date(profile["createdAt"].text).map {
            $0.formatted(.dateTime.year().month().day().hour().minute()
                .locale(Locale(identifier: IMStrings.effectiveLanguage)))
        } ?? IMStrings.text("profileFieldUnavailable")
    }

    private func contactValues(for kind: IMProfileContactKind) -> [String] {
        guard hasCurrentContext,
              !unavailable else {
            return []
        }
        if isCurrentUser {
            return contactDetails.listed(kind)
        }
        let legacy = profile["contactBindings"][kind.rawValue]
        let value = legacy["value"].text
        let verified = legacy["state"] == .string("bound") && !value.isEmpty ? [value] : []
        return verified
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return sectionIsExpanded(section) ? sections[section].rows.count : 0
    }

    private func sectionIsExpanded(_ rawSection: Int) -> Bool {
        return !collapsedSections.contains(sections[rawSection].id)
    }

    func tableView(
        _ tableView: UITableView,
        viewForHeaderInSection index: Int
    ) -> UIView? {
        let section = sections[index].id
        guard let heading = section.heading else {
            return nil
        }
        let expanded = sectionIsExpanded(index)
        let title = section == .introduction ? signatureSectionTitle : IMStrings.text(heading)
        let header = IMCollapsibleHeader.make(title: title,
                                              identifier: "profile.section." + heading,
                                              expanded: expanded,
                                              symbol: section.symbol,
                                              leadingInset: Self.formLeadingInset) { [weak self] in
            self?.toggleSection(section)
        }
        if section == .introduction {
            signatureSectionHeader = header
        }
        return header.button
    }

    func tableView(
        _ tableView: UITableView,
        heightForHeaderInSection section: Int
    ) -> CGFloat {
        let group = sections[section].id
        guard let heading = group.heading else {
            return 12
        }
        let title = group == .introduction ? signatureSectionTitle : IMStrings.text(heading)
        return IMCollapsibleHeader.height(title: title,
                                          width: tableView.bounds.width,
                                          symbol: group.symbol,
                                          leadingInset: Self.formLeadingInset)
    }

    private func toggleSection(_ section: Section) {
        guard section.heading != nil,
              let index = sections.firstIndex(where: {
                  $0.id == section
              }) else {
            return
        }
        let isCollapsing = collapsedSections.insert(section).inserted
        if isCollapsing {
            if section == .details {
                cancelAddressLookup()
            }
            if (section == .introduction && signature.isFirstResponder)
                || (section == .details && address.isFirstResponder) {
                view.byEndEditing(true)
            }
        } else {
            collapsedSections.remove(section)
        }
        table.reloadSections(IndexSet(integer: index),
                             with: UIAccessibility.isReduceMotionEnabled ? .none : .automatic)
    }

    func tableView(
        _ tableView: UITableView,
        heightForRowAt indexPath: IndexPath
    ) -> CGFloat {
        let row = sections[indexPath.section].rows[indexPath.row]
        if row == .signature {
            return signatureEditorHeight + 16
        }
        let factHeight = IMUI.font(.body).lineHeight + IMUI.font(.subheadline).lineHeight * 2 + 24
        switch row {
        /// 用户编号和注册时间按资料行高度展示，至少保留 72 点。
        case .uid, .registered:
            return max(72,
                       factHeight)
        /// 已填写生日时为日期详情预留行高。
        case .birthday where !birthday.isEmpty:
            return max(72,
                       factHeight)
        /// 查看他人的地址或联系方式时为多行文字预留高度。
        case .address where !isCurrentUser, .contactValue where !isCurrentUser:
            return max(72,
                       factHeight)
        /// 其余资料行由内容自动决定高度。
        default:
            return UITableView.automaticDimension
        }
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        switch sections[indexPath.section].rows[indexPath.row] {
        /// 显示当前头像和更换入口。
        case .avatar:
            let cell = infoCell("changeAvatar",
                                symbol: nil,
                                identifier: "profile.avatarEditor",
                                navigable: true)
            editorAvatar.frame.size = CGSize(width: 42,
                                             height: 42)
            editorAvatar.show(profile)
            return cell.byAccessoryType(.none)
                .byAccessoryView(editorAvatar)
        /// 展示用户名表单行。
        case .username:
            return formCell(usernameRow)
        /// 根据资料归属选择昵称标签。
        case .nickname:
            return infoCell(isCurrentUser ? "myProfileNickname" : "profileNickname",
                            symbol: "person",
                            identifier: "profile.nickname",
                            detail: formBaseline?["displayName"]?.text ?? nickname,
                            navigable: isCurrentUser)
        /// 提供个人二维码入口。
        case .qrCodes:
            return infoCell("myProfileQRCode",
                            symbol: "qrcode",
                            identifier: "profile.qrCodes",
                            navigable: true)
        /// 为个性签名编辑区保留上下间距。
        case .signature:
            return formCell(signatureRow,
                            verticalInset: 8,
                            horizontalInset: 0)
        /// 展示完整用户编号并绑定长按操作。
        case .uid:
            let cell = infoCell("profileUID",
                                symbol: "number",
                                identifier: "profile.profileUID",
                                detail: observedUserID,
                                multiline: true)
            cell.jobs_addGestureRetView(UILongPressGestureRecognizer.byConfig { [weak self] (gesture: UILongPressGestureRecognizer) in
                if gesture.state == .began {
                    self?.copyUID()
                }
            })
            return cell
        /// 展示账号注册时间。
        case .registered:
            return infoCell("profileRegisteredAt",
                            symbol: nil,
                            identifier: "profile.profileRegisteredAt",
                            detail: registeredAt,
                            icon: IMProfileClockView(),
                            multiline: true)
        /// 将生日转换为适合显示的日期。
        case .birthday:
            let date = Self.birthdayDisplay(birthday)
            return infoCell("profileBirthday",
                            symbol: "birthday.cake",
                            identifier: "profile.birthday",
                            detail: date.isEmpty ? IMStrings.text("profileBirthdayNotSet") : date,
                            navigable: isCurrentUser,
                            multiline: !date.isEmpty)
        /// 本人资料使用地址表单，其他用户仅展示地址。
        case .address:
            if isCurrentUser {
                return formCell(addressRow)
            }
            return infoCell("profileAddress",
                            symbol: "mappin.and.ellipse",
                            identifier: "profile.address",
                            detail: profile["address"].text,
                            multiline: true)
        /// 按联系方式类别生成分组标题。
        case .contactHeading(let kind):
            return contactHeading(kind)
        /// 他人的联系方式只读，本人的联系方式提供编辑入口。
        case .contactValue(let kind,
                           let value):
            if !isCurrentUser {
                return infoCell(kind.titleKey,
                                symbol: kind.symbol,
                                identifier: "profile." + kind.titleKey,
                                detail: value,
                                multiline: true)
            }
            return IMUI.cellTheme(UITableViewCell.make())
                .byText(contactDetails.verified(kind).contains(value) ? value + "  ✓ " + IMStrings.text("contactVerified") : value)
                .byTitleNumberOfLines(0)
                .byAccessoryType(.disclosureIndicator)
        }
    }

    private func formCell(
        _ body: UIView,
        verticalInset: CGFloat = 0,
        horizontalInset: CGFloat = 16
    ) -> UITableViewCell {
        let cell = IMUI.cellTheme(UITableViewCell.make())
            .bySelectionStyle(.none)
        body.byAddTo(cell.contentView) { make in
            make.leading.trailing.equalToSuperview().inset(horizontalInset)
            make.top.bottom.equalToSuperview().inset(verticalInset)
        }
        return cell
    }

    private func infoCell(
        _ title: String,
        symbol: String?,
        identifier: String,
        detail: String? = nil,
        icon: UIView? = nil,
        navigable: Bool = false,
        multiline: Bool = false
    ) -> UITableViewCell {
        let cell = IMUI.cellTheme(UITableViewCell.make())
            .byIMThemeAccessoryType(navigable && !unavailable ? .disclosureIndicator : .none)
            .bySelectionStyle(navigable && !unavailable ? .default : .none)
            .byAccessibilityIdentifier(identifier)
        guard let detail else {
            return cell.byText(IMStrings.text(title))
                .byImage(symbol.flatMap {
                    UIImage.make(symbol: $0)
                })
                .byImageView {
                    $0.byTintColor(IMUI.green)
                }
        }
        let heading = IMUI.label(IMStrings.text(title))
        let value = IMUI.label(detail,
                               style: .subheadline,
                               color: IMUI.secondary)
            .byNumberOfLines(multiline ? 0 : 1)
        let labels = IMUI.stack(spacing: multiline ? 3 : 12)
            .byAxis(multiline ? .vertical : .horizontal)
            .byAddArrangedSubviews([heading,
                                    value])
        if !multiline {
            value.byTextAlignment(.right)
            heading.setContentCompressionResistancePriority(.required,
                                                            for: .horizontal)
        }
        let content = IMUI.stack(spacing: 16).byAxis(.horizontal)
            .byAlignment(.center)
        if let icon {
            content.byAddArrangedSubview(icon)
            icon.snp.makeConstraints { make in
                make.size.equalTo(20)
            }
        } else if let symbol {
            content.byAddArrangedSubview(formIcon(symbol))
        }
        content.byAddArrangedSubview(labels)
            .byAddTo(cell.contentView) { make in
                make.leading.equalToSuperview().offset(18)
                make.trailing.equalToSuperview().inset(navigable ? 4 : 16)
                make.centerY.equalToSuperview()
                make.top.greaterThanOrEqualToSuperview().offset(8)
                make.bottom.lessThanOrEqualToSuperview().inset(8)
            }
        return cell
    }

    private func contactHeading(_ kind: IMProfileContactKind) -> UITableViewCell {
        let button = UIButton.sys().byImage("plus.circle.fill".sysImg(pointSize: 23),
                                            for: .normal)
            .byTintColor(IMUI.green)
            .byEnabled(!unavailable)
            .byAccessibilityLabel(IMStrings.text(kind.addTitleKey))
            .byAccessibilityIdentifier("profile.add." + kind.rawValue)
            .onTap { [weak self] _ in
                self?.addContact(kind)
            }
        button.frame.size = CGSize(width: 44,
                                   height: 44)
        return infoCell(kind.titleKey,
                        symbol: kind.symbol,
                        identifier: "profile." + kind.titleKey)
            .byAccessoryView(button)
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath,
                              animated: true)
        guard isCurrentUser,
              hasCurrentContext,
              !unavailable else {
            return
        }
        switch sections[indexPath.section].rows[indexPath.row] {
        /// 结束文字编辑后弹出头像选择器。
        case .avatar:
            view.byEndEditing(true)
            avatarService.presentChooser(from: self,
                                         didPublish: { [weak self] in
                                             guard let self,
                                                   self.hasCurrentContext else {
                                                 return
                                             }
                                             self.editorAvatar.show(self.session.displayedUser)
                                         })
        /// 打开昵称编辑器。
        case .nickname:
            editNickname()
        /// 收起键盘并进入个人二维码页面。
        case .qrCodes:
            view.byEndEditing(true)
            byIMPush(IMProfileQRCodeVC())
        /// 打开生日选择器。
        case .birthday:
            chooseBirthday()
        /// 按当前类别新增联系方式。
        case .contactHeading(let kind):
            addContact(kind)
        /// 将选中的联系方式带入编辑界面。
        case .contactValue(let kind,
                           let value):
            addContact(kind,
                       editing: value)
        /// 其他资料行不响应点击。
        default:
            return
        }
    }

    private func editNickname() {
        view.byEndEditing(true)
        let dialog = UIAlertController.make(title: IMStrings.text("myProfileNickname"),
                                            message: nil,
                                            style: .alert)
            .byAddTextField { [nickname] field in
                field.byText(nickname)
                    .byTextContentType(.nickname)
                    .byAccessibilityIdentifier("profile.nickname.input")
            }
        dialog.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                            style: .cancel) {})
        dialog.addAction(UIAlertAction.make(IMStrings.text("done")) { [weak self, weak dialog] in
            guard let self,
                  self.hasCurrentContext,
                  let text = dialog?.textFields?.first?.text,
                  let navigation = self.navigationController ?? self.profileNavigation else {
                return
            }
            let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
            self.nickname = name
            self.editingChanged()
            self.pendingInlineSaves["displayName"] = .string(name)
            self.submitPendingInlineEdits(onReturnTo: navigation)
        })
        IMUI.presentDialog(dialog,
                           on: self)
    }

    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    )
        -> UISwipeActionsConfiguration? {
        guard isCurrentUser,
              !unavailable,
              !birthday.isEmpty,
              sections[indexPath.section].rows[indexPath.row] == .birthday else {
            return nil
        }
        let action = UIContextualAction.makeConversationAction(title: IMStrings.text("profileClearBirthday"),
                                                               image: nil,
                                                               color: JobsCor.systemRed,
                                                               destructive: true) { [weak self] in
            guard let self,
                  self.hasCurrentContext else {
                return
            }
            self.birthday = ""
            self.refreshVisibleRows([.birthday])
            self.editingChanged()
        }
        return UISwipeActionsConfiguration.makeContactActions([action])
    }

    private func reloadContactDetails() {
        guard isCurrentUser,
              hasCurrentContext else {
            return
        }
        contactReload?.cancel()
        contactReload = Task { [weak self, contactService] in
            do {
                let result = try await contactService.list()
                guard let self,
                      !Task.isCancelled,
                      self.hasCurrentContext else {
                    return
                }
                self.contactDetails = result
                self.updateRows()
                self.table.byReloadData()
            } catch {
                return
            }
        }
    }

    private func addContact(
        _ kind: IMProfileContactKind,
        editing: String? = nil
    ) {
        guard isCurrentUser,
              hasCurrentContext,
              !unavailable,
              presentedViewController == nil else {
            return
        }
        view.byEndEditing(true)
        let editor = IMProfileContactEditorVC(kind: kind,
                                              existingValues: contactDetails.listed(kind),
                                              removeValue: { [weak self] value in
                                                  guard let self,
                                                        self.hasCurrentContext,
                                                        !self.unavailable else {
                                                      throw CancellationError()
                                                  }
                                                  self.contactReload?.cancel()
                                                  _ = try await self.contactService.remove(value,
                                                                                           kind: kind)
                                                  self.contactDetails = try await self.contactService.list()
                                                  self.updateRows()
                                                  return self.contactDetails.listed(kind)
                                              }) { [weak self] value in
            guard let self,
                  self.hasCurrentContext,
                  !self.unavailable else {
                throw CancellationError()
            }
            self.contactReload?.cancel()
            _ = try await self.contactService.add(value,
                                                  kind: kind)
            self.contactDetails = try await self.contactService.list()
            self.updateRows()
        }
        editor.editingValue = editing
        editor.verified = contactDetails.verified(kind)
        editor.deliveryAvailable = contactDetails.bindings["delivery"][kind.rawValue] == .bool(true)
        if kind == .phone, !editor.deliveryAvailable, !session.demo {
            Task { [weak editor, weak self] in
                guard let self,
                      let bootstrap = try? await self.session.verifyRestoreEpoch(),
                      self.hasCurrentContext,
                      bootstrap["features"]["sms_otp"] == .bool(true) else {
                    return
                }
                editor?.enableSMSSimulation()
            }
        }
        editor.replaceValue = { [weak self] previous, next in
            guard let self,
                  self.hasCurrentContext,
                  !self.unavailable else {
                throw CancellationError()
            }
            self.contactReload?.cancel()
            self.contactDetails = try await self.contactService.replace(previous,
                                                                        with: next,
                                                                        kind: kind)
            self.updateRows()
            self.table.byReloadData()
        }
        editor.sendVerification = { [contactService] value in
            return try await contactService.issue(value,
                                                      kind: kind)
        }
        editor.verifyCode = { [weak self] challenge, code in
            guard let self,
                  self.hasCurrentContext,
                  !self.unavailable else {
                throw CancellationError()
            }
            self.contactReload?.cancel()
            self.contactDetails = try await self.contactService.verify(challenge: challenge,
                                                                       code: code)
            self.updateRows()
            self.table.byReloadData()
        }
        present(editor,
                animated: true)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        profileNavigation = navigationController
        reloadProfile()
        reloadContactDetails()
    }

    private func displayedProfileChanged() {
        guard isViewLoaded,
              isCurrentUser,
              hasCurrentContext,
              !unavailable else {
            return
        }
        profile = session.displayedUser
        render(replaceEdits: !restoredDraft && profileSave == nil && !signature.isFirstResponder
            && formFields == formBaseline)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        cancelAddressLookup()
        view.byEndEditing(true)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        keyboardFrame = nil
        applyKeyboardLayout(duration: 0,
                            curve: 0)
        guard let navigation = profileNavigation,
              !navigation.viewControllers.contains(where: {
                  $0 === self
              }) else {
            return
        }
        profileNavigation = nil
        commitEdits(onReturnTo: navigation)
    }

    private func render(replaceEdits: Bool = true) {
        if replaceEdits {
            let fields = IMProfileEdit.fields(profile)
            formBaseline = fields
            showFields(fields)
        }
        let editable = isCurrentUser && !unavailable
        username.byEnabled(editable)
        address.byEnabled(editable)
        locateAddressButton.byEnabled(editable && addressLookup == nil)
        copyUsernameButton.byEnabled(!unavailable)
        signature.byEditable(editable)
        if showsAvatarEditor && isCurrentUser {
            editorAvatar.show(profile)
        }
        updateSignatureTitle()
        showStatus(unavailable ? "profileUnavailable" : (isCurrentUser ? nil : "profileReadOnly"))
        updateRows()
        refreshSaveAction()
    }

    private func showFields(_ fields: [String: IMJSON]) {
        username.byText(fields["username"]?.text)
        nickname = fields["displayName"]?.text ?? ""
        signature.byText(fields["signature"]?.text)
        address.byText(fields["address"]?.text)
        birthday = fields["birthday"]?.text ?? ""
        updateSignatureTitle()
    }

    private var formFields: [String: IMJSON] {
        return IMProfileEdit.normalize([
            "username": .string(username.text ?? ""),
            "displayName": .string(nickname),
            "signature": .string(signature.text ?? ""),
            "birthday": .string(birthday),
            "address": .string(address.text ?? ""),
        ])
    }

    private func observeKeyboard() {
        for name in [UIResponder.keyboardWillChangeFrameNotification,
                     UIResponder.keyboardWillHideNotification] {
            onNotification(name.rawValue,
                           queue: .main) { [weak self] notification in
                self?.keyboardChanged(notification)
            }
        }
        for input in [username,
                      address] {
            onNotification(UITextField.textDidBeginEditingNotification.rawValue,
                           object: input,
                           queue: .main) { [weak self] notification in
                self?.repositionActiveInput(notification)
            }
        }
        onNotification(UITextView.textDidBeginEditingNotification.rawValue,
                       object: signature,
                       queue: .main) { [weak self] notification in
            self?.repositionActiveInput(notification)
        }
    }

    private func keyboardChanged(_ notification: Notification) {
        guard view.window != nil else {
            return
        }
        let info = notification.userInfo
        keyboardFrame = notification.name == UIResponder.keyboardWillHideNotification
            ? nil : info?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
        let duration = (info?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber)?.doubleValue ?? 0.25
        let curve = (info?[UIResponder.keyboardAnimationCurveUserInfoKey] as? NSNumber)?.uintValue ?? 0
        applyKeyboardLayout(duration: duration,
                            curve: curve)
    }

    private func repositionActiveInput(_ notification: Notification) {
        if keyboardFrame != nil,
           view.window != nil {
            applyKeyboardLayout(duration: 0.2,
                                curve: 0)
        }
    }

    private func applyKeyboardLayout(
        duration: TimeInterval,
        curve: UInt
    ) {
        let active = editableInputs.first(where: {
            $0.isFirstResponder
        })
        var overlap: CGFloat = 0
        if let keyboardFrame,
           let active,
           let screen = view.window?.windowScene?.screen {
            let frame = content.convert(keyboardFrame,
                                        from: screen.coordinateSpace)
            let intersection = content.bounds.intersection(frame)
            let input = active.convert(active.bounds,
                                       to: content)
            if !intersection.isNull,
               input.minX < intersection.maxX,
               input.maxX > intersection.minX {
                overlap = min(content.bounds.maxY - intersection.minY,
                              max(content.bounds.height - 72,
                                  0))
            }
        }
        if overlap > 0,
           restingScrollOffset == nil {
            restingScrollOffset = table.contentOffset
        }
        let restoreOffset = overlap == 0 ? restingScrollOffset : nil
        if overlap == 0 {
            restingScrollOffset = nil
        }
        keyboardBottom?.update(offset: -overlap)
        let options = UIView.AnimationOptions(rawValue: curve << 16).union([.beginFromCurrentState, .allowUserInteraction])
        UIView.jobsAnimateWithOptions(duration,
                                      options: options) { [weak self, weak active] in
            guard let self else {
                return
            }
            self.content.layoutIfNeeded()
            if overlap > 0,
               let active {
                let field = active.convert(active.bounds,
                                           to: self.table).insetBy(dx: 0,
                                                                   dy: -12)
                self.table.scrollRectToVisible(field,
                                               animated: false)
            } else if let restoreOffset {
                self.table.setContentOffset(restoreOffset,
                                            animated: false)
            }
        }
    }

    private func copyUID() {
        guard hasCurrentContext,
              !observedUserID.isEmpty else {
            return
        }
        view.byEndEditing(true)
        UIPasteboard.general.string = observedUserID
        let message = IMStrings.text("profileUIDCopied")
        JobsToast.show(text: message,
                       in: view.window,
                       config: JobsToast.Config().byDuration(1.6)
                           .byBackgroundColor(IMUI.greenFill))
        UIAccessibility.post(notification: .announcement,
                             argument: message)
    }

    private func copyUsername() {
        let value = username.text ?? ""
        guard hasCurrentContext,
              !unavailable,
              !value.isEmpty else {
            return
        }
        view.byEndEditing(true)
        UIPasteboard.general.string = "@" + value
        let message = IMStrings.text("profileUsernameCopied")
        JobsToast.show(text: message,
                       in: view.window,
                       config: JobsToast.Config().byDuration(1.6)
                           .byBackgroundColor(IMUI.greenFill))
        UIAccessibility.post(notification: .announcement,
                             argument: message)
    }

    private static func birthFormatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }

    private static func birthdayDisplay(_ value: String) -> String {
        guard let date = birthFormatter().date(from: value) else {
            return ""
        }
        return date.formatted(.dateTime.year().month().day().locale(Locale(identifier: IMStrings.effectiveLanguage)))
    }

    private func chooseBirthday() {
        guard hasCurrentContext,
              isCurrentUser,
              !unavailable else {
            return
        }
        view.byEndEditing(true)
        let format = Self.birthFormatter()
        let now = Date()
        birthdayPicker = BRDatePicker().byMode(.ymd)
            .byMinDate(format.date(from: "1900-01-01"))
            .byMaxDate(now)
            .bySelectDate(format.date(from: birthday) ?? now)
            .byToolbar {
                $0.byTitle(IMStrings.text("profileBirthday"))
                    .byCancelText(IMStrings.text("cancel"))
                    .byConfirmText(IMStrings.text("done"))
            }
            .byTheme {
                $0.byPanelBackgroundColor(IMUI.panel)
                    .byToolbarBackgroundColor(IMUI.background)
                    .byTitleColor(IMUI.foreground)
                    .byButtonColor(IMUI.green)
                    .byPickerTextColor(IMUI.secondary)
                    .byPickerSelectedTextColor(IMUI.foreground)
            }
            .byResult { [weak self] date in
                guard let self,
                      self.hasCurrentContext else {
                    return
                }
                self.birthday = format.string(from: date)
                self.refreshVisibleRows([.birthday])
                self.editingChanged()
            }
            .byPresent(in: view)
    }

    private func usernameChanged() {
        if let value = username.text,
           value.contains("@") {
            username.byText(value.replacingOccurrences(of: "@",
                                                       with: ""))
        }
        editingChanged()
    }

    private func editingChanged() {
        editingRevision = UUID()
        updateSignatureTitle()
    }

    private func addressChanged() {
        cancelAddressLookup()
        editingChanged()
    }

    private func cancelAddressLookup() {
        guard addressLookup != nil else {
            return
        }
        addressLookup?.cancel()
        finishAddressLookup()
    }

    private func finishAddressLookup() {
        addressLookup = nil
        addressLookupID = nil
        addressSpinner.stopAnimating()
        address.byRightView(nil,
                            mode: .never)
        locateAddressButton.byEnabled(isCurrentUser && hasCurrentContext && !unavailable)
    }

    private func locateAddress() {
        guard isCurrentUser,
              hasCurrentContext,
              !unavailable,
              addressLookup == nil else {
            return
        }
        view.byEndEditing(true)
        locateAddressButton.byEnabled(false)
        address.byRightView(addressSpinner,
                            mode: .always)
        addressSpinner.startAnimating()
        let lookupID = UUID()
        addressLookupID = lookupID
        addressLookup = Task { [weak self] in
            defer {
                if let self,
                   self.addressLookupID == lookupID {
                    self.finishAddressLookup()
                }
            }
            do {
                let result = try await IMLocationService().currentProfileAddress()
                guard let self,
                      !Task.isCancelled,
                      self.addressLookupID == lookupID,
                      self.hasCurrentContext,
                      !self.unavailable,
                      self.navigationController?.topViewController === self else {
                    return
                }
                self.address.byText(result)
                self.addressAwaitingSave = true
                self.editingChanged()
                self.refreshSaveAction()
            } catch {
                guard let self,
                      !Task.isCancelled,
                      self.addressLookupID == lookupID,
                      self.hasCurrentContext,
                      self.navigationController?.topViewController === self else {
                    return
                }
                let message = (error as? IMLocationService.LocationError)?.localizedDescription
                    ?? IMStrings.text("locationUnavailable")
                IMUI.alert(self,
                           message: message)
            }
        }
    }

    func textViewDidChange(_ textView: UITextView) {
        editingChanged()
    }

    func textViewDidBeginEditing(_ textView: UITextView) {
        if textView === signature {
            refreshSaveAction()
        }
    }

    func textViewDidEndEditing(_ textView: UITextView) {
        guard textView === signature else {
            return
        }
        refreshSaveAction()
        guard let navigation = navigationController ?? profileNavigation,
              let changes = unsavedChanges else {
            return
        }
        let value = formFields["signature"]
        // A blurred value may revert an earlier signature that is still being written.
        if profileSave != nil || changes["signature"] != nil {
            pendingInlineSaves["signature"] = value
            submitPendingInlineEdits(onReturnTo: navigation)
        }
    }

    private func refreshSaveAction() {
        let previous = editableField
        if isCurrentUser && hasCurrentContext && !unavailable {
            if signature.isFirstResponder {
                editableField = "signature"
            } else if address.isFirstResponder || addressAwaitingSave {
                editableField = "address"
            } else {
                editableField = nil
            }
        } else {
            editableField = nil
        }
        guard editableField != previous else {
            return
        }
        guard let editableField else {
            gk_navRightBarButtonItem = nil
            return
        }
        saveProfileButton.byAccessibilityIdentifier("profile." + editableField + ".save")
        saveProfileButton.sizeToFit()
        gk_navRightBarButtonItem = UIBarButtonItem.make(customView: saveProfileButton)
    }

    private func saveProfileField() {
        guard let field = editableField else {
            return
        }
        view.byEndEditing(true)
        if field == "signature" {
            return
        }
        guard let navigation = navigationController,
              profileSave == nil,
              let changes = unsavedChanges,
              let value = changes[field] else {
            if field == "address" && profileSave == nil {
                addressAwaitingSave = false
                refreshSaveAction()
            }
            return
        }
        submitEdits([field: value],
                    draft: changes,
                    onReturnTo: navigation)
    }

    func textView(
        _ textView: UITextView,
        shouldChangeTextIn range: NSRange,
        replacementText text: String
    )
        -> Bool {
        let proposed = ((textView.text ?? "") as NSString).replacingCharacters(in: range,
                                                                               with: text)
        if textView === signature,
           text.rangeOfCharacter(from: .newlines) != nil,
           proposed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return false
        }
        return proposed.unicodeScalars.count <= 200
    }

    private var signatureSectionTitle: String {
        return IMStrings.text("profileSignature") + " (\((signature.text ?? "").unicodeScalars.count)/200)"
    }

    private func updateSignatureTitle() {
        signatureSectionHeader?.setTitle(signatureSectionTitle)
        signaturePlaceholder.byHidden(!isCurrentUser || !(signature.text ?? "").isEmpty)
    }

    private func reloadProfile() {
        guard hasCurrentContext,
              !observedUserID.isEmpty else {
            return
        }
        let revision = editingRevision
        perform { [weak self] in
            guard let self else {
                return
            }
            do {
                let value = try await self.session.fetchUserProfile(self.observedUserID)
                guard self.hasCurrentContext,
                      value["id"].text == self.observedUserID else {
                    return
                }
                self.profile = value
                self.unavailable = false
                self.render(replaceEdits: !self.restoredDraft && self.profileSave == nil
                            && !self.signature.isFirstResponder && self.editingRevision == revision
                            && self.formFields == self.formBaseline)
            } catch {
                guard self.hasCurrentContext else {
                    return
                }
                if let failure = error as? IMAPIError,
                   [401,
                    403,
                    404].contains(failure.status) {
                    self.profile = .null
                    self.unavailable = true
                    self.contactReload?.cancel()
                    self.contactDetails = IMProfileContactDetails()
                    self.render()
                }
                self.showStatus("profileUnavailable")
                throw error
            }
        }
    }

    private func commitEdits(onReturnTo navigation: UINavigationController) {
        if let pending = profileSave {
            Task { [self, weak navigation] in
                await pending.value
                if let navigation {
                    commitEdits(onReturnTo: navigation)
                }
            }
            return
        }
        guard let changes = unsavedChanges else {
            return
        }
        if changes.isEmpty {
            do {
                if restoredDraft,
                   !session.profileMutationInProgress {
                    try session.store.remove("own",
                                             collection: draftCollection,
                                             namespace: namespace)
                }
            } catch {
                reportSaveFailure(error,
                                  to: navigation)
            }
            return
        }
        submitEdits(changes,
                    draft: changes,
                    onReturnTo: navigation)
    }

    private var unsavedChanges: [String: IMJSON]? {
        guard isCurrentUser,
              !unavailable,
              hasCurrentContext,
              let formBaseline else {
            return nil
        }
        return formFields.filter {
            formBaseline[$0.key] != $0.value
        }
    }

    private func submitPendingInlineEdits(onReturnTo navigation: UINavigationController) {
        guard profileSave == nil,
              !pendingInlineSaves.isEmpty else {
            return
        }
        let changes = pendingInlineSaves.filter {
            formBaseline?[$0.key] != $0.value
        }
        pendingInlineSaves.removeAll()
        guard let draft = unsavedChanges,
              !changes.isEmpty else {
            return
        }
        submitEdits(changes,
                    draft: draft,
                    onReturnTo: navigation)
    }

    private func persistEdits(
        _ edits: [String: IMJSON],
        revision: String
    ) throws {
        try session.store.save([
            .object([
                "id": .string("own"), "revision": .string(revision),
                "familyId": .string(credentialFamily ?? ""),
                "changes": .object(edits),
            ])
        ],
                               collection: draftCollection,
                               namespace: namespace)
    }

    private func submitEdits(
        _ changes: [String: IMJSON],
        draft: [String: IMJSON],
        onReturnTo navigation: UINavigationController
    ) {
        let revision = UUID().uuidString
        do {
            try persistEdits(draft,
                             revision: revision)
        } catch {
            reportSaveFailure(error,
                              to: navigation)
            return
        }
        saveProfileButton.byEnabled(false)
        profileSave = Task { [self, weak navigation] in
            defer {
                profileSave = nil
                saveProfileButton.byEnabled(true)
                if let navigation {
                    submitPendingInlineEdits(onReturnTo: navigation)
                }
            }
            guard hasCurrentContext else {
                return
            }
            do {
                if let pending = try session.store.list("profile-editing-outbox",
                                                        namespace: namespace).first,
                   pending["familyId"].text == (credentialFamily ?? "") {
                    let original = IMProfileEdit.intentChanges(pending)
                    if original != changes {
                        try await session.updateOwnProfile(changes: original)
                    }
                }
                guard hasCurrentContext,
                      try session.store.list(draftCollection,
                                             namespace: namespace).first?["revision"].text == revision
                else {
                    return
                }
                try await session.updateOwnProfile(changes: changes)
                guard hasCurrentContext,
                      try session.store.list(draftCollection,
                                             namespace: namespace).first?["revision"].text == revision
                else {
                    return
                }
                formBaseline = formBaseline?.merging(changes) { _, saved in
                    saved
                }
                if changes["displayName"] != nil {
                    refreshVisibleRows([.nickname])
                }
                if let savedAddress = changes["address"],
                   formFields["address"] == savedAddress {
                    addressAwaitingSave = false
                    refreshSaveAction()
                }
                let remaining = unsavedChanges ?? [:]
                restoredDraft = !remaining.isEmpty
                if restoredDraft {
                    try persistEdits(remaining,
                                     revision: revision)
                } else {
                    try session.store.remove("own",
                                             collection: draftCollection,
                                             namespace: namespace)
                }
            } catch {
                if let navigation {
                    reportSaveFailure(error,
                                      to: navigation)
                }
            }
        }
    }

    private func reportSaveFailure(
        _ error: Error,
        to navigation: UINavigationController
    ) {
        guard hasCurrentContext,
              let destination = navigation.topViewController else {
            return
        }
        IMUI.alert(destination,
                   message: error.localizedDescription)
    }
}
