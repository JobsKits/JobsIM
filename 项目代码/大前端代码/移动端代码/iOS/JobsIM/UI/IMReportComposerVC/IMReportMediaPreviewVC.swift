//
//  IMReportMediaPreviewVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit

@MainActor
final class IMReportMediaPreviewVC: IMLocalMediaGalleryVC {

    init(
        items: [IMReportMediaTile],
        page: Int
    ) {
        let pages = items.map {
            Item(id: $0.id,
                 url: $0.evidence.url,
                 thumbnail: $0.thumbnail,
                 isVideo: $0.isVideo,
                 isGIF: $0.isGIF)
        }
        super.init(items: pages,
                   page: page,
                   accessibilityPrefix: "report.preview")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }
}
