//
//  IMAvatarView.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import AVFoundation
import JobsByUIKit
import JobsIMCore
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
final class IMAvatarView: UIView {

    private struct Request: Equatable {
        let namespace: IMNamespace
        let family: String?
        let paths: [String]
        let videoPath: String?
        let showsPlaceholder: Bool
        let own: Bool

        @MainActor
        var belongsToCurrentSession: Bool {
            let session = IMSession.shared
            return session.namespace == namespace && session.currentCredentialPair?.familyID == family
        }
    }

    private lazy var picture = UIImageView.jobsMake {
        $0.byContentMode(.scaleAspectFill)
            .byClipsToBounds(true)
            .byAnimationRepeatCount(0)
    }
    private var loading: Task<Void, Never>?
    private var revision = UUID()
    private var request: Request?
    private var followsOwnProfile = false
    private var displayedPath: String?
    private let preferredPointSize: CGFloat
    private var playbackVisible = true
    private var videoFile: URL?
    private var videoPlayer: AVPlayer?
    private var videoLayer: AVPlayerLayer?

    private init(pointSize: CGFloat) {
        preferredPointSize = pointSize
        super.init(frame: .zero)
        byClipsToBounds(true).byCornerRadius(Self.cornerRadius(for: pointSize))
        picture.byAddTo(self) {
            $0.edges.equalToSuperview()
        }
        isAccessibilityElement = true
        accessibilityLabel = IMStrings.text("avatar")
        display(nil, path: nil)
        onSelector(IMOwnProfilePresentation.didChange, selector: #selector(refreshOwnAvatar))
        for name in [
            UIApplication.didBecomeActiveNotification, UIApplication.willResignActiveNotification,
            UIAccessibility.reduceMotionStatusDidChangeNotification,
        ] {
            NotificationCenter.default.addObserver(
                self, selector: #selector(updatePlayback(_:)), name: name, object: nil)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    isolated deinit {
        loading?.cancel()
        stopVideo()
        NotificationCenter.default.removeObserver(self)
    }

    static func make(pointSize: CGFloat = 96) -> IMAvatarView {
        return IMAvatarView(pointSize: pointSize)
    }

    nonisolated static func cornerRadius(for pointSize: CGFloat) -> CGFloat {
        return min(10, pointSize * 0.14)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updatePlayback()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        videoLayer?.frame = bounds
    }

    func setPlaybackVisible(_ visible: Bool) {
        playbackVisible = visible
        updatePlayback()
    }

    func show(_ profile: IMJSON,
              allowsVideo: Bool = false,
              showsPlaceholder: Bool = true,
              ownHistory: Bool = false) {
        let session = IMSession.shared
        followsOwnProfile = !ownHistory && !profile["id"].text.isEmpty && profile["id"] == session.user["id"]
        let source = followsOwnProfile ? session.displayedUser : profile
        let root = source["avatarURL"].text
        let thumbnail = source["avatarThumbnailURL"].text
        let isVideo = source["contentType"].text == "video/mp4"
        let paths = (isVideo ? [thumbnail] : [root, thumbnail]).filter {
            !$0.isEmpty
        }
        let next = Request(namespace: session.namespace, family: session.currentCredentialPair?.familyID,
                           paths: paths, videoPath: allowsVideo && isVideo ? root : nil,
                           showsPlaceholder: showsPlaceholder, own: followsOwnProfile || ownHistory)
        if request == next, loading != nil {
            return
        }
        loading?.cancel()
        loading = nil
        revision = UUID()
        let needsClear = request != next || window == nil
        request = next
        if needsClear {
            stopVideo()
        }
        let side = max(bounds.width, bounds.height)
        let points = side > 0 ? side : preferredPointSize
        let pixels = min(512, max(32, Int(points * traitCollection.displayScale)))
        if needsClear {
            if next.own, let path = paths.first(where: { IMAvatarLoader.containsOwnFile($0, namespace: next.namespace) }),
               let image = IMAvatarLoader.cachedOwnImage(path, namespace: next.namespace, maxPixelSize: pixels) {
                display(image, path: path)
            } else {
                display(nil, path: nil)
            }
        }
        guard !paths.isEmpty || next.videoPath != nil else {
            return
        }
        let stamp = revision
        loading = Task { [weak self] in
            defer {
                if let self, self.revision == stamp {
                    self.loading = nil
                }
            }
            var foundImage = next.own && self?.displayedPath != nil
            for path in paths where !foundImage {
                let image = await IMAvatarLoader.image(path, namespace: next.namespace, maxPixelSize: pixels, own: next.own)
                guard let self, !Task.isCancelled, self.revision == stamp else {
                    return
                }
                guard next.belongsToCurrentSession else {
                    self.display(nil, path: nil)
                    return
                }
                if let image {
                    if self.displayedPath != path {
                        self.display(image, path: path)
                    }
                    foundImage = true
                    break
                }
            }
            if !foundImage {
                self?.display(nil, path: nil)
            }
            guard let path = next.videoPath,
                  let file = await IMAvatarLoader.localFile(path, namespace: next.namespace, video: true, own: next.own) else {
                return
            }
            guard let self, !Task.isCancelled, self.revision == stamp, next.belongsToCurrentSession else {
                try? FileManager.default.removeItem(at: file)
                return
            }
            self.playVideo(file)
        }
    }

    @objc private func refreshOwnAvatar() {
        guard followsOwnProfile, let previous = request else {
            return
        }
        guard previous.belongsToCurrentSession else {
            show(.null, showsPlaceholder: previous.showsPlaceholder)
            return
        }
        show(IMSession.shared.displayedUser, showsPlaceholder: previous.showsPlaceholder)
    }

    private func playVideo(_ url: URL) {
        stopVideo()
        let player = AVPlayer.make(url: url).byMuted(true)
        let playerLayer = AVPlayerLayer.make(player: player)
        playerLayer.videoGravity = .resizeAspectFill
        playerLayer.frame = bounds
        layer.addSublayer(playerLayer)
        videoPlayer = player
        videoLayer = playerLayer
        videoFile = url
        NotificationCenter.default.addObserver(self, selector: #selector(loopAvatarVideo(_:)),
                                               name: .AVPlayerItemDidPlayToEndTime, object: player.currentItem)
        updatePlayback()
    }

    private func stopVideo() {
        if let item = videoPlayer?.currentItem {
            NotificationCenter.default.removeObserver(self, name: .AVPlayerItemDidPlayToEndTime, object: item)
        }
        videoPlayer?.pause()
        videoPlayer = nil
        videoLayer?.removeFromSuperlayer()
        videoLayer = nil
        if let videoFile {
            try? FileManager.default.removeItem(at: videoFile)
            self.videoFile = nil
        }
    }

    @objc private func loopAvatarVideo(_ notification: Notification) {
        guard let item = notification.object as? AVPlayerItem, item === videoPlayer?.currentItem else {
            return
        }
        videoPlayer?.seek(to: .zero)
        updatePlayback()
    }

    private func display(_ image: UIImage?, path: String?) {
        displayedPath = path
        let frames = image?.images
        let showsPlaceholder = request?.showsPlaceholder != false
        let placeholder = showsPlaceholder ? UIImage.make(named: "Logo") : nil
        picture.stopAnimation()
            .byImage(frames?.first ?? image ?? placeholder)
            .byAnimationImages(frames)
            .byAnimationDuration(image?.duration ?? 0)
        if path != nil {
            accessibilityIdentifier = "avatar.remote"
        } else {
            accessibilityIdentifier = showsPlaceholder ? "avatar.fallback" : nil
        }
        if frames != nil {
            updatePlayback()
        }
    }

    @objc private func updatePlayback(_ notification: Notification? = nil) {
        if (displayedPath != nil || videoFile != nil), request?.belongsToCurrentSession != true {
            stopVideo()
            display(nil, path: nil)
            return
        }
        let active = playbackVisible && window != nil
            && notification?.name != UIApplication.willResignActiveNotification
            && UIApplication.shared.applicationState == .active && !UIAccessibility.isReduceMotionEnabled
        if active {
            videoPlayer?.play()
        } else {
            videoPlayer?.pause()
        }
        let shouldPlay = picture.animationImages?.isEmpty == false && active
        if shouldPlay, !picture.isAnimating {
            picture.startAnimation()
        } else if !shouldPlay, picture.isAnimating {
            picture.stopAnimation()
        }
    }
}
