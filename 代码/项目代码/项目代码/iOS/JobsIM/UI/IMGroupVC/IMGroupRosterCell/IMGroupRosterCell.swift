//
//  IMGroupRosterCell.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月1日，星期二.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMGroupRosterCell: UITableViewCell {

    private static let avatarSize: CGFloat = 50
    private static let columns = 4
    private lazy var grid = IMUI.stack(spacing: 12)

    override init(
        style: UITableViewCell.CellStyle,
        reuseIdentifier: String?
    ) {
        super.init(style: style,
                   reuseIdentifier: reuseIdentifier)
        bySelectionStyle(.none)
            .byIMThemeBackground(normal: IMUI.panel,
                                 selected: IMUI.panel)
        grid.byAddTo(contentView) { make in
            make.edges.equalToSuperview().inset(12)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    func configure(
        members: [IMJSON],
        ownerID: String,
        open: @escaping (IMJSON) -> Void,
        remove: (() -> Void)?,
        add: (() -> Void)?
    ) {
        grid.arrangedSubviews.forEach {
            $0.removeFromSuperview()
        }
        var items = members.map { member in
            let name = member.firstText("displayName",
                                        "username",
                                        "title")
            let avatar = IMAvatarView.make(pointSize: Self.avatarSize)
            avatar.show(member,
                        showsContactInitial: true)
            avatar.byUserInteractionEnabled(false)
            let role = Self.roleTitle(member,
                                      ownerID: ownerID)
            return tile(title: name,
                        identifier: "group.member." + member["id"].text,
                        avatar: avatar,
                        role: role) {
                open(member)
            }
        }
        if let remove {
            items.append(control(title: "removeMember",
                                 symbol: "minus",
                                 identifier: "group.roster.remove",
                                 action: remove))
        }
        if let add {
            items.append(control(title: "addMember",
                                 symbol: "plus",
                                 identifier: "group.roster.add",
                                 action: add))
        }
        for start in stride(from: 0,
                            to: items.count,
                            by: Self.columns) {
            let row = IMUI.stack(spacing: 6)
                .byAxis(.horizontal)
                .byAlignment(.top)
                .byDistribution(.fillEqually)
            let end = min(start + Self.columns,
                          items.count)
            row.byAddArrangedSubviews(Array(items[start..<end]))
            for _ in (end - start)..<Self.columns {
                row.byAddArrangedSubview(UIView.jobsMake { _ in })
            }
            grid.byAddArrangedSubview(row)
        }
    }

    static func roleTitle(
        _ member: IMJSON,
        ownerID: String
    ) -> String? {
        let role = member["role"].text
        if role == "owner" || (role.isEmpty && !ownerID.isEmpty && member["id"].text == ownerID) {
            return IMStrings.text("owner")
        }
        if role == "admin" {
            return IMStrings.text("groupAdminBadge")
        }
        return nil
    }

    private func control(
        title: String,
        symbol: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> UIView {
        // SF Symbols has different intrinsic heights for minus and plus. Draw both discs on square views.
        let disc = UIView.jobsMake {
            $0.byBackgroundColor(IMUI.selection)
                .byCornerRadius(Self.avatarSize / 2)
                .byClipsToBounds(true)
                .byUserInteractionEnabled(false)
        }
        UIImageView.jobsMake {
            $0.byImage(symbol.sysImg(pointSize: 21,
                                     weight: .medium))
                .byTintColor(IMUI.green)
                .byContentMode(.center)
                .byUserInteractionEnabled(false)
        }
            .byAddTo(disc) { make in
                make.center.equalToSuperview()
            }
        return tile(title: IMStrings.text(title),
                    identifier: identifier,
                    avatar: disc,
                    action: action)
    }

    private func tile(
        title: String,
        identifier: String,
        avatar: UIView,
        role: String? = nil,
        action: @escaping () -> Void
    ) -> UIView {
        let button = UIButton.sys().byAccessibilityIdentifier(identifier)
            .byAccessibilityLabel([title,
                                   role].compactMap {
                                       $0
                                   }.joined(separator: " · "))
            .onTap { _ in
                action()
            }
        avatar.byAddTo(button) { make in
            make.top.centerX.equalToSuperview()
            make.width.height.equalTo(Self.avatarSize)
        }
        if let role {
            let badge = IMUI.label(" " + role + " ",
                                   style: .caption2,
                                   color: IMUI.destructiveText)
                .byNumberOfLines(1)
                .byTextAlignment(.center)
                .byAdjustsFontSizeToFitWidth(true)
                .byMinimumScaleFactor(0.65)
                .byBackgroundColor(IMUI.panel)
                .byCornerRadius(5)
                .byClipsToBounds(true)
                .byIsAccessibilityElement(false)
                .byUserInteractionEnabled(false)
                .byAccessibilityIdentifier(identifier + ".role")
            badge.byAddTo(button) { make in
                make.top.equalTo(avatar.snp.top).offset(-4)
                make.trailing.equalToSuperview()
                make.width.lessThanOrEqualToSuperview()
                make.height.greaterThanOrEqualTo(16)
            }
        }
        let name = IMUI.label(title,
                              style: .caption2,
                              color: IMUI.secondary)
            .byTextAlignment(.center)
            .byLineBreakMode(.byTruncatingTail)
        name.isAccessibilityElement = false
        name.byAddTo(button) { make in
            make.top.equalTo(avatar.snp.bottom).offset(4)
            make.left.right.bottom.equalToSuperview()
        }
        return button
    }
}
