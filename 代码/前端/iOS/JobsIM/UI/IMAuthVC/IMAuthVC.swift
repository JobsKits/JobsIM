//
//  IMAuthVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import JobsByUIKit
import JobsIMTransport
import JobsSwiftBaseDefines
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
final class IMAuthVC: IMBaseVC, UITextFieldDelegate {

    private var mode = "login"
    private var requestID = UUID().uuidString
    private var inputSignature = ""
    private var appeared = false
    private var showsOTP = false
    private var challengeProof = ""
    private var challengeRequiresReauthentication = false
    private var submitting = false
    private var remembersPassword = false
    private var restoredUsername: String?
    private var contextSignature = ""
    private var promptedForConnection = false
    private lazy var background = IMAuthBackgroundView()
    private lazy var dismissKeyboardTap = UITapGestureRecognizer.byConfig {
        [weak self] (gesture: UITapGestureRecognizer) in
        self?.dismissKeyboard(outside: gesture)
    }.byCancelsTouchesInView(false)
    private lazy var scroll = UIScrollView.jobsMake {
        $0.byScrollEnabled(false)
            .byBounces(false)
            .byAlwaysBounceVertical(false)
            .byAccessibilityIdentifier("auth.cardScroll")
    }
    private lazy var canvas = UIView.jobsMake {
        $0.byBackgroundColor(JobsCor.clear)
    }
    private lazy var panel = IMAuthGlassView()
    private lazy var form = IMUI.stack(spacing: 12)
    private lazy var logo = UIImageView.jobsMake {
        $0.byImage(UIImage.make(named: "Logo"))
            .byContentMode(.scaleAspectFit)
            .byAccessibilityIdentifier("auth.logo")
    }
    private lazy var cardTitle = IMAuthAppearance.label(IMStrings.text("login"), size: 18, strong: true)
        .byTextAlignment(.center)
        .byAccessibilityIdentifier("auth.cardTitle")
    private lazy var cardHelp = IMAuthAppearance.label(IMStrings.text("authBrandHint"))
        .byTextAlignment(.center)
        .byAccessibilityIdentifier("auth.cardSubtitle")
    private lazy var rail = IMAuthAppearance.button(IMStrings.text("authSwitchRegister"), primary: true) { [weak self] in
        guard let self else {
            return
        }
        self.selectMode(self.mode == "login" ? "register" : "login")
    }.byConfiguration {
        $0.byBackground($0.background.byCornerRadius(0))
    }.byTitleAlignment(.center)
        .byTitleFont(IMAuthAppearance.font(18, weight: .semibold))
        .byAccessibilityIdentifier("auth.modeSwitch")
    private lazy var username = IMAuthTextField("username")
        .byAuthIdentifier("auth.username")
        .byTextContentType(.username)
        .byDelegate(self)
        .byAddAction(for: .editingChanged) { [weak self] _ in
            self?.usernameChanged()
        }
    private lazy var password = IMAuthTextField("password", secure: true)
        .byAuthIdentifier("auth.password")
        .byTextContentType(.password)
        .byDelegate(self)
        .byAddAction(for: .editingChanged) { [weak self] _ in
            self?.invalidateChangedChallenge()
            self?.refreshPasswordFeedback()
        }
    private lazy var confirmPassword = IMAuthTextField("authConfirmPassword", secure: true)
        .byAuthIdentifier("auth.confirmPassword")
        .byTextContentType(.newPassword)
        .byDelegate(self)
        .byAddAction(for: .editingChanged) { [weak self] _ in
            self?.refreshPasswordFeedback()
        }
    private lazy var otp = IMAuthTextField("authOTPChallenge")
        .byAuthIdentifier("auth.otp")
        .byTextContentType(.oneTimeCode)
        .byKeyboardType(.numberPad)
        .byDelegate(self)
    private lazy var code = IMAuthTextField("recoveryCode")
        .byAuthIdentifier("auth.recoveryCode")
        .byDelegate(self)
    private lazy var assistance = IMUI.stack(spacing: 8)
        .byAxis(.horizontal)
        .byDistribution(.fillEqually)
    private lazy var remember = IMAuthAppearance.button(IMStrings.text("authRememberPassword"), compact: true) { [weak self] in
        self?.toggleRemember()
    }.byContentHorizontalAlignment(.leading)
        .byTitleAlignment(.left)
        .byAccessibilityIdentifier("auth.rememberPassword")
    private lazy var recover = IMAuthAppearance.button(IMStrings.text("recover"), compact: true) { [weak self] in
        self?.selectMode("recover")
    }.byContentHorizontalAlignment(.trailing)
        .byTitleAlignment(.right)
        .byAccessibilityIdentifier("auth.recover")
    private lazy var passwordFeedback = IMAuthAppearance.label("", size: 12)
        .byAccessibilityIdentifier("auth.passwordFeedback")
    private lazy var pendingIdentity = IMAuthAppearance.button(IMStrings.text("authVerifyAgain"), compact: true) { [weak self] in
        self?.verifyPendingIdentity()
    }.byAccessibilityIdentifier("auth.pendingIdentity")
    private lazy var status = IMAuthAppearance.label(session.lastError ?? "")
        .byAccessibilityIdentifier("auth.status")
    private lazy var primary = IMAuthAppearance.button(IMStrings.text("login"), primary: true) { [weak self] in
        self?.submit()
    }.byAccessibilityIdentifier("auth.primary")
    private lazy var settings = IMAuthAppearance.button("") { [weak self] in
        self?.openSettings()
    }.byImage("gearshape".sysImg)
        .byConfiguration {
            $0.byBackground(UIBackgroundConfiguration.clear().byBackgroundColor(IMUI.panel).byCornerRadius(22))
        }
        .byAccessibilityLabel(IMStrings.text("settings"))
        .byAccessibilityIdentifier("auth.settings")

    private var currentUsername: String {
        return (username.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    override func viewDidLoad() {
        screenTitle = ""
        hidesScreenHeader = true
        super.viewDidLoad()
        assemble()
        view.jobs_addGestureRetView(dismissKeyboardTap)
        NotificationCenter.default.addObserver(
            self, selector: #selector(refreshLanguage), name: IMStrings.languageDidChange, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(refreshPasswordFeedback), name: IMSession.registrationPasswordPolicyDidChange, object: nil)
        refreshContext(force: true)
    }

    private func assemble() {
        background.byAddTo(view) {
            $0.edges.equalToSuperview()
        }
        view.byInsertSubview(background, below: content)
        content.byBackgroundColor(JobsCor.clear)
        scroll.byAddTo(content) { [unowned self] make in
            make.top.leading.trailing.equalToSuperview()
            make.bottom.equalTo(self.view.keyboardLayoutGuide.snp.top)
        }
        canvas.byAddTo(scroll) { [unowned self] make in
            make.edges.equalTo(self.scroll.contentLayoutGuide)
            make.width.equalTo(self.scroll.frameLayoutGuide)
            make.height.greaterThanOrEqualTo(self.scroll.frameLayoutGuide).priority(.high)
        }
        panel.byAddTo(canvas) { make in
            make.centerX.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().offset(72)
            make.top.equalToSuperview().offset(72).priority(.low)
            make.bottom.lessThanOrEqualToSuperview().offset(-24)
            make.leading.greaterThanOrEqualToSuperview().offset(20)
            make.trailing.lessThanOrEqualToSuperview().offset(-20)
            make.width.equalToSuperview().offset(-40).priority(.high)
            make.width.lessThanOrEqualTo(480)
        }
        form.byAddTo(panel) { make in
            make.top.bottom.equalToSuperview().inset(20)
            make.leading.equalToSuperview().offset(16)
            make.trailing.equalToSuperview().offset(-80)
        }
        rail.byAddTo(panel) { make in
            make.top.trailing.bottom.equalToSuperview()
            make.width.equalTo(64)
        }
        settings.byAddTo(content) { make in
            make.top.equalToSuperview().offset(4)
            make.trailing.equalToSuperview().offset(-16)
            make.size.equalTo(44)
        }
        logo.snp.makeConstraints {
            $0.height.equalTo(44)
        }
        assistance.byAddArrangedSubviews([remember, recover])
        form.byAddArrangedSubviews([logo, cardTitle, cardHelp, username, password, assistance,
                                    confirmPassword, passwordFeedback, otp, code, primary, pendingIdentity, status])
        for field in [username, password, confirmPassword, otp, code] {
            field.snp.makeConstraints {
                $0.height.greaterThanOrEqualTo(46)
            }
        }
        for button in [primary, remember, recover] {
            button.snp.makeConstraints {
                $0.height.greaterThanOrEqualTo(44)
            }
        }
        status.byHidden(session.lastError == nil)
        selectMode("login", animated: false)
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--ui-test-generated-password") {
                password.byText(UUID().uuidString + UUID().uuidString)
            }
        #endif
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        NotificationCenter.default.removeObserver(
            self, name: UIResponder.keyboardDidChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(keyboardFrameChanged(_:)),
            name: UIResponder.keyboardDidChangeFrameNotification, object: nil)
        refreshContext()
        background.setActive(true)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !appeared else {
            return
        }
        appeared = true
        guard !UIAccessibility.isReduceMotionEnabled else {
            return
        }
        panel.byTransform(CGAffineTransform(scaleX: 0.01, y: 0.01))
        UIView.jobsAnimateKeyframes(1, options: [.beginFromCurrentState]) { [weak self] in
            UIView.jobsAddKeyframe(withRelativeStartTime: 0, relativeDuration: 0.65) {
                self?.panel.byTransform(CGAffineTransform(scaleX: 1.1, y: 1.1))
            }
            UIView.jobsAddKeyframe(withRelativeStartTime: 0.65, relativeDuration: 0.35) {
                self?.panel.byTransform(.identity)
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        NotificationCenter.default.removeObserver(
            self, name: UIResponder.keyboardDidChangeFrameNotification, object: nil)
        background.setActive(false)
        super.viewWillDisappear(animated)
    }

    private func refreshContext(force: Bool = false) {
        let context = session.profile + "\u{0}" + session.deployment + "\u{0}" + (session.baseURL?.absoluteString ?? "")
        guard force || context != contextSignature else {
            return
        }
        contextSignature = context
        requestID = UUID().uuidString
        inputSignature = ""
        restoredUsername = nil
        remembersPassword = false
        promptedForConnection = false
        clearChallenge()
        status.byText(session.lastError ?? "").byHidden(session.lastError == nil)
        for field in [username, password, confirmPassword, otp, code] {
            field.byText("")
        }
        password.setPasswordVisible(false)
        confirmPassword.setPasswordVisible(false)
        selectMode("login", animated: false)
        if let candidate = IMDemoEnvironmentService.shared.currentCandidate, candidate.profile == session.profile {
            username.byText(candidate.username)
            password.byText(candidate.password)
            password.setPasswordVisible(true)
            status.byText(IMStrings.text("authDemoReady")).byHidden(false)
        } else if !session.profile.isEmpty, !session.isDemonstrationEnvironment {
            do {
                if let candidate = try IMRememberedLoginStore.shared.restore(for: session.profile) {
                    username.byText(candidate.username)
                    password.byText(candidate.password)
                    restoredUsername = candidate.username
                    remembersPassword = true
                }
            } catch {
                status.byText(error.localizedDescription).byHidden(false)
            }
        }
        refreshRemember()
        refreshPendingIdentity()
    }

    private func usernameChanged() {
        invalidateChangedChallenge()
        refreshPendingIdentity()
        if let restoredUsername, currentUsername != restoredUsername {
            password.byText("")
            self.restoredUsername = nil
            remembersPassword = false
            refreshRemember()
        }
    }

    private func toggleRemember() {
        guard !submitting, !session.isDemonstrationEnvironment else {
            return
        }
        remembersPassword.toggle()
        if !remembersPassword, !session.profile.isEmpty, !currentUsername.isEmpty {
            do {
                try IMRememberedLoginStore.shared.forget(for: session.profile, username: currentUsername)
            } catch {
                remembersPassword = true
                IMUI.alert(self, message: error.localizedDescription)
            }
        }
        refreshRemember()
    }

    private func refreshRemember() {
        remember.bySelected(remembersPassword)
            .byImage((remembersPassword ? "checkmark.circle.fill" : "circle").sysImg(pointSize: 19))
            .byConfiguration {
                $0.byPreferredSymbolConfigurationForImage(IMAuthAppearance.smallIconConfiguration)
            }
            .byEnabled(!submitting && !session.isDemonstrationEnvironment)
    }

    private func openSettings() {
        guard !submitting else { return }
        view.byEndEditing(true)
        let controller = IMSettingsVC(onConnectionChanged: { [weak self] in self?.refreshContext(force: true) })
        navigationController?.pushViewController(controller, animated: true)
    }

    private func pendingIdentityKind() throws -> String? {
        guard !currentUsername.isEmpty, !session.profile.isEmpty else { return nil }
        let deletion = try IMAccountDeletionService(username: currentUsername).rows().first { row in
            !["unsent", "rejected", "cancelled", "retired"].contains(row["state"].text)
                && (row["state"].text != "completed" || row["cleanup"] != .bool(true))
        }
        let change = try IMPasswordChangeService(username: currentUsername).rows().first {
            ["unknown", "pending", "changed"].contains($0["state"].text)
        }
        if let deletion, change == nil || deletion["createdAt"].text >= (change?["createdAt"].text ?? "") {
            return "deletion"
        }
        return change == nil ? nil : "password"
    }

    private func refreshPendingIdentity() {
        pendingIdentity.byHidden((try? pendingIdentityKind()) == nil)
    }

    private func verifyPendingIdentity() {
        do {
            switch try pendingIdentityKind() {
            case "deletion":
                navigationController?.pushViewController(
                    IMAccountDeletionVC(username: currentUsername, verificationOnly: true), animated: true)
            case "password":
                navigationController?.pushViewController(
                    IMPasswordChangeVC(username: currentUsername, verificationOnly: true), animated: true)
            default:
                refreshPendingIdentity()
            }
        } catch {
            IMUI.alert(self, message: error.localizedDescription)
        }
    }

    @objc private func refreshLanguage() {
        primary.byTitle(IMStrings.text(mode))
        cardTitle.byText(IMStrings.text(mode))
        cardHelp.byText(IMStrings.text(mode == "recover" ? "authRecoverHint" : "authBrandHint"))
        rail.byTitle(IMStrings.text(mode == "login" ? "authSwitchRegister" : "authSwitchLogin"))
        remember.byTitle(IMStrings.text("authRememberPassword"))
        recover.byTitle(IMStrings.text("recover"))
        settings.byAccessibilityLabel(IMStrings.text("settings"))
        pendingIdentity.byTitle(IMStrings.text("authVerifyAgain"))
        [username, password, confirmPassword, otp, code].forEach { $0.refreshLocale() }
        refreshPasswordFeedback()
    }

    static func passwordViolation(_ password: String, minimum: Int = IMSession.productionPasswordMinimum) -> String? {
        let normalized = password.precomposedStringWithCanonicalMapping
        let count = normalized.unicodeScalars.count
        if count < minimum { return "authPasswordTooShort" }
        if count > 128 || normalized.utf8.count > 512 { return "authPasswordTooLong" }
        return nil
    }

    private var passwordMinimum: Int {
        mode == "recover" ? IMSession.productionPasswordMinimum : session.registrationPasswordMinimum
    }

    private func passwordFeedbackText(_ key: String) -> String {
        if key == "authPasswordTooShort" || key == "authPasswordRequirements" {
            return String(format: IMStrings.text(key), passwordMinimum)
        }
        return IMStrings.text(key)
    }

    @objc private func refreshPasswordFeedback() {
        let showsRules = mode == "register" || mode == "recover"
        let secret = password.text ?? ""
        let confirmation = confirmPassword.text ?? ""
        let mismatch = mode == "register" && !confirmation.isEmpty &&
            secret.precomposedStringWithCanonicalMapping != confirmation.precomposedStringWithCanonicalMapping
        let message = secret.isEmpty ? nil : Self.passwordViolation(secret, minimum: passwordMinimum)
        passwordFeedback.byText(passwordFeedbackText(message ?? (mismatch ? "authPasswordMismatch" : "authPasswordRequirements")))
            .byHidden(!showsRules)
    }

    private func showConnectionAlert() {
        promptedForConnection = true
        let alert = UIAlertController.make(title: IMStrings.text("connection"), message: IMStrings.text("authConnectionUnavailable"), style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("authOpenSettings")) { [weak self] in
            self?.openSettings()
        })
        IMUI.presentDialog(alert, on: self)
    }

    private func selectMode(_ value: String, animated: Bool = true) {
        guard !submitting else {
            return
        }
        view.byEndEditing(true)
        if view.window != nil {
            view.layoutIfNeeded()
        }
        mode = value
        requestID = UUID().uuidString
        inputSignature = ""
        let registration = value == "register"
        primary.byTitle(IMStrings.text(value))
        cardTitle.byText(IMStrings.text(value))
        cardHelp.byText(IMStrings.text(value == "recover" ? "authRecoverHint" : "authBrandHint"))
        confirmPassword.byHidden(!registration)
        refreshPasswordFeedback()
        assistance.byHidden(value != "login")
        code.byHidden(value != "recover")
        otp.byHidden(value != "login" || !showsOTP)
        if value != "login" {
            clearChallenge()
        }
        refreshReturnKeys()
        password.byTextContentType(value == "login" ? .password : .newPassword)
        rail.byTitle(IMStrings.text(value == "login" ? "authSwitchRegister" : "authSwitchLogin"))
        form.snp.remakeConstraints { make in
            make.top.bottom.equalToSuperview().inset(20)
            make.leading.equalToSuperview().offset(registration ? 80 : 16)
            make.trailing.equalToSuperview().offset(registration ? -16 : -80)
        }
        rail.snp.remakeConstraints { make in
            make.top.bottom.equalToSuperview()
            make.width.equalTo(64)
            if registration {
                make.leading.equalToSuperview()
            } else {
                make.trailing.equalToSuperview()
            }
        }
        guard view.window != nil else {
            return
        }
        if animated && !UIAccessibility.isReduceMotionEnabled {
            UIView.jobsAnimateWithSpring(0.7, delay: 0.1, dampingRatio: 1, initialVelocity: 0.1,
                                        options: [.curveEaseInOut, .beginFromCurrentState]) { [weak self] in
                self?.view.layoutIfNeeded()
            }
        } else {
            view.layoutIfNeeded()
        }
    }

    func textFieldDidBeginEditing(_ textField: UITextField) {
        DispatchQueue.main.async { [weak self, weak textField] in
            guard let self, let textField else {
                return
            }
            self.scroll.byScrollRectToVisible(textField.convert(textField.bounds, to: self.scroll).insetBy(dx: 0, dy: -20), animated: true)
        }
    }

    private var visibleInputFields: [UITextField] {
        return [username, password, confirmPassword, otp, code].filter { !$0.isHidden }
    }

    private func dismissKeyboard(outside gesture: UITapGestureRecognizer) {
        let fields = visibleInputFields
        guard let focused = fields.first(where: { $0.isFirstResponder }),
            !fields.contains(where: { $0.bounds.contains(gesture.location(in: $0)) })
        else { return }
        // Let buttons receive their touch-up before the keyboard moves the form.
        DispatchQueue.main.async { [weak self, weak focused] in
            guard focused?.isFirstResponder == true else { return }
            self?.view.byEndEditing(true)
        }
    }

    private func refreshReturnKeys() {
        let fields = visibleInputFields
        for (index, field) in fields.enumerated() {
            field.byReturnKeyType(index == fields.count - 1 ? .done : .next)
        }
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        guard !submitting else {
            return false
        }
        let fields = visibleInputFields
        if let index = fields.firstIndex(where: { $0 === textField }), fields.indices.contains(index + 1) {
            fields[index + 1].becomeFirstResponder()
            revealFocusedField()
        } else {
            view.byEndEditing(true)
        }
        return false
    }

    @objc private func keyboardFrameChanged(_ notification: Notification) {
        revealFocusedField()
    }

    private func revealFocusedField() {
        guard view.window != nil else {
            return
        }
        view.layoutIfNeeded()
        if let field = [username, password, confirmPassword, otp, code].first(where: { $0.isFirstResponder }) {
            scroll.byScrollRectToVisible(field.convert(field.bounds, to: scroll).insetBy(dx: 0, dy: -20), animated: true)
        } else {
            scroll.byContentOffsetByAnimated(.zero)
        }
    }

    private func clearChallenge() {
        showsOTP = false
        challengeProof = ""
        challengeRequiresReauthentication = false
        otp.byText("").byHidden(true)
        refreshReturnKeys()
    }

    private func invalidateChangedChallenge() {
        let signature = contextSignature + "\u{0}" + currentUsername + "\u{0}" + (password.text ?? "")
        if showsOTP, challengeProof != signature {
            clearChallenge()
        }
    }

    func textFieldDidEndEditing(_ textField: UITextField) {
        guard textField === username, mode == "login", !submitting,
            !session.isDemonstrationEnvironment, !session.profile.isEmpty,
            !currentUsername.isEmpty, (password.text ?? "").isEmpty
        else {
            return
        }
        do {
            if let candidate = try IMRememberedLoginStore.shared.restore(for: session.profile, username: currentUsername) {
                password.byText(candidate.password)
                restoredUsername = candidate.username
                remembersPassword = true
                refreshRemember()
            }
        } catch {
            status.byText(error.localizedDescription).byHidden(false)
        }
    }

    private func setSubmitting(_ value: Bool) {
        submitting = value
        for field in [username, password, confirmPassword, otp, code] {
            field.byEnabled(!value)
        }
        for button in [primary, rail, settings, recover] {
            button.byEnabled(!value)
        }
        refreshRemember()
    }

    private func submit(explicitNew: Bool = false, originalProofConfirmed: Bool = false) {
        guard !submitting else {
            return
        }
        guard !session.serverConfigurationNeedsAttention, session.api != nil, session.baseURL != nil, !session.profile.isEmpty else {
            openSettings()
            return
        }
        view.byEndEditing(true)
        let name = username.text ?? ""
        let secret = password.text ?? ""
        if mode == "register" || mode == "recover", let violation = Self.passwordViolation(secret, minimum: passwordMinimum) {
            passwordFeedback.byText(passwordFeedbackText(violation)).byHidden(false)
            password.becomeFirstResponder()
            return
        }
        if mode == "register",
            secret.precomposedStringWithCanonicalMapping != (confirmPassword.text ?? "").precomposedStringWithCanonicalMapping {
            passwordFeedback.byText(IMStrings.text("authPasswordMismatch")).byHidden(false)
            confirmPassword.becomeFirstResponder()
            return
        }
        let recovery = code.text ?? ""
        let authenticator = mode == "login" ? (otp.text ?? "") : ""
        let newProof = explicitNew || showsOTP && challengeRequiresReauthentication
        if !newProof, !originalProofConfirmed, inputSignature.isEmpty,
            session.pendingAuthentication(name) != nil
        {
            IMUI.confirm(self, title: IMStrings.text("login"), message: IMStrings.text("authUnknownExplanation")) {
                self.submit(originalProofConfirmed: true)
            }
            return
        }
        let signature = contextSignature + "\u{0}" + mode + "\u{0}" + name + "\u{0}" + secret + "\u{0}" + recovery + "\u{0}" + authenticator
        if signature != inputSignature || newProof {
            requestID = UUID().uuidString
            inputSignature = signature
        }
        let submittedMode = mode, submittedProfile = session.profile, submittedDeployment = session.deployment
        let submittedAddress = session.baseURL, submittedRequest = requestID, savePassword = remembersPassword
        let presentationWindow = view.window
        setSubmitting(true)
        Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.setSubmitting(false)
            }
            do {
                _ = try await self.session.authenticate(
                    mode: submittedMode, username: name, password: secret, recoveryCode: recovery,
                    requestID: submittedRequest, otp: authenticator, explicitReauthentication: newProof)
                guard self.session.profile == submittedProfile, self.session.deployment == submittedDeployment,
                    self.session.baseURL == submittedAddress
                else {
                    return
                }
                if submittedMode == "login", !self.session.isDemonstrationEnvironment,
                    let pair = self.session.currentCredentialPair, pair.profile == submittedProfile,
                    pair.deploymentID == submittedDeployment, pair.userID == self.session.user["id"].text {
                    do {
                        try IMRememberedLoginStore.shared.persistAfterVerifiedAuthentication(
                            for: submittedProfile, username: name, password: secret, enabled: savePassword)
                    } catch {
                        if let controller = presentationWindow?.rootViewController {
                            IMUI.alert(controller, message: error.localizedDescription)
                        }
                    }
                }
                self.password.byText("")
                self.confirmPassword.byText("")
                self.otp.byText("")
                self.code.byText("")
                self.inputSignature = ""
                self.clearChallenge()
                if submittedMode == "recover" {
                    self.setSubmitting(false)
                    self.selectMode("login")
                    IMUI.alert(self, title: IMStrings.text("done"), message: IMStrings.text("login"))
                }
            } catch {
                guard self.session.profile == submittedProfile, self.session.deployment == submittedDeployment,
                    self.session.baseURL == submittedAddress
                else {
                    return
                }
                if submittedMode == "login", let failure = error as? IMAPIError, failure.status == 403,
                    self.session.pendingAuthentication(name) == nil || newProof,
                    ["MFA_REQUIRED", "MFA_INVALID", "MFA_REPLAY", "MFA_NOT_ENROLLED"].contains(failure.code)
                {
                    if failure.code == "MFA_NOT_ENROLLED" {
                        self.clearChallenge()
                        IMUI.alert(self, message: IMStrings.text("authMFASetupRequired"))
                    } else {
                        self.showsOTP = true
                        self.challengeProof = self.contextSignature + "\u{0}" + self.currentUsername + "\u{0}" + secret
                        self.challengeRequiresReauthentication = newProof
                        self.otp.byHidden(false)
                        self.refreshReturnKeys()
                        self.status.byText(failure.code == "MFA_REPLAY" ? IMStrings.text("authMFANextCode") : failure.localizedDescription).byHidden(false)
                        self.setSubmitting(false)
                        self.otp.becomeFirstResponder()
                        self.revealFocusedField()
                    }
                    return
                }
                if self.session.pendingAuthentication(name) != nil {
                    self.status.byText(IMStrings.text("authUnknownExplanation")).byHidden(false)
                }
                let serverFailure = (error as? IMAPIError).map { $0.status == 0 || $0.status >= 500 } ?? false
                if let failure = error as? IMAPIError, ["INVALID_PASSWORD", "WEAK_PASSWORD"].contains(failure.code) {
                    let key = failure.code == "WEAK_PASSWORD" ? "authPasswordWeak" : "authPasswordRequirements"
                    self.passwordFeedback.byText(self.passwordFeedbackText(key)).byHidden(self.mode == "login")
                    if self.mode == "login" {
                        IMUI.alert(self, message: self.passwordFeedbackText(key))
                    }
                } else if submittedMode == "register", let failure = error as? IMAPIError,
                          failure.status == 409, failure.code == "USERNAME_TAKEN" {
                    IMUI.alert(self, message: IMStrings.text("authUsernameAlreadyRegistered"))
                } else if error is URLError || error is IMSession.SessionError || serverFailure {
                    await self.session.checkServerConfiguration()
                    if self.session.serverConfigurationNeedsAttention {
                        self.setSubmitting(false)
                        self.openSettings()
                    } else {
                        self.showConnectionAlert()
                    }
                } else {
                    IMUI.alert(self, message: error.localizedDescription)
                }
            }
        }
    }
}
