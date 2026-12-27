//
//  IMForwardRecipientCell.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import UIKit
import SnapKit       // 自动布局约束
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMForwardRecipientCell: UITableViewCell {

    private lazy var avatar = IMAvatarView.make(pointSize: 39)
    private lazy var name = IMUI.label("",
                                       style: .headline)
    private lazy var username = IMUI.label("",
                                           style: .subheadline,
                                           color: IMUI.secondary)
    private lazy var labels = IMUI.stack(spacing: 3).byAddArrangedSubviews([name,
                                                                            username])
    private lazy var row = IMUI.stack(spacing: 11).byAxis(.horizontal)
        .byAlignment(.center)
        .byAddArrangedSubviews([avatar,
                                labels])

    override init(
        style: UITableViewCell.CellStyle,
        reuseIdentifier: String?
    ) {
        super.init(style: style,
                   reuseIdentifier: reuseIdentifier)
        byBackgroundColor(IMUI.background)
        row.byAddTo(contentView) { make in
            make.edges.equalToSuperview().inset(UIEdgeInsets(top: 9,
                                                             left: 16,
                                                             bottom: 9,
                                                             right: 16))
        }
        avatar.snp.makeConstraints { make in
            make.width.height.equalTo(39).priority(999)
        }
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    func show(_ recipient: IMForwardRecipientVC.Recipient) {
        avatar.show(recipient.value)
        name.byText(recipient.title)
        let subtitle = recipient.subtitle
        username.byText(subtitle.isEmpty ? "" : "@" + subtitle)
            .byHidden(subtitle.isEmpty || subtitle == recipient.title)
        accessibilityLabel = [recipient.title,
                              subtitle].filter {
                                  !$0.isEmpty
                              }.joined(separator: ", ")
    }
}
