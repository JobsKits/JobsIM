//
//  Workspace.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import SwiftUI

struct Workspace: View {

    @Bindable var session: ChatSession
    @Environment(\.scenePhase) private var phase
    let account: DesktopAccounts.Entry
    let accounts: DesktopAccounts
    let signedOut: (String?) -> Void
    @State private var addingAccount = false
    @State private var loginNotice: String?
    @State private var search = ""
    @State private var people = false
    @State private var newChat = false
    @State private var settings = false
    @State private var reminders = DesktopReminders()
    @AppStorage("fontScale") private var fontScale = 0
    @State private var confirmLogout = false
    @State private var leaving = false
    @State private var busy = false

    @State private var showBinding = false
    @State private var bindingChannels: [String] = []

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 284)
                .background(.regularMaterial)
            Divider()
            if let room = session.currentRoom {
                ConversationView(session: session,
                                 room: room)
                    .id([room.id, room.membershipGeneration])
            } else {
                VStack(spacing: 18) {
                    BrandMark()
                        .frame(width: 72,
                               height: 72)
                    Text("about")
                        .foregroundStyle(.secondary)
                    Button("newChat") {
                        newChat = true
                    }
                    .controlSize(.large)
                }
                .frame(maxWidth: .infinity,
                       maxHeight: .infinity)
            }
        }
        .disabled(leaving || accounts.switching)
        .font(.system(size: 13 + CGFloat(fontScale)))
        .alert("bindSuccess",
               isPresented: Binding(get: {
                   return !session.registrationChannels.isEmpty
               }, set: { visible in
                   if !visible {
                       session.registrationChannels = []
                   }
               }),
               presenting: session.registrationChannels) { channels in
            Button("bindContinue") {
                bindingChannels = channels
                showBinding = true
            }
            Button("bindLater",
                   role: .cancel) {}
        } message: { _ in
            Text("bindOffer")
        }
        .sheet(isPresented: $showBinding) {
            IdentityBinding(client: session.client, channels: bindingChannels)
        }
        .sheet(isPresented: $addingAccount) {
            SignIn(notice: $loginNotice,
                   accounts: accounts,
                   source: account) {
                addingAccount = false
            }
            .frame(width: 435,
                   height: 485)
            .interactiveDismissDisabled()
        }
        .sheet(isPresented: $settings) {
            DesktopSettings(session: session,
                            reminders: reminders) { notice in
                settings = false
                leave(notice: notice)
            }
        }
        .sheet(isPresented: $newChat) {
            NewConversation(session: session) { room in
                show(room)
                newChat = false
            }
        }
        .confirmationDialog("logout",
                            isPresented: $confirmLogout,
                            titleVisibility: .visible) {
            Button("logout",
                   role: .destructive) {
                leave()
            }
            Button("cancel",
                   role: .cancel) {}
        } message: {
            if !session.outbox.isEmpty || session.drafts.values.contains(where: { !$0.isEmpty }) {
                Text("logoutDiscard",
                     tableName: "Desktop")
            } else {
                Text("logoutConfirmCurrent")
            }
        }
        .alert("error",
               isPresented: Binding(get: {
                   session.alert != nil
               }, set: { shown in
                   if !shown {
                       session.alert = nil
                   }
               })) {
            Button("done") {}
        } message: {
            DesktopError.message(session.alert ?? "error")
        }
        .task {
            if let instance = await session.client.instance, !Task.isCancelled,
               accounts.current?.id == account.id, session.available {
                reminders.configure(instance: instance,
                                    user: session.user)
                session.incoming = reminders.show
                await session.poll()
            }
        }
        .onChange(of: session.expired) {
            if session.expired {
                leave(expired: true)
            }
        }
        .onChange(of: phase,
                  initial: true) {
            session.setForeground(phase == .active)
        }
        .onDisappear {
            session.incoming = nil
            reminders.stop()
            session.setForeground(false)
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                HStack {
                    AccountSwitcher(account: account,
                                    accounts: accounts,
                                    add: {
                                        loginNotice = nil
                                        addingAccount = true
                                    },
                                    logout: {
                                        confirmLogout = true
                                    })
                        .disabled(busy)
                    Button {
                        newChat = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.title2)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut("n",
                                      modifiers: .command)
                    .help("newChat")
                    .accessibilityLabel("newChat")
                }
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("search",
                              text: $search)
                        .textFieldStyle(.plain)
                    if !search.isEmpty {
                        Button {
                            search = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("authClearInput")
                    }
                }
                .padding(9)
                .background(.primary.opacity(0.06),
                            in: .rect(cornerRadius: 9))
                Picker("all",
                       selection: $people) {
                    Text("messages").tag(false)
                    Text("contacts").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .onChange(of: people) {
                    search = ""
                    if people {
                        Task {
                            await session.refreshContacts()
                        }
                    }
                }
            }
            .padding(16)
            Divider()
            if people {
                directory
            } else {
                inbox
            }
            Divider()
            HStack(spacing: 10) {
                Circle()
                    .fill(session.connectionError != nil ? .orange : session.didConnect ? .green : .secondary)
                    .frame(width: 8,
                           height: 8)
                DesktopError.message(status)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer()
                Button {
                    settings = true
                } label: {
                    Label("settings",
                          systemImage: "gearshape")
                }
                .keyboardShortcut(",",
                                  modifiers: .command)
                .help("settings")
                .accessibilityLabel("settings")
                Button {
                    Task {
                        await session.sync()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(session.refreshing)
                .help("reload")
                .accessibilityLabel("reload")
                .keyboardShortcut("r",
                                  modifiers: .command)
                Button {
                    confirmLogout = true
                } label: {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                }
                .help("logout")
                .accessibilityLabel("logout")
            }
            .padding(14)
            .buttonStyle(.borderless)
        }
    }

    private var status: String {
        if let problem = session.connectionError {
            return problem
        }
        return session.didConnect ? "connected" : "chatConnecting"
    }

    private var inbox: some View {
        let entries = session.rooms.filter {
            search.isEmpty || $0.title.localizedCaseInsensitiveContains(search)
        }
        return List(entries) { room in
            let selected = room.id == session.selection
            Button {
                session.selection = room.id
            } label: {
                conversationRow(room)
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .background(selected ? Color.jobsBlue.opacity(0.17) : Color.clear,
                                in: .rect(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 2,
                                     leading: 10,
                                     bottom: 2,
                                     trailing: 10))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .overlay {
            if entries.isEmpty && session.didConnect {
                Text("empty")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func conversationRow(_ room: IMConversation) -> some View {
        HStack(spacing: 10) {
            PersonIcon(name: room.title,
                       group: room.kind == "group")
            VStack(alignment: .leading,
                   spacing: 5) {
                HStack {
                    room.displayTitle
                        .fontWeight(.semibold)
                    Spacer()
                    if let date = session.messages[room.id]?.last?.createdAt ?? room.updatedAt {
                        Text(date,
                             format: Calendar.current.isDateInToday(date) ? .dateTime.hour().minute() : .dateTime.month().day())
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                preview(room)
                    .foregroundStyle(.secondary)
                    .font(.callout)
            }
            .lineLimit(1)
        }
    }

    @ViewBuilder
    private func preview(_ room: IMConversation) -> some View {
        if let text = session.drafts[room.id], !text.isEmpty {
            HStack(spacing: 3) {
                Text("conversationListDraftPrefix")
                    .foregroundStyle(.orange)
                Text(verbatim: text)
            }
        } else if room.id == session.selection, let message = session.messages[room.id]?.last {
            message.summary
        } else {
            Text(LocalizedStringKey(room.kind == "group" ? "groupChats" : "contactsOpenChat"))
        }
    }

    private var directory: some View {
        let filtered = session.contacts.filter(matches)
        let starred = filtered.filter { session.starred.contains($0.id) }
        return List {
            if let error = session.directoryError {
                Notice(key: error)
            }
            if !session.requests.isEmpty {
                Section("requests") {
                    ForEach(session.requests) { request in
                        VStack(alignment: .leading) {
                            Text(verbatim: request.user.name)
                            HStack {
                                Button("accept") {
                                    answer(request,
                                           accept: true)
                                }
                                Button("reject") {
                                    answer(request,
                                           accept: false)
                                }
                            }
                        }
                        .padding(.vertical, 5)
                    }
                }
            }
            if !starred.isEmpty {
                Section("starredFriends") {
                    ForEach(starred) { friend in
                        contactRow(friend)
                    }
                }
            }
            Section("contacts") {
                ForEach(filtered.filter { !session.starred.contains($0.id) }) { friend in
                    contactRow(friend)
                }
                Button("addFriend") {
                    newChat = true
                }
                .buttonStyle(.link)
            }
        }
        .disabled(busy)
        .scrollContentBackground(.hidden)
    }

    private func contactRow(_ friend: IMUser) -> some View {
        HStack {
            Button {
                perform {
                    let room = try await session.client.direct(userID: friend.id)
                    show(room)
                }
            } label: {
                HStack {
                    PersonIcon(name: friend.name,
                               size: 34)
                        .overlay(alignment: .bottomTrailing) {
                            if let online = session.presence[friend.id] {
                                let title = LocalizedStringKey(online ? "presenceOnline" : "presenceOffline")
                                Circle().fill(online ? Color.green : Color.secondary)
                                    .stroke(.background,
                                            lineWidth: 2)
                                    .frame(width: 11,
                                           height: 11)
                                    .help(title)
                                    .accessibilityLabel(Text(title))
                            }
                        }
                    VStack(alignment: .leading) {
                        HStack {
                            Text(verbatim: friend.name)
                            if let online = session.presence[friend.id] {
                                Text(LocalizedStringKey(online ? "presenceOnline" : "presenceOffline"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .layoutPriority(1)
                            }
                        }
                        Text(verbatim: "@" + friend.username)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .lineLimit(1)
                    Spacer()
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            ContactActions(session: session,
                           userID: friend.id,
                           name: friend.name)
        }
    }

    private func matches(_ friend: IMUser) -> Bool {
        return search.isEmpty || friend.name.localizedCaseInsensitiveContains(search) ||
            friend.username.localizedCaseInsensitiveContains(search)
    }

    private func answer(
        _ request: IMContactRequest,
        accept: Bool
    ) {
        perform {
            try await session.client.respond(requestID: request.id,
                                             accept: accept)
            await session.refreshContacts()
        }
    }

    private func perform(_ action: @escaping @MainActor () async throws -> Void) {
        busy = true
        Task {
            defer {
                busy = false
            }
            do {
                try await action()
            } catch {
                session.alert = session.failure(error)
            }
        }
    }

    private func show(_ room: IMConversation) {
        people = false
        search = ""
        session.open(room)
    }

    private func leave(
        expired: Bool = false,
        notice: String? = nil
    ) {
        guard !leaving else {
            return
        }
        leaving = true
        addingAccount = false
        reminders.stop()
        Task {
            let problem = await session.signOut()
            signedOut(notice ?? (expired ? "deviceRevokeRequiresSignIn" : problem))
        }
    }
}
