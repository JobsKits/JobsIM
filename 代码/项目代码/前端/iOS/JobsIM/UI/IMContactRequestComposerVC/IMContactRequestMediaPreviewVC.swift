//
//  IMContactRequestMediaPreviewVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import UIKit

@MainActor
final class IMContactRequestMediaPreviewVC: IMLocalMediaGalleryVC {
    init(items: [IMContactRequestMediaItem], page: Int, remove: @escaping (String) -> Void) {
        let pages = items.map {
            Item(id: $0.file.id, url: $0.file.url, thumbnail: $0.thumbnail,
                 isVideo: $0.isVideo, isGIF: $0.file.mime == "image/gif")
        }
        super.init(items: pages, page: page, accessibilityPrefix: "contact.request.preview", remove: remove)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }
}
