//
//  IMLifecycleTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import UIKit
import XCTest
import WebKit
import Security
import CryptoKit
import Foundation
import AVFoundation
@testable import JobsIM           // JobsIM 应用测试入口
import JobsIMCore                 // 即时通讯基础模型与协议
import JobsCallKit                // 系统来电载荷
import JobsByUIKit                // UIKit 控件与配置封装
import JobsIMStorage              // 即时通讯本地存储
@testable import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
final class IMLifecycleTests: XCTestCase {

    #if DEBUG
        func testVoIPRegistrationIsBoundToSignedApp() throws {
            let bytes = Data(repeating: 0x0a,
                             count: 32)
            #if targetEnvironment(simulator)
                XCTAssertNil(IMSystemCalls.pushEnvironment)
                XCTAssertNil(IMSystemCalls.registrationBody(bytes))
            #endif
            XCTAssertNil(IMSystemCalls.registrationBody(Data(),
                                                        environment: "development"))
            XCTAssertNil(IMSystemCalls.registrationBody(bytes,
                                                        environment: nil))
            XCTAssertNil(IMSystemCalls.registrationBody(bytes,
                                                        environment: "unknown"))
            let production = try XCTUnwrap(IMSystemCalls.registrationBody(bytes,
                                                                          environment: "production"))
            XCTAssertEqual(production["environment"],
                           .string("production"))
            let body = try XCTUnwrap(IMSystemCalls.registrationBody(bytes,
                                                                    environment: "development"))
            let bundle = try XCTUnwrap(Bundle.main.bundleIdentifier)
            XCTAssertEqual(body["token"],
                           .string(String(repeating: "0a",
                                          count: 32)))
            XCTAssertEqual(body["environment"],
                           .string("sandbox"))
            XCTAssertEqual(body["bundleId"],
                           .string(bundle))
            let ready = IMJSON.object(["enabled": .bool(true),
                                       "environment": .string("sandbox"),
                                       "bundleId": .string(bundle)])
            XCTAssertTrue(IMSystemCalls.permitsRegistration(ready,
                                                            body: body))
            for invalid in [ready.setting("enabled",
                                          .bool(false)),
                            ready.setting("environment",
                                          .string("production")),
                            ready.setting("bundleId",
                                          .string(bundle + ".other"))] {
                XCTAssertFalse(IMSystemCalls.permitsRegistration(invalid,
                                                                 body: body))
            }
        }

        func testVoIPInvitationIsBoundAndExpires() throws {
            let owner = IMCallBinding(deployment: "test-instance",
                                      user: "target",
                                      device: "test-device",
                                      family: "test-family",
                                      epoch: "7")
            let id = UUID()
            let payload: [AnyHashable: Any] = [
                "callId": id.uuidString.lowercased(),
                "deploymentId": owner.deployment,
                "calleeId": owner.user,
                "deviceId": owner.device,
                "familyId": owner.family,
                "restoreEpoch": owner.epoch,
                "mode": "audio",
                "expiresAt": 1045
            ]
            let call = try XCTUnwrap(owner.invitation(payload,
                                                      now: 1000))
            XCTAssertEqual(call.id,
                           id)
            XCTAssertFalse(call.video)
            XCTAssertNil(owner.invitation(payload,
                                          now: 1045))
            var future = payload
            future["expiresAt"] = 1091
            XCTAssertNil(owner.invitation(future,
                                          now: 1000))
            for field in payload.keys {
                var invalid = payload
                invalid[field] = "invalid"
                XCTAssertNil(owner.invitation(invalid,
                                              now: 1000))
            }
        }

        func testVoIPAnswerRequiresCurrentRingingCall() throws {
            let owner = IMCallBinding(deployment: "test-instance",
                                      user: "target",
                                      device: "test-device",
                                      family: "test-family",
                                      epoch: "7")
            let id = UUID().uuidString.lowercased()
            let call = try XCTUnwrap(owner.invitation(["callId": id,
                                                       "deploymentId": owner.deployment,
                                                       "calleeId": owner.user,
                                                       "deviceId": owner.device,
                                                       "familyId": owner.family,
                                                       "restoreEpoch": owner.epoch,
                                                       "mode": "video",
                                                       "expiresAt": 1045],
                                                      now: 1000))
            XCTAssertTrue(call.video)
            let signal = IMJSON.object(["id": .string(id),
                                        "conversationId": .string(UUID().uuidString),
                                        "callerId": .string(UUID().uuidString),
                                        "calleeId": .string(owner.user),
                                        "mode": .string("video"),
                                        "direction": .string("incoming"),
                                        "state": .string("ringing")])
            XCTAssertTrue(owner.matches(signal,
                                        invitation: call))
            for (field, replacement) in [("id", UUID().uuidString),
                                         ("mode", "audio"),
                                         ("state", "accepted"),
                                         ("state", "expired"),
                                         ("direction", "outgoing"),
                                         ("calleeId", "other")] {
                XCTAssertFalse(owner.matches(signal.setting(field,
                                                            .string(replacement)),
                                             invitation: call))
            }
        }

        func testCallModeKeepsAudioOffCameraAndDefaultsLegacyInvitesToVideo() {
            XCTAssertEqual(IMVideoCallVC.Mode(signal: .object([:])),
                           .video)
            XCTAssertEqual(IMVideoCallVC.Mode(signal: .object(["mode": .string("audio")])),
                           .audio)
            XCTAssertNil(IMVideoCallVC.Mode(signal: .object(["mode": .string("other")])))
            XCTAssertTrue(IMVideoCallVC.Mode.audio.allows(.microphone))
            XCTAssertFalse(IMVideoCallVC.Mode.audio.allows(.camera))
            XCTAssertFalse(IMVideoCallVC.Mode.audio.allows(.cameraAndMicrophone))
            XCTAssertTrue(IMVideoCallVC.Mode.video.allows(.cameraAndMicrophone))
        }

        func testCallPermissionsUseSystemStateOncePerInput() async {
            var permissions = [AVMediaType: AVAuthorizationStatus]()
            var prompts = [AVMediaType]()
            func query(_ type: WKMediaCaptureType) async -> Bool {
                return await IMCallAudioSession.authorize(type,
                                                          status: {
                                                              permissions[$0] ?? .notDetermined
                                                          },
                                                          request: { device in
                                                              prompts.append(device)
                                                              permissions[device] = .authorized
                                                              return true
                                                          })
            }
            let voice = await query(.microphone)
            let repeated = await query(.microphone)
            XCTAssertTrue(voice && repeated)
            XCTAssertEqual(prompts,
                           [.audio])
            let firstVideo = await query(.cameraAndMicrophone)
            let nextVideo = await query(.cameraAndMicrophone)
            XCTAssertTrue(firstVideo && nextVideo)
            permissions[.video] = .denied
            let revoked = await query(.cameraAndMicrophone)
            XCTAssertFalse(revoked)
            let voiceAfterRevocation = await query(.microphone)
            XCTAssertTrue(voiceAfterRevocation)
            permissions[.audio] = .restricted
            let restricted = await query(.microphone)
            XCTAssertFalse(restricted)
            XCTAssertEqual(prompts,
                           [.audio,
                            .video])
        }

        private func withIsolatedInstance(
            _ run: @MainActor (IMSession, IMAPIClient) async throws -> Void
        ) async throws {
            let environment = ProcessInfo.processInfo.environment
            guard environment["JOBS_IM_RTC_FIXTURE"] == "1",
                  let configuration = IMDeploymentConfiguration.bundled(),
                  configuration.mode == "debug",
                  let url = URL(string: configuration.url),
                  url.host == "127.0.0.1" else {
                throw XCTSkip("A dedicated loopback RTC test build is required")
            }
            let session = IMSession.shared
            XCTAssertNil(session.currentCredentialPair)
            guard session.currentCredentialPair == nil else {
                return
            }
            let file = try XCTUnwrap(Bundle.main.url(forResource: "信任证书",
                                                     withExtension: "crt"))
            let pem = try Data(contentsOf: file)
            let certificate = try IMInstanceCertificate(address: configuration.url,
                                                        certificate: pem,
                                                        verifiedFingerprint: IMInstanceCertificate.sha256Fingerprint(of: pem))
            let client = IMAPIClient(baseURL: IMSession.apiURL(url),
                                     certificate: certificate)
            let bootstrap = try await client.request("bootstrap")
            guard UUID(uuidString: bootstrap["deploymentId"].text) == configuration.deploymentId else {
                return XCTFail("The loopback test instance has changed")
            }
            let requestID = UUID().uuidString
            let response = try await IMIntegrationFixture.register(client,
                                                                   requestID: requestID)
            let pair = try IMCredentialPair(response: response,
                                            profile: UUID().uuidString,
                                            deploymentID: bootstrap["deploymentId"].text,
                                            requestID: requestID)
            let original = (session.baseURL, session.api, session.profile, session.deployment,
                            session.restoreEpoch, session.user, session.credentialPair, session.token)
            let previous = IMTrustStore.shared.certificate(for: configuration.url)
            defer {
                (session.baseURL, session.api, session.profile, session.deployment,
                 session.restoreEpoch, session.user, session.credentialPair, session.token) = original
                if let previous {
                    try? IMTrustStore.shared.save(previous)
                } else {
                    IMTrustStore.shared.remove(configuration.url)
                }
            }
            try IMTrustStore.shared.save(certificate)
            session.baseURL = url
            session.api = client
            session.profile = pair.profile
            session.deployment = pair.deploymentID
            session.restoreEpoch = pair.restoreEpoch
            session.user = response["user"]
            session.credentialPair = pair
            session.token = pair.accessToken
            try await run(session,
                          client)
        }

        private func withIsolatedDirectChat(
            _ run: @MainActor (IMSession, IMSession, IMJSON) async throws -> Void
        ) async throws {
            try await withIsolatedInstance { sender, client in
                let requestID = UUID().uuidString
                let response = try await IMIntegrationFixture.register(client,
                                                                       requestID: requestID)
                let peer = IMSession(store: try IMLocalStore(path: ":memory:"))
                let pair = try IMCredentialPair(response: response,
                                                profile: UUID().uuidString,
                                                deploymentID: sender.deployment,
                                                requestID: requestID)
                peer.api = client
                peer.profile = pair.profile
                peer.deployment = pair.deploymentID
                peer.restoreEpoch = pair.restoreEpoch
                peer.user = response["user"]
                peer.credentialPair = pair
                peer.token = pair.accessToken
                defer {
                    IMSyncCoordinator.shared.stop()
                    peer.stopAuthoritativeSync()
                }
                let invitation = try await sender.action("contacts/requests",
                                                         body: ["userId": peer.user["id"], "requestId": .string(UUID().uuidString)])
                _ = try await peer.action("contacts/requests/" + invitation["id"].text + "/accept")
                let conversation = try await sender.directConversation(user: peer.user)
                try await run(sender,
                              peer,
                              conversation)
            }
        }

        #if targetEnvironment(simulator)
            func testOptInMacDeviceInputLocally() async throws {
                guard ProcessInfo.processInfo.environment["JOBS_IM_MAC_DEVICE_SELF_TEST"] == "1",
                      IMDeploymentConfiguration.bundled()?.url.hasPrefix("https://127.0.0.1:") == true else {
                    throw XCTSkip("Explicit consent and an isolated simulator are required")
                }
                let capture = IMSimulatorCapture()
                defer {
                    capture.stop()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 240) { [weak capture] in
                    capture?.stop()
                }
                let status = try await capture.probeForTesting()
                print("Mac input permissions",
                      String(decoding: status,
                             as: UTF8.self))
                _ = try await capture.handle("start",
                                             mode: .video)
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak capture] in
                    capture?.stop()
                }
                let begin = ContinuousClock.now
                var frames = 0
                var width = 0
                var height = 0
                var packets = 0
                var quietest = Int.max
                var loudest = 0
                while begin.duration(to: .now) < .milliseconds(2800) {
                    let packet = try await capture.handle("read",
                                                          mode: .video)
                    if let str = packet["audio"] as? String,
                       let bytes = Data(base64Encoded: str) {
                        let peak = bytes.withUnsafeBytes { raw in
                            raw.bindMemory(to: Int16.self).reduce(0) {
                                max($0,
                                    abs(Int($1)))
                            }
                        }
                        packets += 1
                        loudest = max(loudest,
                                      peak)
                        quietest = min(quietest,
                                       peak)
                    }
                    if let str = packet["video"] as? String,
                       let bytes = Data(base64Encoded: str),
                       let image = UIImage(data: bytes)?.cgImage {
                        frames += 1
                        width = image.width
                        height = image.height
                    }
                }
                capture.stop()
                print("Mac input counts",
                      packets,
                      quietest,
                      loudest,
                      frames,
                      width,
                      height)
                XCTAssertGreaterThan(packets,
                                     100)
                XCTAssertGreaterThan(loudest,
                                     quietest)
                XCTAssertGreaterThan(frames,
                                     12)
                XCTAssertGreaterThan(width,
                                     0)
                XCTAssertGreaterThan(height,
                                     0)
            }

            func testConnectedVoiceSurvivesBackgroundAndRemoteHangup() async throws {
                try await checkConnectedVoice(terminalGET: false)
            }

            func testTerminalGETClosesVoiceWithoutWebTimers() async throws {
                try await checkConnectedVoice(terminalGET: true)
            }

            private func checkConnectedVoice(terminalGET: Bool) async throws {
                try await withIsolatedDirectChat { _, peer, conversation in
                    let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String]
                    XCTAssertTrue(modes?.contains("audio") == true)
                    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap {
                        $0 as? UIWindowScene
                    }
                        .first {
                            $0.activationState == .foregroundActive
                        })
                    let root = UIViewController()
                    let window = UIWindow.make(scene: scene)
                        .byRootViewController(root)
                        .byHidden(false)
                    defer {
                        window.byHidden(true)
                        window.rootViewController = nil
                    }
                    let page = try XCTUnwrap(IMVideoCallVC(conversation: conversation["id"].text,
                                                           mode: .audio,
                                                           peer: peer.user))
                    page.simulatorCapture.useTestPackets = true
                    root.present(page,
                                 animated: false)
                    let web = try XCTUnwrap(page.content.subviews.compactMap {
                        $0 as? WKWebView
                    }.first)
                    defer {
                        page.simulatorCapture.stop()
                        root.dismiss(animated: false)
                    }
                    @MainActor func waitFor(_ state: String) async throws {
                        for _ in 0..<120 {
                            let status = try? await web.evaluateJavaScript("document.querySelector('.call-screen')?.dataset.status")
                            if status as? String == state {
                                return
                            }
                            try await Task.sleep(for: .milliseconds(100))
                        }
                        XCTFail("Did not reach " + state)
                    }
                    try await waitFor("outgoing")
                    let invitation = try await peer.action("calls/active?audio=1",
                                                           method: "GET")
                    let path = "calls/" + invitation["call"]["id"].text
                    let accepted = try await peer.action(path + "/accept")
                    let answer = try await web.callAsyncJavaScript("""
                        const other = window.testReceiver = new RTCPeerConnection();
                        await other.setRemoteDescription({ type: 'offer', sdp: offer });
                        await other.setLocalDescription(await other.createAnswer());
                        for (let i = 0; i < 60 && other.iceGatheringState !== 'complete'; i++) {
                            await new Promise(resolve => setTimeout(resolve, 50));
                        }
                        return other.localDescription.sdp;
                        """,
                                                                   arguments: ["offer": accepted["offer"].text],
                                                                   in: nil,
                                                                   contentWorld: .page)
                    _ = try await peer.action(path + "/answer",
                                              body: ["answer": .string(try XCTUnwrap(answer as? String))])
                    try await waitFor("connected")
                    let peerEnergy = """
                        const stats = await window.testReceiver.getStats();
                        return [...stats.values()].find(r => r.type === 'inbound-rtp' && r.kind === 'audio')?.totalAudioEnergy ?? 0;
                        """
                    let initial = try await web.callAsyncJavaScript(peerEnergy,
                                                                    arguments: [:],
                                                                    in: nil,
                                                                    contentWorld: .page)
                    // 暂停网页的主动轮询，保留 WebRTC 音频与原生心跳。
                    _ = try await web.evaluateJavaScript("""
                        Object.defineProperty(document, 'visibilityState', {configurable:true, value:'hidden'});
                        document.dispatchEvent(new Event('visibilitychange'));
                        true
                        """)
                    NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification,
                                                    object: UIApplication.shared)
                    if terminalGET {
                        // 隐藏期间收到最后一轮 GET，网页不调用 close，原生仍须回收。
                        let foreign = "/calls/" + UUID().uuidString.lowercased()
                        let blocked = try await web.callAsyncJavaScript("""
                            try {
                                await window.JobsIMCallBridge.request(path, 'GET');
                                return false;
                            } catch (error) {
                                return String(error).includes('CALL_SCOPE_MISMATCH');
                            }
                            """,
                                                                        arguments: ["path": foreign],
                                                                        in: nil,
                                                                        contentWorld: .page)
                        XCTAssertEqual(blocked as? Bool,
                                       true)
                        XCTAssertTrue(root.presentedViewController === page)
                        XCTAssertTrue(page.simulatorCapture.ready)
                        _ = try await peer.action(path + "/hangup")
                        let ended = try await web.callAsyncJavaScript("""
                            const response = await window.JobsIMCallBridge.request(path, 'GET');
                            return response.state;
                            """,
                                                                      arguments: ["path": "/" + path],
                                                                      in: nil,
                                                                      contentWorld: .page)
                        XCTAssertEqual(ended as? String,
                                       "ended")
                        XCTAssertFalse(page.simulatorCapture.ready)
                        for _ in 0..<30 where root.presentedViewController != nil {
                            try await Task.sleep(for: .milliseconds(100))
                        }
                        XCTAssertNil(root.presentedViewController)
                        XCTAssertNil(web.superview)
                        return
                    }
                    print("JobsIM test voice connected in background")
                    for _ in 0..<6 {
                        try await Task.sleep(for: .seconds(8))
                        XCTAssertTrue(root.presentedViewController === page)
                        let alive = try await peer.action(path + "/heartbeat")
                        XCTAssertEqual(alive["state"].text,
                                       "connected")
                    }
                    let after = try await web.callAsyncJavaScript(peerEnergy,
                                                                  arguments: [:],
                                                                  in: nil,
                                                                  contentWorld: .page)
                    XCTAssertGreaterThan(try XCTUnwrap(after as? Double),
                                         (initial as? Double ?? 0) + 0.05)
                    _ = try await peer.action(path + "/hangup")
                    for _ in 0..<130 where root.presentedViewController != nil {
                        try await Task.sleep(for: .milliseconds(100))
                    }
                    XCTAssertNil(root.presentedViewController)
                    XCTAssertFalse(page.simulatorCapture.ready)
                }
            }

            func testMacCaptureThroughSimulatorWebKit() async throws {
                try await withIsolatedDirectChat { sender, peer, conversation in
                    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap {
                        $0 as? UIWindowScene
                    }
                        .first {
                            $0.activationState == .foregroundActive
                        })
                    let root = UIViewController()
                    let window = UIWindow.make(scene: scene)
                        .byRootViewController(root)
                        .byHidden(false)
                    defer {
                        window.byHidden(true)
                        window.rootViewController = nil
                    }
                    let page = try XCTUnwrap(IMVideoCallVC(conversation: conversation["id"].text,
                                                           mode: .video,
                                                           peer: peer.user))
                    page.simulatorCapture.useTestPackets = true
                    let probe = try await page.simulatorCapture.probeForTesting()
                    let devices = try XCTUnwrap(JSONSerialization.jsonObject(with: probe) as? [String: [String: Any]])
                    for track in ["audio",
                                  "video"] {
                        XCTAssertNotNil(devices[track]?["available"] as? Int)
                        XCTAssertNotNil(devices[track]?["authorization"] as? String)
                    }
                    root.present(page,
                                 animated: false)
                    let web = try XCTUnwrap(page.content.subviews.compactMap {
                        $0 as? WKWebView
                    }.first)
                    var state = ""
                    for _ in 0..<80 {
                        state = (try? await web.evaluateJavaScript("document.querySelector('.call-screen')?.dataset.status") as? String) ?? ""
                        if ["outgoing",
                            "unavailable",
                            "mediaUnavailable"].contains(state) {
                            break
                        }
                        try await Task.sleep(for: .milliseconds(100))
                    }
                    XCTAssertEqual(state,
                                   "outgoing")
                    let tracks = try await web.evaluateJavaScript("""
                        (() => {
                            const stream = document.querySelector('.call-preview video')?.srcObject;
                            return window.jobsIMSimulatorCaptureSupported && window.JobsIMCallBridge.simulatorCapture
                                && stream?.getAudioTracks().length === 0 && stream?.getVideoTracks().length === 1
                                && document.querySelector('.call-preview video').muted
                                && document.querySelectorAll('.call-screen audio').length === 1
                                && stream.getTracks().every(track => track.readyState === 'live');
                        })()
                        """)
                    XCTAssertEqual(tracks as? Bool,
                                   true)
                    let signal = try await web.callAsyncJavaScript("""
                        const video = document.querySelector('.call-preview video');
                        if (!video?.srcObject) return false;
                        const canvas = document.createElement('canvas');
                        const surface = canvas.getContext('2d');
                        for (let i = 0; i < 40; i++) {
                            await new Promise(resolve => setTimeout(resolve, 50));
                            if (video.readyState < 2) continue;
                            surface.drawImage(video, 0, 0, 1, 1);
                            const [r, g, b] = surface.getImageData(0, 0, 1, 1).data;
                            if (b > 200 && r + g < 50) return true;
                        }
                        return false;
                        """,
                                                                   arguments: [:],
                                                                   in: nil,
                                                                   contentWorld: .page)
                    XCTAssertEqual(signal as? Bool,
                                   true)
                    let invitation = try await peer.action("calls/active?audio=1",
                                                           method: "GET")
                    XCTAssertEqual(invitation["call"]["conversationId"],
                                   conversation["id"])
                    _ = try await web.evaluateJavaScript("window.JobsIMCallBridge.close(); true")
                    for _ in 0..<50 where root.presentedViewController != nil {
                        try await Task.sleep(for: .milliseconds(100))
                    }
                    XCTAssertNil(root.presentedViewController)
                }
            }
        #endif

        func testCallPageLoadsWithIsolatedInstanceCA() async throws {
            try await withIsolatedDirectChat { receiver, caller, conversation in
                let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap {
                    $0 as? UIWindowScene
                }
                    .first {
                        $0.activationState == .foregroundActive
                    })
                let root = IMRootVC()
                let window = UIWindow.make(scene: scene)
                    .byRootViewController(root)
                    .byHidden(false)
                defer {
                    window.byHidden(true)
                    window.rootViewController = nil
                }
                _ = await receiver.synchronizeAuthoritatively()
                let modes: [IMVideoCallVC.Mode] = [.video,
                                                   .audio,
                                                   .video]
                for (index, mode) in modes.enumerated() {
                    let tab = index == 1 ? IMRootVC.messagesTabIndex : 0
                    root.selectedIndex = tab
                    let stack = try XCTUnwrap(root.selectedViewController as? UINavigationController)
                    if index == 2 {
                        stack.pushViewController(IMChatVC(conversation: conversation),
                                                 animated: false)
                        IMSyncCoordinator.shared.pause()
                    }
                    let previous = stack.topViewController
                    XCTAssertEqual(previous is IMChatVC,
                                   index == 2)
                    let id = UUID().uuidString.lowercased()
                    var offer = "v=0\r\nm=audio 9 UDP/TLS/RTP/SAVPF 111\r\n"
                    if mode == .video {
                        offer += "m=video 9 UDP/TLS/RTP/SAVPF 96\r\n"
                    }
                    let invitation = try await caller.action("calls",
                                                             body: [
                                                                 "id": .string(id),
                                                                 "mode": .string(mode.rawValue),
                                                                 "conversationId": conversation["id"],
                                                                 "offer": .string(offer),
                                                             ])
                    XCTAssertEqual(invitation["state"],
                                   .string("ringing"))
                    for _ in 0..<100 {
                        if root.presentedViewController is IMVideoCallVC {
                            break
                        }
                        try await Task.sleep(for: .milliseconds(100))
                    }
                    let page = try XCTUnwrap(root.presentedViewController as? IMVideoCallVC)
                    XCTAssertEqual(page.modalPresentationStyle,
                                   .fullScreen)
                    XCTAssertEqual(page.modalTransitionStyle,
                                   .coverVertical)
                    XCTAssertEqual(page.screenTitle,
                                   IMStrings.text(mode.titleKey))
                    let web = try XCTUnwrap(page.content.subviews.compactMap {
                        $0 as? WKWebView
                    }.first)
                    let selector = "main.call-screen[data-mode=\(mode.rawValue)][data-status=incoming]"
                    for _ in 0..<80 {
                        let ready = try? await web.evaluateJavaScript("!!document.querySelector('\(selector)')")
                        if ready as? Bool == true && !page.isBeingPresented {
                            break
                        }
                        try await Task.sleep(for: .milliseconds(100))
                    }
                    let title = try await web.evaluateJavaScript("document.querySelector('\(selector) .call-peer-name').textContent")
                    XCTAssertEqual(title as? String,
                                   caller.user["username"].text)
                    let status = try await web.callAsyncJavaScript("""
                        const value = await window.JobsIMCallBridge.request('/calls/active?audio=1', 'GET');
                        return window.isSecureContext && window.JobsIMCallBridge.fullscreen && value.call.id === expected
                            && !value.call.offer && !!document.querySelector('[data-action=accept]');
                        """,
                                                                   arguments: ["expected": id],
                                                                   in: nil,
                                                                   contentWorld: .page)
                    XCTAssertEqual(status as? Bool,
                                   true)
                    XCTAssertEqual(web.bounds.size,
                                   window.bounds.size)
                    try await Task.sleep(for: .milliseconds(350))
                    XCTAssertNil(page.content.subviews.first {
                        $0.accessibilityIdentifier == "call.cancelLoading"
                    })
                    self.capture(window,
                                 name: "Incoming-\(index)-" + mode.rawValue)
                    _ = try await web.evaluateJavaScript("document.querySelector('[data-action=reject]').click()")
                    for _ in 0..<60 {
                        if root.presentedViewController == nil {
                            break
                        }
                        try await Task.sleep(for: .milliseconds(100))
                    }
                    let result = try await caller.action("calls/" + id,
                                                         method: "GET")
                    XCTAssertEqual(result["state"],
                                   .string("rejected"))
                    XCTAssertNil(root.presentedViewController)
                    XCTAssertTrue(stack.topViewController === previous)
                    XCTAssertEqual(root.selectedIndex,
                                   tab)
                }
            }
        }

        private func capture(
            _ window: UIWindow,
            name: String
        ) {
            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                window.drawHierarchy(in: window.bounds,
                                     afterScreenUpdates: true)
            }
            let attachment = XCTAttachment(image: image)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        private final class DeniedMedia: NSObject,
                                         WKUIDelegate {

            func webView(
                _ webView: WKWebView,
                decideMediaCapturePermissionsFor origin: WKSecurityOrigin,
                initiatedBy frame: WKFrameInfo,
                type: WKMediaCaptureType
            ) async -> WKPermissionDecision {
                return .deny
            }
        }

        func testGroupDirectoryShowsVisibleMessageAndItsTime() async throws {
            try await withIsolatedDirectChat { account, peer, _ in
                let group = try await account.action("conversations",
                                                     body: ["kind": .string("group"),
                                                            "memberIds": .array([peer.user["id"]])])
                let id = group["id"].text
                let directory = await account.refreshGroups()
                let entry = try XCTUnwrap(directory.first {
                    $0["id"] == group["id"]
                })
                let blank = IMConversationListState.groupDirectoryRow(entry)
                XCTAssertEqual(blank["groupPreviewTime"],
                               .string(""))
                _ = await peer.synchronizeAuthoritatively()
                let admission = try await peer.resolveSendAdmission(id)
                let text = "刚回家"
                try await peer.send(text,
                                    conversation: id,
                                    admission: admission,
                                    clientID: UUID().uuidString)
                _ = await account.synchronizeAuthoritatively()
                let latest = try XCTUnwrap(account.cachedMessages(id).last)
                let row = IMConversationListState.groupDirectoryRow(entry)
                XCTAssertEqual(row["lastMessage"],
                               .string(text))
                XCTAssertEqual(row["groupPreviewTime"],
                               latest["createdAt"])
                let timestamp = IMMessageCell.messageTimestamp(latest["createdAt"].text)
                XCTAssertFalse(timestamp.isEmpty)
                let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap {
                    $0 as? UIWindowScene
                }
                    .first {
                        $0.activationState == .foregroundActive
                    })
                let page = IMContactsVC(mode: .groups)
                let window = UIWindow.make(scene: scene)
                    .byRootViewController(UINavigationController.make(page))
                    .byHidden(false)
                defer {
                    window.byHidden(true)
                    window.rootViewController = nil
                }
                window.layoutIfNeeded()
                let table = try XCTUnwrap(page.content.subviews.compactMap {
                    $0 as? UITableView
                }.first)
                for _ in 0..<60 where table.visibleCells.isEmpty {
                    try await Task.sleep(for: .milliseconds(100))
                }
                let cell = try XCTUnwrap(table.visibleCells.first)
                XCTAssertTrue(cell.accessibilityLabel?.contains(text) == true)
                XCTAssertTrue(cell.accessibilityLabel?.contains(timestamp) == true)
                try await Task.sleep(for: .milliseconds(350))
                self.capture(window,
                             name: "Group-directory-preview")

                let replacement = entry.setting("membershipGeneration",
                                                .string("999"))
                XCTAssertEqual(IMConversationListState.groupDirectoryRow(replacement)["lastMessage"],
                               .string(""))
                let view = IMJSON.object(["id": .string(id),
                                          "conversationId": .string(id),
                                          "hidden": .bool(true)])
                try account.store.save([view],
                                       collection: "self:conversation_view",
                                       namespace: account.namespace)
                XCTAssertEqual(IMConversationListState.groupDirectoryRow(entry)["lastMessage"],
                               .string(""))
                try account.store.remove(id,
                                         collection: "self:conversation_view",
                                         namespace: account.namespace)
                try IMChatHistoryCutoff.clear([latest],
                                              conversation: id,
                                              namespace: account.namespace)
                page.syncProjectionChanged()
                window.layoutIfNeeded()
                let cleared = try XCTUnwrap(table.visibleCells.first)
                XCTAssertFalse(cleared.accessibilityLabel?.contains(text) == true)
                XCTAssertFalse(cleared.accessibilityLabel?.contains(timestamp) == true)
            }
        }

        func testCallRecordSyncUpdatesOneBubbleForBothUsers() async throws {
            try await withIsolatedDirectChat { caller, receiver, conversation in
                let id = UUID().uuidString.lowercased()
                let chat = conversation["id"].text
                let body: [String: IMJSON] = [
                    "id": .string(id),
                    "conversationId": .string(chat),
                    "mode": .string("audio"),
                    "offer": .string("v=0\r\nm=audio 9 UDP/TLS/RTP/SAVPF 111\r\n"),
                ]
                for _ in 0..<2 {
                    _ = try await caller.action("calls",
                                                body: body)
                }
                @MainActor
                func record(
                    _ account: IMSession,
                    status: String
                ) async throws -> IMJSON {
                    for _ in 0..<20 {
                        _ = await account.synchronizeAuthoritatively()
                        let messages = account.cachedMessages(chat)
                        if let row = messages.first,
                           IMCallMessage(row)?.detail == IMStrings.text(status) {
                            XCTAssertEqual(messages.count,
                                           1)
                            XCTAssertEqual(row["clientMsgId"],
                                           .string("jobsim-call:" + id))
                            XCTAssertEqual(row["senderId"],
                                           caller.user["id"])
                            return row["id"]
                        }
                        try await Task.sleep(for: .milliseconds(200))
                    }
                    XCTFail(account.lastError ?? "Missing call record " + status)
                    return .null
                }
                let original = try await record(caller,
                                                status: "callPlaced")
                let incoming = try await record(receiver,
                                                status: "callPlaced")
                XCTAssertEqual(original,
                               incoming)
                _ = try await receiver.action("calls/" + id + "/reject")
                for account in [caller,
                                receiver] {
                    let updated = try await record(account,
                                                   status: "callDeclined")
                    XCTAssertEqual(original,
                                   updated)
                }
            }
        }

        func testDirectChatSendsOnceAndOffersBothCallModes() async throws {
            try await withIsolatedDirectChat { sender, peer, conversation in
                let id = conversation["id"].text
                XCTAssertEqual(conversation["kind"],
                               .string("direct"))
                let ready = await peer.synchronizeAuthoritatively()
                XCTAssertTrue(ready,
                              peer.lastError ?? "Peer sync unavailable")
                XCTAssertTrue(peer.cachedMessages(id).isEmpty)
                _ = try await peer.action("me/presence",
                                          method: "PATCH",
                                          body: ["online": .bool(true)])
                IMSyncCoordinator.shared.start()
                let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap {
                    $0 as? UIWindowScene
                }
                    .first {
                        $0.activationState == .foregroundActive
                    })
                let chat = IMChatVC(conversation: conversation)
                let navigation = UINavigationController.make(chat)
                let window = UIWindow.make(scene: scene)
                    .byRootViewController(navigation)
                    .byHidden(false)
                defer {
                    window.byHidden(true)
                }
                @MainActor
                func views(_ root: UIView) -> [UIView] {
                    return [root] + root.subviews.flatMap(views)
                }
                @MainActor
                func find(_ identifier: String) -> UIView? {
                    return views(chat.view).first {
                        $0.accessibilityIdentifier == identifier
                    }
                }
                for _ in 0..<120 {
                    if find("chat.composer.tool.audioCall") != nil {
                        break
                    }
                    try await Task.sleep(for: .milliseconds(100))
                }
                let text = "私聊联调 " + UUID().uuidString
                let input = try XCTUnwrap(find("chat.input") as? UITextView)
                input.byText(text)
                chat.textViewDidChange(input)
                window.layoutIfNeeded()
                let send = try XCTUnwrap(find("chat.send") as? UIButton)
                XCTAssertFalse(send.isHidden)
                XCTAssertTrue(send.isEnabled)
                send.sendActions(for: .touchUpInside)
                for _ in 0..<100 {
                    if sender.cachedMessages(id).contains(where: {
                        $0["text"].text == text && $0["status"].text.isEmpty
                    }) {
                        break
                    }
                    try await Task.sleep(for: .milliseconds(100))
                }
                XCTAssertEqual(input.text,
                               "")
                XCTAssertTrue(try sender.store.allOutbox(namespace: sender.namespace).isEmpty)
                let sent = sender.cachedMessages(id)
                XCTAssertEqual(sent.map {
                    $0["text"].text
                },
                               [text],
                               sender.lastError ?? "")
                let message = try XCTUnwrap(sent.first)
                XCTAssertTrue(message["status"].text.isEmpty)
                XCTAssertFalse(message["clientMsgId"].text.isEmpty)
                window.layoutIfNeeded()
                let table = try XCTUnwrap(views(chat.view).compactMap {
                    $0 as? UITableView
                }.first)
                XCTAssertEqual(table.numberOfRows(inSection: 0),
                               1)
                XCTAssertTrue(table.visibleCells.contains { cell in
                    return views(cell).compactMap {
                        $0 as? UILabel
                    }.contains {
                        $0.text?.contains(text) == true
                    }
                })
                for _ in 0..<10 {
                    if await peer.synchronizeAuthoritatively(),
                       !peer.cachedMessages(id).isEmpty {
                        break
                    }
                    try await Task.sleep(for: .milliseconds(200))
                }
                let received = peer.cachedMessages(id)
                XCTAssertEqual(received.map {
                    $0["text"].text
                },
                               [text],
                               peer.lastError ?? "")
                XCTAssertEqual(received.first?["id"],
                               message["id"])
                XCTAssertEqual(received.first?["clientMsgId"],
                               message["clientMsgId"])
                XCTAssertEqual(received.first?["senderId"],
                               sender.user["id"])
                _ = await peer.synchronizeAuthoritatively()
                _ = await sender.synchronizeAuthoritatively()
                XCTAssertEqual(peer.cachedMessages(id).count,
                               1)
                XCTAssertEqual(sender.cachedMessages(id).count,
                               1)

                let plus = try XCTUnwrap(find("chat.composerTools") as? UIButton)
                plus.sendActions(for: .touchUpInside)
                try await Task.sleep(for: .milliseconds(500))
                window.layoutIfNeeded()
                let video = try XCTUnwrap(find("chat.composer.tool.call") as? UIButton)
                let audio = try XCTUnwrap(find("chat.composer.tool.audioCall") as? UIButton)
                XCTAssertEqual(video.accessibilityLabel,
                               IMStrings.text("composerVideoCall"))
                XCTAssertEqual(audio.accessibilityLabel,
                               IMStrings.text("composerAudioCall"))
                let first = video.convert(video.bounds,
                                          to: window)
                let next = audio.convert(audio.bounds,
                                         to: window)
                XCTAssertTrue(window.bounds.contains(first))
                XCTAssertTrue(window.bounds.contains(next))
                XCTAssertEqual(first.midY,
                               next.midY,
                               accuracy: 1)
                XCTAssertEqual(first.maxX,
                               next.minX,
                               accuracy: 1)
                XCTAssertTrue(views(chat.view).contains {
                    ($0 as? UILabel)?.text == IMPresence.title(true) && !$0.isHidden
                })
                self.capture(window,
                             name: "Private-tools")
                window.overrideUserInterfaceStyle = .dark
                try await Task.sleep(for: .milliseconds(250))
                self.capture(window,
                             name: "Private-tools-dark")
                let denied = DeniedMedia()
                defer {
                    withExtendedLifetime(denied) {}
                }
                for (tool, title) in [(audio, "composerAudioCall"),
                                      (video, "composerVideoCall")] {
                    if tool === video {
                        plus.sendActions(for: .touchUpInside)
                        try await Task.sleep(for: .milliseconds(500))
                    }
                    let point = tool.convert(CGPoint(x: tool.bounds.midX,
                                                     y: tool.bounds.midY),
                                             to: window)
                    XCTAssertTrue(window.hitTest(point,
                                                 with: nil) === tool)
                    tool.sendActions(for: .touchUpInside)
                    let page = try XCTUnwrap(navigation.presentedViewController as? IMVideoCallVC)
                    page.loadViewIfNeeded()
                    let web = try XCTUnwrap(page.content.subviews.compactMap {
                        $0 as? WKWebView
                    }.first)
                    web.uiDelegate = denied
                    XCTAssertNil(page.content.subviews.first {
                        $0.accessibilityIdentifier == "call.cancelLoading"
                    })
                    XCTAssertTrue(navigation.topViewController === chat)
                    XCTAssertEqual(page.modalPresentationStyle,
                                   .fullScreen)
                    XCTAssertEqual(page.modalTransitionStyle,
                                   .coverVertical)
                    XCTAssertEqual(page.screenTitle,
                                   IMStrings.text(title))
                    for _ in 0..<80 {
                        let ready = try? await web.evaluateJavaScript("!!document.querySelector('[data-action=dismiss]')")
                        if ready as? Bool == true && !page.isBeingPresented {
                            break
                        }
                        try await Task.sleep(for: .milliseconds(100))
                    }
                    _ = try await web.evaluateJavaScript("document.querySelector('[data-action=dismiss]').click()")
                    for _ in 0..<50 {
                        if navigation.presentedViewController == nil && chat.view.window != nil {
                            break
                        }
                        try await Task.sleep(for: .milliseconds(100))
                    }
                    XCTAssertNil(navigation.presentedViewController)
                    XCTAssertTrue(navigation.topViewController === chat)
                }
            }
        }
    #endif
    func testLiveSyncUsesCanonicalFixedSecureWakeEndpoint() throws {
        let origin = try XCTUnwrap(URL(string: "https://chat.example:9443/site/api/"))
        XCTAssertEqual(IMAPIClient.liveSocketEndpoint(origin)?.absoluteString,
                       "wss://chat.example:9443/site/api/sync/live")
        for value in ["http://chat.example/api/",
                      "https://user@chat.example/api/",
                      "https://chat.example/api/?credential=secret",
                      "https://chat.example/api/#other"] {
            XCTAssertNil(IMAPIClient.liveSocketEndpoint(try XCTUnwrap(URL(string: value))))
        }
        XCTAssertTrue(IMAPIClient.isSyncHint(#"{"type":"sync_available","version":1}"#))
        for frame in [#"{"type":"sync_available","version":2}"#,
                      #"{"type":"sync_available","version":true}"#,
                      #"{"type":"sync_available","version":1,"cursor":"2"}"#,
                      #"{"type":"sync_available","version":1,"version":1}"#] {
            XCTAssertFalse(IMAPIClient.isSyncHint(frame))
        }
    }

    func testChatHistoryNoticeCountsOnlyNewlyAppendedVisiblePeerMessages() {
        func row(
            _ id: String,
            _ sequence: String,
            sender: String = "peer",
            conversation: String = "room",
            unavailable: Bool = false
        ) -> IMJSON {
            return .object([
                "id": .string(id), "senderId": .string(sender), "conversationId": .string(conversation),
                "creationEpoch": .string("1"), "creationSequence": .string(sequence),
                "contentUnavailable": .bool(unavailable),
            ])
        }
        let existing = row("current",
                           "23")
        let next = row("new",
                       "24")
        let values = [row("old-page",
                          "8"),
                      existing.setting("text",
                                       .string("Edited")),
                      next,
                      next,
                      row("own",
                          "25",
                          sender: "me"),
                      row("hidden",
                          "26",
                          unavailable: true),
                      row("other-chat",
                          "27",
                          conversation: "other"),
                      row("unknown",
                          "unknown"),
                      row("withdrawn",
                          "28").setting("deleted",
                                        .bool(true)),]
        XCTAssertEqual(IMChatVC.newMessageIDs(previous: [existing],
                                              current: values,
                                              currentUser: "me",
                                              conversation: "room"),
                       ["new"])
        XCTAssertTrue(IMChatVC.newMessageIDs(previous: [],
                                             current: values,
                                             currentUser: "me",
                                             conversation: "room").isEmpty)
        XCTAssertTrue(IMChatVC.newMessageIDs(previous: values,
                                             current: values,
                                             currentUser: "me",
                                             conversation: "room").isEmpty)
    }

    func testContactsAndGroupAuthorityLifecycle() async throws {
        let api = try IMIntegrationFixture.client()
        let a = try await IMIntegrationFixture.register(api)
        let b = try await IMIntegrationFixture.register(api)
        let c = try await IMIntegrationFixture.register(api)
        let ta = a["token"].text
        let tb = b["token"].text
        let tc = c["token"].text
        let request = try await api.request("contacts/requests",
                                            method: "POST",
                                            body: ["userId": b["user"]["id"], "requestId": .string(UUID().uuidString)],
                                            token: ta)
        let inbox = try await api.request("contacts",
                                          token: tb)
        XCTAssertTrue(
            inbox["requests"].list.contains {
                $0["id"] == request["id"] && $0["state"].text == "pending"
            })
        _ = try await api.request("contacts/requests/\(request["id"].text)/accept",
                                  method: "POST",
                                  token: tb)
        let accepted = try await api.request("contacts",
                                             token: ta)
        XCTAssertTrue(accepted["items"].list.contains {
            $0["id"] == b["user"]["id"]
        })
        _ = try await api.request("contacts/\(b["user"]["id"].text)",
                                  method: "DELETE",
                                  token: ta)
        let removed = try await api.request("contacts",
                                            token: tb)
        XCTAssertFalse(removed["items"].list.contains {
            $0["id"] == a["user"]["id"]
        })
        let refused = try await api.request("contacts/requests",
                                            method: "POST",
                                            body: ["userId": b["user"]["id"], "requestId": .string(UUID().uuidString)],
                                            token: tc)
        _ = try await api.request("contacts/requests/\(refused["id"].text)/reject",
                                  method: "POST",
                                  token: tb)
        for (peer, peerToken) in [(b, tb),
                                  (c, tc)] {
            let fresh = try await api.request("contacts/requests",
                                              method: "POST",
                                              body: ["userId": peer["user"]["id"], "requestId": .string(UUID().uuidString)],
                                              token: ta)
            _ = try await api.request("contacts/requests/" + fresh["id"].text + "/accept",
                                      method: "POST",
                                      token: peerToken)
        }
        let bc = try await api.request("contacts/requests",
                                       method: "POST",
                                       body: ["userId": c["user"]["id"], "requestId": .string(UUID().uuidString)],
                                       token: tb)
        _ = try await api.request("contacts/requests/" + bc["id"].text + "/accept",
                                  method: "POST",
                                  token: tc)
        let group = try await api.request("conversations",
                                          method: "POST",
                                          body: [
                "kind": .string("group"), "title": .string("Native lifecycle"),
                "memberIds": .array([b["user"]["id"],
                                     c["user"]["id"]]),
            ],
                                          token: ta)
        let path = "conversations/" + group["id"].text
        _ = try await api.request(path,
                                  method: "PATCH",
                                  body: ["title": .string("Renamed natively")],
                                  token: ta)
        do {
            _ = try await api.request(path,
                                      method: "PATCH",
                                      body: ["title": .string("Forbidden")],
                                      token: tb)
            XCTFail("Non-owner renamed")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.status,
                           403)
        }
        let beforeRemove = try await api.request(path + "/members",
                                                 token: ta)
        let cGeneration =
            beforeRemove["items"].list.first {
                $0["id"] == c["user"]["id"]
            }?["membershipGeneration"].text
            ?? ""
        XCTAssertFalse(cGeneration.isEmpty)
        _ = try await api.request(path + "/members/" + c["user"]["id"].text + "?membershipGeneration=" + cGeneration,
                                  method: "DELETE",
                                  token: ta)
        do {
            _ = try await api.request(path + "/messages?after=0",
                                      token: tc)
            XCTFail("Removed member read cloud history")
        } catch let error as IMAPIError {
            XCTAssertTrue([403,
                           404].contains(error.status))
        }
        _ = try await api.request(path,
                                  method: "PATCH",
                                  body: ["ownerId": b["user"]["id"]],
                                  token: ta)
        do {
            _ = try await api.request(path + "/members",
                                      method: "POST",
                                      body: ["userId": c["user"]["id"]],
                                      token: ta)
            XCTFail("Old owner invited")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.status,
                           403)
        }
        _ = try await api.request(path + "/members",
                                  method: "POST",
                                  body: ["userId": c["user"]["id"]],
                                  token: tb)
        let beforeLeave = try await api.request(path + "/members",
                                                token: ta)
        let aGeneration =
            beforeLeave["items"].list.first {
                $0["id"] == a["user"]["id"]
            }?["membershipGeneration"].text
            ?? ""
        XCTAssertFalse(aGeneration.isEmpty)
        _ = try await api.request(path + "/members/" + a["user"]["id"].text + "?membershipGeneration=" + aGeneration,
                                  method: "DELETE",
                                  token: ta)
        let members = try await api.request(path + "/members",
                                            token: tb)
        XCTAssertFalse(members["items"].list.contains {
            $0["id"] == a["user"]["id"]
        })
        _ = try await api.request("me",
                                  method: "PATCH",
                                  body: ["displayName": .string("Native governance peer")],
                                  token: tb)
        _ = try await api.request("conversations",
                                  method: "POST",
                                  body: [
                "kind": .string("group"), "title": .string("Native governance group"),
                "memberIds": .array([b["user"]["id"]]),
            ],
                                  token: ta)
        let incoming = try await IMIntegrationFixture.register(api)
        _ = try await api.request("contacts/requests",
                                  method: "POST",
                                  body: ["userId": a["user"]["id"], "requestId": .string(UUID().uuidString)],
                                  token: incoming["token"].text)
        _ = try await api.request("me",
                                  method: "PATCH",
                                  body: ["displayName": .string("Native incoming peer")],
                                  token: incoming["token"].text)
        let profile = UUID().uuidString
        let authoritative = try await api.request("me",
                                                  token: ta)
        try IMKeychain.write(ta,
                             key: profile + ":" + a["user"]["id"].text)
        UserDefaults.standard.set("https://127.0.0.1:8443",
                                  forKey: "instanceURL")
        UserDefaults.standard.set(profile,
                                  forKey: "instanceProfile")
        UserDefaults.standard.set("1",
                                  forKey: "epoch:" + profile)
        UserDefaults.standard.set(try JSONEncoder.make()
            .encode(authoritative),
                                  forKey: "user:" + profile)
        UserDefaults.standard.set(try IMIntegrationFixture.certificate().fingerprint,
                                  forKey: "instanceTrustFingerprint")
        let keys = ["instanceURL",
                    "instanceProfile",
                    "instanceDeployment",
                    "instanceTrustFingerprint",
                    "user:" + profile,
                    "epoch:" + profile,]
        let snapshot = Dictionary(
            uniqueKeysWithValues: keys.compactMap { key in
                UserDefaults.standard.object(forKey: key).map {
                    (key, $0)
                }
            })
        UserDefaults.standard.set(snapshot,
                                  forKey: "ui-fixture:governance")
        _ = try await api.request("blocks/\(b["user"]["id"].text)",
                                  method: "PUT",
                                  token: ta)
        do {
            _ = try await api.request("contacts/requests",
                                      method: "POST",
                                      body: ["userId": a["user"]["id"]],
                                      token: tb)
            XCTFail("Blocked request accepted")
        } catch let error as IMAPIError {
            XCTAssertTrue([403,
                           409].contains(error.status))
        }
        _ = try await api.request("blocks/\(b["user"]["id"].text)",
                                  method: "DELETE",
                                  token: ta)
        let unblocked = try await api.request("contacts",
                                              token: ta)
        XCTAssertFalse(unblocked["items"].list.contains {
            $0["id"] == b["user"]["id"]
        })
        _ = try await api.request("contacts/" + b["user"]["id"].text + "/reopen",
                                  method: "POST",
                                  body: ["requestId": .string(UUID().uuidString)],
                                  token: ta)
        let renewed = try await api.request("contacts/requests",
                                            method: "POST",
                                            body: ["userId": a["user"]["id"], "requestId": .string(UUID().uuidString)],
                                            token: tb)
        _ = try await api.request("contacts/requests/" + renewed["id"].text + "/accept",
                                  method: "POST",
                                  token: ta)
        do {
            _ = try await api.request("contacts/requests/" + request["id"].text + "/accept",
                                      method: "POST",
                                      token: tb)
            XCTFail("Old accepted request reopened relationship")
        } catch let error as IMAPIError {
            XCTAssertTrue([403,
                           409].contains(error.status))
        }

    }
    func testAvatarOperationReconciliationAndPrivateReports() async throws {
        let api = try IMIntegrationFixture.client()
        let account = try await IMIntegrationFixture.register(api)
        let token = account["token"].text
        let me = try await api.request("me",
                                       token: token)
        let file = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Avatar",
                                                            withExtension: "data"))
        let input = try Data(contentsOf: file)
        XCTAssertEqual(input.count,
                       258366)
        XCTAssertEqual(SHA256.hash(data: input).map {
            String(format: "%02x",
                   $0)
        }.joined(),
                       "be2cbcc9654b544d1fc0e762afe981d696f1ed3c9b8b8379187635990a0d55c9")
        let firstID = UUID().uuidString
        let form = ["requestId": firstID, "expectedVersion": me["profileVersion"].text]
        let first = try await api.upload(file,
                                         mimeType: "image/png",
                                         token: token,
                                         path: "me/avatar",
                                         form: form)
        XCTAssertEqual(first["status"].text,
                       "applied")
        let current = try await api.request("me",
                                            token: token)
        XCTAssertFalse(current["avatarURL"].text.isEmpty)
        _ = try await api.upload(file,
                                 mimeType: "image/png",
                                 token: token,
                                 path: "me/avatar",
                                 form: ["requestId": UUID().uuidString, "expectedVersion": current["profileVersion"].text])
        let latest = try await api.request("me",
                                           token: token)
        _ = try await api.upload(file,
                                 mimeType: "image/png",
                                 token: token,
                                 path: "me/avatar",
                                 form: form)
        let original = try await api.request("me/avatar/operations/" + firstID,
                                             token: token)
        XCTAssertEqual(original["current"],
                       .bool(false))
        let reconciled = try await api.request("me",
                                               token: token)
        XCTAssertEqual(reconciled["profileVersion"],
                       latest["profileVersion"])
        let avatarID = try XCTUnwrap(latest["avatarThumbnailURL"].text.split(separator: "/").last)
        let local = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        _ = try await api.download(String(avatarID),
                                   to: local,
                                   token: token,
                                   collection: "avatars")
        XCTAssertGreaterThan(try Data(contentsOf: local).count,
                             0)
        let reportID = UUID().uuidString
        let body: [String: IMJSON] = [
            "targetType": .string("user"), "targetId": account["user"]["id"],
            "reason": .string("Native verified report"), "requestId": .string(reportID),
        ]
        let report = try await api.request("reports",
                                           method: "POST",
                                           body: body,
                                           token: token)
        let repeatReport = try await api.request("reports",
                                                 method: "POST",
                                                 body: body,
                                                 token: token)
        XCTAssertEqual(report["id"],
                       repeatReport["id"])
        let own = try await api.request("reports",
                                        token: token)
        XCTAssertEqual(own["includesChatBodies"],
                       .bool(false))
        XCTAssertTrue(own["items"].list.contains {
            $0["id"] == report["id"]
        })
    }
    func testLANCertificateCodeHonorsBuildAndOriginBoundaries() throws {
        let fixture = try IMIntegrationFixture.certificate()
        let code = "399545"
        let address = "https://192.168.24.37:9443"
        let full = try IMTrustStore.prepareEnrollment(address: address,
                                                      certificate: fixture.certificateDER,
                                                      verification: fixture.fingerprint)
        XCTAssertEqual(full.certificate.fingerprint,
                       fixture.fingerprint)
        XCTAssertEqual(full.certificate.certificateDER,
                       fixture.certificateDER)
        XCTAssertThrowsError(try IMTrustStore.prepareEnrollment(address: address,
                                                                certificate: fixture.certificateDER,
                                                                verification: code,
                                                                permitsLocalCode: false))
        let downloaded = try IMTrustStore.prepareEnrollment(address: address,
                                                            certificate: fixture.certificateDER,
                                                            verification: fixture.fingerprint,
                                                            permitsLocalCode: false)
        XCTAssertEqual(downloaded.certificate.fingerprint,
                       fixture.fingerprint)
        #if DEBUG
            XCTAssertEqual(IMTrustStore.localCode(for: "00000001" + String(repeating: "0",
                                                                           count: 56)),
                           "000001")
            XCTAssertEqual(IMTrustStore.localCode(for: "ffffffff" + String(repeating: "0",
                                                                           count: 56)),
                           "967295")
            XCTAssertEqual(IMTrustStore.localCode(for: fixture.fingerprint),
                           code)
            for target in [address,
                           "https://10.0.0.12:443",
                           "https://172.16.0.1:9443",
                           "https://172.31.255.254:9443/"] {
                XCTAssertTrue(IMTrustStore.allowsLocalCode(for: target))
                let enrolled = try IMTrustStore.prepareEnrollment(address: target,
                                                                  certificate: fixture.certificateDER,
                                                                  verification: " \(code)\n")
                XCTAssertEqual(enrolled.certificate.fingerprint,
                               fixture.fingerprint)
                XCTAssertEqual(enrolled.certificate.address,
                               target)
                XCTAssertEqual(enrolled.certificate.certificateDER,
                               fixture.certificateDER)
                XCTAssertFalse(enrolled.certificate.permits(try XCTUnwrap(URL(string: "https://127.0.0.1:9443/api/bootstrap"))))
            }
        #else
            XCTAssertFalse(IMTrustStore.allowsLocalCode(for: address))
            XCTAssertThrowsError(try IMTrustStore.prepareEnrollment(address: address,
                                                                    certificate: fixture.certificateDER,
                                                                    verification: code))
        #endif
        for target in ["http://192.168.24.37:9443",
                       "https://192.168.24.37",
                       "https://192.168.24.37:0",
                       "https://192.168.24.37:65536",
                       "https://192.168.24.37:9443/api",
                       "https://user@192.168.24.37:9443",
                       "https://192.168.24.37:9443?query",
                       "https://192.168.24.37:9443#fragment",
                       "https://127.0.0.1:9443",
                       "https://172.15.0.1:9443",
                       "https://172.32.0.1:9443",
                       "https://100.64.0.1:9443",
                       "https://8.8.8.8:9443",
                       "https://192.168.01.1:9443",
                       "https://%31%30.0.0.1:9443",
                       "https://[fd00::1]:9443",
                       "https://chat.example:9443",
                       "https://fixture.trycloudflare.com:443"] {
            XCTAssertFalse(IMTrustStore.allowsLocalCode(for: target),
                           target)
            XCTAssertThrowsError(try IMTrustStore.prepareEnrollment(address: target,
                                                                    certificate: fixture.certificateDER,
                                                                    verification: code),
                                 target)
        }
        for invalidCode in ["399546",
                            "39954",
                            "٣٩٩٥٤٥",
                            "399 545",
                            "0399545"] {
            XCTAssertThrowsError(try IMTrustStore.prepareEnrollment(address: address,
                                                                    certificate: fixture.certificateDER,
                                                                    verification: invalidCode),
                                 invalidCode)
        }
        XCTAssertThrowsError(try IMTrustStore.prepareEnrollment(address: address,
                                                                certificate: Data("not a certificate".utf8),
                                                                verification: code))
        let publicAnchor = try IMTrustStore.prepareEnrollment(address: "https://chat.example:9443",
                                                              certificate: fixture.certificateDER,
                                                              verification: fixture.fingerprint)
        XCTAssertEqual(publicAnchor.certificate.fingerprint,
                       fixture.fingerprint)
    }

    func testLANCertificateCodeKeepsTrustSeparateFromReleaseStore() throws {
        let fixture = try IMIntegrationFixture.certificate()
        let address = "https://192.168.24.37:49173"
        let regularKey = "instanceCA:" + address
        let debugKey = "debugInstanceCA:" + address
        let defaults = UserDefaults.standard
        let previousRegular = defaults.object(forKey: regularKey)
        let previousDebug = defaults.object(forKey: debugKey)
        defer {
            defaults.set(previousRegular,
                         forKey: regularKey)
            defaults.set(previousDebug,
                         forKey: debugKey)
        }
        defaults.removeObject(forKey: regularKey)
        defaults.removeObject(forKey: debugKey)
        let store = IMTrustStore.shared
        #if DEBUG
            let local = try IMTrustStore.prepareEnrollment(address: address,
                                                           certificate: fixture.certificateDER,
                                                           verification: "399545")
            try store.save(local)
            XCTAssertNil(defaults.data(forKey: regularKey))
            XCTAssertEqual(store.certificate(for: address)?.fingerprint,
                           fixture.fingerprint)
        #else
            let earlierDebugAnchor = try IMInstanceCertificate(address: address,
                                                               certificate: fixture.certificateDER,
                                                               verifiedFingerprint: fixture.fingerprint)
            defaults.set(try JSONEncoder.make()
                .encode(earlierDebugAnchor),
                         forKey: debugKey)
            XCTAssertNil(store.certificate(for: address))
        #endif
        let full = try IMTrustStore.prepareEnrollment(address: address,
                                                      certificate: fixture.certificateDER,
                                                      verification: fixture.fingerprint)
        try store.save(full)
        XCTAssertNotNil(defaults.data(forKey: regularKey))
        XCTAssertEqual(store.certificate(for: address)?.fingerprint,
                       fixture.fingerprint)
        #if DEBUG
            XCTAssertNil(defaults.data(forKey: debugKey))
        #endif
        store.remove(address)
        XCTAssertNil(store.certificate(for: address))
    }

    #if DEBUG
        func testDebugDeploymentHandoffChecksFreshnessPrivateOriginAndCA() throws {
            let fixture = try IMIntegrationFixture.certificate()
            let deploymentID = UUID()
            let now = Date(timeIntervalSince1970: 2_000_000)
            func handoff(
                url: String,
                fingerprint: String,
                issuedAt: Int64 = 1_999_999
            ) -> IMDebugDeploymentHandoff {
                return IMDebugDeploymentHandoff(issuedAt: issuedAt,
                                                connection: .object([
                    "url": .string(url), "protocolVersion": .string("1"),
                    "deploymentId": .string(deploymentID.uuidString), "caSha256": .string(fingerprint),
                ]),
                                                certificate: fixture.certificateDER)
            }
            let address = "https://192.168.24.37:49173"
            let valid = handoff(url: address,
                                fingerprint: fixture.fingerprint)
            let candidate = try valid.verifiedCandidate()
            XCTAssertEqual(candidate.deploymentID,
                           deploymentID)
            XCTAssertEqual(candidate.certificate.address,
                           address)
            XCTAssertEqual(candidate.certificate.fingerprint,
                           fixture.fingerprint)
            XCTAssertTrue(valid.isNewer(than: 1_999_998,
                                        now: now))
            XCTAssertFalse(valid.isNewer(than: 1_999_999,
                                         now: now))
            XCTAssertFalse(handoff(url: address,
                                   fingerprint: fixture.fingerprint,
                                   issuedAt: 1_913_599)
                .isNewer(than: 0,
                         now: now))
            XCTAssertFalse(handoff(url: address,
                                   fingerprint: fixture.fingerprint,
                                   issuedAt: 2_000_121)
                .isNewer(than: 0,
                         now: now))
            XCTAssertThrowsError(try handoff(url: address,
                                             fingerprint: String(repeating: "0",
                                                                 count: 64))
                .verifiedCandidate())
            for invalid in ["https://192.168.24.37",
                            "https://192.168.24.37:49173/api",
                            "https://chat.example:443"] {
                XCTAssertThrowsError(try handoff(url: invalid,
                                                 fingerprint: fixture.fingerprint).verifiedCandidate())
            }
        }

        func testDebugDeploymentMoveRetainsDraftAndSessionOnlyForSameIdentityAndEpoch() throws {
            let session = IMSession(store: try IMLocalStore(path: ":memory:"))
            let fixture = try IMIntegrationFixture.certificate()
            let address = "https://192.168.24.37:49170"
            let newAddress = "https://192.168.24.37:49171"
            let profile = UUID().uuidString
            let deploymentID = UUID().uuidString
            let defaults = UserDefaults.standard
            let keys = ["instanceURL",
                        "instanceProfile",
                        "instanceDeployment",
                        "instanceTrustFingerprint"]
            let scopedKeys = ["debugInstanceCA:" + newAddress,
                              "epoch:" + profile]
            let oldValues = (keys + scopedKeys).map {
                defaults.object(forKey: $0)
            }
            defer {
                defaults.removeObject(forKey: "epoch:" + session.profile)
                for (key, value) in zip(keys + scopedKeys,
                                        oldValues) {
                    defaults.set(value,
                                 forKey: key)
                }
            }
            session.baseURL = URL(string: address)
            session.profile = profile
            session.deployment = deploymentID
            session.token = "debug-handoff-fixture-token"
            session.user = .object(["id": .string("fixture-account")])
            defaults.set(fixture.fingerprint,
                         forKey: "instanceTrustFingerprint")
            let trust = try IMInstanceCertificate(address: newAddress,
                                                  certificate: fixture.certificateDER,
                                                  verifiedFingerprint: fixture.fingerprint)
            try IMTrustStore.shared.saveDebugHandoffCertificate(trust)
            let priorNamespace = session.namespace
            let draft = IMJSON.object(["id": .string("fixture-draft"), "text": .string("Keep me")])
            try session.store.save([draft],
                                   collection: "drafts",
                                   namespace: priorNamespace)
            let descriptor = IMJSON.object([
                "verifiedURL": .string(newAddress), "deploymentId": .string(deploymentID),
                "trustFingerprint": .string(fixture.fingerprint), "restoreEpoch": .string("1"),
            ])

            session.useInstance(descriptor,
                                recordHistory: false,
                                source: .debugHandoff)
            XCTAssertEqual(session.baseURL?.absoluteString,
                           newAddress)
            XCTAssertEqual(session.namespace,
                           priorNamespace)
            XCTAssertEqual(session.token,
                           "debug-handoff-fixture-token")
            XCTAssertEqual(try session.store.list("drafts",
                                                  namespace: session.namespace),
                           [draft])
            XCTAssertEqual(IMTrustStore.shared.certificate(for: newAddress)?.fingerprint,
                           fixture.fingerprint)

            session.useInstance(descriptor.setting("restoreEpoch",
                                                   .string("2")),
                                recordHistory: false,
                                source: .debugHandoff)
            XCTAssertNil(session.token)
            XCTAssertNotEqual(session.profile,
                              profile)
            XCTAssertEqual(try session.store.list("drafts",
                                                  namespace: priorNamespace),
                           [draft])
        }
    #endif

    func testStrictInstanceTrustDoesNotUseSystemRootStore() async throws {
        let strict = try IMIntegrationFixture.client()
        let bootstrap = try await strict.request("bootstrap")
        XCTAssertFalse(bootstrap["deploymentId"].text.isEmpty)
        let system = IMAPIClient(baseURL: URL(string: "https://127.0.0.1:8443/api/")!)
        do {
            _ = try await system.request("bootstrap")
            XCTFail("Test device unexpectedly trusts local CA globally")
        } catch {
            XCTAssertFalse(error.localizedDescription.isEmpty)
        }
        let certificate = try IMIntegrationFixture.certificate()
        XCTAssertThrowsError(
            try IMInstanceCertificate(address: certificate.address,
                                      certificate: certificate.certificateDER,
                                      verifiedFingerprint: String(repeating: "0",
                                                                  count: 64)))
        XCTAssertFalse(certificate.permits(URL(string: "https://127.0.0.1:20443/api/")!))
    }
    func testCertificateRejectsWrongHostnameAndExpiredLeaf() throws {
        let certificate = try IMIntegrationFixture.certificate()
        let file = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "IntegrationServer",
                                       withExtension: "pem"))
        let pem = try String(contentsOf: file,
                             encoding: .utf8)
        let encoded = pem.components(separatedBy: "-----BEGIN CERTIFICATE-----")[1].components(
            separatedBy: "-----END CERTIFICATE-----")[0]
        let leaf = try XCTUnwrap(
            SecCertificateCreateWithData(nil,
                                         Data(base64Encoded: encoded,
                                              options: .ignoreUnknownCharacters)! as CFData))
        let root = try XCTUnwrap(SecCertificateCreateWithData(nil,
                                                              certificate.certificateDER as CFData))
        // These certificates are valid for two days. Test hostname checks within that interval.
        let fixtureDate = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-15T12:00:00Z"))
        func makeTrust(
            _ host: String,
            date: Date
        ) throws -> SecTrust {
            var trust: SecTrust?
            XCTAssertEqual(SecTrustCreateWithCertificates([leaf,
                                                           root] as CFArray,
                                                          SecPolicyCreateSSL(true,
                                                                             host as CFString),
                                                          &trust),
                           errSecSuccess)
            let value = try XCTUnwrap(trust)
            XCTAssertEqual(SecTrustSetVerifyDate(value,
                                                 date as CFDate),
                           errSecSuccess)
            return value
        }
        let evaluator = IMInstanceEvaluator(certificate: certificate)
        XCTAssertNoThrow(try evaluator.evaluate(makeTrust("127.0.0.1",
                                                          date: fixtureDate),
                                                forHost: "127.0.0.1"))
        XCTAssertThrowsError(
            try evaluator.evaluate(makeTrust("wrong.example.invalid",
                                             date: fixtureDate),
                                   forHost: "wrong.example.invalid"))
        XCTAssertThrowsError(
            try evaluator.evaluate(makeTrust("127.0.0.1",
                                             date: Date(timeIntervalSince1970: 4102444800)),
                                   forHost: "127.0.0.1"))
    }

}
