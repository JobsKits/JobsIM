//
//  IMDeploymentConfiguration.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import Foundation
import JobsIMTransport

struct IMDeploymentConfiguration: Decodable {
    let mode: String
    let url: String
    let deploymentId: UUID

    static func bundled(in bundle: Bundle = .main) -> IMDeploymentConfiguration? {
        guard let resource = bundle.url(forResource: "部署地址", withExtension: "json"),
            let data = try? Data(contentsOf: resource), data.count <= 4096,
            let value = try? JSONDecoder().decode(Self.self, from: data),
            let origin = URLComponents(string: value.url), origin.scheme == "https",
            origin.host != nil, let port = origin.port, (1...65535).contains(port),
            origin.user == nil, origin.password == nil, origin.query == nil, origin.fragment == nil,
            origin.path.isEmpty, ["debug", "online"].contains(value.mode)
        else { return nil }
        return value
    }

    @MainActor
    func bundledTrust(in bundle: Bundle = .main) throws -> IMInstanceCertificate? {
        guard mode == "debug" else { return nil }
        #if DEBUG
            guard IMTrustStore.allowsLocalCode(for: url),
                let archive = bundle.url(forResource: "信任证书", withExtension: "crt")
            else { return nil }
            let certificate = try Data(contentsOf: archive)
            guard certificate.count < 65536 else { throw IMSession.SessionError.invalidInstance }
            return try IMInstanceCertificate(
                address: url, certificate: certificate,
                verifiedFingerprint: IMInstanceCertificate.sha256Fingerprint(of: certificate))
        #else
            return nil
        #endif
    }
}

enum IMRemoteCertificate {
    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }

    static func downloadURL(from text: String) -> URL? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = value.contains("://") ? value : "https://" + value
        guard var parts = URLComponents(string: address), parts.scheme == "https",
            let host = parts.host, !host.isEmpty,
            parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil,
            ["", "/", "/ca.crt"].contains(parts.percentEncodedPath)
        else { return nil }
        parts.path = "/ca.crt"
        return parts.url
    }

    static func download(from text: String) async throws -> Data {
        guard let url = downloadURL(from: text) else { throw URLError(.badURL) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 15
        let session = URLSession(configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        var request = URLRequest(url: url)
        request.setValue("true", forHTTPHeaderField: "ngrok-skip-browser-warning")
        let (stream, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
            response.expectedContentLength < 65536
        else { throw URLError(.badServerResponse) }
        var result = Data()
        for try await byte in stream {
            guard result.count < 65535 else { throw URLError(.dataLengthExceedsMaximum) }
            result.append(byte)
        }
        guard !result.isEmpty else { throw URLError(.zeroByteResource) }
        return result
    }
}
