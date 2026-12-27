//
//  DesktopError.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import SwiftUI

enum DesktopText {

    static let languages = ["zh-Hans", "zh-Hant", "bo", "en", "ja", "fr", "es", "de", "ru", "ko"]

    static func language(for locale: Locale) -> String {
        return Bundle.preferredLocalizations(from: languages,
                                             forPreferences: [locale.identifier, "en"]).first ?? "en"
    }

    // 格式化字符串和系统验证弹窗不会自动读取 SwiftUI 的语言环境。
    static func localized(
        _ key: String,
        locale: Locale,
        bundle: Bundle = .main
    ) -> String {
        let resource = bundle.url(forResource: language(for: locale),
                                  withExtension: "lproj").flatMap(Bundle.init(url:)) ?? bundle
        return resource.localizedString(forKey: key,
                                        value: nil,
                                        table: nil)
    }

    static func passwordHint(
        _ key: String,
        minimum: Int,
        locale: Locale,
        bundle: Bundle = .main
    ) -> String {
        let format = localized(key,
                               locale: locale,
                               bundle: bundle)
        return String(format: format,
                      minimum)
    }
}

enum DesktopError {

    static func message(_ key: String) -> Text {
        let custom = ["requestInterrupted", "requestCertificateFailure", "requestInvalidResponse", "fileAccessFailed",
                      "recoveryRejected", "loginStorageFailure", "currentAccountAlreadyActive"]
        return Text(LocalizedStringKey(key),
                    tableName: custom.contains(key) ? "Desktop" : nil)
    }

    static func key(_ error: Error) -> String {
        guard let problem = error as? IMClientError else {
            return "error"
        }
        switch problem.code {
        // 连接配置和实例校验
        case "INVALID_ORIGIN", "REDIRECT":
            return "invalidURL"
        case "TLS", "INVALID_CA":
            return "requestCertificateFailure"
        case "INVALID_RESPONSE":
            return "requestInvalidResponse"
        case "DEPLOYMENT_CHANGED", "RESTORE_EPOCH_CHANGED":
            return "authDeploymentImportMismatch"
        case "NETWORK":
            return "contactRequestNetwork"
        // 登录与注册
        case "USERNAME_TAKEN":
            return "authUsernameAlreadyRegistered"
        case "USERNAME_NOT_FOUND":
            return "authUsernameNotFound"
        case "INCORRECT_PASSWORD", "INVALID_CREDENTIALS":
            return "authIncorrectPassword"
        case "INVALID_OTP", "MFA_REQUIRED", "MFA_INVALID":
            return "authOTPChallenge"
        case "MFA_REPLAY":
            return "authMFANextCode"
        case "MFA_NOT_ENROLLED":
            return "authMFASetupRequired"
        case "RECOVERY_REJECTED", "RECOVERY_EXPIRED", "RECOVERY_PURPOSE_MISMATCH", "RECOVERY_SUPERSEDED":
            return "recoveryRejected"
        case "RECOVERY_PASSWORD", "INVALID_PASSWORD":
            return "authPasswordRequirements"
        case "KEYCHAIN":
            return "loginStorageFailure"
        case "PASSWORD_WEAK", "WEAK_PASSWORD":
            return "authPasswordWeak"
        // 好友关系和会话
        case "FRIENDSHIP_REQUIRED":
            return "request"
        case "CONTACT_REQUEST_PENDING":
            return "contactRequestAlreadyPending"
        case "FILE_TOO_LARGE", "FILE_UNAVAILABLE":
            return "fileAccessFailed"
        case "SEND_ADMISSION_CHANGED", "IDEMPOTENCY_CONFLICT", "FILE_CHANGED":
            return "sendAdmissionPaused"
        /// 失效的目标账号不改变当前账号状态。
        case "ACCOUNT_SIGN_IN_REQUIRED":
            return "savedAccountReauthenticationRequired"
        /// 当前身份已过期。
        case "AUTH_REQUIRED", "AUTH_CONTEXT_CHANGED", "REFRESH_REAUTH_REQUIRED":
            return "deviceRevokeRequiresSignIn"
        default:
            return "error"
        }
    }
}

struct Notice: View {

    @Environment(\.locale) private var locale
    let key: String
    var minimum = 15
    var symbol = "exclamationmark.triangle.fill"

    var body: some View {
        Label {
            if key == "passwordChangeInvalid" || key == "authPasswordRequirements" {
                Text(verbatim: DesktopText.passwordHint(key,
                                                        minimum: minimum,
                                                        locale: locale))
            } else {
                DesktopError.message(key)
            }
        } icon: {
            Image(systemName: symbol)
        }
        .font(.callout)
        .foregroundStyle(.red)
        .fixedSize(horizontal: false,
                   vertical: true)
        .accessibilityAddTraits(.isStaticText)
    }
}
