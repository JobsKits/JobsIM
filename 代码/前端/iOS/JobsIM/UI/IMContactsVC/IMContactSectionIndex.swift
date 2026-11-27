//
//  IMContactSectionIndex.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import AudioToolbox
import JobsByUIKit
import JobsSwiftBaseDefines
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
final class IMContactSectionIndex: UIControl {
    private final class IndexBubble: UIView {
        static let arrowWidth: CGFloat = 10

        override func draw(_ rect: CGRect) {
            let body = CGRect(x: bounds.minX, y: bounds.minY,
                              width: bounds.width - Self.arrowWidth, height: bounds.height)
            let arrow = UIBezierPath.make()
                .byMove(to: CGPoint(x: body.maxX - 1, y: body.midY - 8))
                .byAddLine(to: CGPoint(x: bounds.maxX, y: body.midY))
                .byAddLine(to: CGPoint(x: body.maxX - 1, y: body.midY + 8))
                .byClose()
            IMUI.greenFill.resolvedColor(with: traitCollection).setFill()
            UIBezierPath.make(roundedRect: body, cornerRadius: 16).byAppend(arrow).byFill()
        }

        override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
            super.traitCollectionDidChange(previousTraitCollection)
            if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
                setNeedsDisplay()
            }
        }
    }

    private let keys: [String]
    private let selectedKey: (Int) -> Void
    private let feedback = UISelectionFeedbackGenerator.jobsMake { _ in }
    private var active: Int?
    private var selection: Int?
    private var available: Set<Int> = []
    private let sound: SystemSoundID
    private lazy var labels = keys.map { key in
        let font = IMUI.font(.caption2)
        return UILabel.jobsMake { label in
            label.byText(key)
                .byDynamicFont(font.withSize(font.pointSize / 2), style: .caption2)
                .byTextColor(IMUI.secondary)
                .byTextAlignment(.center)
                .byUserInteractionEnabled(false)
                .byCornerRadius(7)
                .byClipsToBounds(true)
        }
    }
    private lazy var indicatorBubble = IndexBubble(frame: .zero)
        .byContentMode(.redraw)
        .byUserInteractionEnabled(false)
        .byHidden(true)
    private lazy var indicator = IMUI.label("", style: .largeTitle, color: JobsCor.white)
        .byTextAlignment(.center)
        .byUserInteractionEnabled(false)
        .byAccessibilityIdentifier("contacts.index.indicator")
    private var indicatorPosition: Constraint?

    init(keys: [String], selectedKey: @escaping (Int) -> Void) {
        self.keys = keys
        self.selectedKey = selectedKey
        var soundID: SystemSoundID = 0
        if let file = Bundle.main.url(forResource: "contact-index-tick", withExtension: "wav") {
            _ = AudioServicesCreateSystemSoundID(file as CFURL, &soundID)
        }
        sound = soundID
        super.init(frame: .zero)
        byAccessibilityIdentifier("contacts.index")
        isAccessibilityElement = true
        accessibilityLabel = IMStrings.text("contactsIndex")
        accessibilityTraits = .adjustable
        _ = UIStackView.jobsMake { stack in
            stack.byAxis(.vertical)
                .byDistribution(.fillEqually)
                .byUserInteractionEnabled(false)
                .byAddArrangedSubviews(labels)
                .byAddTo(self) { make in
                    make.edges.equalToSuperview()
                }
        }
        indicatorBubble.byAddTo(self) { [unowned self] make in
            make.trailing.equalTo(self.snp.leading).offset(-4)
            make.height.equalTo(62)
            make.width.equalTo(62 + IndexBubble.arrowWidth)
            self.indicatorPosition = make.centerY.equalTo(self.snp.top).constraint
        }
        indicator.byAddTo(indicatorBubble) { make in
            make.leading.top.bottom.equalToSuperview()
            make.trailing.equalToSuperview().inset(IndexBubble.arrowWidth)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    deinit {
        if sound != 0 {
            AudioServicesDisposeSystemSoundID(sound)
        }
    }

    func updateAvailable(_ available: Set<Int>) {
        self.available = available
        if let selection, !available.contains(selection) {
            showSelection(nil)
        } else {
            updateLabels()
        }
    }

    func showSelection(_ index: Int?) {
        let next = index.flatMap { available.contains($0) ? $0 : nil }
        guard selection != next else {
            return
        }
        selection = next
        accessibilityValue = selection.map { keys[$0] }
        updateLabels()
    }

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        feedback.prepare()
        update(touch.location(in: self))
        return true
    }

    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        update(touch.location(in: self))
        return true
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        finish()
    }

    override func cancelTracking(with event: UIEvent?) {
        finish()
    }

    override func accessibilityIncrement() {
        selectUsingVoiceOver(1)
    }

    override func accessibilityDecrement() {
        selectUsingVoiceOver(-1)
    }

    private func selectUsingVoiceOver(_ direction: Int) {
        let current = selection ?? (direction > 0 ? -1 : keys.count)
        let candidates = available.filter { direction > 0 ? $0 > current : $0 < current }
        guard let index = direction > 0 ? candidates.min() : candidates.max() else {
            return
        }
        showSelection(index)
        selectedKey(index)
    }

    private func update(_ point: CGPoint) {
        guard bounds.height > 0, !keys.isEmpty else {
            return
        }
        let height = bounds.height / CGFloat(keys.count)
        let index = min(max(Int(point.y / height), 0), keys.count - 1)
        guard active != index else {
            return
        }
        active = index
        let key = keys[index]
        indicatorPosition?.update(offset: (CGFloat(index) + 0.5) * height)
        indicator.byText(key)
        indicatorBubble.byHidden(false)
        feedback.selectionChanged()
        feedback.prepare()
        if sound != 0 {
            AudioServicesPlaySystemSound(sound)
        }
        if available.contains(index) {
            showSelection(index)
            selectedKey(index)
        }
    }

    private func finish() {
        active = nil
        indicatorBubble.byHidden(true)
    }

    private func updateLabels() {
        for (index, label) in labels.enumerated() {
            let focused = index == selection
            label.byTextColor(focused ? JobsCor.white : available.contains(index) ? IMUI.green : IMUI.secondary)
                .byBackgroundColor(focused ? IMUI.greenFill : JobsCor.clear)
        }
    }
}
