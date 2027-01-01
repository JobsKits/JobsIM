//
//  IMIntegrationFixture.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import XCTest
import Security
import CryptoKit
import Foundation
@testable import JobsIM  // JobsIM 应用测试入口
import JobsIMCore        // 即时通讯基础模型与协议
import JobsIMStorage     // 隔离测试使用独立本地消息库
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

// 仅使用本轮专用 Debug 服务。真机上的 127.0.0.1 指向手机，不能代表开发机网关。
extension IMIntegrationFixture {

    static func sealedCertificate() throws -> IMInstanceCertificate {
        let environment = ProcessInfo.processInfo.environment
        guard environment["JOBS_IM_NATIVE_SEALED_TESTS"] == "1",
              environment["JOBS_IM_SYNC_INJECTED_TESTS"] != "1" else {
            throw IMAPIError(status: 0,
                             code: "NATIVE_TEST_GATEWAY_REQUIRED",
                             message: "需要隔离网关、IOS_TEST_REGISTRATION=1、JOBS_IM_NATIVE_SEALED_TESTS=1，且不能禁用测试网络")
        }
        let configuration = try XCTUnwrap(IMDeploymentConfiguration.bundled(),
                                          "请在测试宿主中提供隔离网关的部署地址.json")
        return try XCTUnwrap(configuration.bundledTrust(),
                             "需要 Debug 局域网实例及其信任证书.crt")
    }

    static func sealedClient(legacy: Bool = false) async throws -> IMAPIClient {
        let certificate = try sealedCertificate()
        let origin = try XCTUnwrap(URL(string: certificate.address))
        let api = IMAPIClient(baseURL: IMSession.apiURL(origin),
                              certificate: certificate)
        let descriptor = try await api.request("bootstrap")
        let deployment = try XCTUnwrap(IMDeploymentConfiguration.bundled()).deploymentId
        guard UUID(uuidString: descriptor["deploymentId"].text) == deployment,
              (descriptor["features"]["send_admission"] == .bool(true)) == !legacy,
              legacy || descriptor["features"]["e2ee_jim1"] == .bool(true) else {
            throw IMAPIError(status: 0,
                             code: "NATIVE_TEST_GATEWAY_MISMATCH",
                             message: "隔离服务实例标识或协议版本不符，请核对部署地址及旧版准备阶段")
        }
        return api
    }

    static func participant(
        _ api: IMAPIClient,
        test: XCTestCase,
        keepForUI: Bool = false
    ) async throws -> (IMJSON, IMSession) {
        let descriptor = try await api.request("bootstrap")
        let requestID = UUID().uuidString
        let store = try keepForUI ? IMSession.shared.store : IMLocalStore(path: ":memory:")
        let session = IMSession(store: store)
        session.profile = UUID().uuidString
        session.api = api
        session.baseURL = URL(string: try sealedCertificate().address)
        session.deployment = descriptor["deploymentId"].text
        session.restoreEpoch = descriptor["restoreEpoch"].text
        if keepForUI {
            try IMTrustStore.shared.save(sealedCertificate())
            let name = "native_" + UUID().uuidString.replacingOccurrences(of: "-",
                                                                          with: "").prefix(16)
            let reply = try await session.authentication.authenticate(mode: "register",
                                                                       username: String(name),
                                                                       password: UUID().uuidString + UUID().uuidString,
                                                                       otp: "",
                                                                       proposedRequestID: requestID,
                                                                       explicitNew: true,
                                                                       descriptor: descriptor)
            let device = try await session.sealedChat.crypto.register()
            XCTAssertEqual(device.status,
                           "active")
            return (reply, session)
        }
        let reply = try await register(api,
                                       requestID: requestID)
        session.user = reply["user"]
        let pair = try IMCredentialPair(response: reply,
                                        profile: session.profile,
                                        deploymentID: session.deployment,
                                        requestID: requestID)
        // 只清理本次随机新注册账号对应的私钥，绝不按服务或类型批量删除。
        let material = Data("\(session.deployment)\n\(pair.userID)".utf8)
        let scope = Data(SHA256.hash(data: material)).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        test.addTeardownBlock {
            UserDefaults.standard.removeObject(forKey: "JobsIM.verified." + scope)
            for role in ["sign", "decrypt"] {
                let query: [CFString: Any] = [
                    kSecClass: kSecClassKey,
                    kSecAttrKeyType: kSecAttrKeyTypeRSA,
                    kSecAttrKeyClass: kSecAttrKeyClassPrivate,
                    kSecAttrApplicationTag: Data("JobsIM.E2EE.v1.\(scope).\(role)".utf8)
                ]
                let status = SecItemDelete(query as CFDictionary)
                XCTAssertTrue(status == errSecSuccess || status == errSecItemNotFound,
                              "清理专用测试密钥失败 \(status)")
            }
        }
        session.credentialPair = pair
        session.token = pair.accessToken
        let device = try await session.sealedChat.crypto.register()
        XCTAssertEqual(device.userId,
                       pair.userID)
        XCTAssertEqual(device.status,
                       "active")
        return (reply, session)
    }

    static func sealedOriginal(
        _ text: String,
        conversation: IMJSON,
        session: IMSession,
        id: String = UUID().uuidString
    ) async throws -> IMJSON {
        let family = try XCTUnwrap(session.currentCredentialPair?.familyID)
        let wire = try await session.sealedChat.crypto.seal(text,
                                                            conversation: conversation["id"].text,
                                                            message: id)
        XCTAssertTrue(wire.hasPrefix("JIM1."))
        XCTAssertFalse(wire.contains(text))
        return .object([
            "id": .string(id), "clientMsgId": .string(id), "conversationId": conversation["id"],
            "type": .string("text"), "text": .string(wire), "senderId": session.user["id"],
            "restoreEpoch": .string(session.restoreEpoch), "sendAdmission": conversation["sendAdmission"],
            "originFamilyId": .string(family), "status": .string("queued")
        ])
    }

    static func postSealed(
        _ text: String,
        conversation: IMJSON,
        session: IMSession
    ) async throws -> IMJSON {
        let original = try await sealedOriginal(text,
                                                conversation: conversation,
                                                session: session)
        let api = try XCTUnwrap(session.api)
        let result = try await api.request("conversations/" + conversation["id"].text + "/messages",
                                           method: "POST",
                                           body: IMSession.wireFields(original.fields),
                                           token: session.token)
        XCTAssertEqual(result["clientMsgId"],
                       original["clientMsgId"])
        XCTAssertEqual(result["text"],
                       original["text"])
        return result
    }

    @discardableResult
    static func assertSealed(
        _ message: IMJSON,
        session: IMSession,
        expected: String? = nil
    ) async throws -> IMSealedContent {
        XCTAssertEqual(message["type"].text,
                       "text")
        XCTAssertTrue(message["text"].text.hasPrefix("JIM1."))
        XCTAssertTrue(message["attachmentId"].text.isEmpty)
        let clear = try await session.sealedChat.crypto.open(message["text"].text,
                                                             conversation: message["conversationId"].text,
                                                             message: message["clientMsgId"].text,
                                                             owner: message["senderId"].text)
        XCTAssertFalse(clear.legacy)
        if let expected {
            XCTAssertEqual(clear.text,
                           expected)
        }
        return clear
    }
}
