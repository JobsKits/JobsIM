//
//  IMAuthTextField.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit
import QuartzCore
import SnapKit               // 自动布局约束
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMAuthTextField: UITextField {

    enum Failure {

        case missingAccount
        case duplicateAccount
        case invalidPassword
        case passwordMismatch
        case passwordRules
        case passwordWeak
    }

    private let allowsReveal: Bool
    private let allowsClear: Bool
    private var placeholderKey: String
    private let errorKeys: [Failure: String]
    private var ruleViolation = false
    private var activeFailure: Failure?
    private lazy var errorLabel = IMAuthAppearance.label("",
                                                         size: 12)
        .byTextColor(IMAuthAppearance.validationError)
        .byTextAlignment(.left)
        .byHidden(true)
    private(set) var passwordVisible = false
    private lazy var accessories = UIStackView.jobsMake {
        $0.byAxis(.horizontal)
            .byAlignment(.fill)
            .byDistribution(.fillEqually)
    }
    private lazy var clearButton = IMAuthAppearance.button("",
                                                           compact: true) { [weak self] in
        self?.clearInput()
    }.byImage("xmark.circle.fill".sysImg(pointSize: 14))
        .byConfiguration {
            $0.byPreferredSymbolConfigurationForImage(IMAuthAppearance.fieldAccessoryIconConfiguration)
        }
    private lazy var revealButton = IMAuthAppearance.button("",
                                                            compact: true) { [weak self] in
        guard let self,
              self.isEnabled else {
            return
        }
        self.setPasswordVisible(!self.passwordVisible)
    }

    init(
        _ key: String,
        secure: Bool = false,
        allowsClear: Bool = false,
        errors: [Failure: String] = [:]
    ) {
        allowsReveal = secure
        self.allowsClear = allowsClear
        placeholderKey = key
        errorKeys = errors
        super.init(frame: .zero)
        byFont(IMAuthAppearance.font(14))
            .byTextColor(IMUI.foreground)
            .byBackgroundColor(IMAuthAppearance.input)
            .byCornerRadius(11)
            .byBorderWidth(1)
            .byBorderColor(IMAuthAppearance.outline)
            .byAutocorrectionType(.no)
            .byAutocapitalizationType(.none)
            .bySecureTextEntry(secure)
        if allowsClear {
            if allowsReveal {
                // 图标靠近眼睛，两个按钮仍各有 44pt 独立触控区。
                clearButton.byConfiguration {
                    $0.byContentInsets(NSDirectionalEdgeInsets(top: 4,
                                                              leading: 18,
                                                              bottom: 4,
                                                              trailing: 0))
                }
            }
            accessories.byAddArrangedSubview(clearButton)
            byAddAction(for: [.editingChanged, .editingDidBegin, .editingDidEnd]) { [weak self] _ in
                self?.refreshClear()
            }
        }
        if allowsReveal {
            accessories.byAddArrangedSubview(revealButton)
        }
        if allowsClear || allowsReveal {
            accessories.byFrame(CGRect(x: 0,
                                       y: 0,
                                       width: accessoryWidth,
                                       height: 44))
            byRightView(accessories,
                        mode: .always)
            refreshClear()
        }
        refreshLocale()
    }

    func setPlaceholderKey(_ key: String) {
        guard placeholderKey != key else {
            return
        }
        placeholderKey = key
        refreshLocale()
    }

    func refreshLocale() {
        let title = IMStrings.text(placeholderKey)
        let symbol: String
        switch placeholderKey {
        case "username":
            symbol = "person"
        case "password", "authConfirmPassword":
            symbol = "lock"
        case "profileEmailLocalPart", "profileEmailDomain":
            symbol = "envelope"
        case "profilePhoneNumber":
            symbol = "phone"
        case "captchaText":
            symbol = "photo"
        default:
            symbol = "number"
        }
        let icon = NSTextAttachment()
        icon.image = symbol.sysImg(pointSize: 13).withTintColor(IMAuthAppearance.secondary, renderingMode: .alwaysOriginal)
        icon.bounds = CGRect(x: 0, y: -2, width: 14, height: 14)
        let hint = NSMutableAttributedString(attachment: icon)
        hint.append(NSAttributedString(string: "  " + title,
                                      attributes: [
                                          .foregroundColor: IMAuthAppearance.secondary,
                                          .font: IMAuthAppearance.font(14),
                                      ]))
        byAttributedPlaceholder(hint)
            .byAccessibilityLabel(title)
        refreshAccessoryLabels()
        if let activeFailure,
           let key = errorKeys[activeFailure] {
            errorLabel.byText(IMStrings.text(key))
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @discardableResult
    func byAuthIdentifier(_ identifier: String) -> Self {
        byAccessibilityIdentifier(identifier)
        errorLabel.byAccessibilityIdentifier(identifier + ".error")
        refreshAccessoryLabels()
        return self
    }

    func validationRow() -> UIStackView {
        return IMUI.stack(spacing: 4).byAddArrangedSubviews([errorLabel,
                                                             self])
    }

    func showError(
        _ failure: Failure,
        customMessage: String? = nil
    ) {
        guard let key = errorKeys[failure] else {
            return
        }
        let message = customMessage ?? IMStrings.text(key)
        guard activeFailure != failure || errorLabel.text != message else {
            return
        }
        activeFailure = failure
        errorLabel.byText(message)
            .byHidden(false)
        updateBorder()
        UIAccessibility.post(notification: .announcement,
                             argument: message)
        guard !UIAccessibility.isReduceMotionEnabled else {
            return
        }
        let shake = CAKeyframeAnimation(keyPath: "transform.translation.x")
        shake.values = [0,
                        -6,
                        5,
                        -4,
                        2,
                        0]
        shake.duration = 0.3
        shake.timingFunctions = (0..<5).map { _ in
            CAMediaTimingFunction(name: .easeInEaseOut)
        }
        layer.add(shake,
                  forKey: "auth.validationShake")
    }

    func clearError(_ failure: Failure? = nil) {
        guard let activeFailure,
              failure == nil || failure == activeFailure else {
            return
        }
        self.activeFailure = nil
        errorLabel.byHidden(true)
        layer.removeAnimation(forKey: "auth.validationShake")
        updateBorder()
    }

    override var text: String? {
        didSet {
            refreshClear()
        }
    }

    private func clearInput() {
        guard isEnabled,
              isFirstResponder,
              text?.isEmpty == false else {
            return
        }
        // Route the clear through the same challenge and validation handlers as typed input.
        byText("")
        sendActions(for: .editingChanged)
    }

    private var accessoryWidth: CGFloat {
        let showsClear = allowsClear && !clearButton.isHidden
        return (showsClear ? 44 : 0) + (allowsReveal ? 44 : 0)
    }

    private func refreshClear() {
        guard allowsClear else {
            return
        }
        let hidden = !isFirstResponder || text?.isEmpty != false
        if clearButton.isHidden != hidden {
            clearButton.byHidden(hidden)
            setNeedsLayout()
        }
    }

    private func refreshAccessoryLabels() {
        if allowsClear {
            clearButton.byAccessibilityLabel(IMStrings.text("authClearInput"))
                .byAccessibilityIdentifier((accessibilityIdentifier ?? "auth.field") + ".clear")
        }
        refreshReveal()
    }

    func setPasswordVisible(_ visible: Bool) {
        guard allowsReveal,
              passwordVisible != visible else {
            return
        }
        let value = text
        let range = selectedTextRange
        passwordVisible = visible
        // 安全输入切换会重置系统光标，保留正在编辑的位置。
        bySecureTextEntry(!visible)
            .byText(value)
            .bySelectedTextRange(range)
        refreshReveal()
    }

    private func refreshReveal() {
        guard allowsReveal else {
            return
        }
        revealButton.byImage((passwordVisible ? "eye" : "eye.slash").sysImg(pointSize: 14))
            .byConfiguration {
                $0.byPreferredSymbolConfigurationForImage(IMAuthAppearance.fieldAccessoryIconConfiguration)
            }
            .byAccessibilityLabel(IMStrings.text(passwordVisible ? "authHidePassword" : "authShowPassword"))
            .byAccessibilityIdentifier((accessibilityIdentifier ?? "auth.secret") + ".visibility")
    }

    override func textRect(forBounds bounds: CGRect) -> CGRect {
        return inputRect(in: bounds)
    }

    override func editingRect(forBounds bounds: CGRect) -> CGRect {
        return inputRect(in: bounds)
    }

    override func placeholderRect(forBounds bounds: CGRect) -> CGRect {
        let rect = inputRect(in: bounds)
        guard let hint = attributedPlaceholder,
              hint.size().width > rect.width else {
            return rect
        }
        // 窄屏叠加应用大字号时，让出两侧少量留白，不缩小正文和按钮。
        return rect.insetBy(dx: -4,
                            dy: 0)
    }

    private func inputRect(in bounds: CGRect) -> CGRect {
        let trailing = accessoryWidth == 0 ? 12 : accessoryWidth + 4
        return bounds.inset(by: UIEdgeInsets(top: 3,
                                             left: 12,
                                             bottom: 3,
                                             right: trailing))
    }

    override func rightViewRect(forBounds bounds: CGRect) -> CGRect {
        guard allowsReveal || allowsClear else {
            return super.rightViewRect(forBounds: bounds)
        }
        let width = accessoryWidth
        return CGRect(x: bounds.maxX - width - 3,
                      y: bounds.midY - 22,
                      width: width,
                      height: 44)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateBorder()
    }

    func setRuleViolation(_ value: Bool) {
        ruleViolation = value
        updateBorder()
    }

    private func updateBorder() {
        let color = !ruleViolation && activeFailure == nil ? IMAuthAppearance.outline : IMAuthAppearance.validationError
        byBorderColor(color.resolvedColor(with: traitCollection))
    }
}
