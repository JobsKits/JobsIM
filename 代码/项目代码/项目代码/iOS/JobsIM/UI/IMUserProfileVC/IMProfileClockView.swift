//
//  IMProfileClockView.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月24日，星期四.
//

import UIKit
import JobsByUIKit   // UIKit 通知与视图封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMProfileClockView: UIView {

    private var ticking: Task<Void, Never>?

    init() {
        super.init(frame: .zero)
        isOpaque = false
        byBackgroundColor(.clear)
            .byContentMode(.redraw)
            .byUserInteractionEnabled(false)
            .byIsAccessibilityElement(false)
            .byAccessibilityIdentifier("profile.registrationClock")
        for name in [UIApplication.didBecomeActiveNotification,
                     UIApplication.didEnterBackgroundNotification,
                     UIApplication.significantTimeChangeNotification,
                     UIAccessibility.reduceMotionStatusDidChangeNotification] {
            onNotification(name.rawValue,
                           queue: .main) { [weak self] _ in
                self?.updateClock()
            }
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    deinit {
        ticking?.cancel()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updateClock()
    }

    private func updateClock() {
        ticking?.cancel()
        ticking = nil
        guard window != nil,
              UIApplication.shared.applicationState == .active else {
            return
        }
        setNeedsDisplay()
        // 对齐自然秒，减少动态效果时只在整分重绘时针和分针。
        let period: TimeInterval = UIAccessibility.isReduceMotionEnabled ? 60 : 1
        ticking = Task { [weak self] in
            while !Task.isCancelled {
                let elapsed = Date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period)
                do {
                    try await Task.sleep(for: .seconds(period - elapsed))
                } catch {
                    return
                }
                self?.setNeedsDisplay()
            }
        }
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else {
            return
        }
        let now = Calendar.autoupdatingCurrent.dateComponents([.hour,
                                                               .minute,
                                                               .second],
                                                              from: Date())
        let seconds = CGFloat(now.second ?? 0)
        let minutes = CGFloat(now.minute ?? 0) + seconds / 60
        let hours = CGFloat((now.hour ?? 0) % 12) + minutes / 60
        let origin = CGPoint(x: bounds.midX,
                             y: bounds.midY)
        let accent = IMUI.green.resolvedColor(with: traitCollection)
        context.setLineCap(.round)
        context.setLineWidth(1.5)
        context.setStrokeColor(accent.cgColor)
        context.strokeEllipse(in: bounds.insetBy(dx: 1,
                                                 dy: 1))
        func drawHand(
            _ turn: CGFloat,
            length: CGFloat
        ) {
            let angle = turn * 2 * .pi
            context.move(to: origin)
            context.addLine(to: CGPoint(x: origin.x + length * sin(angle),
                                        y: origin.y - length * cos(angle)))
            context.strokePath()
        }
        drawHand(hours / 12,
                 length: 4.2)
        drawHand(minutes / 60,
                 length: 6.5)
        if !UIAccessibility.isReduceMotionEnabled {
            context.setLineWidth(0.9)
            context.setStrokeColor(accent.withAlphaComponent(0.7).cgColor)
            drawHand(seconds / 60,
                     length: 7.5)
        }
    }
}
