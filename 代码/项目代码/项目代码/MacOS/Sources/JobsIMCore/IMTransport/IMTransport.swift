//
//  IMTransport.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import CryptoKit
import Security
import Foundation

final class IMTransport: NSObject,
                         URLSessionTaskDelegate {

    let root: URL
    private let anchor: SecCertificate?
    var trustID: String {
        guard let anchor else {
            return "system"
        }
        let der = SecCertificateCopyData(anchor) as Data
        return Data(SHA256.hash(data: der)).base64EncodedString()
    }

    init(
        origin: String,
        caData: Data?
    ) throws {
        let text = origin.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parts = URLComponents(string: text),
              parts.scheme?.lowercased() == "https",
              let host = parts.host,
              !host.isEmpty,
              parts.user == nil,
              parts.password == nil,
              parts.query == nil,
              parts.fragment == nil,
              ["", "/"].contains(parts.percentEncodedPath),
              (1...65535).contains(parts.port ?? 443),
              !text.contains("\\"),
              !text.contains("%"),
              let root = parts.url else {
            throw IMClientError("INVALID_ORIGIN")
        }
        self.root = root
        if let caData {
            guard caData.count <= 1_048_576 else {
                throw IMClientError("INVALID_CA")
            }
            let certificate: Data
            if let pem = String(data: caData,
                                encoding: .utf8) {
                let rows = pem.split(whereSeparator: \.isNewline)
                guard rows.first == "-----BEGIN CERTIFICATE-----",
                      rows.last == "-----END CERTIFICATE-----",
                      let decoded = Data(base64Encoded: rows.dropFirst().dropLast().joined()) else {
                    throw IMClientError("INVALID_CA")
                }
                certificate = decoded
            } else {
                certificate = caData
            }
            guard let anchor = SecCertificateCreateWithData(nil,
                                                           certificate as CFData) else {
                throw IMClientError("INVALID_CA")
            }
            self.anchor = anchor
        } else {
            anchor = nil
        }
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        let protection = challenge.protectionSpace
        let delimiters = CharacterSet(charactersIn: "[]")
        let peer = protection.host.trimmingCharacters(in: delimiters)
        let origin = root.host?.trimmingCharacters(in: delimiters)
        guard protection.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              peer.lowercased() == origin?.lowercased(),
              protection.port == (root.port ?? 443),
              let trust = protection.serverTrust else {
            completionHandler(.cancelAuthenticationChallenge,
                              nil)
            return
        }
        guard let anchor else {
            completionHandler(.performDefaultHandling,
                              nil)
            return
        }
        // 只在这个实例会话内信任导入的根，仍检查主机名和有效期。
        let policy = SecPolicyCreateSSL(true,
                                        peer as CFString)
        guard SecTrustSetPolicies(trust,
                                  policy) == errSecSuccess,
              SecTrustSetAnchorCertificates(trust,
                                            [anchor] as CFArray) == errSecSuccess,
              SecTrustSetAnchorCertificatesOnly(trust,
                                                true) == errSecSuccess,
              SecTrustEvaluateWithError(trust,
                                        nil) else {
            completionHandler(.cancelAuthenticationChallenge,
                              nil)
            return
        }
        completionHandler(.useCredential,
                          URLCredential.make(trust: trust))
    }
}
