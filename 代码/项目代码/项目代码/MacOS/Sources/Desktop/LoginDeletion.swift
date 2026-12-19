//
//  LoginDeletion.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

struct LoginDeletion: View {

    let server: ServerProfile
    let username: String
    @Environment(\.dismiss) private var dismiss
    @State private var account = ""
    @State private var credential = ""
    @State private var otp = ""
    @State private var recovering = false
    @State private var ticket: IMClient.Deletion?
    @State private var busy = false
    @State private var notice: String?
    @State private var confirmCancel = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("accountDeletion").font(.title3.bold())
                Spacer()
                if busy {
                    ProgressView().controlSize(.small)
                }
                Button("done") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }
            .padding(16)
            Divider()
            Form {
                Section {
                    LabeledContent("settingsServerAddress",
                                   value: server.origin)
                    TextField("username",
                              text: $account)
                        .onChange(of: account) {
                            ticket = nil
                            notice = nil
                            credential = ""
                            otp = ""
                        }
                    Button("reload") {
                        perform { client in
                            ticket = try await client.deletion(username: name)
                            if ticket == nil {
                                notice = "deletionEmpty"
                            }
                        }
                    }
                    .disabled(name.isEmpty)
                } footer: {
                    Text("deletionHelp")
                }
                if let notice {
                    Notice(key: notice)
                }
                if let ticket {
                    status(ticket)
                    if !ticket.final {
                        verification(ticket)
                    }
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 530,
               height: 526)
        .disabled(busy)
        .interactiveDismissDisabled(busy)
        .onAppear {
            account = username
        }
    }

    private var name: String {
        return account.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func status(_ ticket: IMClient.Deletion) -> some View {
        return Section {
            Text(LocalizedStringKey("deletionState_" + ticket.status)).font(.headline)
            Text(verbatim: ticket.deletionId ?? ticket.requestId)
                .textSelection(.enabled)
                .foregroundStyle(.secondary)
            if let until = ticket.cancelUntil, ticket.status == "requested" {
                LabeledContent {
                    Text(until,
                         format: .dateTime.year().month().day().hour().minute().second())
                } label: {
                    Text("deletionDeadline",
                         tableName: "Desktop")
                }
            }
            if ticket.awaitingCancellation {
                Text("deletionCancelHelp").foregroundStyle(.secondary)
            }
        }
    }

    private func verification(_ ticket: IMClient.Deletion) -> some View {
        return Section {
            if ticket.deletionId != nil {
                Toggle("recoveryCode",
                       isOn: $recovering)
                    .onChange(of: recovering) {
                        credential = ""
                        otp = ""
                    }
            }
            SecureField(LocalizedStringKey(recovering ? "recoveryCode" : "currentPassword"),
                        text: $credential)
            if !recovering {
                SecureField("authOTP",
                            text: $otp)
            }
            VStack(alignment: .leading,
                   spacing: 10) {
                if !recovering {
                    Button("deletionCheck") {
                        perform { client in
                            self.ticket = try await client.verifyDeletion(ticket,
                                                                          password: credential)
                        }
                    }
                    if ticket.status == "pending" {
                        Button("deletionRetry") {
                            perform { client in
                                self.ticket = try await client.verifyDeletion(ticket,
                                                                              password: credential,
                                                                              submit: true)
                            }
                        }
                    }
                }
                if ticket.deletionId != nil {
                    Button("deletionQuery") {
                        verify(ticket,
                               cancel: false)
                    }
                }
                if ticket.cancellable {
                    Button("deletionCancel") {
                        confirmCancel = true
                    }
                    .confirmationDialog("deletionCancel",
                                        isPresented: $confirmCancel,
                                        titleVisibility: .visible) {
                        Button("deletionCancel") {
                            verify(ticket,
                                   cancel: true)
                        }
                    } message: {
                        Text("deletionProofHelp")
                    }
                }
            }
            .disabled(credential.isEmpty)
        } footer: {
            VStack(alignment: .leading,
                   spacing: 6) {
                Text("deletionOriginalHelp")
                Text("deletionProofHelp")
            }
        }
    }

    private func verify(
        _ ticket: IMClient.Deletion,
        cancel: Bool
    ) {
        perform { client in
            self.ticket = try await client.deletionRights(ticket,
                                                          credential: credential,
                                                          recoveryCode: recovering,
                                                          otp: otp,
                                                          cancel: cancel)
        }
    }

    private func perform(_ action: @escaping @MainActor (IMClient) async throws -> Void) {
        guard !busy else {
            return
        }
        busy = true
        notice = nil
        Task {
            defer {
                busy = false
                credential = ""
                otp = ""
            }
            do {
                let client = try await server.connect()
                _ = try await client.bootstrap()
                do {
                    try await action(client)
                } catch {
                    ticket = try await client.deletion(username: name)
                    throw error
                }
            } catch let error as IMClientError {
                switch error.code {
                case "ACCOUNT_DELETION_NOT_FOUND":
                    notice = "deletionEmpty"
                case "DATA_RIGHTS_REJECTED", "INVALID_ACCOUNT_RECEIPT", "INVALID_DATA_RIGHTS_PROOF":
                    notice = "deletionReceiptInvalid"
                case "DELETION_VERSION_CHANGED", "DELETION_CHECK_REQUIRED":
                    notice = "deletionPending"
                default:
                    notice = DesktopError.key(error)
                }
            } catch {
                notice = "deletionPending"
            }
        }
    }
}
