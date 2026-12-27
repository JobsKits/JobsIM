//
//  IMVideoUploadControl.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月12日，星期六.
//

import UIKit
import JobsByUIKit  // UIKit 控件与配置封装

@MainActor
final class IMVideoUploadControl: UIButton {

    private let track = CAShapeLayer()
    private let uploaded = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        byAccessibilityIdentifier("message.video.upload")
        layer.backgroundColor = UIColor.black.withAlphaComponent(0.58).cgColor
        track.strokeColor = UIColor.systemGray.cgColor
        uploaded.strokeColor = UIColor.white.cgColor
        for ring in [track,
                     uploaded] {
            ring.fillColor = UIColor.clear.cgColor
            ring.lineWidth = 3
            layer.addSublayer(ring)
        }
        setTitleColor(.white,
                      for: .normal)
        titleLabel?.font = .monospacedDigitSystemFont(ofSize: 12,
                                                      weight: .semibold)
        uploaded.strokeEnd = 0
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = min(bounds.width,
                                 bounds.height) / 2
        let path = UIBezierPath(arcCenter: CGPoint(x: bounds.midX,
                                                   y: bounds.midY),
                                radius: max(0,
                                            layer.cornerRadius - 2),
                                startAngle: -.pi / 2,
                                endAngle: .pi * 3 / 2,
                                clockwise: true).cgPath
        for ring in [track,
                     uploaded] {
            ring.frame = bounds
            ring.path = path
        }
    }

    func show(
        _ fraction: Double,
        paused: Bool
    ) {
        let progress = min(max(fraction,
                               0),
                           1)
        let percent = "\(Int((progress * 100).rounded(.down)))%"
        setTitle(percent,
                 for: .normal)
        accessibilityLabel = IMStrings.text(paused ? "chatVideoResume" : "chatVideoPause",
                                            fallback: paused ? "Resume upload" : "Pause upload")
        accessibilityValue = percent
        isUserInteractionEnabled = progress < 1 || paused
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        uploaded.strokeEnd = CGFloat(progress)
        CATransaction.commit()
    }
}
