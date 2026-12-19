//
//  FlightMark.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

struct FlightMark: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var departure: Date?
    @State private var finished = false

    static let duration = 1.2

    var body: some View {
        Group {
            if finished || reduceMotion || contrast == .increased {
                BrandMark()
                    .frame(width: 100,
                           height: 100)
            } else if let departure {
                TimelineView(.animation(minimumInterval: 1 / 60)) { frame in
                    FlightFrame(progress: frame.date.timeIntervalSince(departure) / Self.duration)
                }
            } else {
                Color.clear
            }
        }
        .frame(width: 100,
               height: 100)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            guard !reduceMotion, contrast != .increased else {
                finished = true
                return
            }
            departure = .now
            defer {
                departure = nil
                finished = true
            }
            try? await Task.sleep(for: .seconds(Self.duration))
        }
    }
}

struct FlightFrame: View {

    let progress: Double

    // 气泡和两个折面沿用 JobsIM 标志的 48 × 48 坐标。飞机落位前不画第二架。
    private static let bubble = Path { path in
        path.move(to: point(23.5, 2))
        path.addCurve(to: point(1.3, 22.5),
                      control1: point(11, 2),
                      control2: point(1.3, 10.8))
        path.addCurve(to: point(7.3, 36.1),
                      control1: point(1.3, 28),
                      control2: point(3.5, 32.5))
        path.addLine(to: point(5.2, 45.3))
        path.addLine(to: point(16.7, 41.7))
        path.addCurve(to: point(23.7, 42.8),
                      control1: point(18.9, 42.4),
                      control2: point(21.2, 42.8))
        path.addCurve(to: point(46.6, 22.5),
                      control1: point(36.7, 42.8),
                      control2: point(46.6, 34.1))
        path.addCurve(to: point(23.5, 2),
                      control1: point(46.6, 10.9),
                      control2: point(36.6, 2))
        path.closeSubpath()
    }
    private static let wing = Path { path in
        path.addLines([point(9.7, 22.3), point(36.5, 11), point(28, 33),
                       point(20.8, 26.4), point(32.2, 14.6), point(17.5, 25)])
        path.closeSubpath()
    }
    private static let fold = Path { path in
        path.addLines([point(17.5, 25), point(18.6, 32), point(22.2, 27.5),
                       point(20.8, 26.4), point(32.2, 14.6)])
        path.closeSubpath()
    }

    private static func point(
        _ x: Double,
        _ y: Double
    ) -> CGPoint {
        return CGPoint(x: x,
                       y: y)
    }

    // 各段的相邻控制柄保持同向，最后一段减速滑入原标志。
    static func position(_ progress: Double) -> CGPoint {
        let point = route(min(1, max(0, progress)))
        return Self.point(point.x * 0.55,
                          point.y * 0.55)
    }

    private static func route(_ time: Double) -> CGPoint {
        let start = point(-158, -25)
        let right = point(105, 14)
        let top = point(-19, -110)
        let left = point(-62, 31)
        if time < 0.29 {
            return curve(time / 0.29, start, point(-117, 39), point(33, 64), right)
        }
        if time < 0.58 {
            return curve((time - 0.29) / 0.29, right, point(184, -41), point(76, -121), top)
        }
        if time < 0.83 {
            return curve((time - 0.58) / 0.25, top, point(-141, -96), point(-143, 41), left)
        }
        let remaining = (1 - time) / 0.17
        return curve(1 - remaining * remaining, left, point(-37, 28), point(-19, 17), .zero)
    }

    private static func curve(
        _ t: Double,
        _ a: CGPoint,
        _ b: CGPoint,
        _ c: CGPoint,
        _ d: CGPoint
    ) -> CGPoint {
        let u = 1 - t
        let p = u * u * u
        let q = 3 * t * u * u
        let r = 3 * t * t * u
        let s = t * t * t
        return point(p * a.x + q * b.x + r * c.x + s * d.x,
                     p * a.y + q * b.y + r * c.y + s * d.y)
    }

    var flight: Double {
        return min(1, max(0, progress / 0.88))
    }

    var bubbleOpacity: Double {
        let reveal = min(1, max(0, (progress - 0.88) / 0.12))
        return reveal * reveal * (3 - 2 * reveal)
    }

    var body: some View {
        Canvas { context, size in
            context.translateBy(x: size.width / 2,
                                y: size.height - 60)
            let t = flight
            let approach = min(1, max(0, (t - 0.83) / 0.17))
            let landing = approach * approach * (3 - 2 * approach)
            let scale = 100.0 / 48
            let sky = GraphicsContext.Shading.linearGradient(Color.flightSky,
                                                             startPoint: .zero,
                                                             endPoint: Self.point(38.4, 45.6))
            if bubbleOpacity > 0 {
                var logo = context
                logo.opacity = bubbleOpacity
                logo.translateBy(x: -50,
                                 y: -50)
                logo.scaleBy(x: scale,
                             y: scale)
                logo.fill(Self.bubble,
                          with: sky)
            }

            for index in 0..<11 {
                let earlier = t - 0.029 - Double(index) * 0.011
                guard earlier >= 0 else {
                    break
                }
                let point = Self.position(earlier)
                let radius = 1.55
                let dot = CGRect(x: point.x - radius,
                                 y: point.y - radius,
                                 width: radius * 2,
                                 height: radius * 2)
                let alpha = (1 - landing) * Double(11 - index) * 0.065
                context.fill(Path(ellipseIn: dot),
                             with: .color(Color.flightTrail.opacity(alpha)))
            }

            let point = Self.position(t)
            let next = Self.position(min(1, t + 0.001))
            let prior = Self.position(max(0, t - 0.001))
            let tangent = atan2(next.y - prior.y, next.x - prior.x)
            let zoom = scale * (0.56 + 0.44 * landing)
            context.translateBy(x: point.x,
                                y: point.y)
            context.rotate(by: .radians((tangent + 46 * .pi / 180) * (1 - landing)))
            context.scaleBy(x: zoom,
                            y: zoom)
            context.translateBy(x: -24,
                                y: -24)
            context.opacity = min(1, t / 0.055)
            // 落位后再同步显现气泡和白色机翼。
            context.stroke(Self.wing,
                           with: .color(.white.opacity(0.72 * (1 - landing))),
                           style: StrokeStyle(lineWidth: 0.85,
                                              lineJoin: .round))
            context.fill(Self.wing,
                         with: sky)
            context.fill(Self.fold,
                         with: .color(.sent))
            context.opacity = bubbleOpacity
            context.fill(Self.wing,
                         with: .color(.white))
            context.fill(Self.fold,
                         with: .color(.flightFold))
        }
        // 给航线留出空间，标题与登录表单始终不参与位移动画。
        .frame(width: 364,
               height: 212)
        .offset(y: -46)
        .frame(width: 100,
               height: 100)
    }
}
