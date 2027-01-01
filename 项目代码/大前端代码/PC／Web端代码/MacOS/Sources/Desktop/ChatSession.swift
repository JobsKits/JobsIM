//
//  ChatSession.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation
import Observation

extension IMConversation {

    var canSend: Bool {
        return !readOnly && !sendAdmission.isEmpty
    }
}

struct Outgoing: Identifiable {

    let id = UUID().uuidString.lowercased()
    let roomID: String
    let text: String
    let file: URL?
    var failure: String?
}

@MainActor
@Observable
final class ChatSession: Identifiable {

    let id = UUID()
    let client: IMClient
    var user: IMUser
    var incoming: ((IMMessage) -> Void)?
    var pendingPasswordChange: String?
    var registrationChannels: [String] = []
    private(set) var rooms: [IMConversation] = []
    private(set) var contacts: [IMUser] = []
    private(set) var starred = Set<String>()
    private(set) var presence: [String: Bool] = [:]
    private(set) var requests: [IMContactRequest] = []
    private(set) var messages: [String: [IMMessage]] = [:]
    private(set) var outbox: [Outgoing] = []
    private(set) var canLoadOlder = Set<String>()
    private(set) var loadingOlder = false
    private(set) var refreshing = false
    private(set) var expired = false
    private(set) var didConnect = false
    private(set) var connectionError: String?
    private(set) var directoryError: String?
    private(set) var historyError: String?
    var drafts: [String: String] = [:]
    var selection: String? {
        didSet {
            if selection != oldValue {
                historyError = nil
            }
        }
    }
    var alert: String?
    private var active = true
    private var revision = 0
    private var fetching = Set<String>()
    private var sending = Set<String>()
    private var directoryRevision = 0
    private var starsKey: String?
    private var foreground = false
    private var heartbeat: Task<Void, Never>?
    private var presenceRevision = 0

    init(
        client: IMClient,
        user: IMUser
    ) {
        self.client = client
        self.user = user
    }

    var available: Bool {
        return active && !expired
    }

    var currentRoom: IMConversation? {
        return rooms.first {
            $0.id == selection
        }
    }

    func setForeground(_ visible: Bool) {
        guard active, foreground != visible else {
            return
        }
        let previous = heartbeat
        if foreground {
            previous?.cancel()
        }
        foreground = visible
        presenceRevision += 1
        presence.removeAll()
        heartbeat = Task { [weak self, client] in
            // 快速切换前后台时串行交接，避免迟到的下线请求覆盖新租约。
            await previous?.value
            guard visible else {
                try? await client.publishPresence(false)
                return
            }
            var retry = 2
            while !Task.isCancelled, self?.foreground == true, self?.expired == false {
                let delay: Int
                do {
                    try await client.publishPresence(true)
                    retry = 2
                    delay = 30
                } catch {
                    delay = retry
                    retry = min(retry * 2, 30)
                }
                do {
                    try await Task.sleep(for: .seconds(delay))
                } catch {
                    return
                }
            }
        }
        if visible && !contacts.isEmpty {
            Task {
                await refreshPresence()
            }
        }
    }

    private func refreshPresence() async {
        guard active, foreground else {
            return
        }
        presenceRevision += 1
        let started = presenceRevision
        let values = try? await client.presence(for: contacts.map(\.id))
        if active, foreground, started == presenceRevision {
            presence = values ?? [:]
        }
    }

    func poll() async {
        var tick = 0
        while !Task.isCancelled && active && !expired {
            await sync(includeContacts: tick % 5 == 0)
            tick += 1
            do {
                try await Task.sleep(for: .seconds(connectionError == nil ? 3 : 6))
            } catch {
                return
            }
        }
    }

    func sync(includeContacts: Bool = true) async {
        guard active, !refreshing else {
            return
        }
        refreshing = true
        defer {
            refreshing = false
        }
        let started = revision
        do {
            var fetched = try await client.conversations()
            // 目录只给最近 100 个会话。未列出的在用会话须逐个核对，不能据此判为退群。
            if fetched.count >= 100 {
                let visible = Set(fetched.map(\.id))
                for old in rooms where !visible.contains(old.id) {
                    guard old.id == selection || !(drafts[old.id] ?? "").isEmpty ||
                            outbox.contains(where: { $0.roomID == old.id }) else {
                        continue
                    }
                    do {
                        let verified = try await client.conversation(old.id)
                        fetched.append(verified)
                    } catch let error as IMClientError where error.status == 403 || error.status == 404 {
                        continue
                    }
                }
            }
            guard active, !Task.isCancelled else {
                return
            }
            didConnect = true
            connectionError = nil
            if started == revision {
                for old in rooms {
                    let next = fetched.first { $0.id == old.id }
                    if next?.membershipGeneration != old.membershipGeneration {
                        clearRoom(old.id)
                    }
                }
                rooms = fetched
                let available = Set(rooms.map(\.id))
                messages = messages.filter {
                    available.contains($0.key)
                }
                if let selected = selection, !available.contains(selected) {
                    selection = nil
                }
                if selection == nil {
                    selection = rooms.first?.id
                }
            }
        } catch {
            guard !Task.isCancelled else {
                return
            }
            presenceRevision += 1
            presence.removeAll()
            connectionError = failure(error)
            return
        }
        if let selection {
            await load(selection)
        }
        if includeContacts && !Task.isCancelled {
            await refreshContacts()
        }
    }

    func refreshContacts() async {
        directoryRevision += 1
        let started = directoryRevision
        do {
            let friends = try await client.contacts()
            let pending = try await client.pendingContacts()
            let scope = try await client.loginScope()
            guard active, started == directoryRevision else {
                return
            }
            let key = scope.contactStarsKey(userID: user.id)
            starsKey = key
            starred = Set(UserDefaults.standard.stringArray(forKey: key) ?? []).intersection(friends.map(\.id))
            contacts = friends
            requests = pending
            directoryError = nil
            await refreshPresence()
        } catch {
            if started == directoryRevision && !Task.isCancelled {
                presenceRevision += 1
                presence.removeAll()
                directoryError = failure(error)
            }
        }
    }

    func setStarred(
        _ value: Bool,
        userID: String
    ) {
        guard active, let starsKey else {
            return
        }
        if value {
            guard contacts.contains(where: { $0.id == userID }) else {
                return
            }
            starred.insert(userID)
        } else {
            starred.remove(userID)
        }
        if starred.isEmpty {
            UserDefaults.standard.removeObject(forKey: starsKey)
        } else {
            UserDefaults.standard.set(starred.sorted(),
                                      forKey: starsKey)
        }
    }

    func removeContact(userID: String) async throws {
        try await client.removeContact(userID: userID)
        setStarred(false,
                   userID: userID)
        await refreshContacts()
    }

    // 离群后再次加入时，不能沿用旧成员身份下的历史或待发送项。
    private func clearRoom(_ id: String) {
        messages[id] = nil
        drafts[id] = nil
        canLoadOlder.remove(id)
        outbox.removeAll {
            $0.roomID == id
        }
    }

    func open(_ room: IMConversation) {
        guard active else {
            return
        }
        if let old = rooms.first(where: { $0.id == room.id }),
           old.membershipGeneration != room.membershipGeneration {
            clearRoom(room.id)
        }
        revision += 1
        rooms.removeAll {
            $0.id == room.id
        }
        rooms.insert(room,
                     at: 0)
        selection = room.id
    }

    func load(
        _ roomID: String,
        older: Bool = false
    ) async {
        guard active, fetching.insert(roomID).inserted else {
            return
        }
        if older {
            loadingOlder = true
        }
        defer {
            fetching.remove(roomID)
            if older {
                loadingOlder = false
            }
        }
        let first = messages[roomID]?.first?.id
        let membership = rooms.first { $0.id == roomID }?.membershipGeneration
        do {
            let page = try await client.history(conversationID: roomID,
                                                before: older ? first : nil)
            let hasOlder = await client.hasOlder(conversationID: roomID)
            let verified = await client.rooms[roomID]
            guard active, let index = rooms.firstIndex(where: { $0.id == roomID && $0.membershipGeneration == membership }) else {
                return
            }
            guard let verified, verified.membershipGeneration == membership else {
                clearRoom(roomID)
                rooms.remove(at: index)
                if selection == roomID {
                    selection = nil
                }
                return
            }
            if verified.canSend != rooms[index].canSend {
                var updated = verified
                updated.title = rooms[index].title
                rooms[index] = updated
            }
            let previous = messages[roomID]
            merge(page,
                  in: roomID)
            // 首次同步与翻阅历史不触发新消息提醒。
            if !older, let previous, let latest = messages[roomID]?.last,
               latest.senderID != user.id, !latest.recalled, !latest.contentUnavailable,
               !previous.contains(where: { $0.id == latest.id }) {
                incoming?(latest)
            }
            if hasOlder {
                canLoadOlder.insert(roomID)
            } else {
                canLoadOlder.remove(roomID)
            }
            if selection == roomID {
                historyError = nil
            }
        } catch {
            if let issue = error as? IMClientError, issue.code == "NOT_A_MEMBER",
               let index = rooms.firstIndex(where: { $0.id == roomID && $0.membershipGeneration == membership }) {
                clearRoom(roomID)
                rooms.remove(at: index)
                if selection == roomID {
                    selection = nil
                }
            } else if selection == roomID && !Task.isCancelled {
                historyError = failure(error)
            }
        }
    }

    // 同一会话的轮询、发送和撤回可交错返回，保留原顺序与最新版本。
    private func merge(
        _ page: [IMMessage],
        in roomID: String
    ) {
        let previous = messages[roomID] ?? []
        var index = Dictionary(uniqueKeysWithValues: previous.map { ($0.id, $0) })
        var confirmed = Set<String>()
        for message in page where message.conversationID == roomID {
            if message.senderID == user.id {
                confirmed.insert(message.clientID)
            }
            if let local = index[message.id],
               (UInt64(local.version) ?? 0) > (UInt64(message.version) ?? 0) {
                continue
            }
            index[message.id] = message
        }
        outbox.removeAll {
            $0.roomID == roomID && confirmed.contains($0.id)
        }
        let sorted = index.values.sorted { first, second in
            if let a = UInt64(first.creationEpoch),
               let b = UInt64(second.creationEpoch),
               let x = UInt64(first.creationSequence),
               let y = UInt64(second.creationSequence),
               a != b || x != y {
                return (a, x) < (b, y)
            }
            return (first.createdAt, first.id) < (second.createdAt, second.id)
        }
        if messages[roomID] != sorted {
            messages[roomID] = sorted
        }
    }

    func enqueue(
        roomID: String,
        file: URL? = nil
    ) {
        guard active, let room = currentRoom, room.id == roomID, room.canSend else {
            return
        }
        let text = file == nil ? (drafts[roomID] ?? "") : ""
        guard text.utf8.count <= 16_384,
              file != nil || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        let item = Outgoing(roomID: roomID,
                            text: text,
                            file: file)
        outbox.append(item)
        if file == nil {
            drafts[roomID] = nil
        }
        deliver(item)
    }

    func deliver(_ item: Outgoing) {
        guard active, outbox.contains(where: { $0.id == item.id }),
              sending.insert(item.id).inserted else {
            return
        }
        if let row = outbox.firstIndex(where: { $0.id == item.id }) {
            outbox[row].failure = nil
        }
        Task {
            defer {
                sending.remove(item.id)
            }
            do {
                let message: IMMessage
                if let file = item.file {
                    message = try await client.sendFile(conversationID: item.roomID,
                                                        fileURL: file,
                                                        clientID: item.id)
                } else {
                    message = try await client.send(conversationID: item.roomID,
                                                    text: item.text,
                                                    clientID: item.id)
                }
                guard active, outbox.contains(where: { $0.id == item.id }) else {
                    return
                }
                merge([message],
                      in: item.roomID)
            } catch {
                if let row = outbox.firstIndex(where: { $0.id == item.id }) {
                    outbox[row].failure = failure(error)
                }
            }
        }
    }

    func recall(_ message: IMMessage) async {
        do {
            guard let room = currentRoom, room.id == message.conversationID else {
                return
            }
            let updated = try await client.recall(message: message)
            if active, rooms.contains(where: { $0.id == room.id && $0.membershipGeneration == room.membershipGeneration }) {
                merge([updated],
                      in: message.conversationID)
            }
        } catch {
            alert = failure(error)
        }
    }

    func failure(_ error: Error) -> String {
        if let issue = error as? IMClientError,
           issue.status == 401 || ["DEPLOYMENT_CHANGED", "RESTORE_EPOCH_CHANGED", "REFRESH_REAUTH_REQUIRED", "AUTH_REQUIRED"].contains(issue.code) {
            expired = true
        }
        if let problem = error as? IMSealFailure {
            return problem.rawValue
        }
        return DesktopError.key(error)
    }

    func signOut() async -> String? {
        setForeground(false)
        active = false
        incoming = nil
        selection = nil
        messages.removeAll()
        drafts.removeAll()
        outbox.removeAll()
        rooms.removeAll()
        contacts.removeAll()
        starred.removeAll()
        starsKey = nil
        requests.removeAll()
        await heartbeat?.value
        heartbeat = nil
        do {
            try await client.logout()
            return nil
        } catch {
            return "requestInterrupted"
        }
    }
}
