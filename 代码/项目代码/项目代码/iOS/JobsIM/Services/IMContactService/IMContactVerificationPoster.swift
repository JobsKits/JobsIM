//
//  IMContactVerificationPoster.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月30日，星期一.
//

import UIKit
import AVFoundation
import JobsIMCore    // 即时通讯基础模型与协议
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

enum IMContactVerificationPoster {

    private static let byteLimit = 128 * 1024

    nonisolated static func firstFrame(at file: URL) async -> UIImage? {
        let generator = AVAssetImageGenerator.make(asset: AVURLAsset.make(url: file))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 360,
                                       height: 360)
        let frame = try? await generator.image(at: .zero)
        return frame.map {
            UIImage(cgImage: $0.image)
        }
    }

    @MainActor
    static func publish(
        for file: IMContactVerificationFile,
        objectID: String,
        in session: IMSession,
        family: String
    ) async {
        guard file.mime.hasPrefix("video/"),
              !Task.isCancelled else {
            return
        }
        let work = Task.detached(priority: .utility) {
            return await firstFrame(at: file.url)?.jpegData(compressionQuality: 0.72)
        }
        let data = await withTaskCancellationHandler {
            return await work.value
        } onCancel: {
            work.cancel()
        }
        guard !Task.isCancelled,
              let data,
              data.count <= byteLimit else {
            return
        }
        _ = try? await session.authorized(synchronizationFamily: family) { api, token in
            return try await api.request("media/contact-verification/\(objectID)/poster",
                                         method: "PUT",
                                         body: ["jpeg": .string(data.base64EncodedString())],
                                         token: token)
        }
    }

    @MainActor
    static func load(
        objectID: String,
        in session: IMSession,
        family: String
    ) async -> UIImage? {
        let reply = try? await session.authorized(synchronizationFamily: family) { api, token in
            return try await api.request("media/contact-verification/\(objectID)/poster",
                                         token: token)
        }
        guard !Task.isCancelled,
              let encoded = reply?["jpeg"].text,
              !encoded.isEmpty,
              encoded.utf8.count <= ((byteLimit + 2) / 3) * 4,
              let data = Data(base64Encoded: encoded),
              data.count <= byteLimit else {
            return nil
        }
        return UIImage(data: data)
    }
}
