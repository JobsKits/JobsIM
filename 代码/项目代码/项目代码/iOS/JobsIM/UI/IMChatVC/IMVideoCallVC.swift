//
//  IMVideoCallVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月3日，星期四.
//

import UIKit
import WebKit
import Security
import JobsIMCore       // 即时通讯基础模型与协议
import JobsByUIKit      // UIKit 控件与配置封装
import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
final class IMVideoCallVC: IMBaseVC,
                           WKNavigationDelegate,
                           WKUIDelegate,
                           WKScriptMessageHandlerWithReply {
    private let conversation: String
    private let incoming: Bool
    private let instance: URL
    private let namespace: IMNamespace
    private let family: String
    private var callID: String?
    private var browser: WKWebView?
    private static let handler = "jobsIMCall"

    init?(
        conversation: String,
        incoming: Bool = false
    ) {
        let session = IMSession.shared
        guard let instance = session.baseURL, instance.scheme == "https",
              let family = session.currentCredentialPair?.familyID else {
            return nil
        }
        self.conversation = conversation
        self.incoming = incoming
        self.instance = instance
        self.namespace = session.namespace
        self.family = family
        super.init(nibName: nil,
                   bundle: nil)
        screenTitle = IMStrings.text("composerVideoCall")
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        let controller = configuration.userContentController
        controller.addScriptMessageHandler(self,
                                           contentWorld: .page,
                                           name: Self.handler)
        let source = """
            window.JobsIMCallBridge = Object.freeze({
                request(path, method, body) {
                    return window.webkit.messageHandlers.jobsIMCall.postMessage({path, method, body: body ?? {}});
                },
                close() {
                    return window.webkit.messageHandlers.jobsIMCall.postMessage({close: true});
                }
            });
            """
        controller.addUserScript(WKUserScript(source: source,
                                              injectionTime: .atDocumentStart,
                                              forMainFrameOnly: true))
        let browser = WKWebView(frame: view.bounds,
                                configuration: configuration)
        browser.translatesAutoresizingMaskIntoConstraints = false
        browser.navigationDelegate = self
        browser.uiDelegate = self
        self.browser = browser
        view.addSubview(browser)
        NSLayoutConstraint.activate([
            browser.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            browser.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            browser.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            browser.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        guard var page = URLComponents(url: instance,
                                       resolvingAgainstBaseURL: false) else { return }
        page.path = "/rtc-call/"
        page.queryItems = [
            URLQueryItem(name: "conversationId",
                         value: conversation),
            URLQueryItem(name: "locale",
                         value: IMStrings.effectiveLanguage),
        ]
        if incoming {
            page.queryItems?.append(URLQueryItem(name: "incoming",
                                                 value: "1"))
        }
        if let url = page.url {
            browser.load(URLRequest(url: url))
        }
        onNotification(UIApplication.didEnterBackgroundNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.leaveCall()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if navigationController?.topViewController !== self {
            endCall()
        }
    }

    private func leaveCall() {
        endCall()
        byIMPop(animated: false)
    }

    private func endCall() {
        removeAllNotifications()
        browser?.configuration.userContentController.removeScriptMessageHandler(forName: Self.handler,
                                                                                contentWorld: .page)
        browser?.stopLoading()
        browser?.removeFromSuperview()
        browser = nil
        guard let id = callID, session.ownsSynchronization(namespace: namespace,
                                                           family: family) else { return }
        callID = nil
        Task { [session, family] in
            _ = try? await session.action("calls/" + id + "/hangup",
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
        guard action.targetFrame?.isMainFrame == true, let url = action.request.url,
              isInstance(scheme: url.scheme,
                         host: url.host,
                         port: url.port),
              ["/rtc-call", "/rtc-call/"].contains(url.path) else {
            return .cancel
        }
        return .allow
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        guard browser != nil else { return }
        let alert = UIAlertController(title: IMStrings.text("composerVideoCall"),
                                      message: error.localizedDescription,
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: IMStrings.text("cancel"),
                                      style: .cancel) { [weak self] _ in
            self?.leaveCall()
        })
        present(alert,
                animated: true)
    }

    func webView(
        _ webView: WKWebView,
        didReceive challenge: URLAuthenticationChallenge
    ) async
        -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        let space = challenge.protectionSpace
        if space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           isInstance(scheme: space.protocol,
                      host: space.host,
                      port: space.port),
           let trust = space.serverTrust,
           let anchor = IMTrustStore.shared.certificate(for: instance.absoluteString),
           let cert = SecCertificateCreateWithData(nil,
                                                   anchor.certificateDER as CFData) {
            guard SecTrustSetAnchorCertificates(trust,
                                                [cert] as CFArray) == errSecSuccess,
                  SecTrustSetAnchorCertificatesOnly(trust,
                                                    true) == errSecSuccess,
                  SecTrustEvaluateWithError(trust,
                                            nil) else {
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
        let allowed = frame.isMainFrame && isInstance(origin)
            && session.ownsSynchronization(namespace: namespace,
                                           family: family)
        return allowed ? .prompt : .deny
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) async -> (Any?, String?) {
        guard browser != nil, message.frameInfo.isMainFrame, isInstance(message.frameInfo.securityOrigin),
              session.ownsSynchronization(namespace: namespace,
                                          family: family),
              let parameters = message.body as? [String: Any] else {
            return (nil, "CALL_SESSION_UNAVAILABLE")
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
        guard let path = parameters["path"] as? String, let method = parameters["method"] as? String else {
            throw unavailable
        }
        let data = try JSONSerialization.data(withJSONObject: parameters["body"] ?? [:])
        let fields = try JSONDecoder().decode([String: IMJSON].self,
                                              from: data)
        let parts = path.split(separator: "/").map(String.init)
        if path == "/calls", method == "POST", fields["conversationId"]?.text == conversation {
            // The server authorizes the conversation and binds the returned call to this device.
        } else if path == "/calls/active", method == "GET" {
            // Only expose an invitation from the conversation that opened this page.
        } else if path == "/calls/ice?conversationId=" + conversation, method == "GET" {
            // TURN credentials can only be requested for the current conversation.
        } else if parts.count >= 2, parts[0] == "calls", parts[1] == callID,
                  path == "/" + parts.joined(separator: "/"),
                  (parts.count == 2 && method == "GET"
                    || parts.count == 3 && method == "POST"
                      && ["accept", "answer", "reject", "hangup", "heartbeat"].contains(parts[2])) {
            // Subsequent operations are scoped to the call returned by the server.
        } else {
            throw unavailable
        }
        let value = try await session.action(String(path.dropFirst()),
                                             method: method,
                                             body: fields,
                                             synchronizationFamily: family)
        guard browser != nil else {
            if path == "/calls", value["conversationId"].text == conversation,
               UUID(uuidString: value["id"].text) != nil {
                _ = try? await session.action("calls/" + value["id"].text + "/hangup",
                                              synchronizationFamily: family)
            }
            throw unavailable
        }
        if path == "/calls/active" {
            guard value["call"]["conversationId"].text == conversation else {
                return .object(["call": .null])
            }
            callID = value["call"]["id"].text
        } else if path == "/calls" {
            guard value["conversationId"].text == conversation else { throw unavailable }
            callID = value["id"].text
        }
        return value
    }
}
