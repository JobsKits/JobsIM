//
//  IMUnreadCountBadge.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import UIKit
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMUnreadCountBadge: UILabel {

    init(fill: UIColor = IMUI.unreadBadgeFill) {
        super.init(frame: .zero)
        byDynamicFont(IMUI.baseFont(.caption1),
                      style: .caption1)
            .byTextColor(JobsCor.white)
            .byTextAlignment(.center)
            .byNumberOfLines(1)
            .byBackgroundColor(fill)
            .byClipsToBounds(true)
            .byUserInteractionEnabled(false)
            .byHidden(true)
        isAccessibilityElement = false
        setContentCompressionResistancePriority(.required,
                                                for: .horizontal)
        setContentCompressionResistancePriority(.required,
                                                for: .vertical)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        let height = max(20,
                         ceil(size.height) + 4)
        return CGSize(width: max(height,
                                 ceil(size.width) + 10),
                      height: height)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
    }

    func show(count: Int) {
        let locale = Locale(identifier: IMStrings.effectiveLanguage)
        show(text: count > 0 ? count.formatted(.number.locale(locale)) : "")
    }

    func show(text: String) {
        let hidden = text.isEmpty || text == "0"
        byText(text)
            .byAccessibilityLabel(hidden ? nil : IMStrings.text("unread") + " " + text)
            .byHidden(hidden)
    }
}
