//
//  IMAPIClient.swift
//  JobsIMTransport
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import Security
import Foundation
import JobsIMCore                      // 即时通讯基础模型与协议
@preconcurrency import JobsNetworking  // 网络请求封装

public final class IMAPIClient: @unchecked Sendable {

    public enum LiveSyncError: Error,
                               Equatable {

        case unavailable
        case retryAfter(Int)
    }

    private let agent: JobsDefaultAgent
    private let trusted: IMInstanceAgent?
    private let liveCertificate: IMInstanceCertificate?
    private let passwordChanges: IMPasswordChangeTransport
    private let migrations: IMMigrationTransport
    private let receipts: IMReceiptTransport

    public init(
        baseURL: URL,
        certificate: IMInstanceCertificate? = nil
    ) {
        liveCertificate = certificate
        passwordChanges = IMPasswordChangeTransport(baseURL: baseURL,
                                                    certificate: certificate)
        migrations = IMMigrationTransport(baseURL: baseURL,
                                          certificate: certificate)
        receipts = IMReceiptTransport(baseURL: baseURL,
                                      certificate: certificate)
        let config = JobsRequestConfig(baseURL: baseURL,
                                       timeout: 4,
                                       logger: JobsLogger(isEnabled: false),
                                       usesEphemeralSession: true)
        trusted = certificate.map {
            IMInstanceAgent(config: config,
                            certificate: $0)
        }
        agent = JobsDefaultAgent(
            config: JobsRequestConfig(baseURL: baseURL,
                                      timeout: 4,
                                      logger: JobsLogger(isEnabled: false),
                                      usesEphemeralSession: true))
    }

    static func liveSocketEndpoint(_ base: URL) -> URL? {
        let endpoint = base.appendingPathComponent("sync").appendingPathComponent("live")
        guard var components = URLComponents(url: endpoint,
                                             resolvingAgainstBaseURL: false),
              components.scheme == "https",
              components.host != nil,
              components.user == nil,
              components.password == nil,
              components.query == nil,
              components.fragment == nil
        else {
            return nil
        }
        components.scheme = "wss"
        return components.url
    }

    static func isSyncHint(_ text: String) -> Bool {
        return text == #"{"type":"sync_available","version":1}"#
    }

    @MainActor
    public func listenForSyncHints(
        token: String,
        didConnect: @escaping @MainActor @Sendable () -> Void,
        didWake: @escaping @MainActor @Sendable () -> Void
    ) async throws {
        let base = agent.config.baseURL
        let httpsEndpoint = base.appendingPathComponent("sync").appendingPathComponent("live")
        guard let endpoint = Self.liveSocketEndpoint(base),
              let host = endpoint.host,
              liveCertificate?.permits(httpsEndpoint) != false
        else {
            throw URLError(.unsupportedURL)
        }
        let delegate = LiveSocketDelegate(host: host,
                                          certificate: liveCertificate,
                                          didConnect: didConnect)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 30
        let session = URLSession(configuration: configuration,
                                 delegate: delegate,
                                 delegateQueue: nil)
        defer {
            session.invalidateAndCancel()
        }
        let request = URLRequest.make(url: endpoint,
                                      method: "GET",
                                      headers: ["Authorization": "Bearer " + token],
                                      body: nil,
                                      timeout: 30)
        let socket = session.webSocketTask(with: request)
        socket.maximumMessageSize = 128
        socket.resume()
        do {
            try await withTaskCancellationHandler {
                try await withThrowingTaskGroup(of: Void.self) { group in
                    group.addTask {
                        while !Task.isCancelled {
                            let frame = try await socket.receive()
                            guard case .string(let text) = frame,
                                  Self.isSyncHint(text) else {
                                socket.cancel(with: .protocolError,
                                              reason: nil)
                                throw URLError(.cannotDecodeContentData)
                            }
                            await didWake()
                        }
                    }
                    group.addTask {
                        try await Self.watchLiveSocket(socket)
                    }
                    defer {
                        group.cancelAll()
                        socket.cancel(with: .goingAway,
                                      reason: nil)
                    }
                    _ = try await group.next()
                }
            } onCancel: {
                socket.cancel(with: .goingAway,
                              reason: nil)
            }
        } catch {
            if !Task.isCancelled,
               let response = socket.response as? HTTPURLResponse {
                if [404,
                    405].contains(response.statusCode) {
                    throw LiveSyncError.unavailable
                }
                if response.statusCode == 429 {
                    let delay = response.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init) ?? 2
                    throw LiveSyncError.retryAfter(min(max(delay,
                                                           1),
                                                       300))
                }
            }
            throw error
        }
    }

    private static func watchLiveSocket(_ socket: URLSessionWebSocketTask) async throws {
        while !Task.isCancelled {
            try await Task.sleep(for: .seconds(30))
            let deadline = Task {
                do {
                    try await Task.sleep(for: .seconds(60))
                    socket.cancel(with: .goingAway,
                                  reason: nil)
                } catch {
                    return
                }
            }
            defer {
                deadline.cancel()
            }
            try await withCheckedThrowingContinuation { (reply: CheckedContinuation<Void, Error>) in
                socket.sendPing { error in
                    if let error {
                        reply.resume(throwing: error)
                    } else {
                        reply.resume()
                    }
                }
            }
        }
    }

    private final class LiveSocketDelegate: NSObject,
                                            URLSessionWebSocketDelegate,
                                            Sendable {

        let host: String
        let evaluator: IMInstanceEvaluator?
        let didConnect: @MainActor @Sendable () -> Void

        init(
            host: String,
            certificate: IMInstanceCertificate?,
            didConnect: @escaping @MainActor @Sendable () -> Void
        ) {
            self.host = host
            evaluator = certificate.map {
                IMInstanceEvaluator(certificate: $0)
            }
            self.didConnect = didConnect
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
            let space = challenge.protectionSpace
            guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
                  space.host.lowercased() == host.lowercased(),
                  let trust = space.serverTrust
            else {
                completionHandler(.cancelAuthenticationChallenge,
                                  nil)
                return
            }
            guard let evaluator else {
                completionHandler(.performDefaultHandling,
                                  nil)
                return
            }
            do {
                try evaluator.evaluate(trust,
                                       forHost: host)
                completionHandler(.useCredential,
                                  URLCredential(trust: trust))
            } catch {
                completionHandler(.cancelAuthenticationChallenge,
                                  nil)
            }
        }

        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            didReceive challenge: URLAuthenticationChallenge,
            completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
        ) {
            urlSession(session,
                       didReceive: challenge,
                       completionHandler: completionHandler)
        }

        func urlSession(
            _ session: URLSession,
            webSocketTask: URLSessionWebSocketTask,
            didOpenWithProtocol protocolName: String?
        ) {
            Task { @MainActor in
                didConnect()
            }
        }

        func urlSession(
            _ session: URLSession,
            webSocketTask: URLSessionWebSocketTask,
            didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
            reason: Data?
        ) {}
    }

    public func request(
        _ path: String,
        method: String = "GET",
        body: [String: IMJSON] = [:],
        token: String? = nil,
        additionalHeaders: [String: String] = [:],
        timeout: TimeInterval = 4
    ) async throws -> IMJSON {
        var headers = additionalHeaders
        headers["Accept"] = "application/json"
        if let token {
            headers["Authorization"] = "Bearer " + token
        }
        let data = try JSONEncoder.make()
            .encode(IMJSON.object(body))
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        let values = object.mapValues {
            JobsValue($0)
        }
        let request = JobsRequest(path: path,
                                  method: HTTPMethod(rawValue: method) ?? .get,
                                  body: body.isEmpty ? nil : values,
                                  headers: headers,
                                  timeout: timeout,
                                  cachePolicy: .networkOnly)
        let cancellation = JobsRequestToken()
        return try await withTaskCancellationHandler {
            if method == "GET" {
                try Task.checkCancellation()
            }
            return try await withCheckedThrowingContinuation { continuation in
                let selected: any JobsAgent = trusted ?? agent
                let transfer = selected.send(request,
                                             as: IMJSON.self) { result in
                    cancellation.setCancel {}
                    if cancellation.isCancelled {
                        continuation.resume(throwing: CancellationError())
                    } else {
                        continuation.resume(with: result.mapError {
                            Self.failure($0)
                        })
                    }
                }
                if method == "GET" {
                    cancellation.setCancel {
                        transfer.cancel()
                    }
                }
            }
        } onCancel: {
            if method == "GET" {
                cancellation.cancel()
            }
        }
    }

    public func chatVideoRequest(
        _ path: String,
        method: String,
        bytes: Data? = nil,
        contentType: String = "application/json",
        token: String,
        family: String
    ) async throws -> IMJSON {
        let base = agent.config.baseURL
        let root = base.appendingPathComponent("media").appendingPathComponent("video-uploads")
        guard let relative = URLComponents(string: path),
              relative.scheme == nil,
              relative.host == nil,
              !relative.path.hasPrefix("/"),
              !relative.path.split(separator: "/").contains(".."),
              let url = URL(string: path,
                            relativeTo: base)?.absoluteURL,
              url.scheme == "https",
              url.host == root.host,
              url.host != nil,
              url.port == root.port,
              url.user == nil,
              url.password == nil,
              url.fragment == nil,
              url.path == root.path || url.path.hasPrefix(root.path + "/"),
              UUID(uuidString: family) != nil,
              !token.isEmpty else {
            throw URLError(.unsupportedURL)
        }
        let headers = [
            "Accept": "application/json",
            "Authorization": "Bearer " + token,
            "X-JobsIM-Auth-Family": family,
        ]
        var request = URLRequest.make(url: url,
                                      method: method,
                                      headers: headers,
                                      body: bytes,
                                      timeout: 120)
        if bytes != nil {
            request.setValue(contentType,
                             forHTTPHeaderField: "Content-Type")
        }
        let cancellation = JobsRequestToken()
        let result: IMJSON = try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                IMInstanceAgent.sendChatVideo(request,
                                              trusted: trusted,
                                              cancellation: cancellation) { result in
                    if cancellation.isCancelled {
                        continuation.resume(throwing: CancellationError())
                    } else {
                        continuation.resume(with: result.mapError {
                            Self.failure($0)
                        })
                    }
                }
            }
        } onCancel: {
            cancellation.cancel()
        }
        try Task.checkCancellation()
        return result
    }

    public func launchSplash(knownDigest: String?) async throws -> IMJSON {
        let endpoint = agent.config.baseURL.appendingPathComponent("splash")
        guard var components = URLComponents(url: endpoint,
                                             resolvingAgainstBaseURL: false),
              components.scheme == "https",
              let host = components.host,
              components.user == nil,
              components.password == nil,
              components.fragment == nil else {
            throw URLError(.unsupportedURL)
        }
        if let knownDigest {
            components.queryItems = [URLQueryItem(name: "knownDigest",
                                                  value: knownDigest)]
        }
        guard let url = components.url,
              liveCertificate?.permits(url) != false else {
            throw URLError(.unsupportedURL)
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.timeoutIntervalForResource = 30
        let delegate = LiveSocketDelegate(host: host,
                                          certificate: liveCertificate,
                                          didConnect: {})
        let session = URLSession(configuration: configuration,
                                 delegate: delegate,
                                 delegateQueue: nil)
        defer {
            session.invalidateAndCancel()
        }
        let request = URLRequest.make(url: url,
                                      method: "GET",
                                      headers: ["Accept": "application/json"],
                                      body: nil,
                                      timeout: 15)
        let (stream, response) = try await session.bytes(for: request,
                                                         delegate: delegate)
        let limit = 4 * 1024 * 1024 + 1024
        guard let http = response as? HTTPURLResponse,
              http.statusCode == 200,
              http.mimeType == "application/json",
              http.expectedContentLength <= Int64(limit) else {
            throw URLError(.badServerResponse)
        }
        var data = Data()
        if http.expectedContentLength > 0 {
            data.reserveCapacity(Int(http.expectedContentLength))
        }
        for try await byte in stream {
            guard data.count < limit else {
                throw URLError(.dataLengthExceedsMaximum)
            }
            data.append(byte)
        }
        return try JSONDecoder.make()
            .decode(IMJSON.self,
                    from: data)
    }

    public func passwordChange(
        _ path: String,
        body: [String: IMJSON],
        token: String?
    ) async throws -> IMJSON {
        return try await sensitiveMutation(path,
                                           body: body,
                                           token: token)
    }

    public func resetDebugData(
        body: [String: IMJSON],
        token: String
    ) async throws -> IMJSON {
        return try await sensitiveMutation("debug/data-reset",
                                           body: body,
                                           token: token)
    }

    private func sensitiveMutation(
        _ path: String,
        body: [String: IMJSON],
        token: String?
    ) async throws -> IMJSON {
        let bytes = try JSONEncoder.make()
            .encode(IMJSON.object(body))
        let cancellation = JobsRequestToken()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                passwordChanges.request(path,
                                        body: bytes,
                                        token: token,
                                        cancellation: cancellation) { result in
                    continuation.resume(with: result.mapError {
                        Self.failure($0)
                    })
                }
            }
        } onCancel: {
            cancellation.cancel()
        }
    }

    public func accountDeletion(
        _ path: String,
        body: [String: IMJSON],
        token: String?
    ) async throws -> IMJSON {
        guard ["auth/deletion-requests",
               "auth/deletion-results",
               "auth/data-rights/proofs",
               "auth/data-rights/query",
               "auth/data-rights/cancel"].contains(path) else {
            throw IMAPIError(status: 0,
                             code: "INVALID_ACCOUNT_DELETION_ROUTE",
                             message: "Invalid account operation")
        }
        return try await sensitiveMutation(path,
                                           body: body,
                                           token: token)
    }

    public func migration(
        _ path: String,
        method: String = "POST",
        body: [String: IMJSON] = [:],
        token: String,
        store: String
    ) async throws -> IMJSON {
        let bytes = try await migrationData(path,
                                            method: method,
                                            body: body,
                                            token: token,
                                            store: store)
        return try JSONDecoder.make()
            .decode(IMJSON.self,
                    from: bytes)
    }

    public func migrationCapsule(
        _ id: String,
        token: String,
        store: String
    ) async throws -> Data {
        guard UUID(uuidString: id) != nil else {
            throw IMAPIError(status: 0,
                             code: "INVALID_MIGRATION_ID",
                             message: "Invalid migration")
        }
        return try await migrationData("sync/migrations/" + id + "/capsule",
                                       method: "GET",
                                       token: token,
                                       store: store)
    }

    public func migrationOriginalObject(
        _ id: String,
        token: String,
        store: String
    ) async throws -> Data {
        guard UUID(uuidString: id) != nil else {
            throw IMAPIError(status: 0,
                             code: "INVALID_MIGRATION_OBJECT",
                             message: "Invalid original object")
        }
        return try await migrationData("media/" + id,
                                       method: "GET",
                                       token: token,
                                       store: store)
    }

    private func migrationData(
        _ path: String,
        method: String,
        body: [String: IMJSON] = [:],
        token: String,
        store: String
    ) async throws -> Data {
        let bytes = try JSONEncoder.make()
            .encode(IMJSON.object(body))
        let cancellation = JobsRequestToken()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                migrations.request(path,
                                   method: method,
                                   body: bytes,
                                   token: token,
                                   store: store,
                                   cancellation: cancellation) { result in
                    continuation.resume(with: result.mapError {
                        Self.failure($0)
                    })
                }
            }
        } onCancel: {
            cancellation.cancel()
        }
    }

    public func receipt(
        _ path: String,
        method: String = "POST",
        body: [String: IMJSON] = [:],
        token: String,
        store: String
    ) async throws -> IMJSON {
        let data = try await receiptData(path,
                                         method: method,
                                         body: body,
                                         token: token,
                                         store: store)
        return try JSONDecoder.make()
            .decode(IMJSON.self,
                    from: data)
    }

    public func receiptOriginalObject(
        _ id: String,
        token: String,
        store: String
    ) async throws -> Data {
        guard UUID(uuidString: id) != nil else {
            throw IMAPIError(status: 0,
                             code: "INVALID_RECEIPT_OBJECT",
                             message: "Invalid original object")
        }
        return try await receiptData("media/" + id,
                                     method: "GET",
                                     token: token,
                                     store: store)
    }

    private func receiptData(
        _ path: String,
        method: String,
        body: [String: IMJSON] = [:],
        token: String,
        store: String
    ) async throws -> Data {
        let bytes = try JSONEncoder.make()
            .encode(IMJSON.object(body))
        let cancellation = JobsRequestToken()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                receipts.request(path,
                                 method: method,
                                 body: bytes,
                                 token: token,
                                 store: store,
                                 cancellation: cancellation) { result in
                    continuation.resume(with: result.mapError {
                        Self.failure($0)
                    })
                }
            }
        } onCancel: {
            cancellation.cancel()
        }
    }

    public func upload(
        _ file: URL,
        mimeType: String,
        token: String,
        path: String = "media",
        form: [String: String] = [:],
        fileName: String? = nil,
        progress: (@MainActor @Sendable (Double) -> Void)? = nil
    ) async throws -> IMJSON {
        let part = JobsUploadFileSpec.file(url: file,
                                           name: "file",
                                           fileName: fileName ?? file.lastPathComponent,
                                           mimeType: mimeType)
        return try await uploadPart(part,
                                    path: path,
                                    form: form,
                                    token: token,
                                    progress: progress)
    }

    public func uploadOriginal(
        _ bytes: Data,
        mimeType: String,
        token: String,
        manifest: [String: String]
    ) async throws -> IMJSON {
        guard let name = manifest["name"],
              !name.isEmpty,
              !bytes.isEmpty else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let part = JobsUploadFileSpec.data(data: bytes,
                                           name: "file",
                                           fileName: name,
                                           mimeType: mimeType)
        return try await uploadPart(part,
                                    path: "media",
                                    form: manifest,
                                    token: token,
                                    progress: nil)
    }

    private func uploadPart(
        _ part: JobsUploadFileSpec,
        path: String,
        form: [String: String],
        token: String,
        progress: (@MainActor @Sendable (Double) -> Void)?
    ) async throws -> IMJSON {
        let request = JobsUploadRequest(path: path,
                                        files: [part],
                                        form: form.mapValues {
                                            JobsValue($0)
                                        },
                                        headers: ["Authorization": "Bearer " + token],
                                        timeout: 120)
        let cancellation = JobsRequestToken()
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                let completion: (Result<IMJSON, JobsError>) -> Void = { result in
                    if cancellation.isCancelled {
                        continuation.resume(throwing: CancellationError())
                    } else {
                        continuation.resume(with: result.mapError {
                            Self.failure($0)
                        })
                    }
                }
                if let trusted {
                    trusted.upload(request,
                                   as: IMJSON.self,
                                   progress: progress,
                                   cancellation: cancellation,
                                   completion: completion)
                } else if let progress {
                    IMInstanceAgent.uploadWithSystemTrust(request,
                                                          baseURL: agent.config.baseURL,
                                                          as: IMJSON.self,
                                                          progress: progress,
                                                          cancellation: cancellation,
                                                          completion: completion)
                } else {
                    let token = agent.upload(request,
                                             as: IMJSON.self,
                                             completion: completion)
                    cancellation.setCancel {
                        token.cancel()
                    }
                }
            }
        } onCancel: {
            cancellation.cancel()
        }
    }

    public func originalJSON(
        _ path: String,
        body: String,
        token: String
    ) async throws -> IMJSON {
        guard let trusted,
              let bytes = body.data(using: .utf8),
              bytes.count <= 2048,
              let decoded = try? JSONDecoder.make()
                  .decode(IMJSON.self,
                          from: bytes),
              case .object = decoded
        else {
            throw IMAPIError(status: 0,
                             code: "EXPORT_TRANSPORT_REQUIRED",
                             message: "Verified instance transport required")
        }
        let cancellation = JobsRequestToken()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                trusted.originalJSON(path,
                                     body: bytes,
                                     accessToken: token,
                                     cancellation: cancellation) { result in
                    continuation.resume(with: result.mapError {
                        Self.failure($0)
                    })
                }
            }
        } onCancel: {
            cancellation.cancel()
        }
    }

    public func downloadPersonalExport(
        _ id: String,
        ticket: String,
        to file: URL,
        token: String
    ) async throws -> URL {
        guard UUID(uuidString: id) != nil,
              let trusted,
              ticket.range(of: "^[A-Za-z0-9_-]{16,256}$",
                           options: .regularExpression) != nil
        else {
            throw IMAPIError(status: 0,
                             code: "EXPORT_TRANSPORT_REQUIRED",
                             message: "Verified instance transport required")
        }
        let cancellation = JobsRequestToken()
        do {
            return try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { continuation in
                    trusted.personalExport(id,
                                           ticket: ticket,
                                           destination: file,
                                           accessToken: token,
                                           cancellation: cancellation) { result in
                        continuation.resume(with: result.mapError {
                            Self.failure($0)
                        })
                    }
                }
            } onCancel: {
                cancellation.cancel()
            }
        } catch {
            try? FileManager.default.removeItem(at: file)
            throw error
        }
    }

    public func download(
        _ id: String,
        to file: URL,
        token: String,
        collection: String = "media"
    ) async throws
        -> URL {
        let url = agent.config.baseURL.appendingPathComponent(collection).appendingPathComponent(id)
        let request = JobsDownloadRequest(absoluteURL: url,
                                          destinationURL: file,
                                          headers: ["Authorization": "Bearer " + token],
                                          timeout: 120)
        let cancellation = JobsRequestToken()
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                let completion: (Result<URL, JobsError>) -> Void = { result in
                    cancellation.setCancel {}
                    if cancellation.isCancelled {
                        continuation.resume(throwing: CancellationError())
                    } else {
                        continuation.resume(with: result.mapError {
                            Self.failure($0)
                        })
                    }
                }
                if let trusted {
                    trusted.download(request,
                                     cancellation: cancellation,
                                     completion: completion)
                } else {
                    let transfer = agent.download(request,
                                                  completion: completion)
                    cancellation.setCancel {
                        transfer.cancel()
                    }
                }
            }
        } onCancel: {
            cancellation.cancel()
        }
    }

    public func downloadChatVideo(
        _ id: String,
        to file: URL,
        token: String
    ) async throws -> URL {
        return try await downloadChatVideoResource(id,
                                                   to: file,
                                                   token: token,
                                                   kind: .chatVideo)
    }

    public func downloadChatVideoPoster(
        _ id: String,
        to file: URL,
        token: String
    ) async throws -> URL {
        return try await downloadChatVideoResource(id,
                                                   to: file,
                                                   token: token,
                                                   kind: .chatVideoPoster)
    }

    private func downloadChatVideoResource(
        _ id: String,
        to file: URL,
        token: String,
        kind: IMAvatarDownload.Kind
    ) async throws -> URL {
        var url = agent.config.baseURL.appendingPathComponent("media").appendingPathComponent(id)
        if kind == .chatVideoPoster {
            url = url.appendingPathComponent("poster")
        }
        guard UUID(uuidString: id) != nil,
              url.scheme == "https",
              url.host != nil,
              url.user == nil,
              url.password == nil,
              url.query == nil,
              url.fragment == nil,
              !token.isEmpty else {
            throw URLError(.unsupportedURL)
        }
        if let trusted {
            return try await trusted.downloadAvatarVideo(url,
                                                         to: file,
                                                         token: token,
                                                         kind: kind,
                                                         progress: { _ in })
        }
        return try await IMAvatarDownload.request(url,
                                                  destination: file,
                                                  token: token,
                                                  kind: kind,
                                                  progress: { _ in })
    }

    public func downloadContactVerificationVideo(
        _ id: String,
        to file: URL,
        token: String
    ) async throws -> URL {
        let url = agent.config.baseURL.appendingPathComponent("media/contact-verification").appendingPathComponent(id)
        guard UUID(uuidString: id) != nil,
              url.scheme == "https",
              url.host != nil,
              url.user == nil,
              url.password == nil else {
            throw URLError(.unsupportedURL)
        }
        if let trusted {
            return try await trusted.downloadAvatarVideo(url,
                                                         to: file,
                                                         token: token,
                                                         kind: .contactVerification,
                                                         progress: { _ in })
        }
        return try await IMAvatarDownload.request(url,
                                                  destination: file,
                                                  token: token,
                                                  kind: .contactVerification,
                                                  progress: { _ in })
    }

    public func downloadAvatarVideo(
        _ id: String,
        to file: URL,
        token: String,
        privatePlayback: Bool,
        progress: @escaping @MainActor @Sendable (Double?) -> Void
    ) async throws -> URL {
        let endpoint = agent.config.baseURL.appendingPathComponent("avatars").appendingPathComponent(id)
        guard UUID(uuidString: id) != nil,
              var components = URLComponents(url: endpoint,
                                             resolvingAgainstBaseURL: false),
              components.scheme == "https",
              components.host != nil,
              components.user == nil,
              components.password == nil else {
            throw URLError(.unsupportedURL)
        }
        if privatePlayback {
            components.queryItems = [URLQueryItem(name: "playback",
                                                  value: "1")]
        }
        guard let url = components.url else {
            throw URLError(.unsupportedURL)
        }
        if let trusted {
            return try await trusted.downloadAvatarVideo(url,
                                                         to: file,
                                                         token: token,
                                                         progress: progress)
        }
        return try await IMAvatarDownload.request(url,
                                                  destination: file,
                                                  token: token,
                                                  progress: progress)
    }

    private static func failure(_ error: JobsError) -> Error {
        switch error {
        // Preserve the documented fields for policy and diagnostics. The UI translates the failure code.
        /// 解析 HTTP 或业务错误，响应未提供说明时使用状态码。
        case .http(let status,
                   let data), .server(let status,
                                      let data):
            let value = data.flatMap {
                try? JSONDecoder.make()
                    .decode(IMJSON.self,
                            from: $0)
            } ?? .null
            return IMAPIError(status: status,
                              code: value["error"]["code"].text,
                              message: value["error"]["message"].text.isEmpty
                                  ? "HTTP \(status)" : value["error"]["message"].text,
                              isServerResponse: true,
                              retryAfter: TimeInterval(value["retryAfter"].text))
        /// 保留连接中断的具体原因，供调用方区分网络故障。
        case .transport(let reason):
            return IMAPIError(status: 0,
                              code: "TRANSPORT_UNKNOWN",
                              message: "Server connection interrupted",
                              transportFailure: IMAPIError.TransportFailure(rawValue: reason))
        /// 响应无法解码时标记为无效响应。
        case .decode:
            return IMAPIError(status: 0,
                              code: "TRANSPORT_UNKNOWN",
                              message: "Invalid server response",
                              transportFailure: .invalidResponse)
        /// 传输失败没有成功提交证明。
        default:
            return IMAPIError(status: 0,
                              code: "TRANSPORT_UNKNOWN",
                              message: error.localizedDescription)
        }
    }

}
