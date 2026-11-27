//
//  IMChatWallpaper.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import JobsByUIKit
import JobsSwiftDSL
import UIKit

@MainActor
final class IMChatWallpaper: UIView {

    override init(frame: CGRect) {
        super.init(frame: frame)
        byBackgroundColor(UIColor.make(light: 0xF4F8F5, dark: 0x121B17))
            .byContentMode(.redraw)
            .byUserInteractionEnabled(false)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext(), !bounds.isEmpty else {
            return
        }
        // Stagger a sparse, original pattern at low contrast behind the message bubbles.
        let stroke = UIColor.make(light: 0xB9D4C4, dark: 0x355147).withAlphaComponent(0.48)
        let symbols = ["bubble.left", "paperplane", "leaf", "moon.stars", "star", "sparkle"]
        let outlines = symbols.map { name in
            name.sysImg(pointSize: 25).withTintColor(stroke, renderingMode: .alwaysOriginal)
        }
        let spacing: CGFloat = 84
        for row in 0...Int(bounds.height / spacing) {
            for column in 0...Int(bounds.width / spacing) {
                let index = (row * 3 + column * 5) % outlines.count
                let outline = outlines[index]
                let center = CGPoint(x: CGFloat(column) * spacing + (row.isMultiple(of: 2) ? 18 : 54),
                                     y: CGFloat(row) * spacing + 32)
                let rotation = CGFloat((row + column * 3) % 7 - 3) * 0.12
                context.saveGState()
                context.translateBy(x: center.x, y: center.y)
                context.rotate(by: rotation)
                outline.draw(in: CGRect(x: -12, y: -10, width: 24, height: 21))
                context.restoreGState()

                stroke.setFill()
                context.fillEllipse(in: CGRect(x: center.x + 27, y: center.y + 29, width: 2, height: 2))
            }
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            setNeedsDisplay()
        }
    }
}
