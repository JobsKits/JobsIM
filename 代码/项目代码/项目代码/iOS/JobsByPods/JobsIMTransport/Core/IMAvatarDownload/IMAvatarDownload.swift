//
//  IMAvatarDownload.swift
//  JobsIMTransport
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import Foundation

@preconcurrency import Alamofire
@preconcurrency import JobsNetworking

enum IMAvatarDownload {
    enum Kind: Sendable {
        case avatar, contactVerification
    }

    private static let publicSession: Session = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.networkServiceType = .background
        return Session(configuration: configuration)
    }()

    static func request(_ url: URL,
                        destination: URL,
                        token: String,
                        trustedSession: Session? = nil,
                        kind: Kind = .avatar,
                        progress: @escaping @MainActor @Sendable (Double?) -> Void) async throws -> URL {
        let network = trustedSession ?? publicSession
        let cancellation = JobsRequestToken()
        let mediaTypes = kind == .avatar ? ["video/mp4"] : ["video/mp4", "video/quicktime", "video/webm"]
        let failureCode = kind == .avatar ? "AVATAR_DOWNLOAD_FAILED" : "CONTACT_VIDEO_DOWNLOAD_FAILED"
        let request = URLRequest.make(url: url, method: "GET",
                                      headers: ["Authorization": "Bearer " + token,
                                                "Accept": mediaTypes.joined(separator: ", ")],
                                      body: nil, timeout: 120)
        do {
            let result: URL = try await withTaskCancellationHandler {
                try Task.checkCancellation()
                return try await withCheckedThrowingContinuation { reply in
                    let transfer = network.download(request, to: { _, _ in (destination, []) })
                        .redirect(using: Redirector(behavior: .doNotFollow))
                    cancellation.setCancel {
                        transfer.cancel()
                    }
                    transfer.downloadProgress { state in
                        guard !cancellation.isCancelled else {
                            return
                        }
                        let limit: Int64 = 64 * 1024 * 1024
                        guard state.completedUnitCount <= limit, state.totalUnitCount <= limit else {
                            cancellation.cancel()
                            return
                        }
                        let fraction = state.totalUnitCount > 0
                            ? Double(state.completedUnitCount) / Double(state.totalUnitCount) : nil
                        Task { @MainActor in
                            progress(fraction)
                        }
                    }
                    transfer.responseURL { response in
                        cancellation.setCancel {}
                        if cancellation.isCancelled {
                            reply.resume(throwing: CancellationError())
                        } else if let http = response.response, !(200..<300).contains(http.statusCode) {
                            reply.resume(throwing: IMAPIError(status: http.statusCode,
                                                              code: failureCode,
                                                              message: "Video download failed"))
                        } else if let error = response.error {
                            reply.resume(throwing: error)
                        } else if let file = response.fileURL, let mime = response.response?.mimeType,
                                  mediaTypes.contains(mime.lowercased()) {
                            reply.resume(returning: file)
                        } else {
                            reply.resume(throwing: URLError(.cannotDecodeContentData))
                        }
                    }
                }
            } onCancel: {
                cancellation.cancel()
            }
            try Task.checkCancellation()
            return result
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }
}
