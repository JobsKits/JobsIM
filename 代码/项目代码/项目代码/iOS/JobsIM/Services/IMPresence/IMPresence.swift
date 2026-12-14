//
//  IMPresence.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月29日，星期日.
//

import UIKit
import JobsIMCore       // 即时通讯基础模型与协议
import JobsByUIKit      // UIKit 控件与配置封装
import JobsSwiftDSL     // 链式配置扩展
import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
final class IMPresence {

    static let shared = IMPresence()
    static let didPublish = Notification.Name("JobsIM.presenceDidPublish")

    struct Binding {
        let scope: IMNamespace
        let api: IMAPIClient
        let token: String

        @MainActor init?(session: IMSession) {
            guard !session.demo,
                  let api = session.api, let token = session.token,
                  UUID(uuidString: session.user["id"].text) != nil else {
                return nil
            }
            scope = session.namespace
            self.api = api
            self.token = token
        }
    }

    private var active = false
    private var heartbeat: Task<Void, Never>?
    private var heartbeatScope: IMNamespace?
    private var lastAdvertised: Binding?
    private var withdrawal: Task<Void, Never>?

    func setActive(_ value: Bool) {
        guard active != value else {
            return
        }
        let previous = value ? nil : Binding(session: IMSession.shared)
        active = value
        sessionChanged(releasing: previous)
    }

    func sessionChanged(releasing previous: Binding? = nil) {
        let scope = active ? authenticatedScope : nil
        guard scope != heartbeatScope else {
            return
        }
        let oldHeartbeat = heartbeat
        oldHeartbeat?.cancel()
        let oldBinding = previous.flatMap { $0.scope == heartbeatScope ? $0 : nil } ?? lastAdvertised
        let pending = withdrawal
        let release = Task {
            await pending?.value
            await oldHeartbeat?.value
            if let oldBinding {
                _ = await publish(false,
                                  using: oldBinding)
            }
        }
        withdrawal = release
        lastAdvertised = nil
        heartbeat = nil
        heartbeatScope = scope
        guard let scope else {
            return
        }
        heartbeat = Task {
            await release.value
            var announced = false
            while !Task.isCancelled, active, let binding = Binding(session: IMSession.shared), binding.scope == scope {
                lastAdvertised = binding
                let published = await publish(true,
                                              using: binding)
                if published, !announced, !Task.isCancelled, active, authenticatedScope == scope {
                    announced = true
                    NSObject.post(Self.didPublish.rawValue,
                                  object: self)
                }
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
        await withdrawal?.value
        var result: [String: Bool] = [:]
        let uniqueIDs = Set(userIDs.compactMap { UUID(uuidString: $0)?.uuidString.lowercased() }).sorted()
        for start in stride(from: 0,
                            to: uniqueIDs.count,
                            by: 100) {
            try Task.checkCancellation()
            guard active, authenticatedScope == scope else {
                return [:]
            }
            let ids = uniqueIDs[start..<min(start + 100,
                                            uniqueIDs.count)]
            let response = try await IMSession.shared.action("contacts/presence",
                                                             body: [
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
        return online ? IMUI.green : IMUI.offlineIndicator
    }

    private var authenticatedScope: IMNamespace? {
        return Binding(session: IMSession.shared)?.scope
    }

    private func publish(
        _ online: Bool,
        using binding: Binding
    ) async -> Bool {
        do {
            _ = try await binding.api.request("me/presence",
                                              method: "PATCH",
                                              body: ["online": .bool(online)],
                                              token: binding.token)
            return true
        } catch {
            return false
        }
    }
}
