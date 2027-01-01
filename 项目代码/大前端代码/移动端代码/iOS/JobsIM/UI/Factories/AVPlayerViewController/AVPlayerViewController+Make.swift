//
//  AVPlayerViewController+Make.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月12日，星期六.
//

import AVKit

extension AVPlayerViewController {

    static func make(
        player: AVPlayer,
        videoGravity: AVLayerVideoGravity
    ) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.videoGravity = videoGravity
        return controller
    }
}
