//
//  IMProfileContactEditorVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import UIKit
import SnapKit                   // 自动布局约束
import JobsByUIKit               // UIKit 控件与配置封装
import JobsSwiftDSL              // 链式配置扩展
import JobsIMTransport           // 即时通讯请求与实例信任
import JobsSwiftBaseDefines      // 基础常量与系统工具

@MainActor
final class IMProfileContactEditorVC: UIViewController,
                                      UITextFieldDelegate {

    var editingValue: String?
    var deliveryAvailable = false
    var smsSimulation = false
    var verified: [String] = []
    var replaceValue: (@MainActor (String, String) async throws -> Void)?
    var sendVerification: (@MainActor (String) async throws -> (id: String, simulated: Bool))?
    var verifyCode: (@MainActor (String, String) async throws -> Void)?
    private var challengeID: String?
    private lazy var send = IMUI.button(IMStrings.text("contactSendCode")) { [weak self] in
        self?.requestCode()
    }.byAccessibilityIdentifier("profile.contact.send")
    private lazy var verificationCode = makeField("contactOTP",
                                                  type: .numberPad,
                                                  identifier: "profile.contact.code")
        .byTextContentType(.oneTimeCode)
    private lazy var verify = IMUI.button(IMStrings.text("contactVerify"),
                                          primary: true) { [weak self] in
        self?.confirmCode()
    }.byAccessibilityIdentifier("profile.contact.verify")
    private lazy var verifyRow = IMUI.stack(spacing: 8)
        .byAxis(.horizontal)
        .byAddArrangedSubviews([verificationCode,
                                send])
        .byHidden(true)

    private let kind: IMProfileContactKind
    private let saveValue: @MainActor (String) async throws -> Void
    private let removeValue: (@MainActor (String) async throws -> [String])?
    private lazy var dialing = IMDialingControl(identifier: "profile.contact.country") { [weak self] in
        self?.resetVerification()
    }
    private var existingValues: [String]
    private var submission: Task<Void, Never>?

    private lazy var mainField = makeField(kind == .email ? "profileEmailLocalPart" : "profilePhoneNumber",
                                           type: kind == .email ? .emailAddress : .phonePad,
                                           identifier: kind == .email ? "profile.contact.emailPrefix" : "profile.contact.phone")
    private lazy var emailDomain = makeField("profileEmailDomain",
                                             type: .emailAddress,
                                             identifier: "profile.contact.emailSuffix")
    private lazy var countryButton = dialing.button
    private lazy var cancel = IMUI.button(IMStrings.text("cancel")) { [weak self] in
        self?.dismiss(animated: true)
    }
    .byBackgroundColor(JobsCor.white)
        .byTitleColor(IMUI.greenFill)
        .byBorderWidth(1)
        .byBorderColor(IMUI.profileFieldBorder)
        .byAccessibilityIdentifier("profile.contact.cancel")
    private lazy var save = IMUI.button(IMStrings.text("save"),
                                        primary: true) { [weak self] in
        self?.submitForm()
    }.byAccessibilityIdentifier("profile.contact.submit")
    private lazy var feedback = IMUI.label("",
                                           style: .footnote,
                                           color: IMUI.secondary)
        .byAccessibilityIdentifier("profile.contact.feedback")
        .byNumberOfLines(0)
        .byHidden(true)
    private lazy var storedRows = IMUI.stack(spacing: 0)

    init(
        kind: IMProfileContactKind,
        existingValues: [String] = [],
        removeValue: (@MainActor (String) async throws -> [String])? = nil,
        saveValue: @escaping @MainActor (String) async throws -> Void
    ) {
        self.kind = kind
        self.existingValues = existingValues
        self.removeValue = removeValue
        self.saveValue = saveValue
        super.init(nibName: nil,
                   bundle: nil)
        byModalPresentationStyle(.pageSheet)
        sheetPresentationController?.detents = [.medium(),
                                                .large()]
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.byBackgroundColor(IMUI.panel)
        configureForm()
        if let editingValue {
            edit(editingValue)
        }
        for field in [mainField,
                      emailDomain] {
            field.byAddAction(for: .editingChanged) { [weak self] _ in
                if let self, self.kind == .phone {
                    self.dialing.acceptInternationalNumber(in: self.mainField)
                }
                self?.resetVerification()
            }
        }
        resetVerification()
        renderStoredValues()
    }

    private func configureForm() {
        let actions = IMUI.stack(spacing: 10)
            .byAxis(.horizontal)
            .byDistribution(.fillEqually)
            .byAddArrangedSubviews([cancel,
                                    save])
            .byAddTo(view) { [unowned self] make in
                make.height.greaterThanOrEqualTo(44)
                make.leading.trailing.equalTo(self.view.safeAreaLayoutGuide).inset(20)
                make.bottom.equalTo(self.view.keyboardLayoutGuide.snp.top).inset(12)
            }
        let scroll = UIScrollView.jobsMake { scroll in
            scroll.byKeyboardDismissMode(.onDrag)
        }
            .byAccessibilityIdentifier("profile.contact.form")
            .byAddTo(view) { [unowned self] make in
                make.top.leading.trailing.equalTo(self.view.safeAreaLayoutGuide)
                make.bottom.equalTo(actions.snp.top).offset(-8)
            }
        let title = IMUI.label(IMStrings.text(kind.addTitleKey),
                               style: .headline)
            .byAccessibilityIdentifier("profile.contact.title")
        IMUI.stack(spacing: 16)
            .byAddArrangedSubviews([title,
                                    makeFields(),
                                    verifyRow,
                                    verify,
                                    feedback,
                                    storedRows])
            .byAddTo(scroll) { make in
                make.top.equalTo(scroll.contentLayoutGuide.snp.top).offset(24)
                make.bottom.equalTo(scroll.contentLayoutGuide.snp.bottom)
                make.leading.trailing.equalTo(scroll.contentLayoutGuide).inset(20)
                make.width.equalTo(scroll.frameLayoutGuide).offset(-40)
            }
    }

    private func makeFields() -> UIStackView {
        let fields = IMUI.stack(spacing: kind == .email ? 0 : 8)
            .byAxis(.horizontal)
            .byAlignment(.center)
        if kind == .email {
            mainField.byTextAlignment(.left)
            emailDomain.byTextAlignment(.left)
                .byTextContentType(.emailAddress)
            let separator = IMUI.label("@")
                .byAccessibilityIdentifier("profile.contact.emailAt")
                .byNumberOfLines(1)
            separator.setContentHuggingPriority(.required,
                                                for: .horizontal)
            separator.setContentCompressionResistancePriority(.required,
                                                              for: .horizontal)
            fields.byAddArrangedSubviews([mainField,
                                          separator,
                                          emailDomain])
            emailDomain.snp.makeConstraints { make in
                make.width.equalTo(mainField).multipliedBy(1.5).priority(.high)
            }
        } else {
            fields.byAddArrangedSubviews([countryButton,
                                          mainField])
            countryButton.setContentHuggingPriority(.required,
                                                    for: .horizontal)
            countryButton.setContentCompressionResistancePriority(.defaultHigh,
                                                                  for: .horizontal)
            countryButton.snp.makeConstraints { make in
                make.width.greaterThanOrEqualTo(56)
                make.width.lessThanOrEqualTo(fields).multipliedBy(0.34).priority(999)
                make.height.equalTo(mainField)
            }
        }
        return fields
    }

    private func edit(_ value: String) {
        editingValue = value
        if kind == .email,
           let separator = value.firstIndex(of: "@") {
            mainField.byText(String(value[..<separator]))
            emailDomain.byText(String(value[value.index(after: separator)...]))
        } else {
            mainField.byText(value)
            if kind == .phone {
                dialing.acceptInternationalNumber(in: mainField)
            }
        }
        resetVerification()
    }

    func enableSMSSimulation() {
        guard kind == .phone, !deliveryAvailable else {
            return
        }
        smsSimulation = true
        deliveryAvailable = true
        if isViewLoaded {
            resetVerification()
        }
    }

    private func resetVerification() {
        challengeID = nil
        verificationCode.byHidden(true)
        verify.byHidden(true)
        verificationCode.byText("")
        feedback.byHidden(true)
        let savedValue = editingValue.flatMap {
            return kind == .phone ? dialing.region.internationalNumber($0) : $0
        }
        let saved = editingValue == nil || savedValue == destination
        let confirmed = verified.contains { value in
            return kind == .phone ? dialing.region.internationalNumber(value) == destination : value == destination
        }
        verifyRow.byHidden(!deliveryAvailable || !saved || confirmed)
    }

    private func requestCode() {
        guard !send.imCoolingDown, let destination,
              let sendVerification else {
            showError(invalidValueMessage)
            return
        }
        runSubmission { editor in
            let challenge = try await sendVerification(destination)
            guard editor.destination == destination else {
                return
            }
            editor.challengeID = challenge.id
            editor.smsSimulation = challenge.simulated
            editor.verificationCode.byText("")
                .byKeyboardType(challenge.simulated ? .default : .numberPad)
                .byPlaceholder(IMStrings.text(challenge.simulated ? "bindTestCode" : "contactOTP"))
            editor.send.imStartCooldown { [weak editor] in
                editor?.send.byEnabled(editor?.submission == nil)
            }
            UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.24) {
                editor.verificationCode.byHidden(false)
                editor.verify.byHidden(false)
                editor.view.layoutIfNeeded()
            }
            editor.verificationCode.isEnabled = true
            editor.verificationCode.becomeFirstResponder()
        }
    }

    private func confirmCode() {
        guard let challengeID,
              let verifyCode,
              let code = verificationCode.text,
              smsSimulation ? !code.isEmpty && code.utf8.count <= 128 : code.range(of: "^[0-9]{6}$",
                         options: .regularExpression) != nil else {
            showError(IMStrings.text("contactOTP"))
            return
        }
        runSubmission { editor in
            try await verifyCode(challengeID,
                                 code)
            if editor.smsSimulation {
                editor.resetVerification()
                editor.feedback.byText(IMStrings.text("bindSimulation"))
                    .byHidden(false)
            } else {
                editor.dismiss(animated: true)
            }
        }
    }

    private func renderStoredValues() {
        storedRows.arrangedSubviews.forEach {
            $0.removeFromSuperview()
        }
        guard removeValue != nil else {
            return
        }
        let deleteTitle = IMStrings.text("deleteAction")
        for value in existingValues {
            let edit = UIButton.sys().byImage("pencil".sysImg())
                .byTintColor(IMUI.green)
                .byAccessibilityLabel(IMStrings.text("edit") + " " + value)
                .byAccessibilityIdentifier("profile.contact.edit")
                .onTap { [weak self] _ in
                    self?.edit(value)
                    self?.mainField.becomeFirstResponder()
                }
            edit.snp.makeConstraints { make in
                make.size.equalTo(44)
            }
            let detail = IMUI.label(verified.contains(value) ? value + "  ✓ " + IMStrings.text("contactVerified") : value,
                                    style: .subheadline)
            let delete = UIButton.sys().byImage("trash".sysImg())
                .byTintColor(JobsCor.systemRed)
                .byAccessibilityLabel(deleteTitle + " " + value)
                .byAccessibilityIdentifier("profile.contact.remove")
                .onTap { [weak self] _ in
                    self?.confirmRemoval(value)
                }
            delete.snp.makeConstraints { make in
                make.size.equalTo(44)
            }
            let row = IMUI.stack(spacing: 8)
                .byAxis(.horizontal)
                .byAlignment(.center)
                .byAddArrangedSubviews([detail,
                                        edit,
                                        delete])
            storedRows.byAddArrangedSubview(row)
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed || presentingViewController == nil {
            submission?.cancel()
        }
    }

    private func makeField(
        _ title: String,
        type: UIKeyboardType,
        identifier: String
    ) -> UITextField {
        let field = IMUI.field(IMStrings.text(title))
            .byKeyboardType(type)
            .byAutocorrectionType(.no)
            .byAutocapitalizationType(.none)
            .byReturnKeyType(.done)
            .byDelegate(self)
            .byAccessibilityIdentifier(identifier)
            .byBorderWidth(1)
            .byBorderColor(IMUI.profileFieldBorder.resolvedColor(with: traitCollection))
            .byLeftView(UIView.jobsMake {
                $0.byFrame(CGRect(x: 0,
                                  y: 0,
                                  width: 10,
                                  height: 1))
            })
            .byRightView(UIView.jobsMake {
                $0.byFrame(CGRect(x: 0,
                                  y: 0,
                                  width: 10,
                                  height: 1))
            })
        field.setContentCompressionResistancePriority(.defaultLow,
                                                      for: .horizontal)
        field.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(max(44,
                                                 IMUI.font(.body).lineHeight + 16))
        }
        return field
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard isViewLoaded,
              traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) else {
            return
        }
        let border = IMUI.profileFieldBorder.resolvedColor(with: traitCollection)
        cancel.byBorderColor(border)
        mainField.byBorderColor(border)
        if kind == .email {
            emailDomain.byBorderColor(border)
        }
    }

    private var invalidValueMessage: String {
        return IMStrings.text(kind == .email ? "profileEmailValueInvalid" : "profilePhoneValueInvalid")
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField === verificationCode {
            confirmCode()
            return false
        }
        submitForm()
        return false
    }

    private var destination: String? {
        let value = (mainField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if kind == .phone {
            return dialing.region.internationalNumber(value)
        }
        let domain = (emailDomain.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let address = value + "@" + domain
        let email = address.range(of: #"^[^@\s]+@[^@\s]+\.[^@\s]+$"#,
                                  options: .regularExpression)
        return address.utf8.count <= 254 && email != nil ? address : nil
    }

    private func submitForm() {
        guard submission == nil else {
            return
        }
        guard let destination else {
            showError(invalidValueMessage)
            return
        }
        runSubmission { editor in
            if let previous = editor.editingValue,
               let replace = editor.replaceValue {
                if destination != previous {
                    try await replace(previous,
                                      destination)
                }
            } else {
                try await editor.saveValue(destination)
            }
            editor.dismiss(animated: true)
        }
    }

    private func confirmRemoval(_ value: String) {
        guard submission == nil,
              let removeValue,
              presentedViewController == nil else {
            return
        }
        view.byEndEditing(true)
        let title = IMStrings.text("deleteAction")
        let alert = UIAlertController.make(title: title,
                                           message: value,
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        alert.addAction(UIAlertAction.make(title,
                                           style: .destructive) { [weak self] in
            self?.runSubmission { editor in
                editor.existingValues = try await removeValue(value)
                editor.verified.removeAll {
                    $0 == value
                }
                if editor.editingValue == value {
                    editor.editingValue = nil
                    editor.mainField.byText("")
                    editor.emailDomain.byText("")
                }
                editor.resetVerification()
                editor.renderStoredValues()
            }
        })
        IMUI.presentDialog(alert,
                           on: self)
    }

    private func runSubmission(_ action: @escaping @MainActor (IMProfileContactEditorVC) async throws -> Void) {
        guard submission == nil else {
            return
        }
        view.byEndEditing(true)
        feedback.byHidden(true)
        save.byEnabled(false)
        cancel.byEnabled(false)
        storedRows.byUserInteractionEnabled(false)
        for control in [mainField,
                        emailDomain,
                        verificationCode,
                        countryButton,
                        verify,
                        send] as [UIControl] {
            control.isEnabled = false
        }
        isModalInPresentation = true
        submission = Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.submission = nil
                self.save.byEnabled(true)
                self.cancel.byEnabled(true)
                self.storedRows.byUserInteractionEnabled(true)
                for control in [self.mainField,
                                self.emailDomain,
                                self.verificationCode,
                                self.countryButton,
                                self.verify,
                                self.send] as [UIControl] {
                    control.isEnabled = control !== self.send || !self.send.imCoolingDown
                }
                self.isModalInPresentation = false
            }
            do {
                try await action(self)
            } catch is CancellationError {
                return
            } catch let error as IMAPIError where error.status == 429 {
                self.send.imStartCooldown(retryAfter: error.retryAfter) { [weak self] in
                    self?.send.byEnabled(true)
                }
                self.showError(error.localizedDescription)
            } catch let error as IMAPIError where error.code == "PROFILE_CONTACT_DETAILS_LIMIT" {
                self.showError(IMStrings.text("profileContactLimit"))
            } catch let error as IMAPIError where error.code == "INVALID_PROFILE_CONTACT_DETAIL" {
                self.showError(self.invalidValueMessage)
            } catch {
                self.showError(error.localizedDescription)
            }
        }
    }

    private func showError(_ message: String) {
        feedback.byText(message)
            .byHidden(false)
    }
}
