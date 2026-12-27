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

    private static let motifs = ["bubble.left",
                                 "paperplane",
                                 "leaf",
                                 "moon.stars",
                                 "star",
                                 "sparkle",
                                 "heart",
                                 "music.note",
                                 "camera",
                                 "cloud",
                                 "gift",
                                 "lightbulb",
                                 "envelope",
                                 "sun.max",
                                 "bell",
                                 "bicycle"]
    private var outlines: [UIImage] = []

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
        guard let context = UIGraphicsGetCurrentContext(),
              !rect.isEmpty else {
            return
        }
        let stroke = IMUI.wallpaperMotif.resolvedColor(with: traitCollection)
            .withAlphaComponent(0.42)
        if outlines.isEmpty {
            outlines = Self.motifs.map { name in
                name.sysImg(pointSize: 25)
                    .withTintColor(stroke,
                                   renderingMode: .alwaysOriginal)
            }
        }

        /// 反算斜向网格覆盖的区域，局部重绘和横竖屏切换共用同一个原点。
        let grid = CGAffineTransform(rotationAngle: -.pi / 10)
        let area = rect.applying(grid.inverted())
            .insetBy(dx: -24,
                     dy: -24)
        let step = CGSize(width: 42,
                          height: 38)
        context.saveGState()
        defer {
            context.restoreGState()
        }
        context.concatenate(grid)
        stroke.setFill()
        for row in Int(floor(area.minY / step.height))...Int(ceil(area.maxY / step.height)) {
            let stagger = row.isMultiple(of: 2) ? 0 : step.width / 2
            let first = Int(floor((area.minX - stagger) / step.width))
            let last = Int(ceil((area.maxX - stagger) / step.width))
            for column in first...last {
                /// 由格点确定细微偏移、大小与方向，重绘时图案不会跳动。
                let seed = (row * 73 + column * 37) & 255
                let outline = outlines[seed % outlines.count]
                let phase = CGFloat(seed)
                let center = CGPoint(x: CGFloat(column) * step.width + stagger + 3 * sin(phase),
                                     y: CGFloat(row) * step.height + 3 * cos(phase * 2))
                let scale = CGFloat(18 + seed % 7) / max(outline.size.width,
                                                         outline.size.height)
                let width = outline.size.width * scale
                let height = outline.size.height * scale
                context.saveGState()
                context.translateBy(x: center.x,
                                    y: center.y)
                context.rotate(by: 0.46 * sin(phase * 3))
                outline.draw(in: CGRect(x: -width / 2,
                                        y: -height / 2,
                                        width: width,
                                        height: height))
                context.restoreGState()

                if seed.isMultiple(of: 3) {
                    context.fillEllipse(in: CGRect(x: center.x + 20,
                                                   y: center.y + 11,
                                                   width: 2,
                                                   height: 2))
                }
            }
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            outlines.removeAll()
            setNeedsDisplay()
        }
    }
}
