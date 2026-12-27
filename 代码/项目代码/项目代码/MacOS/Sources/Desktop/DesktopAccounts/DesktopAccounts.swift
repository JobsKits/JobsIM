//
//  DesktopAccounts.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import Foundation
import Observation

@MainActor
@Observable
final class DesktopAccounts {

    struct Entry: Identifiable {
        let session: ChatSession
        let scope: LoginScope
        let server: ServerProfile

        var id: UUID {
            return session.id
        }
    }

    private(set) var current: Entry?
    private(set) var switching = false
    private var entries: [Entry] = []
    private var hidden = Set<UUID>()

    var choices: [Entry] {
        guard let current else {
            return []
        }
        return entries.filter {
            $0.scope == current.scope && !hidden.contains($0.id)
        }
        .sorted {
            $0.session.user.name.localizedStandardCompare($1.session.user.name) == .orderedAscending
        }
    }

    func requireSource(_ source: Entry?) throws {
        guard !Task.isCancelled, current?.id == source?.id,
              source?.session.available != false else {
            throw CancellationError()
        }
    }

    func hide(
        _ target: Entry,
        from source: Entry
    ) {
        guard !switching, current?.id == source.id, source.session.available,
              target.id != source.id, choices.contains(where: { $0.id == target.id }) else {
            return
        }
        // 隐藏仅影响切换列表。独立的登录历史、凭据和待发原单仍归原账号。
        hidden.insert(target.id)
    }

    func install(
        _ candidate: ChatSession,
        server: ServerProfile,
        from source: Entry?
    ) async throws {
        try requireSource(source)
        let scope = try await candidate.client.loginScope()
        let authenticated = try await candidate.client.session()
        guard authenticated.user.id == candidate.user.id, authenticated.user.username == candidate.user.username,
              source == nil || source?.scope == scope && source?.server == server else {
            throw IMClientError("AUTH_CONTEXT_CHANGED")
        }
        try requireSource(source)
        if let previous = entries.first(where: {
            $0.scope == scope && $0.session.user.id == candidate.user.id
        }) {
            guard previous.session !== candidate else {
                return
            }
            // 重新登录同一账号时，优先复用经复核仍有效的工作区，保留原单所属的登录设备。
            do {
                try await verify(previous)
                try requireSource(source)
                hidden.remove(previous.id)
                select(previous)
                Task {
                    _ = await candidate.signOut()
                }
                return
            } catch {
                try requireSource(source)
                guard isInvalid(error) else {
                    throw error
                }
                discard(previous)
            }
        }
        let account = Entry(session: candidate,
                            scope: scope,
                            server: server)
        entries.append(account)
        select(account)
    }

    func activate(
        _ target: Entry,
        from source: Entry
    ) async throws {
        try requireSource(source)
        guard !switching, target.id != source.id,
              choices.contains(where: { $0.id == target.id }) else {
            return
        }
        switching = true
        defer {
            switching = false
        }
        do {
            try await verify(target)
        } catch {
            try requireSource(source)
            if isInvalid(error) {
                discard(target)
                throw IMClientError("ACCOUNT_SIGN_IN_REQUIRED")
            }
            throw error
        }
        try requireSource(source)
        select(target)
    }

    private func verify(_ entry: Entry) async throws {
        guard entry.session.available else {
            throw IMClientError("AUTH_REQUIRED")
        }
        let client = entry.session.client
        _ = try await client.bootstrap()
        guard try await client.loginScope() == entry.scope else {
            throw IMClientError("DEPLOYMENT_CHANGED")
        }
        let profile = try await client.profile()
        guard profile.id == entry.session.user.id, entry.session.available else {
            throw IMClientError("AUTH_CONTEXT_CHANGED")
        }
        entry.session.user = IMUser(id: profile.id,
                                    username: profile.username,
                                    displayName: profile.displayName,
                                    admin: entry.session.user.admin)
    }

    private func isInvalid(_ error: Error) -> Bool {
        guard let error = error as? IMClientError else {
            return false
        }
        return error.status == 401 || ["AUTH_REQUIRED", "AUTH_CONTEXT_CHANGED", "REFRESH_REAUTH_REQUIRED",
                                      "RESTORE_EPOCH_CHANGED", "DEPLOYMENT_CHANGED", "PROFILE_CONFLICT"].contains(error.code)
    }

    private func select(_ entry: Entry) {
        current?.session.incoming = nil
        current?.session.setForeground(false)
        current = entry
    }

    private func discard(_ entry: Entry) {
        remove(entry)
        Task {
            _ = await entry.session.signOut()
        }
    }

    private func remove(_ entry: Entry) {
        hidden.remove(entry.id)
        entries.removeAll {
            $0.id == entry.id
        }
    }

    func finishLogout(_ source: Entry) {
        guard current?.id == source.id else {
            return
        }
        remove(source)
        current = nil
    }
}
