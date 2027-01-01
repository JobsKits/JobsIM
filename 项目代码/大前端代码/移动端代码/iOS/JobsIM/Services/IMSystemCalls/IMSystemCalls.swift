//
//  IMSystemCalls.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月25日，星期五.
//

import UIKit
import JobsIMCore       // 业务信令
import JobsCallKit      // 系统来电与 VoIP 注册
import JobsIMTransport  // 实例绑定与认证请求

struct IMCallBinding: Equatable {

    let deployment: String
    let user: String
    let device: String
    let family: String
    let epoch: String
}

extension IMCallBinding {

    init(_ pair: IMCredentialPair) {
        deployment = pair.deploymentID
        user = pair.userID
        device = pair.deviceID
        family = pair.familyID
        epoch = pair.restoreEpoch
    }

    func invitation(
        _ payload: [AnyHashable: Any],
        now: TimeInterval
    ) -> JobsIncomingCall? {
        guard payload["deploymentId"] as? String == deployment,
              payload["calleeId"] as? String == user,
              payload["deviceId"] as? String == device,
              payload["familyId"] as? String == family,
              payload["restoreEpoch"] as? String == epoch,
              let expires = payload["expiresAt"] as? NSNumber,
              expires.doubleValue > now,
              expires.doubleValue <= now + 90,
              let raw = payload["callId"] as? String,
              let id = UUID(uuidString: raw),
              raw == id.uuidString.lowercased(),
              let mode = payload["mode"] as? String,
              mode == "audio" || mode == "video" else {
            return nil
        }
        // 推送不带联系人资料。锁屏不展示来自载荷的自由文本。
        return JobsIncomingCall(id: id,
                                name: "JobsIM",
                                video: mode == "video")
    }

    func matches(
        _ signal: IMJSON,
        invitation: JobsIncomingCall
    ) -> Bool {
        return signal["id"].text == invitation.id.uuidString.lowercased()
            && signal["calleeId"].text == user
            && signal["callerId"].text != user
            && UUID(uuidString: signal["callerId"].text) != nil
            && UUID(uuidString: signal["conversationId"].text) != nil
            && signal["direction"].text == "incoming"
            && signal["state"].text == "ringing"
            && signal["mode"].text == (invitation.video ? "video" : "audio")
    }
}

@MainActor
final class IMSystemCalls {

    static let shared = IMSystemCalls()

    private let center = JobsCallCenter()
    private var started = false
    private var owner: IMCallBinding?
    private var ringing: JobsIncomingCall?
    private var monitor: Task<Void, Never>?
    private weak var screen: IMVideoCallVC?
    private var registration: Task<Void, Never>?
    private var registrationID = UUID()
    private var submitted: Data?
    private var registeredClient: IMAPIClient?
    private var retryAfter = Date.distantPast
    private(set) var audioActive = false

    private var current: IMCallBinding? {
        return IMSession.shared.currentCredentialPair.map(IMCallBinding.init)
    }

    private init() {}

    private var supportsSystemCalls: Bool {
        #if targetEnvironment(simulator)
            return false
        #else
            return !ProcessInfo.processInfo.isiOSAppOnMac
        #endif
    }

    func start() {
        guard !started,
              supportsSystemCalls,
              ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return
        }
        started = true
        owner = current
        center.byDecodePush { [weak self] in
            return self?.decode($0)
        }
            .byOnToken { [weak self] token in
                self?.tokenChanged(token)
            }
            .byOnReport { [weak self] call, success in
                self?.reported(call,
                               success: success)
            }
            .byOnAnswer { [weak self] id, done in
                Task { @MainActor in
                    guard let self else {
                        done(false)
                        return
                    }
                    await self.answer(id,
                                      done: done)
                }
            }
            .byOnEnd { [weak self] id, done in
                self?.systemEnded(id)
                done(true)
            }
            .byOnTimeout { [weak self] id in
                self?.systemEnded(id)
            }
            .byOnReset { [weak self] in
                self?.clear()
            }
            .byOnMute { [weak self] id, muted, done in
                guard let self,
                      self.ringing?.id == id,
                      let screen = self.screen else {
                    done(false)
                    return
                }
                screen.setSystemMute(muted,
                                     completion: done)
            }
            .byOnAudio { [weak self] _, active in
                self?.audioActive = active
                self?.screen?.systemAudioChanged(active)
            }
        // 前台来电使用同一套 CallKit 回调，不依赖远程唤醒。
        if Self.pushEnvironment != nil {
            center.startVoIP()
        }
        refresh()
    }

    func refresh() {
        guard started else {
            return
        }
        if owner != current {
            cancelRegistration()
            submitted = nil
            registeredClient = nil
            retryAfter = .distantPast
            owner = current
            clear()
            center.endAll()
        }
        guard let owner,
              let token = center.token,
              token != submitted,
              registration == nil,
              Date() >= retryAfter,
              let body = Self.registrationBody(token) else {
            return
        }
        let attempt = UUID()
        registrationID = attempt
        registration = Task {
            defer {
                if registrationID == attempt {
                    registration = nil
                }
            }
            let session = IMSession.shared
            do {
                let info = try await session.action("me/voip-token",
                                                    method: "GET",
                                                    synchronizationFamily: owner.family)
                guard registrationID == attempt,
                      current == owner,
                      !Task.isCancelled else {
                    return
                }
                guard let client = session.api,
                      Self.permitsRegistration(info,
                                               body: body) else {
                    retryAfter = Date().addingTimeInterval(300)
                    return
                }
                let reply = try await session.action("me/voip-token",
                                                     body: body,
                                                     synchronizationFamily: owner.family)
                if registrationID == attempt,
                   current == owner,
                   !Task.isCancelled,
                   reply["registered"] == .bool(true) {
                    submitted = token
                    registeredClient = client
                    retryAfter = .distantPast
                }
            } catch {
                if registrationID == attempt {
                    retryAfter = Date().addingTimeInterval(30)
                }
            }
        }
    }

    static func permitsRegistration(
        _ info: IMJSON,
        body: [String: IMJSON]
    ) -> Bool {
        return info["enabled"] == .bool(true)
            && info["environment"] == body["environment"]
            && info["bundleId"] == body["bundleId"]
    }

    static var pushEnvironment: String? {
        guard Bundle.main.object(forInfoDictionaryKey: "JobsAPNSEnabled") as? String == "YES",
              let environment = Bundle.main.object(forInfoDictionaryKey: "JobsAPNSEnvironment") as? String,
              ["development",
               "production"].contains(environment) else {
            return nil
        }
        return environment
    }

    static func registrationBody(
        _ token: Data,
        environment: String? = pushEnvironment
    ) -> [String: IMJSON]? {
        guard let environment,
              ["development",
               "production"].contains(environment),
              let bundle = Bundle.main.bundleIdentifier,
              !bundle.isEmpty,
              (16...256).contains(token.count) else {
            return nil
        }
        return ["environment": .string(environment == "development" ? "sandbox" : "production"),
                "bundleId": .string(bundle),
                "token": .string(token.map {
                    String(format: "%02x",
                           $0)
                }.joined())]
    }

    private func cancelRegistration() {
        registrationID = UUID()
        registration?.cancel()
        registration = nil
    }

    private func tokenChanged(_ token: Data?) {
        guard token != submitted || token == nil else {
            return
        }
        cancelRegistration()
        if token == nil,
           let pair = IMSession.shared.currentCredentialPair {
            revoke(pair)
        }
        submitted = nil
        registeredClient = nil
        retryAfter = .distantPast
        refresh()
    }

    // 仅向原实例撤销原绑定，禁止借新账号或新实例重试。
    func revoke(_ pair: IMCredentialPair) {
        guard started,
              owner == IMCallBinding(pair),
              let submitted,
              let body = Self.registrationBody(submitted),
              let api = registeredClient else {
            return
        }
        self.submitted = nil
        registeredClient = nil
        Task {
            _ = try? await api.request("me/voip-token/revoke",
                                       method: "POST",
                                       body: body,
                                       token: pair.accessToken)
        }
    }

    private func decode(_ payload: [AnyHashable: Any]) -> JobsIncomingCall? {
        guard let owner,
              owner == current,
              let call = owner.invitation(payload,
                                          now: Date().timeIntervalSince1970),
              ringing == nil || ringing == call else {
            return nil
        }
        return call
    }

    func presentIfSupported(
        id: String,
        video: Bool
    ) -> Bool {
        guard started,
              let uuid = UUID(uuidString: id),
              let owner,
              owner == current else {
            return false
        }
        if ringing == nil,
           !center.activeIDs.contains(uuid) {
            center.reportIncoming(JobsIncomingCall(id: uuid,
                                                   name: "JobsIM",
                                                   video: video))
        }
        return true
    }

    private func reported(
        _ call: JobsIncomingCall,
        success: Bool
    ) {
        guard success else {
            return
        }
        guard let owner,
              current == owner,
              ringing == nil else {
            center.end(call.id)
            return
        }
        ringing = call
        monitor = Task {
            let deadline = ContinuousClock.now.advanced(by: .seconds(45))
            while !Task.isCancelled,
                  ringing == call,
                  screen == nil {
                do {
                    let signal = try await fetch(call.id,
                                                 owner: owner)
                    guard !Task.isCancelled,
                          ringing == call,
                          screen == nil else {
                        return
                    }
                    if !owner.matches(signal,
                                      invitation: call) {
                        break
                    }
                } catch let error as IMAPIError where [401,
                                                       403,
                                                       404,
                                                       410].contains(error.status) {
                    break
                } catch {
                    // 短时断网不冒充对端挂断，仍受本轮响铃期限约束。
                }
                guard current == owner,
                      ContinuousClock.now < deadline else {
                    break
                }
                try? await Task.sleep(for: .seconds(2))
            }
            if !Task.isCancelled,
               ringing == call,
               screen == nil {
                finish(call.id)
            }
        }
    }

    private func fetch(
        _ id: UUID,
        owner: IMCallBinding
    ) async throws -> IMJSON {
        return try await IMSession.shared.action("calls/" + id.uuidString.lowercased(),
                                                 method: "GET",
                                                 synchronizationFamily: owner.family)
    }

    private var attachedRoot: IMRootVC? {
        guard let root = (UIApplication.shared.delegate as? AppDelegate)?.window?.rootViewController as? IMRootVC,
              root.representsCurrentSession,
              root.viewIfLoaded?.window != nil else {
            return nil
        }
        return root
    }

    private func answer(
        _ id: UUID,
        done: @escaping (Bool) -> Void
    ) async {
        guard let call = ringing,
              call.id == id,
              let owner,
              owner == current,
              let signal = try? await fetch(id,
                                            owner: owner),
              current == owner,
              ringing == call,
              owner.matches(signal,
                            invitation: call) else {
            done(false)
            if ringing?.id == id {
                clear()
            }
            return
        }
        // 冷启动时，场景挂载可能晚于系统接听，等待时间仍受系统动作超时约束。
        let deadline = ContinuousClock.now.advanced(by: .seconds(2))
        while current == owner,
              ringing == call,
              attachedRoot == nil,
              ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(100))
        }
        guard current == owner,
              ringing == call,
              let root = attachedRoot,
              let page = IMVideoCallVC(conversation: signal["conversationId"].text,
                                       mode: call.video ? .video : .audio,
                                       incomingID: signal["id"].text,
                                       systemAnswered: true) else {
            done(false)
            systemEnded(id)
            return
        }
        var presenter: UIViewController = root
        while let next = presenter.presentedViewController {
            presenter = next
        }
        guard !presenter.isBeingDismissed,
              !(presenter is IMVideoCallVC) else {
            done(false)
            systemEnded(id)
            return
        }
        monitor?.cancel()
        monitor = nil
        screen = page
        presenter.present(page,
                          animated: false)
        done(page.presentingViewController != nil)
        if page.presentingViewController == nil {
            systemEnded(id)
        }
    }

    private func systemEnded(_ id: UUID) {
        guard ringing?.id == id else {
            return
        }
        let needsReject = screen == nil
        clear()
        if needsReject,
           let owner,
           current == owner {
            Task {
                _ = try? await IMSession.shared.action("calls/" + id.uuidString.lowercased() + "/reject",
                                                       synchronizationFamily: owner.family)
            }
        }
    }

    private func clear() {
        monitor?.cancel()
        monitor = nil
        ringing = nil
        audioActive = false
        let page = screen
        screen = nil
        page?.systemEnded()
    }

    func finish(_ id: UUID) {
        guard ringing?.id == id else {
            return
        }
        screen = nil
        clear()
        center.end(id)
    }
}
