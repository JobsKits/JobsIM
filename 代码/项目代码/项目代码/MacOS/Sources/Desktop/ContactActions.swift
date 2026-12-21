//
//  ContactActions.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

struct ContactActions: View {

    let session: ChatSession
    let userID: String
    let name: String
    @State private var showing = false

    var body: some View {
        Button {
            showing = true
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.title3)
                .frame(width: 24,
                       height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("chatSettings")
        .accessibilityLabel("chatSettings")
        .accessibilityValue(Text(verbatim: name))
        .sheet(isPresented: $showing) {
            ContactSettings(session: session,
                            userID: userID,
                            name: name)
        }
    }
}

private struct ContactSettings: View {

    let session: ChatSession
    let userID: String
    let name: String
    @Environment(\.dismiss) private var dismiss
    @State private var relationship: IMClient.ContactRelationship?
    @State private var busy = false
    @State private var removing = false
    @State private var failure: String?

    var body: some View {
        VStack(alignment: .leading,
               spacing: 18) {
            HStack {
                Text("chatSettings")
                    .font(.title2.bold())
                Spacer()
                if busy {
                    ProgressView()
                        .controlSize(.small)
                }
                Button("done") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }
            HStack(spacing: 10) {
                PersonIcon(name: name,
                           size: 44)
                VStack(alignment: .leading) {
                    Text(verbatim: name)
                        .font(.headline)
                        .lineLimit(2)
                    if let user = session.contacts.first(where: { $0.id == userID }) {
                        Text(verbatim: "@" + user.username)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Divider()
            if let failure {
                Notice(key: failure)
            }
            if let relationship {
                controls(relationship)
            }
            Button("reload") {
                Task {
                    await refresh()
                }
            }
            .buttonStyle(.link)
        }
        .controlSize(.large)
        .padding(24)
        .frame(width: 400)
        .disabled(busy)
        .interactiveDismissDisabled(busy)
        .task {
            await refresh()
        }
        .confirmationDialog("removeContact",
                            isPresented: $removing,
                            titleVisibility: .visible) {
            Button("removeContact",
                   role: .destructive) {
                Task {
                    await remove()
                }
            }
            Button("cancel",
                   role: .cancel) {}
        } message: {
            Text("removeContactWarning")
        }
    }

    @ViewBuilder
    private func controls(_ state: IMClient.ContactRelationship) -> some View {
        if state.friend && session.contacts.contains(where: { $0.id == userID }) {
            let starred = session.starred.contains(userID)
            Button {
                dismiss()
                session.setStarred(!starred,
                                   userID: userID)
            } label: {
                Label(LocalizedStringKey(starred ? "unstarContact" : "starContact"),
                      systemImage: starred ? "star.fill" : "star")
                    .frame(maxWidth: .infinity)
            }
        }
        if state.blockedByMe {
            Text("blockedMessage")
                .foregroundStyle(.secondary)
        }
        Button {
            Task {
                await refresh(blocked: !state.blockedByMe)
            }
        } label: {
            Label(LocalizedStringKey(state.blockedByMe ? "unblock" : "block"),
                  systemImage: state.blockedByMe ? "person.crop.circle.badge.checkmark" : "nosign")
                .frame(maxWidth: .infinity)
        }
        if state.friend && !state.blockedByMe {
            Button(role: .destructive) {
                removing = true
            } label: {
                Label("removeContact",
                      systemImage: "person.crop.circle.badge.minus")
                    .frame(maxWidth: .infinity)
            }
        }
    }

    // 只有打开具体联系人的设置时才查服务端关系，避免联系人列表轮询逐人发请求。
    private func refresh(blocked: Bool? = nil) async {
        guard !busy else {
            return
        }
        busy = true
        failure = nil
        defer {
            busy = false
        }
        do {
            if let blocked {
                try await session.client.setBlocked(blocked,
                                                    userID: userID)
                await session.sync()
            }
            relationship = try await session.client.relationship(userID: userID)
        } catch {
            relationship = nil
            failure = session.failure(error)
        }
    }

    private func remove() async {
        busy = true
        defer {
            busy = false
        }
        do {
            try await session.removeContact(userID: userID)
            dismiss()
        } catch {
            failure = session.failure(error)
        }
    }
}
