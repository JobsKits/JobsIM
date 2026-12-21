//
//  ProfileSettings.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

struct ProfileSettings: View {

    let session: ChatSession
    let task: DesktopSettings.Run
    @State private var original: IMClient.Profile?
    @State private var fields: [String: String] = [:]
    @State private var details: IMClient.ContactDetails?
    @State private var email = ""
    @State private var phone = ""
    @State private var removing: (kind: String, value: String)?
    @State private var saved = false

    private var changes: [String: String] {
        return fields.filter { original?.fields[$0.key] != $0.value }
    }

    private var valid: Bool {
        guard let name = fields["displayName"],
              !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              name.unicodeScalars.count <= 64,
              fields["signature", default: ""].unicodeScalars.count <= 200,
              fields["address", default: ""].unicodeScalars.count <= 200 else {
            return false
        }
        let date = fields["birthday", default: ""]
        if date.isEmpty {
            return true
        }
        let style = Date.ISO8601FormatStyle().year().month().day()
        return date >= "1900-01-01" && date <= Date.now.formatted(style) &&
            (try? style.parse(date).formatted(style)) == date
    }

    var body: some View {
        Section {
            LabeledContent("username",
                           value: session.user.username)
            LabeledContent("profileUID",
                           value: session.user.id)
            if let date = original?.createdAt {
                LabeledContent("profileRegisteredAt",
                               value: date.formatted())
            }
        }
        .textSelection(.enabled)
        .onAppear {
            load()
        }
        if original != nil {
            Section("profileDetailsSection") {
                TextField("profileNickname",
                          text: field("displayName"))
                TextField("profileSignature",
                          text: field("signature"),
                          axis: .vertical).lineLimit(1...4)
                TextField("profileBirthday",
                          text: field("birthday"),
                          prompt: Text(verbatim: "YYYY-MM-DD"))
                TextField("profileAddress",
                          text: field("address"))
                HStack {
                    if saved && changes.isEmpty {
                        Label("profileUpdated",
                              systemImage: "checkmark.circle")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("cancel") {
                        fields = original?.fields ?? [:]
                    }
                    .disabled(changes.isEmpty)
                    Button("save") {
                        task {
                            var update = changes
                            if let address = update["address"] {
                                update["address"] = address.trimmingCharacters(in: .whitespacesAndNewlines)
                            }
                            let profile = try await session.client.profile(changes: update)
                            apply(profile)
                            saved = true
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!valid || changes.isEmpty)
                }
            }
        }
        if let details {
            Section("profileContactSection") {
                contacts(details.emails,
                         emailKind: true,
                         input: $email)
                contacts(details.phones,
                         emailKind: false,
                         input: $phone)
            }
            .confirmationDialog("deleteAction",
                                isPresented: Binding(get: {
                                    return removing != nil
                                }, set: { shown in
                                    if !shown {
                                        removing = nil
                                    }
                                }),
                                presenting: removing) { item in
                Button("deleteAction",
                       role: .destructive) {
                    task {
                        self.details = try await session.client.contactDetails(kind: item.kind,
                                                                               value: item.value,
                                                                               removing: true)
                    }
                }
            } message: { item in
                Text(verbatim: item.value)
            }
        }
        Button("reload") {
            load()
        }
        .disabled(!changes.isEmpty)
    }

    private func field(_ key: String) -> Binding<String> {
        return Binding(get: {
            return fields[key] ?? ""
        }, set: { value in
            fields[key] = value
        })
    }

    private func contacts(
        _ items: [String],
        emailKind: Bool,
        input: Binding<String>
    ) -> some View {
        let kind = emailKind ? "email" : "phone"
        return Group {
            ForEach(items,
                    id: \.self) { value in
                HStack {
                    Text(verbatim: value).textSelection(.enabled)
                    Spacer()
                    Button("deleteAction",
                           role: .destructive) {
                        removing = (kind, value)
                    }
                }
            }
            HStack {
                TextField(LocalizedStringKey(emailKind ? "profileEmail" : "profilePhone"),
                          text: input)
                Button(LocalizedStringKey(emailKind ? "profileAddEmail" : "profileAddPhone")) {
                    task {
                        details = try await session.client.contactDetails(kind: kind,
                                                                         value: input.wrappedValue)
                        input.wrappedValue = ""
                    }
                }
                .disabled(input.wrappedValue.isEmpty || items.count >= 20)
            }
        }
    }

    private func load() {
        task {
            saved = false
            apply(try await session.client.profile())
            details = try await session.client.contactDetails()
        }
    }

    private func apply(_ profile: IMClient.Profile) {
        original = profile
        fields = profile.fields
        session.user = IMUser(id: profile.id,
                              username: profile.username,
                              displayName: profile.displayName)
    }
}
