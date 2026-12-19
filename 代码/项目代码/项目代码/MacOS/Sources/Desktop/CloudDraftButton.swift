//
//  CloudDraftButton.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

struct CloudDraftButton: View {

    let session: ChatSession
    let room: IMConversation
    @State private var available = false
    @State private var showing = false
    @State private var current: IMClient.CloudDraft?
    @State private var busy = false
    @State private var pending = false
    @State private var issue: String?
    @State private var confirmation: Action?

    private enum Action: String,
                         Identifiable {

        case save = "saveCloudDraft"
        case load = "loadCloudDraft"
        case recover = "recoverCloudDraft"
        case clear = "clearCloudDraft"

        var id: String {
            return rawValue
        }
    }

    private var local: String {
        return session.drafts[room.id] ?? ""
    }

    var body: some View {
        Button {
            current = nil
            showing = true
            reload()
        } label: {
            Image(systemName: "icloud")
                .font(.title2)
                .frame(height: 34)
        }
        .buttonStyle(.plain)
        .help("cloudDraft")
        .accessibilityLabel("cloudDraft")
        .disabled(!available)
        .task {
            available = await session.client.instance?.features["cloud_drafts"] == true
        }
        .sheet(isPresented: $showing) {
            VStack(alignment: .leading,
                   spacing: 16) {
                HStack {
                    Label("cloudDraft",
                          systemImage: "icloud").font(.headline)
                    Spacer()
                    if busy {
                        ProgressView().controlSize(.small)
                    }
                    Button("reload") {
                        reload()
                    }
                    Button("done") {
                        showing = false
                    }
                    .keyboardShortcut(.cancelAction)
                }
                Text("cloudDraftHelp").foregroundStyle(.secondary)
                if let issue {
                    Notice(key: issue)
                }
                if pending {
                    Button("retryOriginalState") {
                        perform {
                            current = try await session.client.finishDraft(room.id)
                        }
                    }
                }
                if let current {
                    options(current)
                }
            }
            .padding(20)
            .frame(width: 460)
            .disabled(busy)
            .interactiveDismissDisabled(busy)
            .confirmationDialog("cloudDraft",
                                isPresented: Binding(get: {
                                    return confirmation != nil
                                }, set: { presented in
                                    if !presented {
                                        confirmation = nil
                                    }
                                }),
                                titleVisibility: .visible,
                                presenting: confirmation) { action in
                Button(LocalizedStringKey(action.rawValue),
                       role: action == .clear ? .destructive : nil) {
                    apply(action)
                }
            } message: { _ in
                Text("cloudDraftHelp")
            }
        }
    }

    @ViewBuilder
    private func options(_ draft: IMClient.CloudDraft) -> some View {
        ScrollView {
            if let text = draft.ownedText, !text.isEmpty {
                Text(verbatim: text)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity,
                           alignment: .leading)
            } else {
                Text("empty").foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity,
               minHeight: 72,
               maxHeight: 150)
        .background(.quaternary,
                    in: .rect(cornerRadius: 10))
        if draft.replyState != "none" {
            Text("draftReplyUnavailable").foregroundStyle(.secondary)
        }
        if draft.ownedText?.isEmpty == false {
            Button("loadCloudDraft") {
                confirmation = .load
            }
        }
        if draft.recovery != nil {
            Button("recoverCloudDraft") {
                confirmation = .recover
            }
        }
        HStack {
            Button("saveCloudDraft") {
                confirmation = .save
            }
            .disabled(!draft.writable || local.isEmpty || local.utf8.count > 16_384)
            Button("clearCloudDraft",
                   role: .destructive) {
                confirmation = .clear
            }
            .disabled(draft.ownedText == nil && draft.replyState == "none")
        }
        .disabled(pending || draft.pendingOperationId != nil)
    }

    private func reload() {
        perform {
            current = try await session.client.cloudDraft(room.id)
        }
    }

    private func apply(_ action: Action) {
        guard let expected = current else {
            return
        }
        perform {
            switch action {
            case .save, .clear:
                current = try await session.client.writeDraft(expected,
                                                              text: action == .save ? local : nil)
            case .load, .recover:
                let latest = try await session.client.cloudDraft(room.id)
                guard session.currentRoom?.id == room.id,
                      session.currentRoom?.membershipGeneration == room.membershipGeneration,
                      expected.version == latest.version,
                      action != .recover || expected.recovery?.operationId == latest.recovery?.operationId,
                      let text = action == .recover ? latest.recovery?.ownedText : latest.ownedText,
                      !text.isEmpty else {
                    throw IMClientError("DRAFT_VERSION_CONFLICT")
                }
                session.drafts[room.id] = text
                showing = false
            }
        }
    }

    private func perform(_ operation: @escaping @MainActor () async throws -> Void) {
        guard !busy else {
            return
        }
        busy = true
        issue = nil
        Task {
            do {
                try await operation()
            } catch let error as IMClientError where error.code == "DRAFT_OPERATION_RETIRED" {
                issue = "draftRetired"
            } catch let error as IMClientError where error.code == "DRAFT_VERSION_CONFLICT" {
                issue = "draftConflict"
            } catch {
                issue = session.failure(error)
            }
            pending = await session.client.draftRequests[room.id] != nil
            busy = false
        }
    }
}
