//
//  IMAvatarDownload.swift
//  JobsIMTransport
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import Foundation
@preconcurrency import Alamofire       // 网络请求与上传下载
@preconcurrency import JobsNetworking  // 网络请求封装

enum IMAvatarDownload {

    enum Kind: Sendable {

        case avatar, contactVerification, chatVideo, chatVideoPoster

        var rules: (mediaTypes: [String], limit: Int64?, failureCode: String) {
            switch self {
            /// 视频头像仅接受 64 MiB 以内的 MP4 文件。
            case .avatar:
                return (["video/mp4"], 64 * 1024 * 1024, "AVATAR_DOWNLOAD_FAILED")
            /// 联系人验证视频可用 MP4、QuickTime 或 WebM，大小上限为 64 MiB。
            case .contactVerification:
                return (["video/mp4",
                         "video/quicktime",
                         "video/webm"], 64 * 1024 * 1024, "CONTACT_VIDEO_DOWNLOAD_FAILED")
            /// 聊天视频可用 MP4、QuickTime 或 WebM，此处不另设大小上限。
            case .chatVideo:
                return (["video/mp4",
                         "video/quicktime",
                         "video/webm"], nil, "CHAT_VIDEO_DOWNLOAD_FAILED")
            /// 聊天视频封面只接受 512 KiB 以内的 JPEG 图片。
            case .chatVideoPoster:
                return (["image/jpeg"], 512 * 1024, "CHAT_VIDEO_POSTER_DOWNLOAD_FAILED")
            }
        }
    }

    private static let publicSession: Session = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.networkServiceType = .background
        return Session(configuration: configuration)
    }()

    static func request(
        _ url: URL,
        destination: URL,
        token: String,
        trustedSession: Session? = nil,
        kind: Kind = .avatar,
        progress: @escaping @MainActor @Sendable (Double?) -> Void
    ) async throws -> URL {
        let network = trustedSession ?? publicSession
        let cancellation = JobsRequestToken()
        let (mediaTypes, limit, failureCode) = kind.rules
        guard !FileManager.default.fileExists(atPath: destination.path) else {
            throw CocoaError(.fileWriteFileExists)
        }
        let request = URLRequest.make(url: url,
                                      method: "GET",
                                      headers: ["Authorization": "Bearer " + token,
                                                "Accept": mediaTypes.joined(separator: ", ")],
                                      body: nil,
                                      timeout: 120)
        do {
            let result: URL = try await withTaskCancellationHandler {
                try Task.checkCancellation()
                return try await withCheckedThrowingContinuation { reply in
                    let transfer = network.download(request,
                                                    to: { _, _ in
                                                        (destination, [])
                                                    })
                        .redirect(using: Redirector(behavior: .doNotFollow))
                    cancellation.setCancel {
                        transfer.cancel()
                    }
                    transfer.downloadProgress { state in
                        guard !cancellation.isCancelled else {
                            return
                        }
                        if let limit,
                           state.completedUnitCount > limit || state.totalUnitCount > limit {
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
                        } else if let http = response.response,
                                  !(200..<300).contains(http.statusCode) {
                            reply.resume(throwing: IMAPIError(status: http.statusCode,
                                                              code: failureCode,
                                                              message: "Video download failed"))
                        } else if let error = response.error {
                            reply.resume(throwing: error)
                        } else if let file = response.fileURL,
                                  let mime = response.response?.mimeType,
                                  mediaTypes.contains(mime.lowercased()),
                                  let bytes = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                                  bytes > 0,
                                  limit.map({
                                      Int64(bytes) <= $0
                                  }) ?? true {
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
