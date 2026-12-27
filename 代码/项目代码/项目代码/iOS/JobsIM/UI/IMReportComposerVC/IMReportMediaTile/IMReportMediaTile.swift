//
//  IMReportMediaTile.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月30日，星期一.
//

import UIKit
import AVFoundation
import JobsByUIKit  // UIKit 控件与配置封装

struct IMReportMediaTile: Sendable {

    let evidence: IMReportEvidenceSelection
    let thumbnail: UIImage?

    var id: String {
        return evidence.url.deletingLastPathComponent().lastPathComponent
    }

    var isVideo: Bool {
        return evidence.mimeType.hasPrefix("video/")
    }

    var isGIF: Bool {
        return evidence.mimeType == "image/gif"
    }

    static func make(_ evidence: IMReportEvidenceSelection) async -> Self {
        let thumbnail: UIImage?
        if evidence.mimeType.hasPrefix("video/") {
            let generator = AVAssetImageGenerator(asset: AVURLAsset.make(url: evidence.url))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 360,
                                           height: 360)
            let frame = try? await generator.image(at: .zero)
            thumbnail = frame.map {
                UIImage(cgImage: $0.image)
            }
        } else {
            thumbnail = await IMContactRequestMediaItem.photo(at: evidence.url,
                                                              maxPixelSize: 360)
        }
        return Self(evidence: evidence,
                    thumbnail: thumbnail)
    }
}
