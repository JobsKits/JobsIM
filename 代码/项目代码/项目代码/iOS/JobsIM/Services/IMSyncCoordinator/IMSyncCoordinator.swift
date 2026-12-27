//
//  IMSyncCoordinator.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import UIKit
import Network
import Foundation
import JobsIMCore       // 即时通讯基础模型与协议
import JobsByUIKit      // UIKit 控件与配置封装
import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
final class IMSyncCoordinator {

    static let shared = IMSyncCoordinator(session: .shared,
                                          presence: .shared)
    static let connectionStatusDidChange = Notification.Name("JobsIM.connectionStatusDidChange")

    enum ConnectionStatus: Equatable {

        case connecting, catchingUp, connected, failed

        var titleKey: String? {
            switch self {
            /// 尝试建立会话同步。
            case .connecting:
                return "chatConnecting"
            /// 连接正常时留给聊天活动指示。
            case .catchingUp:
                return "chatCatchingUp"
            /// 同步已连接时不显示连接状态标题。
            case .connected:
                return nil
            /// 自动尝试达到上限，保留手动入口。
            case .failed:
                return "chatConnectionFailed"
            }
        }
    }

    private struct Binding: Equatable {

        let namespace: IMNamespace
        let family: String
        let api: ObjectIdentifier
    }

    private let session: IMSession
    private let presence: IMPresence
    private var active = false
    private var binding: Binding?
    private var connection: Task<Void, Never>?
    private var fallback: Task<Void, Never>?
    private var pull: Task<Void, Never>?
    private var retryDeadline: Task<Void, Never>?
    private var pending = false
    private var opened = false
    private var socketStoreGeneration: String?
    private var generation = UUID()
    private var attempt: UUID?
    private var consecutiveFailures = 0
    private let pathMonitor = NWPathMonitor()
    private var monitoringPath = false
    private var isNetworkReachable: Bool?
    private(set) var connectionStatus: ConnectionStatus = .connecting

    init(
        session: IMSession,
        presence: IMPresence
    ) {
        self.session = session
        self.presence = presence
        session.syncCoordinator = self
    }

    var hasLiveConnection: Bool {
        guard opened,
              let binding,
              binding == currentBinding(),
              let socketStoreGeneration else {
            return false
        }
        return storeGeneration(for: binding) == socketStoreGeneration
    }

    func setActive(_ value: Bool) {
        // 场景回调可能早于 UIApplication.applicationState 的更新。
        guard active != value else {
            return
        }
        active = value
        presence.setActive(value)
        if value {
            start()
        } else {
            pause()
        }
    }

    func start() {
        guard active else {
            return
        }
        presence.sessionChanged()
        guard let current = currentBinding() else {
            stop()
            if session.token != nil,
               !session.demo {
                setConnectionStatus(.failed)
            }
            return
        }
        guard binding != current else {
            return
        }
        if binding != nil {
            pause()
        }
        binding = current
        monitorNetworkChanges()
        let lifecycle = generation
        beginRetryWindow(lifecycle)
        requestPull(lifecycle)
        fallback = Task {
            var lastPeriodicPull = ContinuousClock.now
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(3))
                } catch {
                    return
                }
                guard isCurrent(lifecycle) else {
                    if generation == lifecycle,
                       !Task.isCancelled {
                        start()
                    }
                    return
                }
                if let socketStoreGeneration,
                   socketStoreGeneration != storeGeneration(for: current) {
                    stop()
                    Task {
                        start()
                    }
                    return
                }
                let now = ContinuousClock.now
                let interval = opened || connectionStatus == .failed ? 30 : 3
                if lastPeriodicPull.duration(to: now) >= .seconds(interval) {
                    lastPeriodicPull = now
                    requestPull(lifecycle)
                }
            }
        }
        listen(current,
               lifecycle: lifecycle)
    }

    func credentialDidChange() {
        guard active,
              let binding,
              binding == currentBinding() else {
            return
        }
        // 同一凭据族续期只重建使用旧访问令牌的通道，保留正在续期的权威拉取。
        presence.sessionChanged()
        listen(binding,
               lifecycle: generation)
    }

    func didBeginCatchUp(
        namespace: IMNamespace,
        family: String
    ) {
        guard let binding,
              binding == currentBinding(),
              binding.namespace == namespace,
              binding.family == family else {
            return
        }
        setConnectionStatus(.catchingUp)
    }

    func didSynchronize(
        namespace: IMNamespace,
        family: String
    ) {
        guard let binding,
              binding == currentBinding(),
              binding.namespace == namespace,
              binding.family == family else {
            return
        }
        // 聊天页也会独立拉取，成功安装当前投影即可结束连接等待。
        consecutiveFailures = 0
        setConnectionStatus(.connected)
    }

    private func listen(
        _ current: Binding,
        lifecycle: UUID
    ) {
        connection?.cancel()
        attempt = nil
        opened = false
        socketStoreGeneration = nil
        connection = Task {
            var delay = 1.0
            while !Task.isCancelled,
                  isCurrent(lifecycle) {
                let connectionAttempt = UUID()
                var minimumDelay = 0.0
                attempt = connectionAttempt
                do {
                    let (api, token) = try await session.authorized(requiredFeature: "authoritative_sync",
                                                                    synchronizationFamily: current.family) { api, token in
                        return (api, token)
                    }
                    guard isCurrent(lifecycle),
                          ObjectIdentifier(api) == current.api else {
                        return
                    }
                    guard let store = storeGeneration(for: current) else {
                        throw IMSession.SessionError.noInstance
                    }
                    socketStoreGeneration = store
                    try await api.listenForSyncHints(token: token,
                                                     didConnect: {
                                                         guard self.isCurrent(lifecycle),
                                                               self.attempt == connectionAttempt,
                                                               self.storeGeneration(for: current) == store else {
                                                             return
                                                         }
                                                         self.opened = true
                                                         self.requestPull(lifecycle)
                                                     },
                                                     didWake: {
                                                         guard self.isCurrent(lifecycle),
                                                               self.attempt == connectionAttempt,
                                                               self.storeGeneration(for: current) == store else {
                                                             return
                                                         }
                                                         self.requestPull(lifecycle)
                                                     })
                } catch {
                    guard isCurrent(lifecycle),
                          attempt == connectionAttempt else {
                        return
                    }
                    let code = (error as? URLError)?.code
                    let liveError = error as? IMAPIClient.LiveSyncError
                    if case .retryAfter(let seconds)? = liveError {
                        minimumDelay = Double(seconds)
                    }
                    if liveError == .unavailable
                        || code == .secureConnectionFailed || code == .serverCertificateUntrusted
                        || code == .serverCertificateHasBadDate || code == .serverCertificateHasUnknownRoot
                        || code == .serverCertificateNotYetValid || code == .clientCertificateRejected
                        || code == .userCancelledAuthentication {
                        attempt = nil
                        socketStoreGeneration = nil
                        opened = false
                        return
                    }
                }
                guard isCurrent(lifecycle) else {
                    return
                }
                if opened {
                    delay = 1
                    beginRetryWindow(lifecycle)
                    // A server-closed live stream can indicate device revocation.
                    requestPull(lifecycle)
                }
                attempt = nil
                socketStoreGeneration = nil
                opened = false
                do {
                    try await Task.sleep(for: .seconds(max(minimumDelay,
                                                           Double.random(in: 0...delay))))
                } catch {
                    return
                }
                delay = min(delay * 2,
                            30)
            }
        }
    }

    func stop() {
        resetConnection()
        session.stopAuthoritativeSync()
    }

    func pause() {
        resetConnection()
        session.pauseAuthoritativeSync()
    }

    func retryConnection() {
        guard currentBinding() != nil else {
            return
        }
        pause()
        start()
    }

    private func monitorNetworkChanges() {
        guard !monitoringPath else {
            return
        }
        monitoringPath = true
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let reachable = path.status == .satisfied
            Task { @MainActor [weak self] in
                guard let self else {
                    return
                }
                let reconnect = reachable && self.isNetworkReachable == false
                self.isNetworkReachable = reachable
                if reconnect {
                    self.retryConnection()
                }
            }
        }
        pathMonitor.start(queue: .global(qos: .utility))
    }

    private func setConnectionStatus(_ status: ConnectionStatus) {
        if status != .connecting {
            retryDeadline?.cancel()
            retryDeadline = nil
        }
        guard connectionStatus != status else {
            return
        }
        connectionStatus = status
        NSObject.post(Self.connectionStatusDidChange.rawValue,
                      object: self)
    }

    private func beginRetryWindow(_ lifecycle: UUID) {
        guard retryDeadline == nil else {
            return
        }
        setConnectionStatus(.connecting)
        retryDeadline = Task {
            do {
                try await Task.sleep(for: .seconds(12),
                                     tolerance: .zero)
            } catch {
                return
            }
            guard isCurrent(lifecycle) else {
                return
            }
            retryDeadline = nil
            setConnectionStatus(.failed)
        }
    }

    private func resetConnection() {
        generation = UUID()
        binding = nil
        attempt = nil
        socketStoreGeneration = nil
        pending = false
        opened = false
        consecutiveFailures = 0
        connection?.cancel()
        connection = nil
        fallback?.cancel()
        fallback = nil
        pull?.cancel()
        pull = nil
        retryDeadline?.cancel()
        retryDeadline = nil
    }

    private func currentBinding() -> Binding? {
        guard active,
              let pair = session.currentCredentialPair,
              let api = session.api
        else {
            return nil
        }
        return Binding(namespace: pair.namespace,
                       family: pair.familyID,
                       api: ObjectIdentifier(api))
    }

    private func isCurrent(_ lifecycle: UUID) -> Bool {
        return !Task.isCancelled && generation == lifecycle && binding != nil && binding == currentBinding()
    }

    private func storeGeneration(for binding: Binding) -> String? {
        guard let state = try? session.store.syncStateIfPresent(namespace: binding.namespace),
              state["scopeId"].text == binding.namespace.deploymentID,
              state["principalId"].text == binding.namespace.account,
              state["sourceContextId"].text == binding.namespace.sourceContextID,
              state["deviceId"].text == binding.namespace.deviceID,
              state["restoreEpoch"].text == binding.namespace.restoreEpoch,
              UUID(uuidString: state["storeGeneration"].text) != nil
        else {
            return nil
        }
        return state["storeGeneration"].text
    }

    private func requestPull(_ lifecycle: UUID) {
        guard isCurrent(lifecycle) else {
            return
        }
        pending = true
        guard pull == nil else {
            return
        }
        pull = Task {
            while pending,
                  isCurrent(lifecycle) {
                pending = false
                async let inbox = session.contactRequestsSnapshot()
                let synchronized = await session.synchronizeAuthoritatively()
                guard isCurrent(lifecycle) else {
                    return
                }
                if synchronized {
                    consecutiveFailures = 0
                    setConnectionStatus(.connected)
                } else {
                    consecutiveFailures = min(consecutiveFailures + 1,
                                              3)
                    if consecutiveFailures == 3 {
                        setConnectionStatus(.failed)
                    } else if connectionStatus == .connected || connectionStatus == .catchingUp {
                        beginRetryWindow(lifecycle)
                    }
                }
                _ = await inbox
                // Coalesce bursts even when the authoritative server is replying immediately.
                try? await Task.sleep(for: .milliseconds(250))
            }
            if generation == lifecycle {
                pull = nil
            }
        }
    }
}
