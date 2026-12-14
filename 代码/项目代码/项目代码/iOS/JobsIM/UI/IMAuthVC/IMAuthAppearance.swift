//
//  IMAuthAppearance.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
enum IMAuthAppearance {

    static let smallIconConfiguration = UIImage.SymbolConfiguration(pointSize: 19,
                                                                    weight: .regular,
                                                                    scale: .medium)
    static let fieldAccessoryIconConfiguration = UIImage.SymbolConfiguration(pointSize: 14,
                                                                             weight: .regular)

    static func font(
        _ size: CGFloat,
        weight: UIFont.Weight = .regular
    ) -> UIFont {
        let adjustment = CGFloat(UserDefaults.standard.integer(forKey: "fontScale"))
        return JobsFont.systemFont(ofSize: size + adjustment,
                                   weight: weight)
    }

    static var assistanceFont: UIFont {
        return font(14,
                    weight: .medium)
    }

    static func label(
        _ text: String,
        size: CGFloat = 12,
        strong: Bool = false
    ) -> UILabel {
        return UILabel.jobsMake {
            $0.byText(text)
                .byDynamicFont(font(size,
                                    weight: strong ? .semibold : .regular),
                               style: .subheadline)
                .byTextColor(strong ? IMUI.foreground : glassSecondary)
                .byNumberOfLines(0)
        }
    }

    static func button(
        _ title: String,
        primary: Bool = false,
        compact: Bool = false,
        symbol: String? = nil,
        toned: Bool = false,
        imagePlacement: NSDirectionalRectEdge = .leading,
        action: @escaping () -> Void
    ) -> UIButton {
        let foreground = primary ? JobsCor.white : accent
        let background = UIBackgroundConfiguration.clear()
            .byBackgroundColor(primary ? IMUI.greenFill : (toned ? input : JobsCor.clear))
            .byCornerRadius(primary || toned ? 12 : 0)
        let horizontalInset: CGFloat = toned ? 10 : 0
        var configuration = UIButton.Configuration.plain()
            .byBackground(background)
            .byBaseForegroundColor(foreground)
            .byContentInsets(
                NSDirectionalEdgeInsets(top: compact ? 4 : 10,
                                        leading: horizontalInset,
                                        bottom: compact ? 4 : 10,
                                        trailing: horizontalInset)
            )
            .byImagePlacement(imagePlacement)
            .byTitleAlignment(imagePlacement == .top ? .center : .automatic)
            .byImagePadding(5)
        configuration.image = symbol.flatMap {
            UIImage.make(symbol: $0)
        }
        return UIButton.sys()
            .byConfiguration(configuration)
            .byTitle(title)
            .byTitleColor(foreground)
            .byTitleColor(foreground,
                          for: .disabled)
            .byTitleColor(foreground,
                          for: .selected)
            .byTitleColor(foreground,
                          for: .highlighted)
            .byTitleFont(
                font(compact ? 12 : 14,
                     weight: primary ? .semibold : .regular)
            )
            .byNumberOfLines(0)
            .onTap { _ in
                action()
            }
    }
}
