//
//  ConversationView.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import SwiftUI
import UniformTypeIdentifiers

struct ConversationView: View {

    @AppStorage("fontScale") private var fontScale = 0
    let session: ChatSession
    let room: IMConversation
    @State private var search = ""
    @State private var searching = false
    @State private var choosingFile = false
    @State private var upload: URL?
    @State private var downloading = false
    @State private var saving = false
    @State private var attachment: ReceivedFile?
    @State private var name = ""
    @State private var recall: IMMessage?
    @FocusState private var writing: Bool

    private var rows: [IMMessage] {
        let messages = session.messages[room.id] ?? []
        if searching && !search.isEmpty {
            return messages.filter {
                $0.text.localizedCaseInsensitiveContains(search)
            }
        }
        return messages
    }

    private var pending: [Outgoing] {
        return session.outbox.filter {
            $0.roomID == room.id
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if let error = session.historyError {
                HStack {
                    Notice(key: error)
                    Button("retryConnection") {
                        Task {
                            await session.load(room.id)
                        }
                    }
                }
                .padding(10)
            }
            transcript
            composer
        }
        .task {
            await session.load(room.id)
        }
        .confirmationDialog("recallMessage",
                            isPresented: Binding(get: {
                                recall != nil
                            }, set: { presented in
                                if !presented {
                                    recall = nil
                                }
                            }),
                            presenting: recall) { item in
            Button("recallMessage",
                   role: .destructive) {
                Task {
                    await session.recall(item)
                }
            }
            Button("cancel",
                   role: .cancel) {}
        } message: { item in
            item.summary
        }
        .fileImporter(isPresented: $choosingFile,
                      allowedContentTypes: [.data]) { result in
            if case let .success(url) = result {
                upload = url
            }
        }
        .confirmationDialog("profileQRConfirmSend",
                            isPresented: Binding(get: {
                                upload != nil
                            }, set: { presented in
                                if !presented {
                                    upload = nil
                                }
                            }),
                            titleVisibility: .visible,
                            presenting: upload) { url in
            Button("send") {
                session.enqueue(roomID: room.id,
                                file: url)
            }
            Button("cancel",
                   role: .cancel) {}
        } message: { url in
            Text(verbatim: "\(url.lastPathComponent) → \(room.title)")
        }
        .fileExporter(isPresented: $saving,
                      document: attachment,
                      contentType: .data,
                      defaultFilename: name) { result in
            if case .failure = result {
                session.alert = "error"
            }
            attachment = nil
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            PersonIcon(name: room.title,
                       group: room.kind == "group",
                       size: 36)
            room.displayTitle
                .font(.title3.bold())
                .lineLimit(1)
            if room.kind == "group" {
                Label(String(room.memberIDs.count),
                      systemImage: "person.2")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if downloading {
                ProgressView()
                    .controlSize(.small)
            }
            if searching {
                TextField("searchChat",
                          text: $search)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 210)
            }
            Button {
                searching.toggle()
                search = ""
            } label: {
                Image(systemName: searching ? "xmark.circle" : "magnifyingglass")
            }
            .buttonStyle(.plain)
            .keyboardShortcut("f",
                              modifiers: .command)
            .help("searchChat")
            .accessibilityLabel("searchChat")
            if room.kind == "direct",
               let peer = room.memberIDs.first(where: { $0 != session.user.id }) {
                ContactActions(session: session,
                               userID: peer,
                               name: room.title)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .modifier(Surface())
    }

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 15) {
                    if session.canLoadOlder.contains(room.id) {
                        Button("loadMore") {
                            Task {
                                await session.load(room.id,
                                                   older: true)
                            }
                        }
                        .disabled(session.loadingOlder)
                    }
                    ForEach(rows) { item in
                        let mine = item.senderID == session.user.id
                        MessageBubble(message: item,
                                      mine: mine,
                                      sender: sender(for: item)) {
                            save(item)
                        }
                        .contextMenu {
                            if !item.text.isEmpty {
                                Button("profileCopyUsername") {
                                    NSPasteboard.general.copyMessage(item.text)
                                }
                            }
                            if mine && !item.recalled && Date().timeIntervalSince(item.createdAt) < 300 {
                                Button("recallMessage",
                                       role: .destructive) {
                                    recall = item
                                }
                            }
                        }
                    }
                    ForEach(pending) { item in
                        VStack(alignment: .trailing,
                               spacing: 6) {
                            Text(verbatim: item.file?.lastPathComponent ?? item.text)
                                .textSelection(.enabled)
                                .lineLimit(6)
                                .padding(12)
                                .background(Color.jobsBlue.opacity(0.12),
                                            in: .rect(cornerRadius: 14))
                            if let failure = item.failure {
                                HStack {
                                    Notice(key: failure)
                                    Button("retryOriginalMessage") {
                                        session.deliver(item)
                                    }
                                }
                            } else {
                                Text("queued")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity,
                               alignment: .trailing)
                    }
                    Color.clear.frame(height: 1).id("end")
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
            }
            .onAppear {
                proxy.scrollTo("end",
                               anchor: .bottom)
            }
            .overlay {
                if rows.isEmpty && pending.isEmpty && session.historyError == nil {
                    if session.messages[room.id] == nil {
                        ProgressView()
                    } else {
                        Text("empty")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .onChange(of: rows.last?.id) {
                if !searching && !session.loadingOlder {
                    proxy.scrollTo("end",
                                   anchor: .bottom)
                }
            }
            .onChange(of: pending.last?.id) {
                proxy.scrollTo("end",
                               anchor: .bottom)
            }
        }
    }

    private var composer: some View {
        HStack(alignment: .bottom,
               spacing: 12) {
            Button {
                choosingFile = true
            } label: {
                Image(systemName: "paperclip")
                    .font(.title2)
                    .frame(height: 34)
            }
            .help("attach")
            .accessibilityLabel("attach")
            .buttonStyle(.plain)
            CloudDraftButton(session: session,
                             room: room)
            TextField(LocalizedStringKey(room.canSend ? "messages" : "readOnly"),
                      text: Binding(get: {
                          session.drafts[room.id] ?? ""
                      }, set: { text in
                          session.drafts[room.id] = text
                      }),
                      axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 13 + CGFloat(fontScale)))
                .lineLimit(1...6)
                .padding(.vertical, 8)
                .focused($writing)
                .accessibilityIdentifier("composer")
            if byteCount > 16_384 {
                Text(verbatim: "\(byteCount) / 16384 UTF-8")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.red)
            }
            Button {
                session.enqueue(roomID: room.id)
                writing = true
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(sendable ? Color.sent : Color.secondary.opacity(0.5))
            }
            .disabled(!sendable)
            .buttonStyle(.plain)
            .keyboardShortcut(.return,
                              modifiers: .command)
            .accessibilityLabel("send")
            .help("send")
        }
        .disabled(!room.canSend)
        .padding(12)
        .modifier(Surface())
        .clipShape(.rect(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(writing ? Color.jobsBlue : .rule,
                        lineWidth: 1)
                .allowsHitTesting(false)
        }
        .padding([.horizontal, .bottom], 18)
    }

    private var byteCount: Int {
        return session.drafts[room.id]?.utf8.count ?? 0
    }

    private var sendable: Bool {
        return room.canSend && byteCount <= 16_384 &&
            !(session.drafts[room.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func sender(for message: IMMessage) -> String {
        if message.senderID == session.user.id {
            return session.user.name
        }
        return session.contacts.first(where: { $0.id == message.senderID })?.name ??
            (room.kind == "group" ? String(message.senderID.prefix(8)) : room.title)
    }

    private func save(_ item: IMMessage) {
        if let bytes = item.sealedFile,
           !item.recalled, !item.contentUnavailable {
            attachment = ReceivedFile(data: bytes)
            name = "JobsIM.bin"
            saving = true
            return
        }
        guard let id = item.attachmentID, !downloading else {
            return
        }
        downloading = true
        Task {
            defer {
                downloading = false
            }
            do {
                let data = try await session.client.download(attachmentID: id)
                guard session.selection == room.id,
                      session.currentRoom?.membershipGeneration == room.membershipGeneration else {
                    return
                }
                attachment = ReceivedFile(data: data)
                let filename = String(item.text.split(separator: "/").last ?? "")
                name = filename.isEmpty || filename.hasPrefix(".") || filename.contains(":") ? "JobsIM.bin" : filename
                saving = true
            } catch {
                session.alert = session.failure(error)
            }
        }
    }
}
