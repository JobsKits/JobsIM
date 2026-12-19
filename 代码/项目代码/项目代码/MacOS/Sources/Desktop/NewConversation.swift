//
//  NewConversation.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import SwiftUI

struct NewConversation: View {

    let session: ChatSession
    let open: (IMConversation) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var isGroup = false
    @State private var query = ""
    @State private var results: [IMUser] = []
    @State private var selected: Set<String> = []
    @State private var groupRequestID = IMClient.nonce()
    @State private var requested: Set<String> = []
    @State private var problem: String?
    @State private var busy = false
    @State private var searched = false

    var body: some View {
        VStack(alignment: .leading,
               spacing: 16) {
            Text("newChat")
                .font(.title2.bold())
            Picker("newChat",
                   selection: $isGroup) {
                Text("searchPeople").tag(false)
                Text("contactsCreateGroup").tag(true)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .onChange(of: isGroup) {
                query = ""
                problem = nil
            }
            HStack {
                TextField(LocalizedStringKey(isGroup ? "displayName" : "username"),
                          text: $query)
                    .onSubmit(submit)
                    .onChange(of: query) {
                        groupRequestID = IMClient.nonce()
                        searched = false
                        results = []
                    }
                if !isGroup {
                    Button("search",
                           action: submit)
                        .disabled(trimmed.isEmpty)
                }
            }
            .controlSize(.large)
            List(isGroup ? session.contacts : results) { person in
                HStack {
                    PersonIcon(name: person.name,
                               size: 32)
                    VStack(alignment: .leading) {
                        Text(verbatim: person.name)
                        Text(verbatim: "@" + person.username)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if isGroup {
                        Toggle("member",
                               isOn: membership(person.id))
                            .labelsHidden()
                    } else {
                        if !session.contacts.contains(where: { $0.id == person.id }) {
                            Button(LocalizedStringKey(requested.contains(person.id) ? "pending" : "request")) {
                                perform {
                                    try await session.client.requestContact(userID: person.id)
                                    requested.insert(person.id)
                                }
                            }
                            .disabled(requested.contains(person.id))
                        }
                        Button("contactsOpenChat") {
                            perform {
                                open(try await session.client.direct(username: person.username))
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .overlay {
                if isGroup && session.contacts.isEmpty || !isGroup && results.isEmpty && searched {
                    Text("empty")
                        .foregroundStyle(.secondary)
                }
            }
            if let problem {
                Notice(key: problem)
            } else if isGroup && selected.count < 2 {
                Text("groupSelectionInvalid",
                     tableName: "Desktop")
                    .foregroundStyle(.secondary)
            }
            HStack {
                if busy {
                    ProgressView()
                        .controlSize(.small)
                }
                Spacer()
                Button("cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                if isGroup {
                    Button("contactsCreateGroup",
                           action: submit)
                        .disabled(trimmed.isEmpty || selected.count < 2)
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .disabled(busy)
        .padding(24)
        .frame(width: 490,
               height: 470)
        .task {
            await session.refreshContacts()
        }
    }

    private var trimmed: String {
        return query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func membership(_ id: String) -> Binding<Bool> {
        return Binding(get: {
            selected.contains(id)
        }, set: { added in
            groupRequestID = IMClient.nonce()
            if added {
                selected.insert(id)
            } else {
                selected.remove(id)
            }
        })
    }

    private func submit() {
        guard !trimmed.isEmpty, !busy else {
            return
        }
        if isGroup {
            guard selected.count >= 2 else {
                return
            }
            perform {
                open(try await session.client.group(title: trimmed,
                                                     memberIDs: selected.sorted(),
                                                     requestID: groupRequestID))
            }
        } else {
            perform {
                let found = try await session.client.users(query: trimmed)
                results = found.filter {
                    $0.id != session.user.id
                }
                searched = true
            }
        }
    }

    private func perform(_ action: @escaping @MainActor () async throws -> Void) {
        busy = true
        problem = nil
        Task {
            defer {
                busy = false
            }
            do {
                try await action()
            } catch {
                problem = session.failure(error)
            }
        }
    }
}
