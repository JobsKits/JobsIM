//
//  IMAvatarUploadIndicator.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月29日，星期日.
//

import UIKit
import SnapKit       // 自动布局约束
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMAvatarUploadIndicator: UIButton {

    private let track = CAShapeLayer.jobsMake { _ in }
    private let ring = CAShapeLayer.jobsMake { _ in }
    private var fraction: Double?
    private lazy var arrow = UIImageView.jobsMake {
        $0.byImage(UIImage.make(symbol: "arrow.up"))
            .byContentMode(.scaleAspectFit)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        byHidden(true)
            .byUserInteractionEnabled(true)
            .byTintColor(IMUI.green)
            .byIsAccessibilityElement(false)
        for shape in [track,
                      ring] {
            shape.fillColor = nil
            shape.lineWidth = 2
            shape.lineCap = .round
            layer.addSublayer(shape)
        }
        arrow.byAddTo(self) { make in
            make.center.equalToSuperview()
            make.width.height.equalTo(11)
        }
        arrow.isAccessibilityElement = false
        updateColors()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func point(
        inside point: CGPoint,
        with event: UIEvent?
    ) -> Bool {
        bounds.insetBy(dx: -10,
                       dy: -10).contains(point)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let center = CGPoint(x: bounds.midX,
                             y: bounds.midY)
        let radius = max(0,
                         min(bounds.width,
                             bounds.height) / 2 - 2)
        let path = UIBezierPath(arcCenter: center,
                                radius: radius,
                                startAngle: -.pi / 2,
                                endAngle: .pi * 1.5,
                                clockwise: true)
        for shape in [track,
                      ring] {
            shape.frame = bounds
            shape.path = path.cgPath
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updateAnimations()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateColors()
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()
        updateColors()
    }

    func show(_ value: Double?) {
        if let value,
           value.isFinite {
            let bounded = min(1,
                              max(0,
                                  value))
            fraction = max(fraction ?? 0,
                           bounded)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ring.strokeEnd = CGFloat(fraction ?? 0.3)
        CATransaction.commit()
        accessibilityValue = fraction?.formatted(.percent.precision(.fractionLength(0))
            .locale(Locale(identifier: IMStrings.effectiveLanguage)))
        if isHidden {
            byAccessibilityIdentifier("personal.avatar.upload")
                .byAccessibilityLabel(IMStrings.text("avatarVideoUploading"))
                .byAccessibilityTraits([.button, .updatesFrequently])
                .byIsAccessibilityElement(true)
                .byHidden(false)
            accessibilityHint = IMStrings.text("avatarCancelQuestion")
        }
        updateAnimations()
    }

    func hide() {
        byIsAccessibilityElement(false)
            .byAccessibilityIdentifier(nil)
            .byAccessibilityLabel(nil)
            .byAccessibilityValue(nil)
            .byAccessibilityTraits([])
            .byHidden(true)
        accessibilityHint = nil
        fraction = nil
        updateAnimations()
    }

    private func updateColors() {
        let accent = tintColor.resolvedColor(with: traitCollection)
        track.strokeColor = accent.withAlphaComponent(0.24).cgColor
        ring.strokeColor = accent.cgColor
    }

    private func updateAnimations() {
        guard window != nil,
              !isHidden,
              !UIAccessibility.isReduceMotionEnabled else {
            ring.removeAnimation(forKey: "uploadRotation")
            arrow.layer.removeAnimation(forKey: "uploadArrow")
            return
        }
        if fraction == nil {
            if ring.animation(forKey: "uploadRotation") == nil {
                let spin = CABasicAnimation(keyPath: "transform.rotation.z")
                spin.fromValue = 0
                spin.toValue = Double.pi * 2
                spin.duration = 1
                spin.repeatCount = .infinity
                ring.add(spin,
                         forKey: "uploadRotation")
            }
        } else {
            ring.removeAnimation(forKey: "uploadRotation")
        }
        if arrow.layer.animation(forKey: "uploadArrow") == nil {
            let rises = CAKeyframeAnimation(keyPath: "transform.translation.y")
            rises.values = [3,
                            0,
                            -3]
            let fades = CAKeyframeAnimation(keyPath: "opacity")
            fades.values = [0,
                            1,
                            0]
            let motion = CAAnimationGroup.jobsMake { _ in }
            motion.animations = [rises,
                                 fades]
            motion.duration = 0.9
            motion.repeatCount = .infinity
            arrow.layer.add(motion,
                            forKey: "uploadArrow")
        }
    }
}
