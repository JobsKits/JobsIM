//
//  IMConversationCell.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMConversationCell: UITableViewCell {

    static let messageListReuseIdentifier = "messageConversation"
    static let archiveRowID = "archive.folder"
    static let hiddenRowID = "hidden.folder"

    static func isFolder(_ id: String) -> Bool {
        return id == archiveRowID || id == hiddenRowID
    }

    private lazy var avatar = IMAvatarView.make(pointSize: usesMessageLayout ? 48 : 54)
    private var contactAvatarAction: (() -> Void)?
    private lazy var contactAvatarButton = UIButton.sys()
        .onTap { [weak self] _ in
            self?.contactAvatarAction?()
        }
    private lazy var contactAvatarShade = UIView.jobsMake { shade in
        shade.byBackgroundColor(.black)
            .byCornerRadius(usesMessageLayout ? 24 : 27)
            .byAlpha(0.42)
            .byUserInteractionEnabled(false)
            .byHidden(true)
    }
    private lazy var contactPresence = IMUI.label("",
                                                  style: .caption2)
        .byTextAlignment(.center)
        .byNumberOfLines(1)
        .byAdjustsFontSizeToFitWidth(true)
        .byMinimumScaleFactor(0.65)
        .byBackgroundColor(usesMessageLayout ? IMUI.conversationCanvas : IMUI.background)
        .byCornerRadius(6)
        .byClipsToBounds(true)
        .byHidden(true)
        .byAccessibilityIdentifier(usesMessageLayout ? "messages.presence" : "contacts.presence")
    private lazy var contactSeparator = UIView.jobsMake {
        $0.byBackgroundColor(IMUI.separator)
            .byHidden(true)
            .byAccessibilityIdentifier("contacts.separator")
    }
    private lazy var name = IMUI.label("",
                                       style: .headline)
    private lazy var summary = IMUI.label("",
                                          style: .subheadline,
                                          color: IMUI.secondary)
    private lazy var meta = IMUI.label("",
                                       style: .caption1,
                                       color: IMUI.secondary)
    private lazy var badge = usesMessageLayout ? IMUnreadCountBadge() : IMUnreadCountBadge(fill: IMUI.greenFill)
    private var contactAvatarLeading: Constraint?
    private var contactMetaTrailing: Constraint?
    private lazy var folderIcon = UIImageView.jobsMake { view in
        view.byImage("archivebox.fill".sysImg(pointSize: 20))
            .byTintColor(IMUI.green)
            .byContentMode(.center)
            .byBackgroundColor(IMUI.selection)
            .byCornerRadius(6)
            .byHidden(true)
    }
    private lazy var pinIcon = UIImageView.jobsMake { view in
        view.byImage("pin.fill".sysImg(pointSize: 12))
            .byTintColor(IMUI.green)
            .byContentMode(.center)
            .byHidden(true)
    }
    private var usesMessageLayout: Bool {
        return reuseIdentifier == Self.messageListReuseIdentifier
    }

    override init(
        style: UITableViewCell.CellStyle,
        reuseIdentifier: String?
    ) {
        super.init(style: style,
                   reuseIdentifier: reuseIdentifier)
        if usesMessageLayout {
            assembleMessageRow()
        } else {
            assembleDefaultRow()
        }
    }

    private func assembleMessageRow() {
        byIMThemeBackground(normal: IMUI.conversationCanvas,
                            selected: IMUI.selection)
        avatar.byBackgroundColor(IMUI.panel)
            .byAddTo(contentView) { make in
                make.leading.equalToSuperview().inset(12)
                make.centerY.equalToSuperview()
                make.width.height.equalTo(48)
                make.top.greaterThanOrEqualToSuperview().inset(12)
            }
        folderIcon.byAddTo(contentView) { make in
            make.edges.equalTo(self.avatar)
        }
        assemblePresenceOverlay()
        meta.byNumberOfLines(1)
            .byAddTo(contentView) { make in
                make.trailing.equalToSuperview().inset(16)
            }
        meta.setContentCompressionResistancePriority(.required,
                                                     for: .horizontal)
        name.byNumberOfLines(1)
            .byLineBreakMode(.byTruncatingTail)
            .byAddTo(contentView) { make in
                make.leading.equalTo(self.avatar.snp.trailing).offset(12)
                make.trailing.lessThanOrEqualTo(self.meta.snp.leading).offset(-8)
                make.top.equalToSuperview().inset(12)
                make.firstBaseline.equalTo(self.meta.snp.firstBaseline)
            }
        let previewText = summary.byNumberOfLines(1)
            .byLineBreakMode(.byTruncatingTail)
        let preview = UIStackView.jobsMake { stack in
            stack.byAlignment(.center)
                .bySpacing(8)
                .byAddArrangedSubviews([previewText,
                                        pinIcon])
        }
        pinIcon.snp.makeConstraints { make in
            make.width.height.equalTo(18).priority(999)
        }
        badge.byAddTo(contentView) { make in
            make.leading.equalTo(self.avatar).offset(-3)
            make.top.equalTo(self.avatar).offset(-6)
        }
        preview.byAddTo(contentView) { make in
            make.leading.equalTo(self.name)
            make.trailing.equalTo(self.meta)
            make.top.equalTo(self.name.snp.bottom).offset(4)
            make.bottom.lessThanOrEqualToSuperview().inset(12)
        }
        UIView().byBackgroundColor(IMUI.separator)
            .byAddTo(contentView) { make in
                make.leading.equalTo(self.name)
                make.trailing.bottom.equalToSuperview()
                make.height.equalTo(0.5)
            }
    }

    private func assembleDefaultRow() {
        byBackgroundColor(IMUI.background)
        avatar.byBackgroundColor(IMUI.panel)
            .byClipsToBounds(true)
            .byAddTo(contentView) { [unowned self] make in
                contactAvatarLeading = make.leading.equalToSuperview().offset(24).constraint
                make.centerY.equalToSuperview()
                make.width.height.equalTo(54)
                make.top.greaterThanOrEqualToSuperview().inset(10)
            }
        assemblePresenceOverlay()
        meta.byAddTo(contentView) { [unowned self] make in
            contactMetaTrailing = make.trailing.equalToSuperview().offset(-24).constraint
            make.top.equalToSuperview().inset(20)
        }
        name.byAddTo(contentView) { [unowned self] make in
            make.leading.equalTo(avatar.snp.trailing).offset(16)
            make.trailing.lessThanOrEqualTo(meta.snp.leading).offset(-12)
            make.top.equalToSuperview().inset(15)
        }
        summary.byNumberOfLines(1)
            .byAddTo(contentView) { [unowned self] make in
                make.leading.equalTo(name)
                make.trailing.lessThanOrEqualTo(self.meta.snp.trailing)
                make.top.equalTo(name.snp.bottom).offset(4)
                make.bottom.equalToSuperview().inset(15).priority(999)
            }
        badge.byAddTo(contentView) { [unowned self] make in
            make.trailing.equalTo(meta)
            make.top.equalTo(meta.snp.bottom).offset(10)
        }
        contactSeparator.byAddTo(contentView) { make in
            make.leading.equalTo(self.name)
            make.trailing.bottom.equalToSuperview()
            make.height.equalTo(0.5)
        }
    }

    private func assemblePresenceOverlay() {
        contactAvatarShade.byAddTo(contentView) { make in
            make.edges.equalTo(self.avatar)
        }
        contactPresence.byAddTo(contentView) { make in
            make.trailing.equalTo(self.avatar).offset(6)
            make.leading.greaterThanOrEqualToSuperview()
            make.bottom.equalTo(self.avatar).offset(3)
            make.width.greaterThanOrEqualTo(35)
            make.width.lessThanOrEqualTo(72)
        }
    }

    func setContactInsets(
        leading: CGFloat,
        trailing: CGFloat
    ) {
        contactAvatarLeading?.update(offset: leading)
        contactMetaTrailing?.update(offset: -trailing)
    }

    func setContactSeparatorVisible(_ visible: Bool) {
        guard !usesMessageLayout else {
            return
        }
        contactSeparator.byHidden(!visible)
    }

    func setContactPresence(
        _ online: Bool?,
        isCurrentUser: Bool = false
    ) {
        let title = isCurrentUser ? IMStrings.text("contactsCurrentUser") : online.map(IMPresence.title)
        contactAvatarShade.byHidden(isCurrentUser || online != false)
        contactPresence.byText(title ?? "")
            .byHidden(title == nil)
        if isCurrentUser {
            contactPresence.byTextColor(IMUI.green)
        } else if let online {
            contactPresence.byTextColor(IMPresence.color(online))
        }
        accessibilityValue = title
    }

    func setContactAvatarAction(_ action: @escaping () -> Void) {
        contactAvatarAction = action
        avatar.isAccessibilityElement = false
        if contactAvatarButton.superview == nil {
            contactAvatarButton.isAccessibilityElement = false
            contactAvatarButton.byAddTo(contentView) { make in
                make.edges.equalTo(self.avatar)
            }
        }
        contactAvatarButton.isEnabled = true
        byAccessibilityCustomActions([
            UIAccessibilityCustomAction(name: IMStrings.text("avatar")) { [weak self] _ in
                guard let action = self?.contactAvatarAction else {
                    return false
                }
                action()
                return true
            }
        ])
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        setContactPresence(nil)
        setContactSeparatorVisible(false)
        if contactAvatarAction != nil {
            contactAvatarAction = nil
            contactAvatarButton.isEnabled = false
            byAccessibilityCustomActions(nil)
            avatar.isAccessibilityElement = true
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    func configure(
        _ item: IMJSON,
        avatarProfile: IMJSON? = nil,
        contactSignature: Bool = false,
        draft: String = "",
        matching query: String = "",
        showsContactInitial: Bool = false
    ) {
        accessibilityIdentifier = "conversation." + item["id"].text
        let title = item.firstText("title",
                                   "displayName",
                                   "username",
                                   "text")
        name.byText(title)
        if let highlighted = IMUI.highlight(title,
                                            query: query) {
            name.byAttributedString(highlighted)
        }
        let id = item["id"].text
        let isFolder = usesMessageLayout && Self.isFolder(id)
        let isPinned = usesMessageLayout && item["personalView"]["pinnedRank"] != .null
        if usesMessageLayout {
            if isFolder {
                folderIcon.byImage((id == Self.archiveRowID ? "archivebox" : "eye.slash").sysImg)
            }
            folderIcon.byHidden(!isFolder)
            avatar.byHidden(isFolder)
            pinIcon.byHidden(!isPinned)
        }
        if !isFolder {
            avatar.show(avatarProfile ?? item,
                        showsContactInitial: showsContactInitial)
        }
        let preview =
            item["lastMessage"].text.isEmpty ? item["lastMessage"]["text"].text : item["lastMessage"].text
        let isVoice = item["lastMessageType"].text == "audio" || item["lastMessage"]["type"].text == "audio"
        var subtitle = preview
        if preview.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if usesMessageLayout {
                subtitle = item["kind"].text == "self" ? avatarProfile?["signature"].text ?? "" : ""
            } else {
                subtitle = item.firstText("username",
                                          "text")
            }
        }
        if usesMessageLayout,
           item["lastMessageContactCard"] == .bool(true),
           !preview.isEmpty {
            let lastLine = preview.split(separator: "\n").last.map(String.init) ?? preview
            let username = lastLine.hasPrefix("@") ? String(lastLine.dropFirst()) : lastLine
            subtitle = "[" + IMStrings.text("contactCardPreview") + "]" + username
        }
        if isVoice {
            subtitle = "[" + IMStrings.text("audio") + "]"
        }
        let showsMention = usesMessageLayout && item["hasUnreadMention"] == .bool(true)
        if contactSignature {
            subtitle = item["signature"].text
        } else if !showsMention,
                  !draft.isEmpty,
                  usesMessageLayout {
            subtitle = IMStrings.text("conversationListDraftPrefix") + " " + draft
        }
        if showsMention {
            let prefix = "[" + IMStrings.text("conversationListMentionPrefix") + "]"
            let text = subtitle.isEmpty ? prefix : prefix + " " + subtitle
            let preview = NSMutableAttributedString(string: text,
                                                    attributes: [.foregroundColor: IMUI.secondary])
            preview.addAttribute(.foregroundColor,
                                 value: JobsCor.systemRed,
                                 range: NSRange(location: 0,
                                                length: prefix.utf16.count))
            summary.byTextColor(IMUI.secondary)
                .byAttributedString(preview)
        } else {
            summary.byText(subtitle)
                .byTextColor(draft.isEmpty ? IMUI.secondary : JobsCor.systemRed)
            if let highlighted = IMUI.highlight(subtitle,
                                                query: query) {
                summary.byAttributedString(highlighted)
            }
        }
        if usesMessageLayout {
            badge.show(count: Self.unreadCount(item))
        } else {
            badge.show(text: item["unreadCount"].text)
        }
        if case .string(let createdAt) = item["groupPreviewTime"] {
            meta.byTextAlignment(.right)
                .byText(IMMessageCell.messageTimestamp(createdAt))
        } else {
            meta.byTextAlignment(.natural)
                .byText(item["updatedAt"].text.count >= 16 ? String(item["updatedAt"].text.dropFirst(11).prefix(5)) : "")
        }
        let pinLabel = isPinned ? IMStrings.text("pinnedConversation") : ""
        let unreadLabel = usesMessageLayout && !badge.isHidden ? badge.accessibilityLabel ?? "" : ""
        accessibilityLabel = [title,
                              summary.text ?? "",
                              meta.text ?? "",
                              pinLabel,
                              unreadLabel]
            .filter {
                !$0.isEmpty
            }
            .joined(separator: ", ")
    }

    static func unreadCount(_ item: IMJSON) -> Int {
        let value = item["unreadCount"].text
        let count = Int(value.hasPrefix("~") ? String(value.dropFirst()) : value) ?? 0
        return max(0,
                   count,
                   value == "•" || item["personalView"]["manualUnread"] == .bool(true) ? 1 : 0)
    }
}
