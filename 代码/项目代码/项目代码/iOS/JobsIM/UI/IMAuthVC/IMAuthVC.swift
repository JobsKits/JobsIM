//
//  IMAuthVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsIMTransport       // 即时通讯请求与实例信任
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMAuthVC: IMBaseVC,
                      UITextFieldDelegate {

    var onReturnToApp: (() -> Void)?

    private static let logoFlightKey = "auth.logo.flight"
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
    private var rememberTarget: String?
    private var contextSignature = ""
    private var observedHistoryScope: IMSession.RememberedLoginScope?
    private var keyboardEndFrame = CGRect.null
    private var promptedForConnection = false
    private let railFeedback = UIImpactFeedbackGenerator(style: .light)
    private lazy var usernameSuggestions = IMAuthUsernameSuggestions()
    private lazy var background = IMAuthBackgroundView()
    private lazy var dismissKeyboardTap = UITapGestureRecognizer.byConfig {
        [weak self] (gesture: UITapGestureRecognizer) in
        self?.dismissKeyboard(outside: gesture)
    }
        .byCancelsTouchesInView(false)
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
    private lazy var cardTitle = IMAuthAppearance.label(IMStrings.text("login"),
                                                        size: 18,
                                                        strong: true)
        .byTextAlignment(.center)
        .byAccessibilityIdentifier("auth.cardTitle")
    private lazy var cardHelp = IMAuthAppearance.label(IMStrings.text("authRecoverHint"))
        .byTextAlignment(.center)
        .byHidden(true)
        .byAccessibilityIdentifier("auth.cardSubtitle")
    private lazy var connectionFooter = IMAuthAppearance.label("")
        .byTextAlignment(.center)
        .byAccessibilityIdentifier("auth.connectionNotice")
    private lazy var returnToApp = IMAuthAppearance.button(IMStrings.text("authReturnToApp"),
                                                           symbol: "arrow.left") { [weak self] in
        guard let self, self.mode == "login", !self.submitting else {
            return
        }
        self.view.byEndEditing(true)
        self.onReturnToApp?()
    }.byAccessibilityIdentifier("auth.returnToApp")
    private lazy var rail = IMAuthAppearance.button(IMStrings.text("authSwitchRegister"),
                                                    primary: true) { [weak self] in
        guard let self, !self.submitting else {
            return
        }
        self.railFeedback.impactOccurred()
        IMUI.playWhoosh()
        self.selectMode(self.mode == "login" ? "register" : "login")
    }.byConfiguration {
        $0.byBackground($0.background.byCornerRadius(0))
            .byImagePlacement(.top)
            .byImagePadding(10)
            .byPreferredSymbolConfigurationForImage(
                UIImage.SymbolConfiguration(pointSize: 28,
                                            weight: .medium))
    }
        .byTitleAlignment(.center)
        .byTitleFont(IMAuthAppearance.font(18,
                                           weight: .semibold))
        .byAccessibilityIdentifier("auth.modeSwitch")
    private lazy var username = IMAuthTextField("username",
                                                allowsClear: true,
                                                errors: [
                                                    .missingAccount: "authUsernameNotFound",
                                                    .duplicateAccount: "authUsernameAlreadyRegistered",
                                                ])
        .byAuthIdentifier("auth.username")
        .byTextContentType(.username)
        .byDelegate(self)
        .byAddAction(for: .editingChanged) { [weak self] _ in
            self?.usernameChanged()
        }
    private lazy var password: IMAuthTextField = IMAuthTextField("password",
                                                                 secure: true,
                                                                 allowsClear: true,
                                                                 errors: [
                                                                     .invalidPassword: "authIncorrectPassword",
                                                                 ])
        .byAuthIdentifier("auth.password")
        .byTextContentType(.password)
        .byDelegate(self)
        .byAddAction(for: .editingChanged) { [weak self] _ in
            self?.password.clearError()
            self?.invalidateChangedChallenge()
            self?.refreshPasswordFeedback()
        }
    private lazy var confirmPassword = IMAuthTextField("authConfirmPassword",
                                                       secure: true,
                                                       allowsClear: true,
                                                       errors: [
                                                           .passwordMismatch: "authPasswordMismatch",
                                                       ])
        .byAuthIdentifier("auth.confirmPassword")
        .byTextContentType(.newPassword)
        .byDelegate(self)
        .byAddAction(for: .editingChanged) { [weak self] _ in
            self?.refreshPasswordFeedback()
        }
    private lazy var confirmationRow = confirmPassword.validationRow()
    private lazy var otp = IMAuthTextField("authOTPChallenge",
                                           allowsClear: true)
        .byAuthIdentifier("auth.otp")
        .byTextContentType(.oneTimeCode)
        .byKeyboardType(.numberPad)
        .byDelegate(self)
    private lazy var code = IMAuthTextField("recoveryCode",
                                            allowsClear: true)
        .byAuthIdentifier("auth.recoveryCode")
        .byDelegate(self)
    private lazy var assistance = IMUI.stack(spacing: 8)
        .byAxis(.horizontal)
        .byDistribution(.fillEqually)
    private lazy var remember = IMAuthAppearance.button(IMStrings.text("authRememberPassword"),
                                                        compact: true) { [weak self] in
        self?.toggleRemember()
    }.byContentHorizontalAlignment(.leading)
        .byTitleAlignment(.left)
        .byTitleFont(IMAuthAppearance.assistanceFont)
        .byAccessibilityIdentifier("auth.rememberPassword")
    private lazy var recover = IMAuthAppearance.button(IMStrings.text("recover"),
                                                       compact: true) { [weak self] in
        self?.selectMode("recover")
    }.byContentHorizontalAlignment(.trailing)
        .byTitleAlignment(.right)
        .byTitleFont(IMAuthAppearance.assistanceFont)
        .byAccessibilityIdentifier("auth.recover")
    private lazy var passwordFeedback = IMAuthAppearance.label("",
                                                               size: 12)
        .byAccessibilityIdentifier("auth.passwordFeedback")
    private lazy var pendingIdentity = IMAuthAppearance.button(IMStrings.text("authVerifyAgain"),
                                                               compact: true) { [weak self] in
        self?.verifyPendingIdentity()
    }.byAccessibilityIdentifier("auth.pendingIdentity")
    private lazy var status = IMAuthAppearance.label("")
        .byHidden(true)
        .byAccessibilityIdentifier("auth.status")
    private lazy var primary = IMAuthAppearance.button(IMStrings.text("login"),
                                                       primary: true) { [weak self] in
        self?.submit()
    }.byAccessibilityIdentifier("auth.primary")
    private lazy var settings = IMAuthAppearance.button("") { [weak self] in
        self?.openSettings()
    }.byImage("gearshape".sysImg)
        .byConfiguration {
            $0.byBackground(UIBackgroundConfiguration.clear().byBackgroundColor(IMUI.panel)
                .byCornerRadius(22))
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
        onNotification(IMStrings.languageDidChange.rawValue,
                       queue: .main) { [weak self] _ in
            self?.refreshLanguage()
        }
        onNotification(IMSession.registrationPasswordPolicyDidChange.rawValue,
                       queue: .main) { [weak self] _ in
            self?.refreshPasswordFeedback()
        }
        onNotification(IMSession.serverConfigurationDidChange.rawValue,
                       object: session,
                       queue: .main) { [weak self] _ in
            self?.refreshConnectionFooter()
        }
        refreshContext(force: true)
    }

    private func assemble() {
        background.byAddTo(view) {
            $0.edges.equalToSuperview()
        }
        view.byInsertSubview(background,
                             below: content)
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
        usernameSuggestions.onSelect = { [weak self] name in
            self?.selectSuggestedUsername(name)
        }
        form.byAddArrangedSubviews([logo, cardTitle, cardHelp, username.validationRow(),
                                    password.validationRow(), assistance, confirmationRow,
                                    passwordFeedback, otp, code, primary, returnToApp, connectionFooter,
                                    pendingIdentity, status])
        form.setCustomSpacing(6,
                              after: primary)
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
        returnToApp.snp.makeConstraints {
            $0.height.greaterThanOrEqualTo(44).priority(.high)
        }
        selectMode("login",
                   animated: false)
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--ui-test-generated-password") {
                password.byText(UUID().uuidString + UUID().uuidString)
            }
        #endif
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        removeNotification(UIAccessibility.reduceMotionStatusDidChangeNotification.rawValue)
        onNotification(UIAccessibility.reduceMotionStatusDidChangeNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.logo.layer.removeAnimation(forKey: Self.logoFlightKey)
        }
        removeNotification(UIResponder.keyboardDidChangeFrameNotification.rawValue)
        onNotification(UIResponder.keyboardDidChangeFrameNotification.rawValue,
                       queue: .main) { [weak self] notification in
            self?.keyboardFrameChanged(notification)
        }
        removeNotification(IMSession.rememberedLoginScopeDidChange.rawValue,
                           object: session)
        onNotification(IMSession.rememberedLoginScopeDidChange.rawValue,
                       object: session,
                       queue: .main) { [weak self] _ in
            self?.rememberedLoginScopeChanged()
        }
        refreshContext()
        rememberedLoginScopeChanged()
        refreshConnectionFooter()
        Task { [session] in
            await session.checkServerConfiguration()
        }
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
        playLogoFlight()
        panel.byTransform(CGAffineTransform(scaleX: 0.01,
                                            y: 0.01))
        UIView.jobsAnimateKeyframes(1,
                                    options: [.beginFromCurrentState]) { [weak self] in
            UIView.jobsAddKeyframe(withRelativeStartTime: 0,
                                   relativeDuration: 0.65) {
                self?.panel.byTransform(CGAffineTransform(scaleX: 1.1,
                                                          y: 1.1))
            }
            UIView.jobsAddKeyframe(withRelativeStartTime: 0.65,
                                   relativeDuration: 0.35) {
                self?.panel.byTransform(.identity)
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        removeNotification(UIAccessibility.reduceMotionStatusDidChangeNotification.rawValue)
        logo.layer.removeAnimation(forKey: Self.logoFlightKey)
        removeNotification(UIResponder.keyboardDidChangeFrameNotification.rawValue)
        removeNotification(IMSession.rememberedLoginScopeDidChange.rawValue,
                           object: session)
        usernameSuggestions.dismiss()
        keyboardEndFrame = .null
        background.setActive(false)
        super.viewWillDisappear(animated)
    }

    private func refreshContext(force: Bool = false) {
        let context = session.profile + "\u{0}" + session.deployment + "\u{0}" + (session.baseURL?.absoluteString ?? "")
        guard force || context != contextSignature else {
            return
        }
        contextSignature = context
        observedHistoryScope = session.rememberedLoginScope
        usernameSuggestions.dismiss()
        requestID = UUID().uuidString
        inputSignature = ""
        restoredUsername = nil
        rememberTarget = nil
        remembersPassword = false
        promptedForConnection = false
        clearChallenge()
        for field in [username, password, confirmPassword, otp, code] {
            field.clearError()
            field.byText("")
        }
        password.setPasswordVisible(false)
        confirmPassword.setPasswordVisible(false)
        selectMode("login",
                   animated: false)
        restoreRememberedLoginIfEmpty()
        refreshRemember()
        refreshPendingIdentity()
    }

    private func rememberedLoginScopeChanged() {
        let scope = session.rememberedLoginScope
        guard scope != observedHistoryScope else {
            return
        }
        observedHistoryScope = scope
        usernameSuggestions.dismiss()
        if let previous = restoredUsername {
            if currentUsername == previous {
                username.byText("")
            }
            password.byText("")
            password.setPasswordVisible(false)
            restoredUsername = nil
            rememberTarget = nil
            remembersPassword = false
        }
        restoreRememberedLoginIfEmpty()
        refreshRemember()
        refreshPendingIdentity()
        refreshUsernameSuggestions()
    }

    private func restoreRememberedLoginIfEmpty() {
        guard mode == "login", !submitting, !username.isFirstResponder,
              currentUsername.isEmpty, (password.text ?? "").isEmpty,
              session.rememberedLoginScope != nil, !session.profile.isEmpty else {
            return
        }
        do {
            guard let candidate = try IMRememberedLoginStore.shared.restore(for: session.profile) else {
                return
            }
            username.byText(candidate.username)
            password.byText(candidate.password)
            restoredUsername = candidate.username
            rememberTarget = candidate.username
            remembersPassword = true
        } catch {
            status.byText(error.localizedDescription)
                .byHidden(false)
        }
    }

    private func usernameChanged() {
        username.clearError()
        password.clearError()
        invalidateChangedChallenge()
        refreshPendingIdentity()
        if let previous = restoredUsername ?? rememberTarget, currentUsername != previous {
            password.byText("")
            password.setPasswordVisible(false)
            restoredUsername = nil
            rememberTarget = nil
            remembersPassword = false
            refreshRemember()
        }
        refreshPasswordFeedback()
        refreshUsernameSuggestions()
    }

    private func refreshUsernameSuggestions() {
        guard mode == "login", username.isFirstResponder, !submitting,
              session.rememberedLoginScope != nil, !session.profile.isEmpty else {
            usernameSuggestions.dismiss()
            return
        }
        let names = (try? IMRememberedLoginStore.shared.successfulUsernames(for: session.profile)) ?? []
        let query = restoredUsername == currentUsername ? "" : currentUsername
        usernameSuggestions.update(names,
                                   matching: query)
        let minimumRoom = usernameSuggestions.minimumRoomBelowAnchor
        if minimumRoom > 0 {
            view.layoutIfNeeded()
            let field = username.convert(username.bounds,
                                         to: scroll)
            scroll.byScrollRectToVisible(field.union(field.offsetBy(dx: 0,
                                                                    dy: minimumRoom)),
                                         animated: false)
        }
        usernameSuggestions.show(anchoredTo: username,
                                 in: view,
                                 keyboardEndFrame: keyboardEndFrame)
    }

    private func selectSuggestedUsername(_ name: String) {
        guard mode == "login", !submitting, username.isFirstResponder,
              (try? IMRememberedLoginStore.shared.successfulUsernames(for: session.profile).contains(name)) == true else {
            return
        }
        username.byText(name)
        password.byText("")
        password.setPasswordVisible(false)
        restoredUsername = nil
        rememberTarget = nil
        remembersPassword = false
        do {
            if let candidate = try IMRememberedLoginStore.shared.restore(for: session.profile,
                                                                         username: name) {
                password.byText(candidate.password)
                restoredUsername = candidate.username
                rememberTarget = candidate.username
                remembersPassword = true
            }
        } catch {
            status.byText(error.localizedDescription)
                .byHidden(false)
        }
        username.clearError()
        password.clearError()
        invalidateChangedChallenge()
        refreshRemember()
        refreshPendingIdentity()
        view.byEndEditing(true)
        refreshUsernameSuggestions()
    }

    private func toggleRemember() {
        guard !submitting, !session.demo else {
            return
        }
        remembersPassword.toggle()
        rememberTarget = remembersPassword && !currentUsername.isEmpty ? currentUsername : nil
        if !remembersPassword, !session.profile.isEmpty, !currentUsername.isEmpty {
            do {
                try IMRememberedLoginStore.shared.forget(for: session.profile,
                                                         username: currentUsername)
            } catch {
                remembersPassword = true
                rememberTarget = currentUsername
                IMUI.alert(self,
                           message: error.localizedDescription)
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
            .byEnabled(!submitting && !session.demo)
    }

    func openSettings() {
        guard !submitting else { return }
        view.byEndEditing(true)
        let controller = IMSettingsVC(onConnectionChanged: { [weak self] in self?.refreshContext(force: true) })
        byIMPush(controller)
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
                byIMPush(IMAccountDeletionVC(username: currentUsername,
                                             verificationOnly: true))
            case "password":
                byIMPush(IMPasswordChangeVC(username: currentUsername,
                                            verificationOnly: true))
            default:
                refreshPendingIdentity()
            }
        } catch {
            IMUI.alert(self,
                       message: error.localizedDescription)
        }
    }

    private func refreshLanguage() {
        primary.byTitle(IMStrings.text(mode))
        cardTitle.byText(IMStrings.text(mode))
        cardHelp.byText(IMStrings.text("authRecoverHint"))
        returnToApp.byTitle(IMStrings.text("authReturnToApp"))
        refreshConnectionFooter()
        refreshRail()
        remember.byTitle(IMStrings.text("authRememberPassword"))
        recover.byTitle(IMStrings.text("recover"))
        settings.byAccessibilityLabel(IMStrings.text("settings"))
        pendingIdentity.byTitle(IMStrings.text("authVerifyAgain"))
        [username, password, confirmPassword, otp, code].forEach { $0.refreshLocale() }
        refreshPasswordFeedback()
        refreshUsernameSuggestions()
    }

    private func isConnectionMessage(_ message: String?) -> Bool {
        return message == IMStrings.text("connectionNeeded") || message == IMStrings.text("authConnectionUnavailable")
    }

    private func refreshConnectionFooter() {
        connectionFooter.byText(IMStrings.text("connectionNeeded"))
            .byHidden(session.authenticationServerAvailable)
        if isConnectionMessage(status.text) {
            status.byText("")
                .byHidden(true)
        }
    }

    private func refreshRail() {
        let offersRegistration = mode == "login"
        let key = offersRegistration ? "authSwitchRegister" : "authSwitchLogin"
        rail.byTitle(IMStrings.text(key))
            .byImage((offersRegistration ? "person.crop.circle.fill" : "arrow.left.circle.fill").sysImg(pointSize: 28))
    }

    static func passwordViolation(
        _ password: String,
        minimum: Int = IMSession.productionPasswordMinimum
    ) -> String? {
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
            return String(format: IMStrings.text(key),
                          passwordMinimum)
        }
        return IMStrings.text(key)
    }

    private func refreshPasswordFeedback() {
        let showsRules = mode == "register" || mode == "recover"
        let secret = password.text ?? ""
        let message = secret.isEmpty ? nil : Self.passwordViolation(secret,
                                                                    minimum: passwordMinimum)
        passwordFeedback.byText(passwordFeedbackText(message ?? "authPasswordRequirements"))
            .byHidden(!showsRules)
        updateConfirmationFeedback()
        refreshPrimaryState()
    }

    private var registrationFieldsValid: Bool {
        let name = username.text ?? ""
        let secret = password.text ?? ""
        let confirmation = confirmPassword.text ?? ""
        let validUsername = (3...32).contains(name.utf8.count) && name.utf8.allSatisfy {
            (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 95
        }
        return validUsername && Self.passwordViolation(secret,
                                                       minimum: passwordMinimum) == nil
            && secret.precomposedStringWithCanonicalMapping == confirmation.precomposedStringWithCanonicalMapping
    }

    private func updateConfirmationFeedback() {
        let secret = (password.text ?? "").precomposedStringWithCanonicalMapping
        let confirmation = (confirmPassword.text ?? "").precomposedStringWithCanonicalMapping
        guard mode == "register", !confirmation.isEmpty, !secret.isEmpty, secret != confirmation else {
            confirmPassword.clearError()
            return
        }
        if confirmPassword.isFirstResponder && secret.hasPrefix(confirmation) {
            confirmPassword.clearError()
        } else {
            confirmPassword.showError(.passwordMismatch)
        }
    }

    private func refreshPrimaryState() {
        let enabled = !submitting && (mode != "register" || registrationFieldsValid)
        guard primary.isEnabled != enabled else {
            return
        }
        primary.byEnabled(enabled)
            .byConfiguration {
                $0.byBackground($0.background.byBackgroundColor(enabled ? IMUI.greenFill : IMAuthAppearance.inactiveButton))
            }
    }

    private func showConnectionAlert() {
        promptedForConnection = true
        let alert = UIAlertController.make(title: IMStrings.text("connection"),
                                           message: IMStrings.text("authConnectionUnavailable"),
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("authOpenSettings")) { [weak self] in
            self?.openSettings()
        })
        IMUI.presentDialog(alert,
                           on: self)
    }

    private func playLogoFlight() {
        logo.layer.removeAnimation(forKey: Self.logoFlightKey)
        guard mode != "recover", !UIAccessibility.isReduceMotionEnabled else {
            return
        }
        let start = CGAffineTransform(translationX: -12,
                                      y: 8)
            .rotated(by: -0.14)
            .scaledBy(x: 0.01,
                      y: 0.01)
        let crest = CGAffineTransform(translationX: 6,
                                      y: -4)
            .rotated(by: 0.07)
            .scaledBy(x: 1.1,
                      y: 1.1)
        let curve = CAMediaTimingFunction(name: .easeInEaseOut)
        let flight = CAKeyframeAnimation(keyPath: "transform")
            .byValues([start, crest, .identity].map { transform in
                NSValue(caTransform3D: CATransform3DMakeAffineTransform(transform))
            })
            .byKeyTimes([0, 0.65, 1])
            .byTimingFunctions([curve, curve])
            .byDuration(0.85)
        logo.layer.add(flight,
                       forKey: Self.logoFlightKey)
    }

    private func selectMode(
        _ value: String,
        animated: Bool = true
    ) {
        guard !submitting else {
            return
        }
        view.byEndEditing(true)
        if view.window != nil {
            view.layoutIfNeeded()
        }
        let modeChanged = mode != value
        mode = value
        if value != "login", restoredUsername != nil {
            password.byText("")
            password.setPasswordVisible(false)
            restoredUsername = nil
            rememberTarget = nil
            remembersPassword = false
            refreshRemember()
        }
        username.clearError()
        password.clearError()
        confirmPassword.clearError()
        status.byText("")
            .byHidden(true)
        refreshUsernameSuggestions()
        requestID = UUID().uuidString
        inputSignature = ""
        let registration = value == "register"
        primary.byTitle(IMStrings.text(value))
        cardTitle.byText(IMStrings.text(value))
        cardHelp.byHidden(value != "recover")
        refreshConnectionFooter()
        confirmPassword.byHidden(!registration)
        confirmationRow.byHidden(!registration)
        refreshPasswordFeedback()
        assistance.byHidden(value != "login")
        returnToApp.byHidden(value != "login" || onReturnToApp == nil)
        code.byHidden(value != "recover")
        otp.byHidden(value != "login" || !showsOTP)
        if value != "login" {
            clearChallenge()
        }
        refreshReturnKeys()
        password.byTextContentType(value == "login" ? .password : .newPassword)
        refreshRail()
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
        if animated && modeChanged {
            playLogoFlight()
        }
        if animated && !UIAccessibility.isReduceMotionEnabled {
            UIView.jobsAnimateWithSpring(0.7,
                                         delay: 0.1,
                                         dampingRatio: 1,
                                         initialVelocity: 0.1,
                                         options: [.curveEaseInOut, .beginFromCurrentState]) { [weak self] in
                self?.view.layoutIfNeeded()
            }
        } else {
            view.layoutIfNeeded()
        }
    }

    func textFieldDidBeginEditing(_ textField: UITextField) {
        if textField === username {
            refreshUsernameSuggestions()
        }
        DispatchQueue.main.async { [weak self, weak textField] in
            guard let self, let textField else {
                return
            }
            self.scroll.byScrollRectToVisible(textField.convert(textField.bounds,
                                                                to: self.scroll).insetBy(dx: 0,
                                                                                         dy: -20),
                                              animated: textField !== self.username)
            if textField === self.username {
                self.refreshUsernameSuggestions()
            }
        }
    }

    private var visibleInputFields: [UITextField] {
        return [username, password, confirmPassword, otp, code].filter { !$0.isHidden }
    }

    private func dismissKeyboard(outside gesture: UITapGestureRecognizer) {
        let fields = visibleInputFields
        guard let focused = fields.first(where: { $0.isFirstResponder }),
            !usernameSuggestions.contains(gesture),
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

    func textField(
        _ textField: UITextField,
        shouldChangeCharactersIn range: NSRange,
        replacementString string: String
    ) -> Bool {
        guard mode != "login", textField === password, textField.isSecureTextEntry,
              textField.markedTextRange == nil, !string.contains(where: \.isNewline),
              let current = textField.text, let selection = Range(range,
                                                                  in: current) else {
            return true
        }
        // Apply the UIKit edit once before live registration feedback relayouts the password field.
        textField.text = current.replacingCharacters(in: selection,
                                                     with: string)
        if let cursor = textField.position(from: textField.beginningOfDocument,
                                           offset: range.location + string.utf16.count) {
            textField.selectedTextRange = textField.textRange(from: cursor,
                                                              to: cursor)
        }
        textField.sendActions(for: .editingChanged)
        return false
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
        };return false
    }

    private func keyboardFrameChanged(_ notification: Notification) {
        keyboardEndFrame = (notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue ?? .null
        revealFocusedField()
        refreshUsernameSuggestions()
    }

    private func revealFocusedField() {
        guard view.window != nil else {
            return
        }
        view.layoutIfNeeded()
        if let field = [username, password, confirmPassword, otp, code].first(where: { $0.isFirstResponder }) {
            scroll.byScrollRectToVisible(field.convert(field.bounds,
                                                       to: scroll).insetBy(dx: 0,
                                                                           dy: -20),
                                         animated: field !== username)
        } else {
            scroll.byContentOffsetByAnimated(.zero)
        }
    }

    private func clearChallenge() {
        showsOTP = false
        challengeProof = ""
        challengeRequiresReauthentication = false
        otp.byText("")
            .byHidden(true)
        refreshReturnKeys()
    }

    private func invalidateChangedChallenge() {
        let signature = contextSignature + "\u{0}" + currentUsername + "\u{0}" + (password.text ?? "")
        if showsOTP, challengeProof != signature {
            clearChallenge()
        }
    }

    func textFieldDidEndEditing(_ textField: UITextField) {
        if textField === confirmPassword {
            updateConfirmationFeedback()
        }
        if textField === username {
            usernameSuggestions.dismiss()
        }
        guard textField === username, mode == "login", !submitting,
            !session.demo, !session.profile.isEmpty,
            !currentUsername.isEmpty, (password.text ?? "").isEmpty
        else {
            return
        }
        do {
            if let candidate = try IMRememberedLoginStore.shared.restore(for: session.profile,
                                                                         username: currentUsername) {
                password.setPasswordVisible(false)
                password.byText(candidate.password)
                restoredUsername = candidate.username
                rememberTarget = candidate.username
                remembersPassword = true
                refreshRemember()
            }
        } catch {
            status.byText(error.localizedDescription)
                .byHidden(false)
        }
    }

    private func setSubmitting(_ value: Bool) {
        submitting = value
        for field in [username, password, confirmPassword, otp, code] {
            field.byEnabled(!value)
        }
        for button in [rail, settings, recover, returnToApp] {
            button.byEnabled(!value)
        }
        refreshPrimaryState()
        refreshUsernameSuggestions()
        refreshRemember()
    }

    private func submit(
        explicitNew: Bool = false,
        originalProofConfirmed: Bool = false
    ) {
        guard !submitting, mode != "register" || registrationFieldsValid else {
            return
        }
        guard !session.serverConfigurationNeedsAttention, session.api != nil, session.baseURL != nil, !session.profile.isEmpty else {
            openSettings()
            return
        }
        view.byEndEditing(true)
        let name = username.text ?? ""
        let secret = password.text ?? ""
        if mode == "register" || mode == "recover", let violation = Self.passwordViolation(secret,
                                                                                           minimum: passwordMinimum) {
            passwordFeedback.byText(passwordFeedbackText(violation))
                .byHidden(false)
            password.becomeFirstResponder()
            return
        }
        let recovery = code.text ?? ""
        let authenticator = mode == "login" ? (otp.text ?? "") : ""
        let newProof = explicitNew || showsOTP && challengeRequiresReauthentication
        if !newProof, !originalProofConfirmed, inputSignature.isEmpty,
            session.pendingAuthentication(name) != nil
        {
            IMUI.confirm(self,
                         title: IMStrings.text("login"),
                         message: IMStrings.text("authUnknownExplanation")) {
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
        username.clearError()
        password.clearError()
        setSubmitting(true)
        Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.setSubmitting(false)
            }
            do {
                _ = try await self.session.authenticate(mode: submittedMode,
                                                        username: name,
                                                        password: secret,
                                                        recoveryCode: recovery,
                                                        requestID: submittedRequest,
                                                        otp: authenticator,
                                                        explicitReauthentication: newProof)
                guard self.session.profile == submittedProfile, self.session.deployment == submittedDeployment,
                    self.session.baseURL == submittedAddress
                else {
                    return
                }
                if submittedMode == "login", !self.session.demo,
                    let pair = self.session.currentCredentialPair, pair.profile == submittedProfile,
                    pair.deploymentID == submittedDeployment, pair.userID == self.session.user["id"].text {
                    do {
                        try IMRememberedLoginStore.shared.persistAfterVerifiedAuthentication(for: submittedProfile,
                                                                                             username: name,
                                                                                             password: secret,
                                                                                             enabled: savePassword)
                    } catch {
                        if let controller = presentationWindow?.rootViewController {
                            IMUI.alert(controller,
                                       message: error.localizedDescription)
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
                    IMUI.alert(self,
                               title: IMStrings.text("done"),
                               message: IMStrings.text("login"))
                } else {
                    self.onReturnToApp?()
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
                        IMUI.alert(self,
                                   message: IMStrings.text("authMFASetupRequired"))
                    } else {
                        self.showsOTP = true
                        self.challengeProof = self.contextSignature + "\u{0}" + self.currentUsername + "\u{0}" + secret
                        self.challengeRequiresReauthentication = newProof
                        self.otp.byHidden(false)
                        self.refreshReturnKeys()
                        self.status.byText(failure.code == "MFA_REPLAY" ? IMStrings.text("authMFANextCode") : failure.localizedDescription)
                            .byHidden(false)
                        self.setSubmitting(false)
                        self.otp.becomeFirstResponder()
                        self.revealFocusedField()
                    }
                    return
                }
                if self.session.pendingAuthentication(name) != nil {
                    self.status.byText(IMStrings.text("authUnknownExplanation"))
                        .byHidden(false)
                }
                let serverFailure = (error as? IMAPIError).map { $0.status == 0 || $0.status >= 500 } ?? false
                if submittedMode == "login", let failure = error as? IMAPIError,
                   failure.code == "USERNAME_NOT_FOUND" {
                    self.username.showError(.missingAccount)
                } else if submittedMode == "login", let failure = error as? IMAPIError,
                          failure.code == "INCORRECT_PASSWORD" {
                    self.password.showError(.invalidPassword)
                } else if let failure = error as? IMAPIError, ["INVALID_PASSWORD", "WEAK_PASSWORD"].contains(failure.code) {
                    let key = failure.code == "WEAK_PASSWORD" ? "authPasswordWeak" : "authPasswordRequirements"
                    self.passwordFeedback.byText(self.passwordFeedbackText(key))
                        .byHidden(self.mode == "login")
                    if self.mode == "login" {
                        IMUI.alert(self,
                                   message: self.passwordFeedbackText(key))
                    }
                } else if submittedMode == "register", let failure = error as? IMAPIError,
                          failure.status == 409, failure.code == "USERNAME_TAKEN" {
                    self.username.showError(.duplicateAccount)
                } else if error is URLError || error is IMSession.SessionError || serverFailure {
                    await self.session.checkServerConfiguration()
                    if self.session.serverConfigurationNeedsAttention {
                        self.setSubmitting(false)
                        self.openSettings()
                    } else {
                        self.showConnectionAlert()
                    }
                } else {
                    IMUI.alert(self,
                               message: error.localizedDescription)
                }
            }
        }
    }
}
