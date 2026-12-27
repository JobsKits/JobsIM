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

    static let shared = IMPresence(session: .shared)
    static let didPublish = Notification.Name("JobsIM.presenceDidPublish")

    struct Binding: Equatable {

        let scope: IMNamespace
        let family: String?
        let api: IMAPIClient
        let token: String

        @MainActor init?(session: IMSession) {
            guard !session.demo,
                  let api = session.api,
                  let token = session.token,
                  UUID(uuidString: session.user["id"].text) != nil else {
                return nil
            }
            scope = session.namespace
            family = session.currentCredentialPair?.familyID
            self.api = api
            self.token = token
        }

        static func == (
            lhs: Binding,
            rhs: Binding
        ) -> Bool {
            return lhs.matchesSession(rhs) && lhs.api === rhs.api && lhs.token == rhs.token
        }

        func matchesSession(_ other: Binding?) -> Bool {
            return scope == other?.scope && family == other?.family
        }
    }

    typealias Publisher = @MainActor (Bool, Binding) async throws -> Void
    private let session: IMSession
    private let publisher: Publisher?
    private var active = false
    private var heartbeat: Task<Void, Never>?
    private var heartbeatBinding: Binding?
    private var withdrawal: Task<Void, Never>?

    init(
        session: IMSession,
        publisher: Publisher? = nil
    ) {
        self.session = session
        self.publisher = publisher
    }

    func setActive(_ value: Bool) {
        guard active != value else {
            return
        }
        let previous = value ? nil : Binding(session: session)
        active = value
        sessionChanged(releasing: previous)
    }

    func sessionChanged(releasing previous: Binding? = nil) {
        let current = active ? Binding(session: session) : nil
        guard current != heartbeatBinding else {
            return
        }
        let oldHeartbeat = heartbeat
        oldHeartbeat?.cancel()
        let oldBinding = previous.flatMap {
            $0.matchesSession(heartbeatBinding) ? $0 : nil
        } ?? heartbeatBinding
        let pending = withdrawal
        let release = Task {
            await pending?.value
            await oldHeartbeat?.value
            // 同一登录会话续期不会改变服务端租约的主键。
            let resumed = active ? Binding(session: session) : nil
            if let oldBinding,
               !oldBinding.matchesSession(resumed) {
                _ = await publish(false,
                                  using: oldBinding)
            }
        }
        withdrawal = release
        heartbeat = nil
        heartbeatBinding = current
        guard let current else {
            return
        }
        heartbeat = Task {
            await release.value
            var announced = false
            var retry = 2
            while !Task.isCancelled,
                  active,
                  Binding(session: session) == current {
                let published = await publish(true,
                                              using: current)
                guard !Task.isCancelled,
                      active,
                      Binding(session: session) == current else {
                    break
                }
                if published,
                   !announced {
                    NSObject.post(Self.didPublish.rawValue,
                                  object: self)
                }
                announced = published
                let delay = published ? 30 : retry
                retry = published ? 2 : min(retry * 2,
                                            30)
                do {
                    try await Task.sleep(for: .seconds(delay))
                } catch {
                    return
                }
            }
            if !Task.isCancelled,
               heartbeatBinding == current {
                sessionChanged()
            }
        }
    }

    func statuses(for userIDs: [String]) async throws -> [String: Bool] {
        guard active,
              let binding = Binding(session: session) else {
            return [:]
        }
        func ownsRead() -> Bool {
            return active && session.api === binding.api && binding.matchesSession(Binding(session: session))
        }
        await withdrawal?.value
        var result: [String: Bool] = [:]
        let uniqueIDs = Set(userIDs.compactMap {
            UUID(uuidString: $0)?.uuidString.lowercased()
        }).sorted()
        for start in stride(from: 0,
                            to: uniqueIDs.count,
                            by: 100) {
            try Task.checkCancellation()
            guard ownsRead() else {
                return [:]
            }
            let ids = uniqueIDs[start..<min(start + 100,
                                            uniqueIDs.count)]
            let response = try await session.action("contacts/presence",
                                                    body: ["userIds": .array(ids.map(IMJSON.string))],
                                                    synchronizationFamily: binding.family)
            guard ownsRead() else {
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

    private func publish(
        _ online: Bool,
        using binding: Binding
    ) async -> Bool {
        do {
            if let publisher {
                try await publisher(online,
                                    binding)
            } else if online {
                // 前台心跳需要与收发消息共享访问令牌续期和账号校验。
                _ = try await session.action("me/presence",
                                             method: "PATCH",
                                             body: ["online": .bool(true)],
                                             synchronizationFamily: binding.family)
            } else {
                // 切换账号后只允许用原凭据撤下原租约。
                _ = try await binding.api.request("me/presence",
                                                  method: "PATCH",
                                                  body: ["online": .bool(false)],
                                                  token: binding.token)
            }
            return true
        } catch {
            return false
        }
    }
}
