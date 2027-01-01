//
//  ReportSettings.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

struct ReportSettings: View {

    let session: ChatSession
    let task: DesktopSettings.Run
    @State private var items: [IMClient.Report]?
    @State private var contact = ""
    @State private var reason = ""
    @State private var confirm = false
    @State private var requestID = IMClient.nonce()
    @State private var submitted = false

    var body: some View {
        Section {
            if !session.contacts.isEmpty {
                Picker("reportUser",
                       selection: $contact) {
                    Text(verbatim: "—").tag("")
                    ForEach(session.contacts) { user in
                        Text(verbatim: "\(user.name) · @\(user.username)").tag(user.id)
                    }
                }
                .onChange(of: contact) {
                    requestID = IMClient.nonce()
                }
                TextField("reportReason",
                          text: $reason,
                          axis: .vertical)
                    .lineLimit(2...5)
                    .onChange(of: reason) {
                        requestID = IMClient.nonce()
                    }
                Button("report") {
                    confirm = true
                }
                .disabled(contact.isEmpty || reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          reason.unicodeScalars.count > 1000)
                .confirmationDialog("report",
                                    isPresented: $confirm,
                                    titleVisibility: .visible) {
                    Button("report",
                           role: .destructive) {
                        task {
                            let item = try await session.client.report(contact: contact,
                                                                       reason: reason,
                                                                       requestID: requestID)
                            items = [item] + (items ?? []).filter { $0.id != item.id }
                            contact = ""
                            reason = ""
                            submitted = true
                        }
                    }
                } message: {
                    Text(verbatim: reason)
                }
            }
            if submitted {
                Text("reportSubmitted").foregroundStyle(.secondary)
            }
            Button("reload") {
                load()
            }
        }
        .onAppear {
            load()
        }
        if let items {
            Section("myReports") {
                if items.isEmpty {
                    Text("empty").foregroundStyle(.secondary)
                }
                ForEach(items) { item in
                    VStack(alignment: .leading,
                           spacing: 5) {
                        HStack {
                            let kind = ["user": "reportUser", "conversation": "reportConversation", "message": "reportMessage"]
                            Text(LocalizedStringKey(kind[item.targetType] ?? "report"))
                            Text(item.createdAt,
                                 format: .dateTime.year().month().day().hour().minute()).foregroundStyle(.secondary)
                            Spacer()
                            Text(LocalizedStringKey(item.state)).foregroundStyle(.tint)
                        }
                        Text(verbatim: item.targetId).font(.caption).foregroundStyle(.secondary)
                        Text(verbatim: item.reason).textSelection(.enabled)
                    }
                }
            }
        }
    }

    private func load() {
        task {
            items = try await session.client.reports()
        }
    }
}
