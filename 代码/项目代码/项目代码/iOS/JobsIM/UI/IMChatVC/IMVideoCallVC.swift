//
//  IMVideoCallVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月3日，星期四.
//

import UIKit
import WebKit
import Security
import AVFoundation
import SnapKit          // 自动布局约束
import JobsIMCore       // 即时通讯基础模型与协议
import JobsByUIKit      // UIKit 控件与配置封装
import JobsSwiftDSL     // WebKit 链式配置
import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
final class IMVideoCallVC: IMBaseVC,
                           WKNavigationDelegate,
                           WKUIDelegate,
                           WKScriptMessageHandlerWithReply {

    enum Mode: String {

        case video
        case audio

        init?(signal: IMJSON) {
            let value = signal["mode"]
            self.init(rawValue: value == .null ? "video" : value.text)
        }

        var titleKey: String {
            return self == .audio ? "composerAudioCall" : "composerVideoCall"
        }

        func allows(_ capture: WKMediaCaptureType) -> Bool {
            return self == .video || capture == .microphone
        }
    }

    private let mode: Mode
    private let conversation: String
    private let incomingID: String?
    private let peer: IMJSON
    private var accepted = false
    private let systemAnswered: Bool
    private var avatarTask: Task<Void, Never>?
    private var isLeaving = false
    private var confirmedEnd = false
    private let instance: URL
    private let namespace: IMNamespace
    private let family: String
    private var callID: String?
    private var outgoingID: String?
    private var browser: WKWebView?
    #if targetEnvironment(simulator)
        let simulatorCapture = IMSimulatorCapture()
        private let captureBridge = """
            simulatorCapture: true,
            capture(command) {
                return window.webkit.messageHandlers.jobsIMCall.postMessage({capture: command});
            },
            """
    #else
        private let captureBridge = ""
    #endif
    private static let handler = "jobsIMCall"
    private static let terminalStates: Set<String> = ["rejected",
                                                      "ended",
                                                      "expired"]
    private let audioSession = IMCallAudioSession()
    private var heartbeat: Task<Void, Never>?
    private var lastContact = ContinuousClock.now
    private var loadingExit: UIButton?
    private var loadingTask: Task<Void, Never>?

    init?(
        conversation: String,
        mode: Mode = .video,
        incomingID: String? = nil,
        systemAnswered: Bool = false,
        peer: IMJSON = .null
    ) {
        let session = IMSession.shared
        if let incomingID,
           UUID(uuidString: incomingID) == nil {
            return nil
        }
        guard let instance = session.baseURL,
              instance.scheme == "https",
              let family = session.currentCredentialPair?.familyID else {
            return nil
        }
        self.mode = mode
        self.conversation = conversation
        self.incomingID = incomingID
        self.systemAnswered = systemAnswered && incomingID != nil
        self.peer = peer
        self.callID = incomingID
        self.instance = instance
        self.namespace = session.namespace
        self.family = family
        super.init(nibName: nil,
                   bundle: nil)
        screenTitle = IMStrings.text(mode.titleKey)
        hidesScreenHeader = true
        byModalPresentationStyle(.fullScreen)
        modalTransitionStyle = .coverVertical
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .lightContent
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.byBackgroundColor(.black)
        content.byBackgroundColor(.black)
        content.snp.remakeConstraints { make in
            make.edges.equalToSuperview()
        }
        let configuration = WKWebViewConfiguration.make { config in
            config.byWebsiteDataStore(.nonPersistent())
                .byAllowsInlineMediaPlayback()
                .byMediaTypesRequiringUserActionForPlayback([])
        }
        let name = peer.firstText("username",
                                  "displayName")
        let encodedName = (try? JSONEncoder().encode(name)).map {
            String(decoding: $0,
                   as: UTF8.self)
        } ?? "\"\""
        let source = """
            window.JobsIMCallBridge = Object.freeze({
                audio: true,
                fullscreen: true,
                backgroundAudio: true,
                systemAnswerID: "\(systemAnswered ? incomingID ?? "" : "")",
                callState(status) {
                    return window.webkit.messageHandlers.jobsIMCall.postMessage({callState: status});
                },
                \(captureBridge)
                peerName: \(encodedName),
                request(path, method, body) {
                    return window.webkit.messageHandlers.jobsIMCall.postMessage({path, method, body: body ?? {}});
                },
                close() {
                    return window.webkit.messageHandlers.jobsIMCall.postMessage({close: true});
                }
            });
            const callReady = new MutationObserver(() => {
                if (document.querySelector('.call-screen [data-action], .native-video-call button')) {
                    callReady.disconnect();
                    window.webkit.messageHandlers.jobsIMCall.postMessage({ready: true});
                }
            });
            callReady.observe(document, {childList: true, subtree: true});
            """
        configuration.userContentController.byAddHandlerWithReply(self,
                                                                  name: Self.handler,
                                                                  in: .page)
            .byAddUserScript(source: source,
                             injectionTime: .atDocumentStart,
                             forMainFrameOnly: true)
        let browser = WKWebView.make(configuration: configuration)
            .byNavigationDelegate(self)
            .byUIDelegate(self)
            .byAddTo(content) { make in
                make.edges.equalToSuperview()
            }
        browser.isOpaque = false
        browser.scrollView.byContentInsetAdjustmentBehavior(.never)
            .byScrollEnabled(false)
        self.browser = browser
        // 正常载入时不闪现第二套按钮。页面卡住仍可从底部退出。
        loadingTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled,
                  let self,
                  self.browser != nil else {
                return
            }
            let button = IMUI.button(IMStrings.text("close")) { [weak self] in
                self?.leaveCall()
            }.byTitleColor(.white)
                .byBackgroundColor(.systemRed)
                .byAccessibilityIdentifier("call.loadingExit")
            button.layer.cornerRadius = 24
            button.byAddTo(content) { make in
                make.bottom.equalTo(self.view.safeAreaLayoutGuide).offset(-44)
                make.centerX.equalToSuperview()
                make.height.equalTo(48)
                make.width.greaterThanOrEqualTo(96)
            }
            loadingExit = button
            if systemAnswered {
                try? await Task.sleep(for: .seconds(13))
                if !Task.isCancelled {
                    leaveCall()
                }
            }
        }
        guard var page = URLComponents(url: instance,
                                       resolvingAgainstBaseURL: false) else {
            return
        }
        page.path = "/rtc-call/"
        page.queryItems = [URLQueryItem(name: "conversationId",
                                        value: conversation),
                           URLQueryItem(name: "mode",
                                        value: mode.rawValue),
                           URLQueryItem(name: "locale",
                                        value: IMStrings.effectiveLanguage),]
        if incomingID != nil {
            page.queryItems?.append(URLQueryItem(name: "incoming",
                                                 value: "1"))
        }
        if let url = page.url {
            browser.loadRequest(URLRequest(url: url))
        }
        onNotification(UIApplication.didEnterBackgroundNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.enteredBackground()
        }
    }

    // 只有对端应答已经应用、媒体接通后才能发心跳，提前发送会清掉主叫尚未读取的应答。
    private func updateCallState(_ state: String) {
        guard !confirmedEnd else {
            return
        }
        if ["ended",
            "unavailable",
            "mediaUnavailable"].contains(state) {
            stopHeartbeat()
            audioSession.stop()
            if systemAnswered {
                leaveCall()
            }
            return
        }
        guard mode == .audio,
              state == "connected",
              let id = callID,
              heartbeat == nil,
              incomingID == nil || accepted else {
            return
        }
        lastContact = .now
        heartbeat = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled,
                      let self,
                      self.callID == id else {
                    return
                }
                await self.maintainVoiceCall(id)
            }
        }
    }

    private func maintainVoiceCall(_ id: String) async {
        guard session.ownsSynchronization(namespace: namespace,
                                          family: family) else {
            leaveCall()
            return
        }
        // 前台页面正常轮询时不重复发送。切后台或网页定时器暂停时由原生接管。
        guard lastContact.duration(to: .now) >= .seconds(12) else {
            return
        }
        do {
            let result = try await session.action("calls/" + id + "/heartbeat",
                                                  synchronizationFamily: family)
            guard !Task.isCancelled,
                  callID == id else {
                return
            }
            let state = result["state"].text
            guard matchesCall(result,
                              id: id),
                  state == "connected" || Self.terminalStates.contains(state) else {
                throw IMAPIError(status: 502,
                                 code: "CALL_SCOPE_MISMATCH",
                                 message: "Invalid heartbeat response")
            }
            guard state == "connected" else {
                finishSignaling()
                return
            }
            lastContact = .now
        } catch {
            guard !Task.isCancelled,
                  callID == id else {
                return
            }
            let status = (error as? IMAPIError)?.status ?? 0
            if [401,
                403,
                404,
                409].contains(status) {
                finishSignaling()
            } else if lastContact.duration(to: .now) >= .seconds(40) {
                leaveCall()
            }
        }
    }

    private func stopHeartbeat() {
        heartbeat?.cancel()
        heartbeat = nil
    }

    private func matchesCall(
        _ signal: IMJSON,
        id: String
    ) -> Bool {
        return signal["id"].text == id
            && signal["conversationId"].text == conversation
            && signal["direction"].text == (incomingID == nil ? "outgoing" : "incoming")
            && Mode(signal: signal) == mode
    }

    // 信令已结束，不再补发挂断。后台的网页定时器可能已经暂停。
    private func finishSignaling() {
        guard !confirmedEnd,
              !isLeaving,
              let browser else {
            return
        }
        confirmedEnd = true
        finishSystemCall()
        callID = nil
        stopHeartbeat()
        audioSession.stop()
        #if targetEnvironment(simulator)
            simulatorCapture.stop()
        #endif
        guard UIApplication.shared.applicationState == .active else {
            leaveCall()
            return
        }
        // 前台留给网页显示结束状态的时间，原生退出不依赖网页回调。
        Task { [weak self, weak browser] in
            try? await Task.sleep(for: .milliseconds(750))
            guard !Task.isCancelled,
                  let self,
                  let browser,
                  self.browser === browser else {
                return
            }
            self.leaveCall()
        }
    }

    private func enteredBackground() {
        if mode != .audio || (heartbeat == nil && !systemAnswered) {
            leaveCall()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed || presentingViewController == nil {
            endCall()
        }
    }

    override func syncProjectionChanged() {
        if !session.ownsSynchronization(namespace: namespace,
                                        family: family) {
            leaveCall()
        }
    }

    private func leaveCall() {
        guard !isLeaving else {
            return
        }
        isLeaving = true
        endCall()
        dismiss(animated: UIApplication.shared.applicationState == .active)
    }

    private func clearLoadingExit() {
        loadingTask?.cancel()
        loadingTask = nil
        loadingExit?.removeFromSuperview()
        loadingExit = nil
    }

    func systemEnded() {
        leaveCall()
    }

    private func finishSystemCall() {
        if systemAnswered,
           let incomingID,
           let id = UUID(uuidString: incomingID) {
            IMSystemCalls.shared.finish(id)
        }
    }

    func systemAudioChanged(_ active: Bool) {
        guard systemAnswered,
              !isLeaving else {
            return
        }
        browser?.setAllMediaPlaybackSuspended(!active,
                                              completionHandler: nil)
    }

    func setSystemMute(
        _ muted: Bool,
        completion: @escaping (Bool) -> Void
    ) {
        guard systemAnswered,
              let browser,
              !isLeaving,
              !confirmedEnd else {
            completion(false)
            return
        }
        Task { [weak self, weak browser] in
            let applied = try? await browser?.callAsyncJavaScript("return window.jobsIMSetSystemMute?.(muted) === true",
                                                                  arguments: ["muted": muted],
                                                                  in: nil,
                                                                  contentWorld: .page)
            completion(self?.isLeaving == false && self?.browser === browser && applied as? Bool == true)
        }
    }

    private func endCall() {
        finishSystemCall()
        clearLoadingExit()
        stopHeartbeat()
        audioSession.stop()
        #if targetEnvironment(simulator)
            simulatorCapture.stop()
        #endif
        avatarTask?.cancel()
        avatarTask = nil
        removeAllNotifications()
        browser?.configuration.userContentController.byRemoveHandler(named: Self.handler,
                                                                     in: .page)
        browser?.setAllMediaPlaybackSuspended(true,
                                              completionHandler: nil)
        browser?.setMicrophoneCaptureState(.none,
                                           completionHandler: nil)
        if mode == .video {
            browser?.setCameraCaptureState(.none,
                                           completionHandler: nil)
        }
        browser?.byStopLoading()
            .removeFromSuperview()
        browser = nil
        let id = callID
        callID = nil
        guard let id,
              session.ownsSynchronization(namespace: namespace,
                                          family: family) else {
            return
        }
        let operation = incomingID != nil && !accepted ? "reject" : "hangup"
        Task { [session, family] in
            _ = try? await session.action("calls/" + id + "/" + operation,
                                          synchronizationFamily: family)
        }
    }

    private func isInstance(
        scheme: String?,
        host: String?,
        port: Int?
    ) -> Bool {
        return scheme == "https" && host?.lowercased() == instance.host?.lowercased()
            && (port ?? 443) == (instance.port ?? 443)
    }

    private func isInstance(_ origin: WKSecurityOrigin) -> Bool {
        return isInstance(scheme: origin.protocol,
                          host: origin.host,
                          port: origin.port == 0 ? nil : origin.port)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor action: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
        guard action.targetFrame?.isMainFrame == true,
              let url = action.request.url,
              isInstance(scheme: url.scheme,
                         host: url.host,
                         port: url.port),
              ["/rtc-call",
               "/rtc-call/"].contains(url.path) else {
            return .cancel
        }
        return .allow
    }

    func webView(
        _ webView: WKWebView,
        didFinish navigation: WKNavigation!
    ) {
        let path = peer.firstText("avatarThumbnailURL",
                                  "avatarURL")
        guard !path.isEmpty,
              webView === browser else {
            return
        }
        // 通话先展示，头像随后按本人当前会话的权限加载。
        avatarTask?.cancel()
        avatarTask = Task { [weak self, namespace] in
            guard let image = await IMAvatarLoader.image(path,
                                                         namespace: namespace),
                  let data = image.jpegData(compressionQuality: 0.85),
                  !Task.isCancelled,
                  let self,
                  let browser = self.browser,
                  session.ownsSynchronization(namespace: namespace,
                                              family: family) else {
                return
            }
            let avatar = "data:image/jpeg;base64," + data.base64EncodedString()
            _ = try? await browser.callAsyncJavaScript("window.dispatchEvent(new CustomEvent('jobsIMPeerAvatar', {detail: avatar}))",
                                                       arguments: ["avatar": avatar],
                                                       in: nil,
                                                       contentWorld: .page)
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if browser === webView {
            leaveCall()
        }
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        guard browser != nil else {
            return
        }
        if systemAnswered {
            leaveCall()
            return
        }
        let alert = UIAlertController.make(title: IMStrings.text(mode.titleKey),
                                           message: error.localizedDescription,
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("close"),
                                           style: .cancel) { [weak self] in
            self?.leaveCall()
        })
        IMUI.presentDialog(alert,
                           on: self)
    }

    func webView(
        _ webView: WKWebView,
        respondTo challenge: URLAuthenticationChallenge
    ) async
        -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        let space = challenge.protectionSpace
        guard webView === browser,
              space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              isInstance(scheme: space.protocol,
                         host: space.host,
                         port: space.port),
              let trust = space.serverTrust else {
            return (.cancelAuthenticationChallenge, nil)
        }
        if let anchor = IMTrustStore.shared.certificate(for: instance.absoluteString) {
            guard anchor.address == instance.absoluteString,
                  let cert = SecCertificateCreateWithData(nil,
                                                          anchor.certificateDER as CFData) else {
                return (.cancelAuthenticationChallenge, nil)
            }
            let policy = SecPolicyCreateSSL(true,
                                            space.host as CFString)
            guard SecTrustSetPolicies(trust,
                                      policy) == errSecSuccess,
                  SecTrustSetAnchorCertificates(trust,
                                                [cert] as CFArray) == errSecSuccess,
                  SecTrustSetAnchorCertificatesOnly(trust,
                                                    true) == errSecSuccess else {
                return (.cancelAuthenticationChallenge, nil)
            }
            let trusted = await withCheckedContinuation { continuation in
                let status = SecTrustEvaluateAsyncWithError(trust,
                                                            .main) { _, accepted, _ in
                    continuation.resume(returning: accepted)
                }
                if status != errSecSuccess {
                    continuation.resume(returning: false)
                }
            }
            guard trusted,
                  browser === webView,
                  session.ownsSynchronization(namespace: namespace,
                                              family: family) else {
                return (.cancelAuthenticationChallenge, nil)
            }
            return (.useCredential, URLCredential(trust: trust))
        }
        return (.performDefaultHandling, nil)
    }

    func webView(
        _ webView: WKWebView,
        decideMediaCapturePermissionsFor origin: WKSecurityOrigin,
        initiatedBy frame: WKFrameInfo,
        type: WKMediaCaptureType
    ) async -> WKPermissionDecision {
        #if targetEnvironment(simulator)
            // 模拟器上的 WebKit 默认提供循环测试音和测试图。旧页面也不得使用。
            return .deny
        #else
            func isCurrentCall() -> Bool {
                guard let url = webView.url else {
                    return false
                }
                return webView === browser && frame.isMainFrame && isInstance(origin)
                    && isInstance(scheme: url.scheme,
                                  host: url.host,
                                  port: url.port)
                    && ["/rtc-call",
                        "/rtc-call/"].contains(url.path)
                    && mode.allows(type) && !isLeaving && !confirmedEnd
                    && (UIApplication.shared.applicationState != .background
                        || (systemAnswered && mode == .audio && IMSystemCalls.shared.audioActive
                            && AVCaptureDevice.authorizationStatus(for: .audio) == .authorized))
                    && session.ownsSynchronization(namespace: namespace,
                                                   family: family)
            }
            guard isCurrentCall(),
                  await IMCallAudioSession.authorize(type),
                  isCurrentCall() else {
                return .deny
            }
            do {
                try await audioSession.start(video: mode == .video,
                                             systemManaged: systemAnswered)
                return isCurrentCall() ? .grant : .deny
            } catch {
                return .deny
            }
        #endif
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) async -> (Any?, String?) {
        guard let browser,
              message.webView === browser,
              message.frameInfo.isMainFrame,
              isInstance(message.frameInfo.securityOrigin),
              session.ownsSynchronization(namespace: namespace,
                                          family: family),
              let parameters = message.body as? [String: Any] else {
            return (nil, "CALL_SESSION_UNAVAILABLE")
        }
        #if targetEnvironment(simulator)
            if let command = parameters["capture"] as? String {
                // 结束时中断在途读取是正常收尾，避免网页把它误判为设备故障。
                func finishedCaptureReply() -> (Any?, String?) {
                    if command == "start" {
                        if self.browser === browser {
                            self.leaveCall()
                        }
                        return (nil, "CALL_SESSION_UNAVAILABLE")
                    }
                    return ([String: String](), nil)
                }
                guard !confirmedEnd else {
                    return finishedCaptureReply()
                }
                do {
                    let packet = try await simulatorCapture.handle(command,
                                                                   mode: mode)
                    guard !confirmedEnd,
                          self.browser === browser else {
                        return finishedCaptureReply()
                    }
                    if command == "start",
                       mode == .audio {
                        try await audioSession.start(video: false)
                    }
                    return (packet, nil)
                } catch {
                    simulatorCapture.stop()
                    if confirmedEnd {
                        return finishedCaptureReply()
                    }
                    return (nil, "MAC_CAPTURE_UNAVAILABLE")
                }
            }
        #endif
        if let state = parameters["callState"] as? String {
            updateCallState(state)
            return (true, nil)
        }
        if parameters["ready"] as? Bool == true {
            clearLoadingExit()
            return (true, nil)
        }
        if parameters["close"] as? Bool == true {
            leaveCall()
            return (true, nil)
        }
        do {
            let result = try await request(parameters)
            let data = try JSONEncoder().encode(result)
            return (try JSONSerialization.jsonObject(with: data,
                                                     options: .fragmentsAllowed), nil)
        } catch {
            return (nil, (error as? IMAPIError)?.code ?? "CALL_REQUEST_FAILED")
        }
    }

    private func request(_ parameters: [String: Any]) async throws -> IMJSON {
        let unavailable = IMAPIError(status: 403,
                                     code: "CALL_SCOPE_MISMATCH",
                                     message: "Invalid call request")
        guard !isLeaving,
              !confirmedEnd,
              let browser,
              let path = parameters["path"] as? String,
              let method = parameters["method"] as? String else {
            throw unavailable
        }
        #if targetEnvironment(simulator)
            if method == "POST",
               path == "/calls" || path.hasSuffix("/accept"),
               !simulatorCapture.ready {
                throw unavailable
            }
        #endif
        let data = try JSONSerialization.data(withJSONObject: parameters["body"] ?? [:])
        let fields = try JSONDecoder().decode([String: IMJSON].self,
                                              from: data)
        let parts = path.split(separator: "/").map(String.init)
        let active = path == "/calls/active?audio=1" || path == "/calls/active"
        let requestedID: String?
        if path == "/calls",
           incomingID == nil,
           method == "POST",
           fields["conversationId"]?.text == conversation,
           Mode(signal: .object(fields)) == mode,
           let id = fields["id"]?.text,
           UUID(uuidString: id) != nil,
           outgoingID == nil || outgoingID == id {
            // 丢包后允许原单重试，同一页面不绑定第二通呼叫。
            outgoingID = id
            requestedID = id
        } else if active,
                  method == "GET" {
            guard incomingID != nil else {
                return .object(["call": .null])
            }
            requestedID = nil
        } else if path == "/calls/ice?conversationId=" + conversation,
                  method == "GET" {
            requestedID = nil
        } else if parts.count >= 2,
                  parts[0] == "calls",
                  parts[1] == callID,
                  path == "/" + parts.joined(separator: "/"),
                  (parts.count == 2 && method == "GET"
                    || parts.count == 3 && method == "POST"
                      && ["accept",
                          "answer",
                          "reject",
                          "hangup",
                          "heartbeat"].contains(parts[2])) {
            requestedID = parts[1]
        } else {
            throw unavailable
        }
        let value = try await session.action(String(path.dropFirst()),
                                             method: method,
                                             body: fields,
                                             synchronizationFamily: family)
        guard !confirmedEnd,
              session.ownsSynchronization(namespace: namespace,
                                          family: family) else {
            throw unavailable
        }
        if let requestedID,
           !matchesCall(value,
                        id: requestedID) {
            throw unavailable
        }
        let state = value["state"].text
        guard !isLeaving,
              self.browser === browser else {
            // 取消时可能尚在拨号或接听。仅补偿本次请求确实建立的通话。
            if let requestedID,
               ["ringing",
                "accepted",
                "connected"].contains(state),
               path == "/calls" || path.hasSuffix("/accept") {
                _ = try? await session.action("calls/" + requestedID + "/hangup",
                                              synchronizationFamily: family)
            }
            throw unavailable
        }
        if active {
            guard let incomingID,
                  callID == incomingID,
                  matchesCall(value["call"],
                              id: incomingID) else {
                return .object(["call": .null])
            }
        } else if let requestedID {
            if path == "/calls" {
                callID = requestedID
            }
            guard callID == requestedID else {
                throw unavailable
            }
            if Self.terminalStates.contains(state) {
                finishSignaling()
            } else if path.hasSuffix("/accept") {
                accepted = true
            } else if path.hasSuffix("/heartbeat"),
                      state == "connected" {
                lastContact = .now
            }
        }
        return value
    }
}
