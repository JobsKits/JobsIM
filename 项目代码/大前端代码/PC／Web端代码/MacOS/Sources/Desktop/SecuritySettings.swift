//
//  SecuritySettings.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import LocalAuthentication
import SwiftUI

struct SecuritySettings: View {

    let session: ChatSession
    let minimum: Int
    let task: DesktopSettings.Run
    let signedOut: (String?) -> Void
    @Environment(\.locale) private var locale
    @State private var replacement = ""
    @State private var adminOTP = ""
    @State private var verification = ""
    @State private var confirm = false
    @State private var resetCodes = false
    @State private var generationID = IMClient.nonce()
    @State private var codes: [String] = []
    @State private var pending = ""
    @State private var result = ""

    private var valid: Bool {
        return replacement == verification && IMClient.passwordIssue(replacement,
                                                                      minimum: minimum) == nil
    }

    var body: some View {
        Section {
            SecureField("newPassword",
                        text: $replacement)
            SecureField("confirmPassword",
                        text: $verification)
            if session.user.admin == true {
                SecureField("authOTP",
                            text: $adminOTP)
            }
            if !valid && !replacement.isEmpty {
                Text(verbatim: DesktopText.passwordHint("passwordChangeInvalid",
                                                        minimum: minimum,
                                                        locale: locale))
                    .foregroundStyle(.secondary)
            }
            if !result.isEmpty {
                Text(LocalizedStringKey(result)).foregroundStyle(.secondary)
            }
            HStack {
                if !pending.isEmpty {
                    Button("passwordChangeCheck") {
                        submit(checking: true)
                    }
                }
                Button(LocalizedStringKey(pending.isEmpty ? "passwordChange" : "passwordChangeRetry")) {
                    confirm = true
                }
                .confirmationDialog("passwordChange",
                                    isPresented: $confirm,
                                    titleVisibility: .visible) {
                    Button("passwordChange",
                           role: .destructive) {
                        submit(checking: false)
                    }
                } message: {
                    Text("passwordChangeHelp")
                }
            }
            .disabled(!valid)
        } header: {
            Text("passwordChange")
        } footer: {
            Text("passwordChangeHelp")
        }
        .onAppear {
            pending = session.pendingPasswordChange ?? ""
        }
        Section {
            if codes.isEmpty {
                Button("settingsRecoveryGenerate") {
                    resetCodes = true
                }
                .confirmationDialog("settingsRecoveryGenerate",
                                    isPresented: $resetCodes,
                                    titleVisibility: .visible) {
                    Button("settingsRecoveryVerify",
                           role: .destructive) {
                        generate()
                    }
                } message: {
                    Text("settingsRecoveryReplaceWarning")
                }
            } else {
                Text(verbatim: codes.joined(separator: "\n"))
                    .font(.body.monospaced())
                    .textSelection(.enabled)
                    .privacySensitive()
                Button("close") {
                    codes = []
                }
            }
        } header: {
            Text("recoveryCodes")
        } footer: {
            Text(LocalizedStringKey(codes.isEmpty ? "settingsRecoveryAvailability" : "recoveryWarning"))
        }
        .onDisappear {
            codes = []
        }
        DeletionSettings(session: session,
                         task: task,
                         signedOut: signedOut)
    }

    private func generate() {
        task {
            let context = LAContext.make()
            let reason = DesktopText.localized("settingsRecoveryVerify",
                                               locale: locale)
            do {
                guard try await context.evaluatePolicy(.deviceOwnerAuthentication,
                                                       localizedReason: reason) else {
                    return
                }
            } catch {
                throw IMClientError("OWNER_UNAVAILABLE")
            }
            codes = try await session.client.recoveryCodes(requestID: generationID)
            generationID = IMClient.nonce()
        }
    }

    private func submit(checking: Bool) {
        guard valid else {
            return
        }
        task {
            if pending.isEmpty {
                pending = IMClient.nonce()
                session.pendingPasswordChange = pending
            }
            defer {
                replacement = ""
                adminOTP = ""
                verification = ""
            }
            let reply: IMClient.PasswordResult
            do {
                reply = try await session.client.changePassword(current: "",
                                                                replacement: replacement,
                                                                otp: adminOTP,
                                                                requestID: pending,
                                                                checking: checking)
            } catch let error as IMClientError {
                if error.code == "PASSWORD_CHANGE_OPERATION_NOT_FOUND" {
                    result = "passwordChangeEmpty"
                    return
                }
                if error.status == 0 || error.status >= 500 {
                    result = "passwordChangeUnknown"
                }
                throw error
            }
            if reply.requiresNewLogin || reply.status == "changed" {
                session.pendingPasswordChange = nil
                do {
                    try await session.client.forgetPassword(for: session.user)
                    signedOut(reply.status == "changed" ? "passwordChangeSignedOut" : "passwordChangeUnknown")
                } catch {
                    signedOut(DesktopError.key(error))
                }
            } else if reply.status == "retired" {
                session.pendingPasswordChange = nil
                pending = ""
                result = "passwordChangeRetired"
            } else {
                result = "passwordChangeUnknown"
            }
        }
    }
}

private extension LAContext {

    static func make() -> LAContext {
        return LAContext()
    }
}
