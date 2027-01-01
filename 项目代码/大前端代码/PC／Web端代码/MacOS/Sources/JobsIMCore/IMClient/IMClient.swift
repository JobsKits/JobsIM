//
//  IMClient.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation

actor IMClient {

    private static let commonPasswords: Set<String> = [
        "passwordpassword", "123456789012345", "1234567890123456", "qwertyuiopasdfgh", "letmeinletmeinletmein",
    ]

    enum PasswordIssue {
        case mismatch, length, common
    }

    static func passwordIssue(
        _ value: String,
        minimum: Int,
        confirming original: String? = nil
    ) -> PasswordIssue? {
        let normalized = value.precomposedStringWithCanonicalMapping
        if let original {
            guard !value.isEmpty, !original.isEmpty else {
                return nil
            }
            if normalized != original.precomposedStringWithCanonicalMapping {
                return .mismatch
            }
        }
        guard (minimum...128).contains(normalized.unicodeScalars.count),
              normalized.utf8.count <= 512 else {
            return .length
        }
        return commonPasswords.contains(normalized.lowercased()) ? .common : nil
    }

    struct Session: Decodable,
                    Sendable {

        let token: String
        let refreshToken: String
        let user: IMUser
        let deviceId: String
        let familyId: String
        let sourceContextId: String
        let refreshGeneration: String
        let restoreEpoch: String
    }

    struct List<Item: Decodable>: Decodable {

        let items: [Item]
    }

    private struct Failure: Decodable {

        struct Detail: Decodable {

            let code: String
        }

        let error: Detail
    }

    private let transport: IMTransport
    var serverAddress: String {
        return transport.root.absoluteString
    }
    private let http: URLSession
    private var refreshing: Task<Session, Error>?
    private var changingLogin = false
    private(set) var instance: IMBootstrap?
    private(set) var credentials: Session?
    private(set) var generation = 0
    var sealed: IMSealedChat?
    var names: [String: IMUser] = [:]
    var rooms: [String: IMConversation] = [:]
    var previews: [String: IMMessage] = [:]
    var anchors: [String: [String: UInt64]] = [:]
    var windows: [String: HistoryWindow] = [:]
    var draftRequests: [String: DraftRequest] = [:]
    var pending: [String: SendIntent] = [:]
    var completed: [String: CompletedSend] = [:]
    var sending = Set<String>()

    init(
        origin: String,
        caData: Data? = nil
    ) throws {
        transport = try IMTransport(origin: origin,
                                    caData: caData)
        http = URLSession.make(transport: transport)
    }

    deinit {
        http.invalidateAndCancel()
    }

    func bootstrap() async throws -> IMBootstrap {
        let data = try await fetch("bootstrap")
        let value: IMBootstrap = try decode(data)
        guard !value.deploymentID.isEmpty, UInt64(value.restoreEpoch) != nil else {
            throw IMClientError("INVALID_RESPONSE")
        }
        if let prior = instance, prior.deploymentID != value.deploymentID {
            clear()
            throw IMClientError("DEPLOYMENT_CHANGED")
        }
        if let credentials, value.restoreEpoch != credentials.restoreEpoch {
            clear()
            throw IMClientError("RESTORE_EPOCH_CHANGED")
        }
        instance = value
        return value
    }

    func loginScope() throws -> LoginScope {
        guard let instance else {
            throw IMClientError("AUTH_CONTEXT_CHANGED")
        }
        return LoginScope(instance: instance,
                          transport: transport)
    }

    func deletionProofRequest(
        _ path: String,
        body: [String: String]
    ) async throws -> Data {
        guard ["auth/deletion-results", "auth/deletion-requests", "auth/data-rights/proofs",
               "auth/data-rights/query", "auth/data-rights/cancel"].contains(path) else {
            throw IMClientError("INVALID_REQUEST")
        }
        return try await fetch(path,
                               body: try JSONEncoder.make().encode(body))
    }

    func forgetPassword(
        for user: IMUser,
        removeUsername: Bool = false
    ) async throws {
        try await LoginHistory.shared.forget(in: loginScope(),
                                             username: user.username,
                                             userID: user.id,
                                             removeUsername: removeUsername)
    }

    private func recoverySecret(
        _ password: String,
        policy: IMBootstrap
    ) throws -> String {
        if let issue = Self.passwordIssue(password,
                                          minimum: policy.passwordMinimum()) {
            throw IMClientError(issue == .common ? "WEAK_PASSWORD" : "RECOVERY_PASSWORD")
        }
        return password.precomposedStringWithCanonicalMapping
    }

    func recoverPassword(
        username: String,
        proof: String,
        isGrant: Bool,
        password: String,
        requestID: String,
        expectedScope: LoginScope? = nil
    ) async throws {
        guard !changingLogin, credentials == nil else {
            throw IMClientError("REQUEST_IN_PROGRESS")
        }
        changingLogin = true
        defer {
            changingLogin = false
        }
        let policy = try await bootstrap()
        if let expectedScope, try loginScope() != expectedScope {
            throw IMClientError("DEPLOYMENT_CHANGED")
        }
        let secret = try recoverySecret(password,
                                        policy: policy)
        let body = ["username": username,
                    "password": secret,
                    "requestId": requestID,
                    isGrant ? "grant" : "code": proof]
        let data = try await fetch(isGrant ? "auth/reset-password" : "auth/recover",
                                   body: try JSONEncoder.make().encode(body))
        let result: [String: String] = try decode(data)
        guard result["status"] == "recovered" else {
            throw IMClientError("INVALID_RESPONSE")
        }
    }

    struct ContactOptions: Decodable,
                           Sendable {
        let email: [String]
        let phone: [String]
    }

    struct ContactChallenge: Decodable,
                            Sendable {
        let challengeId: String
        let simulated: Bool?
    }

    private struct ContactResult: Decodable {
        let proof: String?
        let status: String?
    }

    func recoveryOptions(_ username: String) async throws -> ContactOptions {
        let body = try JSONEncoder.make().encode(["username": username])
        return try decode(await fetch("auth/contact/options",
                                      body: body))
    }

    func contactSend(
        username: String,
        registering: Bool,
        kind: String,
        value: String
    ) async throws -> String {
        let body = ["username": username, "purpose": registering ? "register" : "recover",
                    "kind": kind, "value": value]
        let result: ContactChallenge = try decode(await fetch("auth/contact/send",
                                                              body: JSONEncoder.make().encode(body)))
        guard !result.challengeId.isEmpty else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return result.challengeId
    }

    func contactVerify(
        challenge: String,
        code: String
    ) async throws -> String {
        let body = ["challengeId": challenge, "code": code]
        let result: ContactResult = try decode(await fetch("auth/contact/verify",
                                                           body: JSONEncoder.make().encode(body)))
        guard let proof = result.proof, !proof.isEmpty else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return proof
    }

    func contactReset(
        proof: String,
        password: String,
        expectedScope: LoginScope?
    ) async throws {
        let policy = try await bootstrap()
        if let expectedScope, try loginScope() != expectedScope {
            throw IMClientError("DEPLOYMENT_CHANGED")
        }
        let secret = try recoverySecret(password,
                                        policy: policy)
        let body = ["proof": proof, "newPassword": secret]
        let result: ContactResult = try decode(await fetch("auth/contact/reset",
                                                           body: JSONEncoder.make().encode(body)))
        guard result.status == "changed" else {
            throw IMClientError("INVALID_RESPONSE")
        }
    }

    struct RegistrationCaptcha: Codable {
        let captchaId: String
        let imageBase64: String
    }

    func registrationCaptcha(previous: String) async throws -> RegistrationCaptcha {
        let body = previous.isEmpty ? [:] : ["previousId": previous]
        return try decode(await fetch("auth/captcha",
                                      body: JSONEncoder.make().encode(body)))
    }

    func authenticate(
        username: String,
        password: String,
        register: Bool,
        captchaID: String = "",
        captchaCode: String = "",
        otp: String = "",
        expectedScope: LoginScope? = nil,
        requestID: String = IMClient.nonce()
    ) async throws -> IMUser {
        guard !changingLogin, credentials == nil else {
            throw IMClientError("REQUEST_IN_PROGRESS")
        }
        changingLogin = true
        defer {
            changingLogin = false
        }
        let started = generation
        let bootstrap = try await bootstrap()
        if let expectedScope, try loginScope() != expectedScope {
            throw IMClientError("DEPLOYMENT_CHANGED")
        }
        guard started == generation else {
            throw IMClientError("AUTH_CONTEXT_CHANGED")
        }
        var body = ["username": username,
                    "password": password.precomposedStringWithCanonicalMapping,
                    "deviceName": "MacOS",
                    "requestId": requestID]
        if register && !captchaID.isEmpty {
            body["captchaId"] = captchaID
            body["captchaCode"] = captchaCode
        }
        if !otp.isEmpty {
            body["otp"] = otp
        }
        let data = try await fetch(register ? "auth/register" : "auth/login",
                                   body: try JSONEncoder.make().encode(body))
        let pair: Session = try decode(data)
        guard started == generation,
              pair.user.username == username,
              pair.restoreEpoch == bootstrap.restoreEpoch,
              !pair.token.isEmpty,
              !pair.refreshToken.isEmpty,
              !pair.familyId.isEmpty,
              !pair.deviceId.isEmpty,
              !pair.user.id.isEmpty else {
            throw IMClientError("AUTH_CONTEXT_CHANGED")
        }
        credentials = pair
        let channel = IMSealedChat(instance: bootstrap.deploymentID,
                                   user: pair.user.id) { [weak self] path, body in
            guard let self else {
                throw IMClientError("AUTH_CONTEXT_CHANGED")
            }
            return try await self.sealedRequest(path,
                                                body: body,
                                                family: pair.familyId)
        }
        sealed = channel
        // 登录可供设备审批和撤权。发信时必须另行核对设备和完整收件名单。
        _ = try? await channel.register()
        guard generation == started,
              credentials?.familyId == pair.familyId else {
            throw IMClientError("AUTH_CONTEXT_CHANGED")
        }
        return pair.user
    }

    private func sealedRequest(
        _ path: String,
        body: [String: String]?,
        family: String
    ) async throws -> Data {
        guard credentials?.familyId == family else {
            throw IMClientError("AUTH_CONTEXT_CHANGED")
        }
        return try await request(path,
                                 body: body.map {
                                     try JSONEncoder.make().encode($0)
                                 })
    }

    func logout() async throws {
        let previous = credentials
        clear()
        if let previous {
            _ = try await fetch("auth/logout",
                                token: previous.token,
                                body: Data("{}".utf8))
        }
    }

    private func clear() {
        generation += 1
        sealed = nil
        credentials = nil
        refreshing?.cancel()
        refreshing = nil
        rooms.removeAll()
        names.removeAll()
        previews.removeAll()
        anchors.removeAll()
        windows.removeAll()
        draftRequests.removeAll()
        pending.removeAll()
        completed.removeAll()
        sending.removeAll()
    }

    func session() throws -> Session {
        guard let credentials else {
            throw IMClientError("AUTH_REQUIRED",
                                status: 401)
        }
        return credentials
    }

    // 短时下载凭证只允许送至当前受信实例的专用路径，不写入 URL 或历史。
    func downloadArchive(
        id: String,
        ticket: String
    ) async throws -> Data {
        guard UUID(uuidString: id) != nil,
              ticket.range(of: "^[A-Za-z0-9_-]{16,256}$",
                           options: .regularExpression) != nil else {
            throw IMClientError("INVALID_RESPONSE")
        }
        let started = generation
        let url = transport.root.appending(path: "api/me/data-exports/\(id)/download")
        var request = URLRequest(url: url)
        request.setValue("Bearer " + (try session().token),
                         forHTTPHeaderField: "Authorization")
        request.setValue(ticket,
                         forHTTPHeaderField: "X-JobsIM-Download-Token")
        let (file, response) = try await http.download(for: request)
        defer {
            try? FileManager.default.removeItem(at: file)
        }
        guard generation == started, let http = response as? HTTPURLResponse,
              http.url == url, http.statusCode == 200, http.mimeType == "application/zip" else {
            throw IMClientError("INVALID_RESPONSE")
        }
        // 服务端二次校验失败会截断流。无注释的 JobsIM ZIP 必须有完整结束记录。
        let bytes = try Data(contentsOf: file,
                             options: .alwaysMapped)
        guard bytes.count >= 22, bytes.starts(with: [80, 75, 3, 4]),
              bytes.suffix(22).starts(with: [80, 75, 5, 6]), bytes.suffix(2) == Data([0, 0]) else {
            throw IMClientError("INVALID_RESPONSE")
        }
        return bytes
    }

    // 刷新只消费一次旧凭据。结果未知时本机结束该登录，禁止复用旧刷新凭据。
    func refresh() async throws {
        let current = try session()
        let job: Task<Session, Error>
        if let refreshing {
            job = refreshing
        } else {
            job = Task {
                let body = ["requestId": Self.nonce(),
                            "refreshToken": current.refreshToken,
                            "refreshGeneration": current.refreshGeneration,
                            "familyId": current.familyId]
                let data = try await self.fetch("auth/refresh",
                                                body: try JSONEncoder.make().encode(body))
                let result: Session = try self.decode(data)
                guard result.user.id == current.user.id,
                      result.familyId == current.familyId,
                      result.sourceContextId == current.sourceContextId,
                      result.deviceId == current.deviceId,
                      result.restoreEpoch == current.restoreEpoch,
                      result.refreshGeneration != current.refreshGeneration,
                      !result.token.isEmpty,
                      !result.refreshToken.isEmpty else {
                    throw IMClientError("REFRESH_REAUTH_REQUIRED")
                }
                return result
            }
            refreshing = job
        }
        do {
            let newPair = try await job.value
            guard credentials?.familyId == current.familyId else {
                throw IMClientError("AUTH_CONTEXT_CHANGED")
            }
            if credentials?.token == current.token {
                credentials = newPair
                refreshing = nil
            }
        } catch {
            if credentials?.token == current.token {
                clear()
            }
            throw IMClientError("REFRESH_REAUTH_REQUIRED",
                                status: 401)
        }
    }

    func request(
        _ path: String,
        query: [URLQueryItem] = [],
        body: Data? = nil,
        contentType: String = "application/json",
        method: String? = nil
    ) async throws -> Data {
        if path.hasSuffix("/draft") || path.hasSuffix("/draft-results") || path == "media" {
            throw IMSealFailure.unavailable
        }
        let original = try session()
        do {
            return try await fetch(path,
                                   query: query,
                                   token: original.token,
                                   body: body,
                                   contentType: contentType,
                                   method: method)
        } catch let error as IMClientError where error.status == 401 && error.code == "ACCESS_EXPIRED" {
            if credentials?.token == original.token {
                try await refresh()
            }
            let pair = try session()
            guard pair.familyId == original.familyId else {
                throw IMClientError("AUTH_CONTEXT_CHANGED")
            }
            return try await fetch(path,
                                   query: query,
                                   token: pair.token,
                                   body: body,
                                   contentType: contentType,
                                   method: method)
        }
    }

    private func fetch(
        _ path: String,
        query: [URLQueryItem] = [],
        token: String? = nil,
        body: Data? = nil,
        contentType: String = "application/json",
        method: String? = nil
    ) async throws -> Data {
        let started = generation
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-/_"))
        guard path.utf8.count < 512,
              path.unicodeScalars.allSatisfy({
                  return $0.isASCII && allowed.contains($0)
              }) else {
            throw IMClientError("INVALID_REQUEST")
        }
        var url = transport.root.appending(path: "api/" + path)
        if !query.isEmpty {
            url.append(queryItems: query)
        }
        var request = URLRequest(url: url)
        if path == "me/presence" || path == "contacts/presence" {
            request.timeoutInterval = 5
        }
        (request.httpMethod, request.httpBody) = (method ?? (body == nil ? "GET" : "POST"), body)
        if body != nil {
            request.setValue(contentType,
                             forHTTPHeaderField: "Content-Type")
        }
        if path == "auth/login" {
            request.setValue("fields-v1",
                             forHTTPHeaderField: "X-JobsIM-Auth-Feedback")
        }
        if let token {
            request.setValue("Bearer " + token,
                             forHTTPHeaderField: "Authorization")
        }
        let result: (Data, URLResponse)
        do {
            result = try await http.data(for: request)
        } catch {
            try Task.checkCancellation()
            let code = (error as NSError).code
            if (-1206 ... -1200).contains(code) || code == NSURLErrorCancelled {
                throw IMClientError("TLS")
            }
            throw IMClientError("NETWORK")
        }
        guard started == generation else {
            throw IMClientError("AUTH_CONTEXT_CHANGED")
        }
        guard let response = result.1 as? HTTPURLResponse,
              response.url == url else {
            throw IMClientError("INVALID_RESPONSE")
        }
        let status = response.statusCode
        if (300...399).contains(status) {
            throw IMClientError("REDIRECT",
                                status: status)
        }
        guard (200...299).contains(status) else {
            let value = try? JSONDecoder.make().decode(Failure.self,
                                                       from: result.0)
            let retry = response.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init)
            throw IMClientError(value?.error.code ?? "HTTP_\(status)",
                                status: status,
                                retryAfter: retry.map(TimeInterval.init))
        }
        return result.0
    }

    func decode<Value: Decodable>(_ data: Data) throws -> Value {
        do {
            return try JSONDecoder.make().decode(Value.self,
                                                 from: data)
        } catch {
            throw IMClientError("INVALID_RESPONSE")
        }
    }

    static func nonce() -> String {
        return UUID().uuidString.lowercased()
    }
}
