//
//  IMIdentityContactRow.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月26日，星期六.
//

import UIKit
import SnapKit
import JobsByUIKit
import JobsIMCore
import JobsIMTransport
import JobsSwiftDSL

@MainActor
final class IMIdentityContactRow: UIStackView {
    private let kind: IMProfileContactKind
    private let service: IMProfileContactDetailsService
    private var challenge = ""
    private var busy = false
    private var simulated = false
    private lazy var dialing = IMDialingControl(identifier: "binding.country") { [weak self] in
        self?.reset()
    }
    private lazy var first = IMAuthTextField(kind == .email ? "profileEmailLocalPart" : "profilePhoneNumber")
        .byKeyboardType(kind == .email ? .emailAddress : .phonePad)
    private let domain = IMAuthTextField("profileEmailDomain").byKeyboardType(.emailAddress)
    private let code = IMAuthTextField("contactOTP").byTextContentType(.oneTimeCode)
    private let status = IMUI.label("", style: .footnote).byHidden(true)
    private lazy var send = IMUI.button(IMStrings.text("contactSendCode")) { [weak self] in
        self?.submit(confirm: false)
    }
    private lazy var verify = IMUI.button(IMStrings.text("contactVerify"), primary: true) { [weak self] in
        self?.submit(confirm: true)
    }.byHidden(true)
    private var destination: String {
        let name = (first.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let host = (domain.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return kind == .email ? name + "@" + host : dialing.region.internationalNumber(name) ?? ""
    }
    private var valid: Bool {
        let pattern = kind == .email ? #"^[^@\s]+@[^@\s]+\.[^@\s]+$"# : #"^\+[1-9][0-9]{6,14}$"#
        return destination.range(of: pattern, options: .regularExpression) != nil
    }

    init(
        kind: IMProfileContactKind,
        service: IMProfileContactDetailsService
    ) {
        self.kind = kind
        self.service = service
        super.init(frame: .zero)
        byAxis(.vertical)
        spacing = 10
        byAddArrangedSubview(IMUI.label(IMStrings.text(kind == .email ? "bindEmail" : "bindPhone"), style: .headline))
        let address = IMUI.stack(spacing: 6).byAxis(.horizontal)
        if kind == .phone {
            address.byAddArrangedSubview(dialing.button)
            dialing.button.snp.makeConstraints { make in
                make.height.equalTo(first)
                make.width.lessThanOrEqualTo(address).multipliedBy(0.34).priority(999)
            }
        }
        address.byAddArrangedSubview(first)
        if kind == .email {
            let at = IMUI.label("@")
            at.setContentHuggingPriority(.required, for: .horizontal)
            address.byAddArrangedSubviews([at, domain])
            domain.snp.makeConstraints { make in
                make.width.equalTo(first).multipliedBy(1.2).priority(.high)
            }
        }
        for field in [first, domain] {
            field.byAddAction(for: .editingChanged) { [weak self] _ in
                if let self, self.kind == .phone {
                    self.dialing.acceptInternationalNumber(in: self.first)
                }
                self?.reset()
            }
        }
        first.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(46)
        }
        send.setContentCompressionResistancePriority(.required, for: .horizontal)
        code.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        code.byAddAction(for: .editingChanged) { [weak self] _ in
            self?.updateAvailability()
        }
        let actions = IMUI.stack(spacing: 8).byAxis(.horizontal)
            .byAddArrangedSubviews([code, send])
        actions.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(46)
        }
        byAddArrangedSubviews([address, actions, verify, status])
        reset()
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) unavailable")
    }

    private func reset() {
        challenge = ""
        status.byHidden(true)
        code.byText("").byHidden(true)
        verify.byHidden(true)
        updateAvailability()
    }

    private func updateAvailability() {
        first.byEnabled(!busy)
        dialing.button.byEnabled(!busy)
        domain.byEnabled(!busy)
        code.byEnabled(!busy)
        send.byEnabled(!busy && valid && !send.imCoolingDown)
        let input = code.text ?? ""
        let ready = simulated ? !input.isEmpty && input.utf8.count <= 128 : input.range(of: "^[0-9]{6}$", options: .regularExpression) != nil
        verify.byEnabled(!busy && !challenge.isEmpty && ready)
    }

    private func cooldown(_ retryAfter: TimeInterval? = nil) {
        send.imStartCooldown(retryAfter: retryAfter) { [weak self] in
            self?.updateAvailability()
        }
    }

    private func submit(confirm: Bool) {
        guard !busy, valid, confirm ? verify.isEnabled : send.isEnabled else {
            return
        }
        busy = true
        updateAvailability()
        status.byHidden(true)
        Task { @MainActor in
            defer {
                busy = false
                updateAvailability()
            }
            do {
                if confirm {
                    let result = try await service.verify(challenge: challenge, code: code.text ?? "")
                    let simulated = result.bindings["simulated"] == .bool(true)
                    reset()
                    send.byHidden(!simulated)
                    status.byText(IMStrings.text(simulated ? "bindSimulation" : "contactVerified")).byHidden(false)
                    status.byTextColor(simulated ? .systemOrange : .systemGreen)
                    if !simulated {
                        first.isUserInteractionEnabled = false
                        dialing.button.isUserInteractionEnabled = false
                        domain.isUserInteractionEnabled = false
                    }
                } else {
                    let response = try await service.issue(destination, kind: kind)
                    challenge = response.id
                    simulated = response.simulated
                    code.byText("").byKeyboardType(simulated ? .default : .numberPad)
                    if simulated {
                        code.setPlaceholderKey("bindTestCode")
                    } else {
                        code.setPlaceholderKey("contactOTP")
                    }
                    cooldown()
                    UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.24) {
                        self.code.byHidden(false)
                        self.verify.byHidden(false)
                        self.superview?.layoutIfNeeded()
                    }
                }
            } catch {
                if !confirm, let failure = error as? IMAPIError, failure.status == 429 {
                    cooldown(failure.retryAfter)
                }
                status.byText(error.localizedDescription).byTextColor(.systemRed).byHidden(false)
            }
        }
    }
}
