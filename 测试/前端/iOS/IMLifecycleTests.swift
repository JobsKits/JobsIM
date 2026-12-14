//
//  IMLifecycleTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import XCTest
import Security
import CryptoKit
import Foundation
@testable import JobsIM           // JobsIM 应用测试入口
import JobsIMCore                 // 即时通讯基础模型与协议
import JobsIMStorage              // 即时通讯本地存储
@testable import JobsIMTransport  // 即时通讯请求与实例信任

@MainActor
final class IMLifecycleTests: XCTestCase {
    func testLiveSyncUsesCanonicalFixedSecureWakeEndpoint() throws {
        let origin = try XCTUnwrap(URL(string: "https://chat.example:9443/site/api/"))
        XCTAssertEqual(IMAPIClient.liveSocketEndpoint(origin)?.absoluteString, "wss://chat.example:9443/site/api/sync/live")
        for value in ["http://chat.example/api/", "https://user@chat.example/api/",
                      "https://chat.example/api/?credential=secret", "https://chat.example/api/#other"] {
            XCTAssertNil(IMAPIClient.liveSocketEndpoint(try XCTUnwrap(URL(string: value))))
        }
        XCTAssertTrue(IMAPIClient.isSyncHint(#"{"type":"sync_available","version":1}"#))
        for frame in [#"{"type":"sync_available","version":2}"#, #"{"type":"sync_available","version":true}"#,
                      #"{"type":"sync_available","version":1,"cursor":"2"}"#,
                      #"{"type":"sync_available","version":1,"version":1}"#] {
            XCTAssertFalse(IMAPIClient.isSyncHint(frame))
        }
    }

    func testChatHistoryNoticeCountsOnlyNewlyAppendedVisiblePeerMessages() {
        func row(_ id: String, _ sequence: String, sender: String = "peer", conversation: String = "room",
                 unavailable: Bool = false) -> IMJSON {
            return .object([
                "id": .string(id), "senderId": .string(sender), "conversationId": .string(conversation),
                "creationEpoch": .string("1"), "creationSequence": .string(sequence),
                "contentUnavailable": .bool(unavailable),
            ])
        }
        let existing = row("current", "23")
        let next = row("new", "24")
        let values = [
            row("old-page", "8"), existing.setting("text", .string("Edited")), next, next,
            row("own", "25", sender: "me"), row("hidden", "26", unavailable: true),
            row("other-chat", "27", conversation: "other"),
            row("unknown", "unknown"), row("withdrawn", "28").setting("deleted", .bool(true)),
        ]
        XCTAssertEqual(IMChatVC.newMessageIDs(
            previous: [existing], current: values, currentUser: "me", conversation: "room"), ["new"])
        XCTAssertTrue(IMChatVC.newMessageIDs(
            previous: [], current: values, currentUser: "me", conversation: "room").isEmpty)
        XCTAssertTrue(IMChatVC.newMessageIDs(
            previous: values, current: values, currentUser: "me", conversation: "room").isEmpty)
    }

    func testContactsAndGroupAuthorityLifecycle() async throws {
        let api = try IMIntegrationFixture.client()
        let a = try await IMIntegrationFixture.register(api)
        let b = try await IMIntegrationFixture.register(api)
        let c = try await IMIntegrationFixture.register(api)
        let ta = a["token"].text, tb = b["token"].text, tc = c["token"].text
        let request = try await api.request(
            "contacts/requests", method: "POST",
            body: ["userId": b["user"]["id"], "requestId": .string(UUID().uuidString)], token: ta)
        let inbox = try await api.request("contacts", token: tb)
        XCTAssertTrue(
            inbox["requests"].list.contains { $0["id"] == request["id"] && $0["state"].text == "pending" })
        _ = try await api.request("contacts/requests/\(request["id"].text)/accept", method: "POST", token: tb)
        let accepted = try await api.request("contacts", token: ta)
        XCTAssertTrue(accepted["items"].list.contains { $0["id"] == b["user"]["id"] })
        _ = try await api.request("contacts/\(b["user"]["id"].text)", method: "DELETE", token: ta)
        let removed = try await api.request("contacts", token: tb)
        XCTAssertFalse(removed["items"].list.contains { $0["id"] == a["user"]["id"] })
        let refused = try await api.request(
            "contacts/requests", method: "POST",
            body: ["userId": b["user"]["id"], "requestId": .string(UUID().uuidString)], token: tc)
        _ = try await api.request("contacts/requests/\(refused["id"].text)/reject", method: "POST", token: tb)
        for (peer, peerToken) in [(b, tb), (c, tc)] {
            let fresh = try await api.request(
                "contacts/requests", method: "POST",
                body: ["userId": peer["user"]["id"], "requestId": .string(UUID().uuidString)], token: ta)
            _ = try await api.request(
                "contacts/requests/" + fresh["id"].text + "/accept", method: "POST", token: peerToken)
        }
        let bc = try await api.request(
            "contacts/requests", method: "POST",
            body: ["userId": c["user"]["id"], "requestId": .string(UUID().uuidString)], token: tb)
        _ = try await api.request("contacts/requests/" + bc["id"].text + "/accept", method: "POST", token: tc)
        let group = try await api.request(
            "conversations", method: "POST",
            body: [
                "kind": .string("group"), "title": .string("Native lifecycle"),
                "memberIds": .array([b["user"]["id"], c["user"]["id"]]),
            ], token: ta)
        let path = "conversations/" + group["id"].text
        _ = try await api.request(
            path, method: "PATCH", body: ["title": .string("Renamed natively")], token: ta)
        do {
            _ = try await api.request(
                path, method: "PATCH", body: ["title": .string("Forbidden")], token: tb);
            XCTFail("Non-owner renamed")
        } catch let error as IMAPIError { XCTAssertEqual(error.status, 403) }
        let beforeRemove = try await api.request(path + "/members", token: ta)
        let cGeneration =
            beforeRemove["items"].list.first { $0["id"] == c["user"]["id"] }?["membershipGeneration"].text
            ?? ""
        XCTAssertFalse(cGeneration.isEmpty)
        _ = try await api.request(
            path + "/members/" + c["user"]["id"].text + "?membershipGeneration=" + cGeneration,
            method: "DELETE", token: ta)
        do {
            _ = try await api.request(path + "/messages?after=0", token: tc);
            XCTFail("Removed member read cloud history")
        } catch let error as IMAPIError { XCTAssertTrue([403, 404].contains(error.status)) }
        _ = try await api.request(path, method: "PATCH", body: ["ownerId": b["user"]["id"]], token: ta)
        do {
            _ = try await api.request(
                path + "/members", method: "POST", body: ["userId": c["user"]["id"]], token: ta);
            XCTFail("Old owner invited")
        } catch let error as IMAPIError { XCTAssertEqual(error.status, 403) }
        _ = try await api.request(
            path + "/members", method: "POST", body: ["userId": c["user"]["id"]], token: tb)
        let beforeLeave = try await api.request(path + "/members", token: ta)
        let aGeneration =
            beforeLeave["items"].list.first { $0["id"] == a["user"]["id"] }?["membershipGeneration"].text
            ?? ""
        XCTAssertFalse(aGeneration.isEmpty)
        _ = try await api.request(
            path + "/members/" + a["user"]["id"].text + "?membershipGeneration=" + aGeneration,
            method: "DELETE", token: ta)
        let members = try await api.request(path + "/members", token: tb)
        XCTAssertFalse(members["items"].list.contains { $0["id"] == a["user"]["id"] })
        _ = try await api.request(
            "me", method: "PATCH", body: ["displayName": .string("Native governance peer")], token: tb)
        _ = try await api.request(
            "conversations", method: "POST",
            body: [
                "kind": .string("group"), "title": .string("Native governance group"),
                "memberIds": .array([b["user"]["id"]]),
            ], token: ta)
        let incoming = try await IMIntegrationFixture.register(api)
        _ = try await api.request(
            "contacts/requests", method: "POST",
            body: ["userId": a["user"]["id"], "requestId": .string(UUID().uuidString)],
            token: incoming["token"].text)
        _ = try await api.request(
            "me", method: "PATCH", body: ["displayName": .string("Native incoming peer")],
            token: incoming["token"].text)
        let profile = UUID().uuidString
        let authoritative = try await api.request("me", token: ta)
        try IMKeychain.write(ta, key: profile + ":" + a["user"]["id"].text)
        UserDefaults.standard.set("https://127.0.0.1:8443", forKey: "instanceURL")
        UserDefaults.standard.set(profile, forKey: "instanceProfile")
        UserDefaults.standard.set("1", forKey: "epoch:" + profile)
        UserDefaults.standard.set(try JSONEncoder.make().encode(authoritative), forKey: "user:" + profile)
        UserDefaults.standard.set(
            try IMIntegrationFixture.certificate().fingerprint, forKey: "instanceTrustFingerprint")
        let keys = [
            "instanceURL", "instanceProfile", "instanceDeployment", "instanceTrustFingerprint",
            "user:" + profile, "epoch:" + profile,
        ]
        let snapshot = Dictionary(
            uniqueKeysWithValues: keys.compactMap { key in
                UserDefaults.standard.object(forKey: key).map { (key, $0) }
            })
        UserDefaults.standard.set(snapshot, forKey: "ui-fixture:governance")
        _ = try await api.request("blocks/\(b["user"]["id"].text)", method: "PUT", token: ta)
        do {
            _ = try await api.request(
                "contacts/requests", method: "POST", body: ["userId": a["user"]["id"]], token: tb);
            XCTFail("Blocked request accepted")
        } catch let error as IMAPIError { XCTAssertTrue([403, 409].contains(error.status)) }
        _ = try await api.request("blocks/\(b["user"]["id"].text)", method: "DELETE", token: ta)
        let unblocked = try await api.request("contacts", token: ta)
        XCTAssertFalse(unblocked["items"].list.contains { $0["id"] == b["user"]["id"] })
        _ = try await api.request(
            "contacts/" + b["user"]["id"].text + "/reopen", method: "POST",
            body: ["requestId": .string(UUID().uuidString)], token: ta)
        let renewed = try await api.request(
            "contacts/requests", method: "POST",
            body: ["userId": a["user"]["id"], "requestId": .string(UUID().uuidString)], token: tb)
        _ = try await api.request(
            "contacts/requests/" + renewed["id"].text + "/accept", method: "POST", token: ta)
        do {
            _ = try await api.request(
                "contacts/requests/" + request["id"].text + "/accept", method: "POST", token: tb);
            XCTFail("Old accepted request reopened relationship")
        } catch let error as IMAPIError { XCTAssertTrue([403, 409].contains(error.status)) }

    }
    func testAvatarOperationReconciliationAndPrivateReports() async throws {
        let api = try IMIntegrationFixture.client()
        let account = try await IMIntegrationFixture.register(api)
        let token = account["token"].text
        let me = try await api.request("me", token: token)
        let file = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Avatar", withExtension: "data"))
        let input = try Data(contentsOf: file)
        XCTAssertEqual(input.count, 258366)
        XCTAssertEqual(
            SHA256.hash(data: input).map { String(format: "%02x", $0) }.joined(),
            "be2cbcc9654b544d1fc0e762afe981d696f1ed3c9b8b8379187635990a0d55c9")
        let firstID = UUID().uuidString
        let form = ["requestId": firstID, "expectedVersion": me["profileVersion"].text]
        let first = try await api.upload(
            file, mimeType: "image/png", token: token, path: "me/avatar", form: form)
        XCTAssertEqual(first["status"].text, "applied")
        let current = try await api.request("me", token: token)
        XCTAssertFalse(current["avatarURL"].text.isEmpty)
        _ = try await api.upload(
            file, mimeType: "image/png", token: token, path: "me/avatar",
            form: ["requestId": UUID().uuidString, "expectedVersion": current["profileVersion"].text])
        let latest = try await api.request("me", token: token)
        _ = try await api.upload(file, mimeType: "image/png", token: token, path: "me/avatar", form: form)
        let original = try await api.request("me/avatar/operations/" + firstID, token: token)
        XCTAssertEqual(original["current"], .bool(false))
        let reconciled = try await api.request("me", token: token)
        XCTAssertEqual(reconciled["profileVersion"], latest["profileVersion"])
        let avatarID = try XCTUnwrap(latest["avatarThumbnailURL"].text.split(separator: "/").last)
        let local = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        _ = try await api.download(String(avatarID), to: local, token: token, collection: "avatars")
        XCTAssertGreaterThan(try Data(contentsOf: local).count, 0)
        let reportID = UUID().uuidString
        let body: [String: IMJSON] = [
            "targetType": .string("user"), "targetId": account["user"]["id"],
            "reason": .string("Native verified report"), "requestId": .string(reportID),
        ]
        let report = try await api.request("reports", method: "POST", body: body, token: token)
        let repeatReport = try await api.request("reports", method: "POST", body: body, token: token)
        XCTAssertEqual(report["id"], repeatReport["id"])
        let own = try await api.request("reports", token: token)
        XCTAssertEqual(own["includesChatBodies"], .bool(false))
        XCTAssertTrue(own["items"].list.contains { $0["id"] == report["id"] })
    }
    func testLANCertificateCodeHonorsBuildAndOriginBoundaries() throws {
        let fixture = try IMIntegrationFixture.certificate()
        let code = "399545"
        let address = "https://192.168.24.37:9443"
        let full = try IMTrustStore.prepareEnrollment(
            address: address, certificate: fixture.certificateDER, verification: fixture.fingerprint)
        XCTAssertEqual(full.certificate.fingerprint, fixture.fingerprint)
        XCTAssertEqual(full.certificate.certificateDER, fixture.certificateDER)
        XCTAssertThrowsError(try IMTrustStore.prepareEnrollment(
            address: address, certificate: fixture.certificateDER, verification: code, permitsLocalCode: false))
        let downloaded = try IMTrustStore.prepareEnrollment(
            address: address, certificate: fixture.certificateDER, verification: fixture.fingerprint, permitsLocalCode: false)
        XCTAssertEqual(downloaded.certificate.fingerprint, fixture.fingerprint)
        #if DEBUG
            XCTAssertEqual(IMTrustStore.localCode(for: "00000001" + String(repeating: "0", count: 56)), "000001")
            XCTAssertEqual(IMTrustStore.localCode(for: "ffffffff" + String(repeating: "0", count: 56)), "967295")
            XCTAssertEqual(IMTrustStore.localCode(for: fixture.fingerprint), code)
            for target in [address, "https://10.0.0.12:443", "https://172.16.0.1:9443", "https://172.31.255.254:9443/"] {
                XCTAssertTrue(IMTrustStore.allowsLocalCode(for: target))
                let enrolled = try IMTrustStore.prepareEnrollment(
                    address: target, certificate: fixture.certificateDER, verification: " \(code)\n")
                XCTAssertEqual(enrolled.certificate.fingerprint, fixture.fingerprint)
                XCTAssertEqual(enrolled.certificate.address, target)
                XCTAssertEqual(enrolled.certificate.certificateDER, fixture.certificateDER)
                XCTAssertFalse(enrolled.certificate.permits(try XCTUnwrap(URL(string: "https://127.0.0.1:9443/api/bootstrap"))))
            }
        #else
            XCTAssertFalse(IMTrustStore.allowsLocalCode(for: address))
            XCTAssertThrowsError(try IMTrustStore.prepareEnrollment(
                address: address, certificate: fixture.certificateDER, verification: code))
        #endif
        for target in [
            "http://192.168.24.37:9443", "https://192.168.24.37", "https://192.168.24.37:0",
            "https://192.168.24.37:65536", "https://192.168.24.37:9443/api", "https://user@192.168.24.37:9443",
            "https://192.168.24.37:9443?query", "https://192.168.24.37:9443#fragment",
            "https://127.0.0.1:9443", "https://172.15.0.1:9443", "https://172.32.0.1:9443", "https://100.64.0.1:9443",
            "https://8.8.8.8:9443", "https://192.168.01.1:9443", "https://%31%30.0.0.1:9443",
            "https://[fd00::1]:9443", "https://chat.example:9443", "https://fixture.trycloudflare.com:443"
        ] {
            XCTAssertFalse(IMTrustStore.allowsLocalCode(for: target), target)
            XCTAssertThrowsError(try IMTrustStore.prepareEnrollment(
                address: target, certificate: fixture.certificateDER, verification: code), target)
        }
        for invalidCode in ["399546", "39954", "٣٩٩٥٤٥", "399 545", "0399545"] {
            XCTAssertThrowsError(try IMTrustStore.prepareEnrollment(
                address: address, certificate: fixture.certificateDER, verification: invalidCode), invalidCode)
        }
        XCTAssertThrowsError(try IMTrustStore.prepareEnrollment(
            address: address, certificate: Data("not a certificate".utf8), verification: code))
        let publicAnchor = try IMTrustStore.prepareEnrollment(
            address: "https://chat.example:9443", certificate: fixture.certificateDER, verification: fixture.fingerprint)
        XCTAssertEqual(publicAnchor.certificate.fingerprint, fixture.fingerprint)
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
            defaults.set(previousRegular, forKey: regularKey)
            defaults.set(previousDebug, forKey: debugKey)
        }
        defaults.removeObject(forKey: regularKey)
        defaults.removeObject(forKey: debugKey)
        let store = IMTrustStore.shared
        #if DEBUG
            let local = try IMTrustStore.prepareEnrollment(
                address: address, certificate: fixture.certificateDER, verification: "399545")
            try store.save(local)
            XCTAssertNil(defaults.data(forKey: regularKey))
            XCTAssertEqual(store.certificate(for: address)?.fingerprint, fixture.fingerprint)
        #else
            let earlierDebugAnchor = try IMInstanceCertificate(
                address: address, certificate: fixture.certificateDER, verifiedFingerprint: fixture.fingerprint)
            defaults.set(try JSONEncoder.make().encode(earlierDebugAnchor), forKey: debugKey)
            XCTAssertNil(store.certificate(for: address))
        #endif
        let full = try IMTrustStore.prepareEnrollment(
            address: address, certificate: fixture.certificateDER, verification: fixture.fingerprint)
        try store.save(full)
        XCTAssertNotNil(defaults.data(forKey: regularKey))
        XCTAssertEqual(store.certificate(for: address)?.fingerprint, fixture.fingerprint)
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
            func handoff(url: String, fingerprint: String, issuedAt: Int64 = 1_999_999) -> IMDebugDeploymentHandoff {
                return IMDebugDeploymentHandoff(issuedAt: issuedAt, connection: .object([
                    "url": .string(url), "protocolVersion": .string("1"),
                    "deploymentId": .string(deploymentID.uuidString), "caSha256": .string(fingerprint),
                ]), certificate: fixture.certificateDER)
            }
            let address = "https://192.168.24.37:49173"
            let valid = handoff(url: address, fingerprint: fixture.fingerprint)
            let candidate = try valid.verifiedCandidate()
            XCTAssertEqual(candidate.deploymentID, deploymentID)
            XCTAssertEqual(candidate.certificate.address, address)
            XCTAssertEqual(candidate.certificate.fingerprint, fixture.fingerprint)
            XCTAssertTrue(valid.isNewer(than: 1_999_998, now: now))
            XCTAssertFalse(valid.isNewer(than: 1_999_999, now: now))
            XCTAssertFalse(handoff(url: address, fingerprint: fixture.fingerprint, issuedAt: 1_913_599)
                .isNewer(than: 0, now: now))
            XCTAssertFalse(handoff(url: address, fingerprint: fixture.fingerprint, issuedAt: 2_000_121)
                .isNewer(than: 0, now: now))
            XCTAssertThrowsError(try handoff(url: address, fingerprint: String(repeating: "0", count: 64))
                .verifiedCandidate())
            for invalid in ["https://192.168.24.37", "https://192.168.24.37:49173/api", "https://chat.example:443"] {
                XCTAssertThrowsError(try handoff(url: invalid, fingerprint: fixture.fingerprint).verifiedCandidate())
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
            let keys = ["instanceURL", "instanceProfile", "instanceDeployment", "instanceTrustFingerprint"]
            let scopedKeys = ["debugInstanceCA:" + newAddress, "epoch:" + profile]
            let oldValues = (keys + scopedKeys).map { defaults.object(forKey: $0) }
            defer {
                defaults.removeObject(forKey: "epoch:" + session.profile)
                for (key, value) in zip(keys + scopedKeys, oldValues) {
                    defaults.set(value, forKey: key)
                }
            }
            session.baseURL = URL(string: address)
            session.profile = profile
            session.deployment = deploymentID
            session.token = "debug-handoff-fixture-token"
            session.user = .object(["id": .string("fixture-account")])
            defaults.set(fixture.fingerprint, forKey: "instanceTrustFingerprint")
            let trust = try IMInstanceCertificate(
                address: newAddress, certificate: fixture.certificateDER, verifiedFingerprint: fixture.fingerprint)
            try IMTrustStore.shared.saveDebugHandoffCertificate(trust)
            let priorNamespace = session.namespace
            let draft = IMJSON.object(["id": .string("fixture-draft"), "text": .string("Keep me")])
            try session.store.save([draft], collection: "drafts", namespace: priorNamespace)
            let descriptor = IMJSON.object([
                "verifiedURL": .string(newAddress), "deploymentId": .string(deploymentID),
                "trustFingerprint": .string(fixture.fingerprint), "restoreEpoch": .string("1"),
            ])

            session.useInstance(descriptor, recordHistory: false, source: .debugHandoff)
            XCTAssertEqual(session.baseURL?.absoluteString, newAddress)
            XCTAssertEqual(session.namespace, priorNamespace)
            XCTAssertEqual(session.token, "debug-handoff-fixture-token")
            XCTAssertEqual(try session.store.list("drafts", namespace: session.namespace), [draft])
            XCTAssertEqual(IMTrustStore.shared.certificate(for: newAddress)?.fingerprint, fixture.fingerprint)

            session.useInstance(descriptor.setting("restoreEpoch", .string("2")),
                                recordHistory: false, source: .debugHandoff)
            XCTAssertNil(session.token)
            XCTAssertNotEqual(session.profile, profile)
            XCTAssertEqual(try session.store.list("drafts", namespace: priorNamespace), [draft])
        }
    #endif

    func testStrictInstanceTrustDoesNotUseSystemRootStore() async throws {
        let strict = try IMIntegrationFixture.client()
        let bootstrap = try await strict.request("bootstrap")
        XCTAssertFalse(bootstrap["deploymentId"].text.isEmpty)
        let system = IMAPIClient(baseURL: URL(string: "https://127.0.0.1:8443/api/")!)
        do {
            _ = try await system.request("bootstrap");
            XCTFail("Test device unexpectedly trusts local CA globally")
        } catch { XCTAssertFalse(error.localizedDescription.isEmpty) }
        let certificate = try IMIntegrationFixture.certificate()
        XCTAssertThrowsError(
            try IMInstanceCertificate(
                address: certificate.address, certificate: certificate.certificateDER,
                verifiedFingerprint: String(repeating: "0", count: 64)))
        XCTAssertFalse(certificate.permits(URL(string: "https://127.0.0.1:20443/api/")!))
    }
    func testCertificateRejectsWrongHostnameAndExpiredLeaf() throws {
        let certificate = try IMIntegrationFixture.certificate()
        let file = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "IntegrationServer", withExtension: "pem"))
        let pem = try String(contentsOf: file, encoding: .utf8)
        let encoded = pem.components(separatedBy: "-----BEGIN CERTIFICATE-----")[1].components(
            separatedBy: "-----END CERTIFICATE-----")[0]
        let leaf = try XCTUnwrap(
            SecCertificateCreateWithData(
                nil, Data(base64Encoded: encoded, options: .ignoreUnknownCharacters)! as CFData))
        let root = try XCTUnwrap(SecCertificateCreateWithData(nil, certificate.certificateDER as CFData))
        // These certificates are valid for two days. Test hostname checks within that interval.
        let fixtureDate = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-15T12:00:00Z"))
        func makeTrust(_ host: String, date: Date) throws -> SecTrust {
            var trust: SecTrust?
            XCTAssertEqual(
                SecTrustCreateWithCertificates(
                    [leaf, root] as CFArray, SecPolicyCreateSSL(true, host as CFString), &trust),
                errSecSuccess)
            let value = try XCTUnwrap(trust)
            XCTAssertEqual(SecTrustSetVerifyDate(value, date as CFDate), errSecSuccess)
            return value
        }
        let evaluator = IMInstanceEvaluator(certificate: certificate)
        XCTAssertNoThrow(try evaluator.evaluate(makeTrust("127.0.0.1", date: fixtureDate), forHost: "127.0.0.1"))
        XCTAssertThrowsError(
            try evaluator.evaluate(makeTrust("wrong.example.invalid", date: fixtureDate), forHost: "wrong.example.invalid"))
        XCTAssertThrowsError(
            try evaluator.evaluate(
                makeTrust("127.0.0.1", date: Date(timeIntervalSince1970: 4102444800)), forHost: "127.0.0.1"))
    }

}
