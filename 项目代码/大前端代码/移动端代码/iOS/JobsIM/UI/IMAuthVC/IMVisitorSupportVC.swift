//
//  IMVisitorSupportVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月26日，星期六.
//

import UIKit
import WebKit
import Security
import SnapKit
import JobsByUIKit
import JobsSwiftDSL
import JobsIMTransport

@MainActor
final class IMVisitorSupportVC: UIViewController,
                                WKNavigationDelegate {
    private let instance: URL
    private var browser: WKWebView?
    private static var stores: [String: WKWebsiteDataStore] = [:]

    init(instance: URL) {
        self.instance = instance
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = IMStrings.text("bindSupport")
        view.byBackgroundColor(IMUI.panel)
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .close,
                                                            primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })
        guard instance.scheme == "https",
              var link = URLComponents(url: instance,
                                       resolvingAgainstBaseURL: false) else {
            return
        }
        link.path = "/"
        link.fragment = nil
        link.queryItems = [URLQueryItem(name: "accountHelp",
                                        value: "1")]
        guard let url = link.url else {
            return
        }
        // Visitor cookies stay in this process and never share the app's authenticated session.
        let store = Self.stores[instance.absoluteString] ?? .nonPersistent()
        Self.stores[instance.absoluteString] = store
        let configuration = WKWebViewConfiguration.make {
            $0.byWebsiteDataStore(store)
        }
        let web = WKWebView.make(configuration: configuration)
            .byNavigationDelegate(self)
            .byAddTo(view) { [unowned self] make in
                make.edges.equalTo(self.view.safeAreaLayoutGuide)
            }
        browser = web
        web.load(URLRequest(url: url))
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
        guard webView === browser, IMSession.shared.baseURL == instance,
              let url = navigationAction.request.url,
              isInstance(scheme: url.scheme,
                         host: url.host,
                         port: url.port) else {
            return .cancel
        }
        if url.path == "/" && url.query == "accountHelp=1" {
            return .allow
        }
        if url.path == "/" {
            dismiss(animated: true)
        }
        return .cancel
    }

    private func isInstance(
        scheme: String?,
        host: String?,
        port: Int?
    ) -> Bool {
        return scheme == "https" && host?.lowercased() == instance.host?.lowercased()
            && (port ?? 443) == (instance.port ?? 443)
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
                  IMSession.shared.baseURL == instance else {
                return (.cancelAuthenticationChallenge, nil)
            }
            return (.useCredential, URLCredential(trust: trust))
        }
        return (.performDefaultHandling, nil)
    }
}
