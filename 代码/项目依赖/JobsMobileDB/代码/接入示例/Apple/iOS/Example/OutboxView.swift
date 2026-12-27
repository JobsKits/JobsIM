//
//  OutboxView.swift
//  JobsMobileDBExample
//
//  Created by Jobs on 2026年12月15日，星期二.
//

import SwiftUI

struct OutboxView: View {

    @State private var message: (token: String, pending: Bool)?
    @State private var work: String? = "load"
    @State private var failed = false
    @State private var reopened = false
    @Environment(\.colorScheme) private var colorScheme

    private var accent: Color {
        if colorScheme == .dark {
            return Color(red: 0.4,
                         green: 0.8,
                         blue: 1)
        }
        return .indigo
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let message {
                        Label(message.pending ? "Pending" : "Sent",
                              systemImage: message.pending ? "clock" : "checkmark.circle.fill")
                            .font(.headline)
                            .accessibilityIdentifier(message.pending ? "pending" : "sent")
                        Text(message.token)
                            .font(.footnote.monospaced())
                            .textSelection(.enabled)
                            .accessibilityIdentifier("token")
                    } else if work == nil && !failed {
                        Label("No messages",
                              systemImage: "tray")
                    }
                    if work != nil {
                        ProgressView()
                    } else if reopened {
                        Label("Reopened and verified",
                              systemImage: "checkmark.circle")
                            .accessibilityIdentifier("reopened")
                    } else if failed {
                        Text("Could not verify. Reopen the database.")
                    }
                } header: {
                    Text("Outbox").foregroundStyle(.primary)
                }
                Section {
                    Button("Write offline") {
                        work = "send"
                    }
                    .disabled(message?.pending == true || failed)
                    .accessibilityIdentifier("send")
                    Button("Reopen database") {
                        work = "read"
                    }
                    .accessibilityIdentifier("read")
                    Button("Confirm twice") {
                        work = "ack"
                    }
                    .disabled(message?.pending != true || failed)
                    .accessibilityIdentifier("ack")
                } footer: {
                    Text("Write a sample, reopen the app and confirm twice. The message ID stays the same.")
                        .foregroundStyle(.primary)
                }
                .disabled(work != nil)
            }
            .tint(accent)
            .navigationTitle("JobsMobileDB")
            .task(id: work) {
                guard let action = work else {
                    return
                }
                reopened = false
                do {
                    if action == "send" {
                        try await Outbox.write("send",
                                               token: UUID().uuidString)
                    } else if action == "ack",
                              let message {
                        try await Outbox.write("ack",
                                               token: message.token)
                    }
                    let stored = try await Outbox.read()
                    if action == "read",
                       !failed,
                       stored?.token != message?.token || stored?.pending != message?.pending {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                    message = stored
                    reopened = action == "read"
                    failed = false
                } catch {
                    failed = true
                }
                work = nil
            }
        }
    }
}
