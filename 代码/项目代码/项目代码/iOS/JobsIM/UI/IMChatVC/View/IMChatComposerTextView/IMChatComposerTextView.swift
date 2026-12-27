//
//  IMChatComposerTextView.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月12日，星期六.
//

import UIKit
import SnapKit       // 自动布局约束
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMChatComposerTextView: UITextView {

    private let onShake: () -> Bool
    private var layoutWidth: CGFloat = 0
    private let placeholder = UILabel.jobsMake { label in
        label.byNumberOfLines(1)
            .byIsAccessibilityElement(false)
            .byUserInteractionEnabled(false)
    }

    init(onShake: @escaping () -> Bool) {
        self.onShake = onShake
        super.init(frame: .zero,
                   textContainer: nil)
        byTextContainerInset(UIEdgeInsets(top: 8,
                                          left: 0,
                                          bottom: 8,
                                          right: 0))
            .byTextContainer {
                $0.lineFragmentPadding = 0
            }
        returnKeyType = .default
        autocorrectionType = .no
        autocapitalizationType = .none
        showsVerticalScrollIndicator = false
        placeholder.byAddTo(self) { make in
            make.top.equalTo(self.frameLayoutGuide.snp.top).offset(8)
            make.leading.trailing.equalTo(self.frameLayoutGuide)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override var text: String! {
        didSet {
            updateTextLayout()
        }
    }

    override var intrinsicContentSize: CGSize {
        let height = bounds.width > 0 ? sizeThatFits(CGSize(width: bounds.width,
                                                            height: .greatestFiniteMagnitude)).height : 38
        return CGSize(width: UIView.noIntrinsicMetric,
                      height: min(108,
                                  max(38,
                                      ceil(height))))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if layoutWidth != bounds.width {
            layoutWidth = bounds.width
            invalidateIntrinsicContentSize()
        }
    }

    func updateTypography(
        font: UIFont,
        placeholder title: String,
        color: UIColor
    ) {
        byFont(font)
        placeholder.byText(title)
            .byFont(font)
            .byTextColor(color)
        updateTextLayout()
    }

    func updateTextLayout() {
        placeholder.byHidden(!(text ?? "").isEmpty)
        invalidateIntrinsicContentSize()
    }

    override func motionEnded(
        _ motion: UIEvent.EventSubtype,
        with event: UIEvent?
    ) {
        if motion != .motionShake || !onShake() {
            super.motionEnded(motion,
                              with: event)
        }
    }
}
