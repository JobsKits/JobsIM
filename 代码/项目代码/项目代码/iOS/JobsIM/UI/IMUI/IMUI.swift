//
//  IMUI.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import AudioToolbox
import JobsByUIKit
import JobsSwiftBaseDefines
import JobsSwiftDSL
import JobsSwiftSearcher
import JobsToast
import SnapKit
import UIKit

@MainActor
enum IMUI {

    private static let whooshSound: SystemSoundID? = {
        guard let file = Bundle.main.url(forResource: "chat-send-whoosh", withExtension: "wav") else {
            return nil
        }
        var sound: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(file as CFURL, &sound) == kAudioServicesNoError else {
            return nil
        }
        return sound
    }()

    static func playWhoosh() {
        if UIApplication.shared.applicationState == .active, let sound = whooshSound {
            AudioServicesPlaySystemSound(sound)
        }
    }

    static let foreground = UIColor.make(light: 0x17201B, dark: 0xEDF4EF)
    static let green = UIColor.make(light: 0x287C66, dark: 0x65C8AB)
    // 文字强调色随主题变化，承载白字的实心底色保持足够深。
    static let greenFill = UIColor.make(hex: 0x287C66)
    static let background = UIColor.make(light: 0xFAF9F6, dark: 0x101512)
    static let conversationCanvas = UIColor.make(light: 0xFFFFFF, dark: 0x101512)
    static let panel = UIColor.make(light: 0xFFFFFF, dark: 0x1B241F)
    static let secondary = UIColor.make(light: 0x66726C, dark: 0xABB7AE)
    static let separator = UIColor.make(light: 0xD7E0DA, dark: 0x34453A)
    static let selection = UIColor.make(light: 0xF2F6F3, dark: 0x28382F)

    @discardableResult
    static func cellTheme(_ cell: UITableViewCell) -> UITableViewCell {
        cell
            .byBackgroundColor(panel)
            .byIMThemeBackground(normal: panel, selected: selection)
            .byContentView {
                $0.byBackgroundColor(JobsCor.clear)
            }
            .byTitleCor(foreground)
            .byDetailTitleCor(secondary)
            .byTitleFont(font(.body))
            .byDetailTitleFont(font(.subheadline))
    }

    static func emptyButton(
        title: String? = nil, subtitle: String? = nil, action: @escaping () -> Void
    ) -> UIButton {
        let title = title ?? IMStrings.text("empty")
        let subtitle = subtitle ?? IMStrings.text("reload")
        return UIButton.sys()
            .byAccessibilityIdentifier("empty.state")
            .byTitle(title, for: .normal)
            .bySubTitle(subtitle, for: .normal)
            .byAccessibilityLabel(title + ", " + subtitle)
            .byTitleFont(font(.headline))
            .bySubTitleFont(font(.subheadline))
            .byTitleColor(foreground, for: .normal)
            .bySubTitleColor(secondary, for: .normal)
            .byImage(UIImage.make(named: "Logo")?.withRenderingMode(.alwaysOriginal), for: .normal)
            .byImagePlacement(.top)
            .byTitlePadding(6)
            .byTitleAlignment(.center)
            .byNumberOfLines(0)
            .onTap { _ in
                action()
            }
    }

    static func defaultListEmptyButton(action: (() -> Void)? = nil) -> UIButton {
        let title = "暂无数据".tr
        let subtitle = "下拉刷新或点我试试".tr
        let primary = UIColor { traits in
            return traits.userInterfaceStyle == .dark ? .white : UIColor(red: 23 / 255, green: 32 / 255,
                                                                           blue: 27 / 255, alpha: 1)
        }
        let button = UIButton.sys()
            .byAccessibilityIdentifier("empty.state.default")
            .byTitle(title, for: .normal)
            .bySubTitle(subtitle, for: .normal)
            .byAccessibilityLabel(title + ", " + subtitle)
            .byTitleFont(font(.headline))
            .bySubTitleFont(font(.subheadline))
            .byTitleColor(primary, for: .normal)
            .bySubTitleColor(secondary, for: .normal)
            .byTintColor(primary)
            .byImage("tray".sysImg.withRenderingMode(.alwaysTemplate), for: .normal)
            .byImagePlacement(.top)
            .byTitleAlignment(.center)
            .byNumberOfLines(0)
        if let action {
            button.onTap { _ in
                action()
            }
        }
        return button
    }

    static func installPullRefresh(on scroll: UIScrollView, action: @escaping () -> Void) {
        scroll.byAlwaysBounceVertical(true)
            .pullDown(action) { animator in
                animator.pullToRefreshDescription = IMStrings.text("pullToRefresh")
                animator.releaseToRefreshDescription = IMStrings.text("reload")
                animator.loadingDescription = IMStrings.text("reload") + "…"
                styleRefreshAnimator(animator)
            }
    }

    static func styleRefreshAnimator(_ animator: UIView) {
        // The ES animators build the label and spinner as direct subviews.
        for view in animator.subviews {
            if let label = view as? UILabel {
                label.byTextColor(secondary)
            } else if let indicator = view as? UIActivityIndicatorView {
                indicator.color = .white
                indicator.byBackgroundColor(UIColor.make(light: 0x52675A, dark: 0x101512))
                    .byCornerRadius(indicator.bounds.height / 2)
            }
        }
    }

    static func label(_ text: String = "", style: UIFont.TextStyle = .body, color: UIColor? = nil) -> UILabel
    {
        UILabel.jobsMake { label in
            label
                .byText(text)
                .byDynamicFont(baseFont(style), style: style)
                .byTextColor(color ?? IMUI.foreground)
                .byNumberOfLines(0)
        }
    }

    static func font(_ style: UIFont.TextStyle) -> UIFont {
        return UIFontMetrics(forTextStyle: style).scaledFont(for: baseFont(style))
    }

    static func baseFont(_ style: UIFont.TextStyle) -> UIFont {
        let role: (size: CGFloat, weight: UIFont.Weight)
        switch style {
        case .largeTitle: role = (30, .semibold)
        case .title1: role = (24, .semibold)
        case .title2: role = (21, .semibold)
        case .title3: role = (19, .semibold)
        case .headline: role = (17, .semibold)
        case .subheadline: role = (14, .regular)
        case .footnote: role = (13, .regular)
        case .caption1: role = (12, .medium)
        case .caption2: role = (11, .medium)
        default: role = (16, .regular)
        }
        let adjustment = CGFloat(UserDefaults.standard.integer(forKey: "fontScale"))
        return JobsFont.systemFont(ofSize: role.size + adjustment, weight: role.weight)
    }

    static func styleSearch(_ field: UISearchTextField, placeholder: String) {
        field
            .byFont(font(.body))
            .byTextColor(foreground)
            .byAttributedPlaceholder(.make(string: placeholder, attributes: [
                .foregroundColor: secondary, .font: font(.body)
            ]))
    }

    static func match(_ query: String, in text: String) -> Range<String.Index>? {
        guard !query.isEmpty else { return nil }
        return text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive])
    }

    static func searchQuery(_ text: String?) -> String {
        return (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func searchExcerpt(_ text: String, query: String) -> String {
        let normalized = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard let range = match(query, in: normalized) else { return text }
        let start = normalized.index(range.lowerBound, offsetBy: -12, limitedBy: normalized.startIndex)
            ?? normalized.startIndex
        let end = normalized.index(range.upperBound, offsetBy: 44, limitedBy: normalized.endIndex)
            ?? normalized.endIndex
        return (start == normalized.startIndex ? "" : "…") + normalized[start..<end]
            + (end == normalized.endIndex ? "" : "…")
    }

    static func highlight(_ text: String, query: String) -> NSAttributedString? {
        guard let first = match(query, in: text) else { return nil }
        let attributed = NSMutableAttributedString(string: text)
        var remaining = first.lowerBound..<text.endIndex
        while let range = text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive], range: remaining) {
            attributed.byAddAttributes([
                .foregroundColor: green, .backgroundColor: selection,
                .underlineStyle: NSUnderlineStyle.single.rawValue,
            ], range: NSRange(range, in: text))
            remaining = range.upperBound..<text.endIndex
        }
        return attributed
    }

    static func button(_ title: String, primary: Bool = false, action: @escaping () -> Void) -> UIButton {
        UIButton.sys()
            .byTitle(title)
            .byTitleColor(primary ? JobsCor.white : green)
            .byTitleFont(font(.headline))
            .byBackgroundColor(primary ? greenFill : JobsCor.clear)
            .byCornerRadius(14)
            .onTap { _ in
                action()
            }
    }

    static func showSuccessToast(_ title: String, in window: UIWindow, identifier: String) {
        let reducesMotion = UIAccessibility.isReduceMotionEnabled
        let toast = JobsToast.show(text: "", in: window, config: .init()
            .byDuration(2.4).byHorizontalPadding(0).byVerticalPadding(0)
            .byBackgroundColor(panel), showDuration: reducesMotion ? 0 : 0.18)
        toast.byUserInteractionEnabled(false).byAccessibilityIdentifier(identifier)
        let check = UIImageView.jobsMake {
            $0.byImage("checkmark.circle.fill".sysImg(pointSize: 23).withRenderingMode(.alwaysTemplate))
                .byTintColor(UIColor.make(light: 0x166E61, dark: 0x72DBCA))
                .byContentMode(.scaleAspectFit)
        }
        stack(spacing: 8).byAxis(.horizontal).byAlignment(.center)
            .byAddArrangedSubviews([check, label(title, style: .subheadline)])
            .byAddTo(toast) { make in
                make.edges.equalToSuperview().inset(UIEdgeInsets(top: 10, left: 16, bottom: 10, right: 16))
            }
        check.snp.makeConstraints { make in
            make.size.equalTo(24)
        }
        guard !reducesMotion else {
            return
        }
        check.byTransform(CGAffineTransform(scaleX: 0.35, y: 0.35))
        UIView.animate(withDuration: 0.45, delay: 0.06, usingSpringWithDamping: 0.62,
                       initialSpringVelocity: 0, options: [.allowUserInteraction]) {
            check.byTransform(.identity)
        }
    }

    static func searchEntry(identifier: String, action: @escaping () -> Void) -> UIButton {
        let title = IMStrings.text("search")
        let button = UIButton.sys()
            .byAccessibilityLabel(title)
            .byAccessibilityIdentifier(identifier)
            .byConfiguration { configuration in
                var style = configuration
                style.background = style.background
                    .byBackgroundColor(IMUI.selection)
                    .byCornerRadius(16)
                    .byBackgroundInsets(NSDirectionalEdgeInsets(top: 2, leading: 0, bottom: 10, trailing: 0))
                return style
            }
            .onTap { _ in action() }
        let glyph = UIImageView.jobsMake {
            $0.byImage("magnifyingglass".sysImg(pointSize: 14))
                .byTintColor(secondary)
                .byContentMode(.scaleAspectFit)
        }
        let caption = label(title, style: .subheadline, color: secondary).byNumberOfLines(1)
        let pair = stack(spacing: 6)
            .byAxis(.horizontal)
            .byAlignment(.center)
            .byUserInteractionEnabled(false)
            .byAddArrangedSubviews([glyph, caption])
        pair.byAddTo(button) { make in
            make.centerX.equalToSuperview()
            make.centerY.equalToSuperview().offset(-4)
            make.leading.greaterThanOrEqualToSuperview().inset(8)
            make.trailing.lessThanOrEqualToSuperview().inset(8)
        }
        return button
    }

    static func searcher(placeholder: String, identifier: String,
                         onChange: @escaping (String) -> Void,
                         onSubmit: @escaping (String) -> Void) -> JobsSwiftSearcherView {
        let configuration = JobsSwiftSearcherConfig.defaultConfig
            .byPlaceholder(placeholder)
            .byInputOnly(true)
            .byShowsSearchButton(false)
            .byPersistsHistory(false)
            .byAccessibilityIdentifierPrefix(identifier)
            .bySearchTextChangedBlock(onChange)
            .bySearchSubmittedBlock(onSubmit)
        let searcher = JobsSwiftSearcherView(config: configuration)
            .byActionColor(green)
            .byBackgroundColor(JobsCor.clear)
        // The input-only searcher inherits the currently presented JobsIM window's appearance.
        searcher.overrideUserInterfaceStyle = .unspecified
        searcher.textField.byTextColor(foreground)
            .byPlaceholderColor(secondary)
            .byFont(font(.body))
        return searcher
    }

    static let searchInputHeight: CGFloat = 64
    static let searchEntryHeight: CGFloat = 44

    static func field(_ placeholder: String, secure: Bool = false) -> UITextField {
        UITextField.jobsMake { field in
            field
                .byAttributedPlaceholder(
                    .make(
                        string: placeholder,
                        attributes: [
                            .foregroundColor: IMUI.secondary, .font: font(.body),
                        ])
                )
                .bySecureTextEntry(secure)
                .byFont(font(.body))
                .byTextColor(IMUI.foreground)
                .byBackgroundColor(panel)
                .byCornerRadius(12)
                .byAutocorrectionType(.no)
                .byAutocapitalizationType(.none)
                .byAccessibilityLabel(placeholder)
        }
    }

    static func stack(spacing: CGFloat = 12) -> UIStackView {
        UIStackView.jobsMake { stack in
            stack
                .byAxis(.vertical)
                .bySpacing(spacing)
        }
    }

    static func alert(_ controller: UIViewController, title: String? = nil, message: String) {
        let alert = UIAlertController.make(
            title: title ?? IMStrings.text("error"), message: message, style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("done"), style: .cancel) {})
        presentDialog(alert, on: controller)
    }

    static func presentDialog(_ dialog: UIViewController, on controller: UIViewController) {
        let present = {
            guard controller.viewIfLoaded?.window != nil else {
                return
            }
            controller.present(dialog, animated: true)
        }
        if let current = controller.presentedViewController {
            if current.isBeingDismissed, let coordinator = current.transitionCoordinator {
                coordinator.animate(alongsideTransition: nil) {
                    _ in present()
                }
            } else {
                current.dismiss(animated: true, completion: present)
            }
        } else {
            present()
        }
    }

    static func confirm(
        _ controller: UIViewController, title: String, message: String, action: @escaping () -> Void
    ) {
        let alert = UIAlertController.make(title: title, message: message, style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("continue"), style: .default, handler: action))
        presentDialog(alert, on: controller)
    }

    static func prompt(
        _ controller: UIViewController, title: String, value: String = "", secure: Bool = false,
        action: @escaping (String) -> Void
    ) {
        let alert = UIAlertController.make(title: title, message: nil, style: .alert)
        alert.addTextField { field in
            field
                .byText(value)
                .bySecureTextEntry(secure)
        }
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(
            UIAlertAction.make(IMStrings.text("continue")) {
                action(alert.textFields?.first?.text ?? "")
            })
        presentDialog(alert, on: controller)
    }
}
