//
//  IMTabSelectionAnimation.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import UIKit
import Lottie       // 矢量动画播放
import JobsByUIKit  // UIKit 控件与配置封装

@MainActor
final class IMTabSelectionAnimation {

    private struct GlyphProvider: AnimationImageProvider {

        let glyph: CGImage

        var cacheEligible: Bool {
            false
        }

        func imageForAsset(asset: ImageAsset) -> CGImage? {
            return glyph
        }
    }

    private static let glyphSize = CGSize(width: 28,
                                          height: 26)
    private lazy var contactsAnimation = LottieAnimation.named("TabContactsSelection",
                                                               bundle: .main)
    private lazy var messagesAnimation = LottieAnimation.named("TabMessagesSelection",
                                                               bundle: .main)
    private lazy var profileAnimation = LottieAnimation.named("TabSelection",
                                                              bundle: .main)
    private weak var item: UITabBarItem?
    private var original: UIImage?
    private var displayed: UIImage?
    private var task: Task<Void, Never>?

    func play(
        on item: UITabBarItem,
        accent: UIColor
    ) {
        stop()
        guard !UIAccessibility.isReduceMotionEnabled else {
            return
        }
        let animation: LottieAnimation?
        switch item.tag {
        /// Two people cross paths on the contacts tab.
        case 0:
            animation = contactsAnimation
        /// One bubble makes room for a second on the messages tab.
        case IMRootVC.messagesTabIndex:
            animation = messagesAnimation
        /// The current account retains its existing avatar feedback.
        default:
            animation = profileAnimation
        }
        guard let animation,
              let icon = item.selectedImage ?? item.image,
              let placement = fittedGlyphRect(icon.size),
              let glyph = makeGlyph(icon,
                                    in: placement,
                                    accent: accent)
        else {
            return
        }
        self.item = item
        original = item.selectedImage
        let view = LottieAnimationView.makeTabPlayback(animation,
                                                       imageProvider: GlyphProvider(glyph: glyph))
        applyAccent(accent,
                    to: view)
        view.layoutIfNeeded()
        let renderer = UIGraphicsImageRenderer.make(size: animation.bounds.size)
        let frameCount = Int(animation.endFrame - animation.startFrame)
        let frameInterval = Duration.milliseconds(Int64((1_000 / animation.framerate).rounded()))
        task = Task { [weak self, weak item] in
            for frame in 0..<frameCount {
                guard let self,
                      let item,
                      !Task.isCancelled else {
                    return
                }
                guard UIApplication.shared.applicationState == .active,
                      !UIAccessibility.isReduceMotionEnabled,
                      item.selectedImage == (self.displayed ?? self.original)
                else {
                    self.finish()
                    return
                }
                view.currentFrame = animation.startFrame + CGFloat(frame)
                view.forceDisplayUpdate()
                let image = renderer.image { context in
                    view.layer.render(in: context.cgContext)
                }.withRenderingMode(.alwaysOriginal)
                item.selectedImage = image
                self.displayed = item.selectedImage
                do {
                    try await Task.sleep(for: frameInterval)
                } catch {
                    return
                }
            }
            self?.finish()
        }
    }

    func stop() {
        task?.cancel()
        finish()
    }

    private func finish() {
        if let item,
           let displayed,
           item.selectedImage == displayed {
            item.selectedImage = original
        }
        item = nil
        original = nil
        displayed = nil
        task = nil
    }

    private func fittedGlyphRect(_ size: CGSize) -> CGRect? {
        guard size.width > 0,
              size.height > 0 else {
            return nil
        }
        let scale = min(Self.glyphSize.width / size.width,
                        Self.glyphSize.height / size.height,
                        1)
        let width = size.width * scale
        let height = size.height * scale
        return CGRect(x: (Self.glyphSize.width - width) / 2,
                      y: (Self.glyphSize.height - height) / 2,
                      width: width,
                      height: height)
    }

    private func makeGlyph(
        _ image: UIImage,
        in rect: CGRect,
        accent: UIColor
    ) -> CGImage? {
        let icon = image.renderingMode == .alwaysOriginal ? image : image.withTintColor(accent,
                                                                                        renderingMode: .alwaysOriginal)
        return UIGraphicsImageRenderer.make(size: Self.glyphSize)
            .image { _ in
                icon.draw(in: rect)
            }.cgImage
    }

    private func applyAccent(
        _ color: UIColor,
        to view: LottieAnimationView
    ) {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        guard color.getRed(&red,
                           green: &green,
                           blue: &blue,
                           alpha: &alpha) else {
            return
        }
        let value = LottieColor(r: Double(red),
                                g: Double(green),
                                b: Double(blue),
                                a: Double(alpha))
        view.setValueProvider(ColorValueProvider(value),
                              keypath: AnimationKeypath(keypath: "**.Outline.Color"))
    }
}

private extension LottieAnimationView {

    static func makeTabPlayback(
        _ animation: LottieAnimation,
        imageProvider: AnimationImageProvider
    ) -> LottieAnimationView {
        return LottieAnimationView(animation: animation,
                                   imageProvider: imageProvider,
                                   configuration: LottieConfiguration(renderingEngine: .mainThread))
    }
}
