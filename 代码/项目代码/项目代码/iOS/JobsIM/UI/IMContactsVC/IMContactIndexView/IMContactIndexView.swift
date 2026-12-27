//
//  IMContactIndexView.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月12日，星期六.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMContactIndexView: UIControl {

    private static let keyHeight: CGFloat = 14

    private let keys: [String]
    private let selectionHandler: (Int) -> Void
    private let tickHandler: (() -> Void)?
    private let feedback = UISelectionFeedbackGenerator.jobsMake { _ in }
    private let fontMetrics = UIFontMetrics(forTextStyle: .caption2)
    private var available: IndexSet = []
    private var activeIndex: Int?
    private var selectedIndex: Int?
    private var labelHeight: CGFloat = 0
    private var bubblePosition: Constraint?

    private lazy var labels = keys.map { key in
        UILabel.jobsMake { label in
            label.byText(key)
                .byTextAlignment(.center)
                .byCornerRadius(7)
                .byClipsToBounds(true)
        }
    }
    private let bubble = IMContactIndexBubble()
    private let indicator = UILabel.jobsMake { label in
        label.byBackgroundColor(JobsCor.clear)
            .byFont(JobsFont.preferredFont(forTextStyle: .largeTitle))
            .byTextAlignment(.center)
            .byAdjustsFontSizeToFitWidth(true)
            .byAccessibilityIdentifier("contacts.index.indicator")
    }

    var preferredHeight: CGFloat {
        return CGFloat(keys.count) * Self.keyHeight
    }

    init(
        keys: [String],
        selectionHandler: @escaping (Int) -> Void,
        tickHandler: (() -> Void)?
    ) {
        self.keys = keys
        self.selectionHandler = selectionHandler
        self.tickHandler = tickHandler
        super.init(frame: .zero)

        isOpaque = false
        byIsAccessibilityElement(true)
            .byAccessibilityTraits(.adjustable)
            .byClipsToBounds(false)
        assemble()
        updateLabels()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    private func assemble() {
        UIStackView.jobsMake { stack in
            stack.byAxis(.vertical)
                .byDistribution(.fillEqually)
                .byUserInteractionEnabled(false)
                .byAddArrangedSubviews(self.labels)
        }
            .byAddTo(self) { make in
                make.edges.equalToSuperview()
            }
        bubble.byAddTo(self) { make in
            make.trailing.equalTo(self.snp.leading).offset(-4)
            make.width.equalTo(IMContactIndexBubble.side + IMContactIndexBubble.arrowWidth)
            make.height.equalTo(IMContactIndexBubble.side)
            self.bubblePosition = make.centerY.equalTo(self.snp.top).constraint
        }
        indicator.byTextColor(JobsCor.white)
            .byAddTo(bubble) { make in
                make.leading.top.bottom.equalToSuperview()
                make.trailing.equalToSuperview().inset(IMContactIndexBubble.arrowWidth)
            }
    }

    func updateAvailable(_ sections: IndexSet) {
        available = sections.intersection(IndexSet(integersIn: keys.indices))
        if let selectedIndex,
           !available.contains(selectedIndex) {
            updateSelection(nil)
            return
        }
        updateLabels()
    }

    func showSelection(_ index: Int) {
        updateSelection(keys.indices.contains(index) && available.contains(index) ? index : nil)
    }

    private func updateSelection(_ index: Int?) {
        guard selectedIndex != index else {
            return
        }
        selectedIndex = index
        byAccessibilityValue(index.map {
            keys[$0]
        })
        updateLabels()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let height = bounds.height / CGFloat(max(keys.count,
                                                 1))
        guard labelHeight != height else {
            return
        }
        labelHeight = height
        updateLabels()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.preferredContentSizeCategory != previousTraitCollection?.preferredContentSizeCategory {
            updateLabels()
        }
    }

    private func updateLabels() {
        let base = fontMetrics.scaledFont(for: JobsFont.systemFont(ofSize: 10,
                                                                   weight: .semibold),
                                          compatibleWith: traitCollection)
        let enlarged = base.withSize(base.pointSize * 1.15)
        let scale = min(1,
                        (labelHeight > 0 ? labelHeight : Self.keyHeight) / enlarged.lineHeight)
        let normalFont = base.withSize(base.pointSize * scale)
        let selectedFont = enlarged.withSize(enlarged.pointSize * scale)
        for (index, label) in labels.enumerated() {
            let selected = index == selectedIndex
            let textColor = available.contains(index) ? IMUI.green : IMUI.secondary
            label.byBackgroundColor(selected ? IMUI.greenFill : JobsCor.clear)
                .byFont(selected ? selectedFont : normalFont)
                .byTextColor(selected ? JobsCor.white : textColor)
        }
    }

    override func beginTracking(
        _ touch: UITouch,
        with event: UIEvent?
    ) -> Bool {
        feedback.prepare()
        track(touch)
        return true
    }

    override func continueTracking(
        _ touch: UITouch,
        with event: UIEvent?
    ) -> Bool {
        track(touch)
        return true
    }

    override func endTracking(
        _ touch: UITouch?,
        with event: UIEvent?
    ) {
        finishTracking()
    }

    override func cancelTracking(with event: UIEvent?) {
        finishTracking()
    }

    private func track(_ touch: UITouch) {
        guard bounds.height > 0,
              !keys.isEmpty else {
            return
        }
        let height = bounds.height / CGFloat(keys.count)
        let position = touch.location(in: self).y / height
        let index = Int(min(max(position,
                                0),
                            CGFloat(keys.count - 1)))
        guard activeIndex != index else {
            return
        }
        activeIndex = index
        bubblePosition?.update(offset: (CGFloat(index) + 0.5) * height)
        indicator.byText(keys[index])
        bubble.byVisible(true)
        feedback.selectionChanged()
        feedback.prepare()
        tickHandler?()
        if available.contains(index) {
            select(index)
        }
    }

    private func finishTracking() {
        activeIndex = nil
        bubble.byVisible(false)
    }

    override func accessibilityIncrement() {
        let next = if let selectedIndex {
            available.integerGreaterThan(selectedIndex)
        } else {
            available.first
        }
        if let next {
            select(next)
        }
    }

    override func accessibilityDecrement() {
        let previous = if let selectedIndex {
            available.integerLessThan(selectedIndex)
        } else {
            available.last
        }
        if let previous {
            select(previous)
        }
    }

    private func select(_ index: Int) {
        showSelection(index)
        selectionHandler(index)
    }
}

@MainActor
private final class IMContactIndexBubble: UIView {

    static let side: CGFloat = 62
    static let arrowWidth: CGFloat = 10

    init() {
        super.init(frame: .zero)
        isOpaque = false
        byBackgroundColor(JobsCor.clear)
            .byContentMode(.redraw)
            .byUserInteractionEnabled(false)
            .byVisible(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func draw(_ rect: CGRect) {
        var box = bounds
        box.size.width -= Self.arrowWidth
        let arrow = UIBezierPath.make()
            .byMove(to: CGPoint(x: box.maxX - 1,
                                y: box.midY - 8))
            .byAddLine(to: CGPoint(x: bounds.maxX,
                                   y: box.midY))
            .byAddLine(to: CGPoint(x: box.maxX - 1,
                                   y: box.midY + 8))
            .byClose()
        IMUI.greenFill.setFill()
        UIBezierPath.make(roundedRect: box,
                          cornerRadius: 16)
            .byAppend(arrow)
            .byFill()
    }
}
