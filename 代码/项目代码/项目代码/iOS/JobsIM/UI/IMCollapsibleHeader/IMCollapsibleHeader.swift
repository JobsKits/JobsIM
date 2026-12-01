//
//  IMCollapsibleHeader.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import JobsByUIKit
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
struct IMCollapsibleHeader {
    private static let insets = NSDirectionalEdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16)
    private static let spacing: CGFloat = 8
    private static let iconSize: CGFloat = 22
    static let titleStyle: UIFont.TextStyle = .headline
    private static let expandedColor = UIColor.make(light: 0x28745F, dark: 0x79D5B8)
    private static let collapsedColor = UIColor.make(light: 0x4E5B53, dark: 0x94A198)
    let button: UIButton
    private let label: UILabel
    private let chevron: UIImageView
    private let leadingIcon: UIImageView?
    private let expandedTint: UIColor

    private init(title: String, identifier: String, expanded: Bool, color: UIColor,
                 symbol: String?, leadingInset: CGFloat, action: @escaping () -> Void) {
        expandedTint = color
        button = UIButton.sys()
            .byAccessibilityLabel(title)
            .byAccessibilityIdentifier(identifier)
            .onTap { _ in
                action()
            }
        chevron = UIImageView.jobsMake { $0.byContentMode(.center) }
        label = IMUI.label(title, style: Self.titleStyle, color: color)
            .byNumberOfLines(0)
            .byLineBreakMode(.byWordWrapping)
            .byTextAlignment(.natural)
        leadingIcon = symbol.map { symbol in
            UIImageView.jobsMake {
                $0.byImage(symbol.sysImg(pointSize: 17, weight: .medium))
                    .byContentMode(.center)
            }
        }
        chevron.snp.makeConstraints { make in
            make.size.equalTo(Self.iconSize)
        }
        if let leadingIcon {
            leadingIcon.snp.makeConstraints { make in
                make.size.equalTo(Self.iconSize)
            }
        }
        let pieces: [UIView] = leadingIcon.map { [$0] } ?? []
        let visualContent = IMUI.stack(spacing: Self.spacing)
            .byAxis(.horizontal)
            .byAlignment(.center)
            .byUserInteractionEnabled(false)
            .byAddArrangedSubviews(pieces + [label, chevron])
            .byAddTo(button) { make in
                make.leading.equalToSuperview().inset(leadingInset)
                make.trailing.equalToSuperview().inset(Self.insets.trailing)
                make.top.equalToSuperview().inset(Self.insets.top)
                make.bottom.equalToSuperview().inset(Self.insets.bottom)
            }
        visualContent.accessibilityElementsHidden = true
        setExpanded(expanded)
    }

    static func make(title: String, identifier: String, expanded: Bool, color: UIColor? = nil,
                     symbol: String? = nil, leadingInset: CGFloat? = nil,
                     action: @escaping () -> Void) -> IMCollapsibleHeader {
        return IMCollapsibleHeader(title: title, identifier: identifier, expanded: expanded,
                                   color: color ?? expandedColor, symbol: symbol,
                                   leadingInset: leadingInset ?? Self.insets.leading,
                                   action: action)
    }

    static func tint(expanded: Bool) -> UIColor {
        return expanded ? expandedColor : collapsedColor
    }

    func setTitle(_ title: String) {
        label.byText(title)
        button.byAccessibilityLabel(title)
    }

    func setExpanded(_ expanded: Bool) {
        let tint = expanded ? expandedTint : Self.collapsedColor
        label.byTextColor(tint)
        leadingIcon?.byTintColor(tint)
        chevron.byImage((expanded ? "chevron.up" : "chevron.down").sysImg(pointSize: 13, weight: .semibold))
            .byTintColor(tint)
        button.accessibilityValue = IMStrings.text(expanded ? "settingsExpanded" : "settingsCollapsed")
    }

    static func height(title: String, width: CGFloat, symbol: String? = nil, leadingInset: CGFloat? = nil) -> CGFloat {
        let font = IMUI.font(titleStyle)
        let verticalPadding = insets.top + insets.bottom
        let leadingIconWidth = symbol == nil ? CGFloat.zero : iconSize + spacing
        let titleWidth = width - (leadingInset ?? insets.leading) - insets.trailing - spacing - iconSize - leadingIconWidth
        guard titleWidth > 0 else {
            return max(44, ceil(font.lineHeight + verticalPadding))
        }
        let titleHeight = (title as NSString).boundingRect(
            with: CGSize(width: titleWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font], context: nil).height
        return max(44, ceil(max(titleHeight, iconSize) + verticalPadding))
    }
}
