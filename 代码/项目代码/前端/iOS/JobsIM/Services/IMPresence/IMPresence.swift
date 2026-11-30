//
//  IMPresence.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月29日，星期日.
//

import UIKit

import JobsIMCore
import JobsSwiftDSL

@MainActor
final class IMPresence {

    static let shared = IMPresence()
    private var active = false
    private var heartbeat: Task<Void, Never>?
    private var heartbeatScope: IMNamespace?
    private var backgroundWrite: Task<Void, Never>?

    func setActive(_ value: Bool) {
        guard active != value else {
            return
        }
        active = value
        if value {
            sessionChanged()
        } else {
            let previous = heartbeat
            previous?.cancel()
            heartbeat = nil
            heartbeatScope = nil
            guard let scope = authenticatedScope else {
                return
            }
            backgroundWrite = Task {
                await previous?.value
                guard !active, authenticatedScope == scope else {
                    return
                }
                await publish(false)
            }
        }
    }

    func sessionChanged() {
        let scope = active ? authenticatedScope : nil
        guard scope != heartbeatScope else {
            return
        }
        heartbeat?.cancel()
        heartbeat = nil
        heartbeatScope = scope
        guard let scope else {
            return
        }
        heartbeat = Task {
            await backgroundWrite?.value
            while !Task.isCancelled, active, authenticatedScope == scope {
                await publish(true)
                do {
                    try await Task.sleep(for: .seconds(30))
                } catch {
                    return
                }
            }
        }
    }

    func statuses(for userIDs: [String]) async throws -> [String: Bool] {
        guard active, let scope = authenticatedScope else {
            return [:]
        }
        var result: [String: Bool] = [:]
        let uniqueIDs = Set(userIDs.compactMap { UUID(uuidString: $0)?.uuidString.lowercased() }).sorted()
        for start in stride(from: 0, to: uniqueIDs.count, by: 100) {
            try Task.checkCancellation()
            guard active, authenticatedScope == scope else {
                return [:]
            }
            let ids = uniqueIDs[start..<min(start + 100, uniqueIDs.count)]
            let response = try await IMSession.shared.action("contacts/presence", body: [
                "userIds": .array(ids.map(IMJSON.string)),
            ])
            guard active, authenticatedScope == scope else {
                return [:]
            }
            for item in response["items"].list where ids.contains(item["userId"].text.lowercased()) {
                if case .bool(let online) = item["online"] {
                    result[item["userId"].text.lowercased()] = online
                }
            }
        }
        return result
    }

    static func title(_ online: Bool) -> String {
        return IMStrings.text(online ? "presenceOnline" : "presenceOffline")
    }

    static func color(_ online: Bool) -> UIColor {
        return online ? IMUI.green : UIColor.make(light: 0x58645F, dark: 0x929D96)
    }

    private var authenticatedScope: IMNamespace? {
        let session = IMSession.shared
        guard !session.demo, !session.isDemonstrationEnvironment,
              session.token != nil, UUID(uuidString: session.user["id"].text) != nil else {
            return nil
        }
        return session.namespace
    }

    private func publish(_ online: Bool) async {
        let session = IMSession.shared
        guard let api = session.api, let token = session.token else {
            return
        }
        _ = try? await api.request("me/presence", method: "PATCH", body: ["online": .bool(online)], token: token)
    }
}
