//
//  IMRegistrationCaptcha.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月26日，星期六.
//

import UIKit
import SnapKit
import JobsIMCore
import JobsIMTransport
import JobsByUIKit
import JobsSwiftDSL
import JobsSwiftGraphicCaptcha

@MainActor
final class IMRegistrationCaptcha {
    private let captcha = JobsSwiftGraphicCaptchaView.jobsMake { _ in }
    private var previousID = ""
    private weak var client: IMAPIClient?
    private var expiryTask: Task<Void, Never>?
    private var isActive = false
    private var isSubmitting = false
    private lazy var spinner = UIActivityIndicatorView.jobsMake {
        $0.byColor(IMUI.green)
            .byUserInteractionEnabled(false)
    }
    private lazy var retry = UIImageView.jobsMake {
        $0.byImage("arrow.clockwise".sysImg(pointSize: 18))
            .byTintColor(IMUI.green)
            .byHidden(true)
            .byUserInteractionEnabled(false)
    }
    var onChange: (() -> Void)?
    let field = IMAuthTextField("captchaText")
        .byAuthIdentifier("auth.captchaCode")
        .byKeyboardType(.numberPad)
    lazy var row = IMUI.stack(spacing: 6)
        .byAxis(.horizontal)
        .byAlignment(.center)
        .byAddArrangedSubviews([field, captcha])
        .byHidden(true)

    var identifier: String {
        return row.isHidden ? "" : captcha.serverChallenge?.identifier ?? ""
    }
    var code: String {
        return row.isHidden ? "" : field.text ?? ""
    }
    var ready: Bool {
        guard !row.isHidden else {
            return true
        }
        guard let deadline = captcha.serverChallenge?.expiresAt,
              deadline > Date() else {
            return false
        }
        return code.range(of: "^[0-9]{5}$",
                          options: .regularExpression) != nil
    }

    init() {
        captcha.byCornerRadius(7)
            .byAccessibilityLabel(IMStrings.text("captchaRefresh"))
            .byAccessibilityIdentifier("auth.captchaImage")
        captcha.isAccessibilityElement = true
        captcha.accessibilityTraits = .button
        captcha.clipsToBounds = true
        field.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(46)
        }
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        captcha.snp.makeConstraints { make in
            make.width.equalTo(row.snp.width).multipliedBy(0.41)
            make.height.equalTo(44)
        }
        spinner.byAddTo(captcha) { make in
            make.center.equalToSuperview()
        }
        retry.byAddTo(captcha) { make in
            make.center.equalToSuperview()
        }
        field.byAddAction(for: .editingChanged) { [weak self] _ in
            self?.onChange?()
        }
        captcha.onChallengeChanged = { [weak self] current in
            guard let self else {
                return
            }
            self.retry.byHidden(true)
            self.captcha.byAccessibilityLabel(IMStrings.text("captchaRefresh"))
            self.captcha.shouldRefreshWhenTapped = current != nil
            if let current {
                self.previousID = current.identifier
                self.spinner.stopAnimating()
            } else {
                self.field.byText("")
                self.spinner.startAnimating()
            }
            self.scheduleRefresh()
            self.onChange?()
        }
        captcha.onChallengeFailure = { [weak self] _ in
            guard let self else {
                return
            }
            self.spinner.stopAnimating()
            self.retry.byHidden(false)
            self.captcha.byAccessibilityLabel(IMStrings.text("reload"))
            self.captcha.shouldRefreshWhenTapped = true
        }
        captcha.serverChallengeProvider = { [weak self] complete in
            guard let self, let client = self.client else {
                complete(.failure(IMSession.SessionError.noInstance))
                return nil
            }
            // 空字典会被传输层省略，首次取图也必须发送 JSON 对象。
            let body: [String: IMJSON] = ["previousId": .string(self.previousID)]
            let task = Task { @MainActor in
                do {
                    let reply = try await client.request("auth/captcha",
                                                         method: "POST",
                                                         body: body)
                    try Task.checkCancellation()
                    let timestamp = reply["expiresAt"].text
                    let fractional = ISO8601DateFormatter.make(options: [.withInternetDateTime, .withFractionalSeconds])
                    guard let deadline = fractional.date(from: timestamp) ?? ISO8601DateFormatter.make().date(from: timestamp),
                          let data = Data(base64Encoded: reply["imageBase64"].text),
                          let image = UIImage(data: data),
                          !reply["captchaId"].text.isEmpty else {
                        throw IMSession.SessionError.invalidInstance
                    }
                    complete(.success(JobsGraphicCaptchaChallenge(identifier: reply["captchaId"].text,
                                                                 image: image,
                                                                 expiresAt: deadline)))
                } catch {
                    complete(.failure(error))
                }
            }
            return {
                task.cancel()
            }
        }
    }

    func setActive(_ active: Bool) {
        isActive = active
        scheduleRefresh()
    }

    func setSubmitting(_ submitting: Bool) {
        isSubmitting = submitting
        row.byUserInteractionEnabled(!submitting)
        scheduleRefresh()
    }

    // 提交时保留原题，返回前台时按同一截止时间重新核对。
    private func scheduleRefresh() {
        expiryTask?.cancel()
        expiryTask = nil
        guard isActive,
              !isSubmitting,
              !row.isHidden,
              let deadline = captcha.serverChallenge?.expiresAt else {
            return
        }
        let remaining = deadline.timeIntervalSinceNow
        guard remaining > 0 else {
            captcha.refreshCaptcha()
            return
        }
        expiryTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .seconds(remaining))
                try Task.checkCancellation()
            } catch {
                return
            }
            self?.scheduleRefresh()
        }
    }

    func refreshLocale() {
        field.refreshLocale()
        captcha.byAccessibilityLabel(IMStrings.text(retry.isHidden ? "captchaRefresh" : "reload"))
    }

    func show(_ api: IMAPIClient?) {
        row.byHidden(api == nil)
        field.byText("")
        if client !== api {
            previousID = ""
        }
        client = api
        if api == nil {
            expiryTask?.cancel()
            expiryTask = nil
            captcha.cancelPendingRequests()
            spinner.stopAnimating()
        } else {
            captcha.usesServerValidation = true
        }
    }
}
