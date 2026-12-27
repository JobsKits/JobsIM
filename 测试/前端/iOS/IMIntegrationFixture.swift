//
//  IMIntegrationFixture.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import XCTest
import Foundation
@testable import JobsIM  // JobsIM 应用测试入口
import JobsIMCore        // 即时通讯基础模型与协议
import JobsIMTransport   // 即时通讯请求与实例信任

@MainActor
final class IMTestValue<Value> {

    var value: Value

    init(_ value: Value) {
        self.value = value
    }
}

@MainActor
enum IMIntegrationFixture {

    static func certificate() throws -> IMInstanceCertificate {
        if ProcessInfo.processInfo.environment["JOBS_IM_NATIVE_MEDIA_FIXTURE"] == "1" {
            let file = try XCTUnwrap(
                Bundle(for: IMLifecycleTests.self).url(forResource: "SelfStatePublic",
                                                       withExtension: "json"))
            let fixture = try JSONDecoder.make()
                .decode(IMJSON.self,
                        from: Data(contentsOf: file))
            return try IMInstanceCertificate(address: fixture["url"].text,
                                             certificate: Data(fixture["caPEM"].text.utf8),
                                             verifiedFingerprint: fixture["fingerprint"].text)
        }
        let file = try XCTUnwrap(
            Bundle(for: IMLifecycleTests.self).url(forResource: "IntegrationCA",
                                                   withExtension: "pem"))
        return try IMInstanceCertificate(address: "https://127.0.0.1:8443",
                                         certificate: Data(contentsOf: file),
                                         verifiedFingerprint: "a5303379ba7fafcb197ed761a6ac132c6f9c2e762a06c205bba6d6372cb4a9d8")
    }
    static func client() throws -> IMAPIClient {
        let certificate = try certificate()
        let address = try XCTUnwrap(URL(string: certificate.address))
        try IMTrustStore.shared.save(certificate)
        return IMAPIClient(baseURL: IMSession.apiURL(address),
                           certificate: certificate)
    }
    static func register(
        _ client: IMAPIClient,
        requestID: String = UUID().uuidString
    ) async throws -> IMJSON {
        return try await client.request("auth/register",
                                        method: "POST",
                                        body: [
                "username": .string(
                    "native_" + UUID().uuidString.replacingOccurrences(of: "-",
                                                                       with: "").prefix(16)),
                "password": .string(UUID().uuidString + UUID().uuidString),
                "requestId": .string(requestID),
                "deviceName": .string("JobsIM native lifecycle test"),
            ])
    }
}
