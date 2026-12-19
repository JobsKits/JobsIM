//
//  DeletionSettings.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

struct DeletionSettings: View {

    let session: ChatSession
    let task: DesktopSettings.Run
    let signedOut: (String?) -> Void
    @State private var password = ""
    @State private var otp = ""
    @State private var confirming = false
    @State private var previous: IMClient.Deletion?

    var body: some View {
        Section {
            Text("deletionHelp").foregroundStyle(.secondary)
            SecureField("currentPassword",
                        text: $password)
            SecureField("authOTP",
                        text: $otp)
            Button(LocalizedStringKey(previous == nil ? "deletionRequest" : "deletionRetry"),
                   role: .destructive) {
                confirming = true
            }
            .disabled(password.isEmpty)
            .confirmationDialog("accountDeletion",
                                isPresented: $confirming,
                                titleVisibility: .visible) {
                Button("deletionRequest",
                       role: .destructive) {
                    submit()
                }
            } message: {
                Text(verbatim: "@" + session.user.username)
                Text("deletionHelp")
            }
        } header: {
            Text("accountDeletion")
        }
    }

    private func submit() {
        task {
            defer {
                password = ""
                otp = ""
            }
            let original = try await session.client.prepareDeletion()
            previous = original
            let confirmed = try await session.client.verifyDeletion(original,
                                                                     password: password,
                                                                     otp: otp,
                                                                     submit: true)
            do {
                try await session.client.forgetPassword(for: session.user,
                                                        removeUsername: true)
                signedOut("deletionState_" + confirmed.status)
            } catch {
                signedOut("deletionCleanupPending")
            }
        }
    }
}
