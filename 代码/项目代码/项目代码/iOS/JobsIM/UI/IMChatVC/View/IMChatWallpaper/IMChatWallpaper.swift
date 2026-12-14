//
//  IMChatWallpaper.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import UIKit
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMChatWallpaper: UIView {

    override init(frame: CGRect) {
        super.init(frame: frame)
        byBackgroundColor(IMUI.wallpaperBackground)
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
        // Stagger the low-contrast pattern behind the message bubbles.
        let stroke = IMUI.wallpaperMotif.withAlphaComponent(0.48)
        let symbols = ["bubble.left", "paperplane", "leaf", "moon.stars", "star", "sparkle"]
        let outlines = symbols.map { name in
            name.sysImg(pointSize: 25).withTintColor(stroke,
                                                     renderingMode: .alwaysOriginal)
        }
        let spacing: CGFloat = 58
        for row in 0...Int(bounds.height / spacing) {
            for column in 0...Int(bounds.width / spacing) {
                let index = (row * 3 + column * 5) % outlines.count
                let outline = outlines[index]
                let center = CGPoint(x: CGFloat(column) * spacing + (row.isMultiple(of: 2) ? 16 : 43),
                                     y: CGFloat(row) * spacing + 20)
                let rotation = CGFloat((row + column * 3) % 7 - 3) * 0.12
                context.saveGState()
                context.translateBy(x: center.x,
                                    y: center.y)
                context.rotate(by: rotation)
                outline.draw(in: CGRect(x: -12,
                                        y: -10,
                                        width: 24,
                                        height: 21))
                context.restoreGState()

                stroke.setFill()
                context.fillEllipse(in: CGRect(x: center.x + 18,
                                               y: center.y + 18,
                                               width: 2,
                                               height: 2))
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
