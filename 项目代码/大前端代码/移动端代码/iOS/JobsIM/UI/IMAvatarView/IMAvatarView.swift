//
//  IMAvatarView.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import UIKit
import AVFoundation
import SnapKit             // 自动布局约束
import JobsIMCore          // 即时通讯基础模型与协议
import JobsByUIKit         // UIKit 控件与配置封装
import JobsSwiftDSL        // 链式配置扩展
import JobsAvatarHistory   // 头像历史组件
import JobsAvatarInitials  // 头像缩写与配色

@MainActor
final class IMAvatarView: UIView {

    private struct Request: Equatable {

        let namespace: IMNamespace
        let family: String?
        let paths: [String]
        let videoPath: String?
        let gifPath: String?
        let assetID: String?
        let allowsVideo: Bool
        let loopsVideoPreview: Bool
        let showsPlaceholder: Bool
        let contactInitial: String?
        let contactColorSeed: String?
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
    private var contactInitialLabel: UILabel?
    private var loading: Task<Void, Never>?
    private var revision = UUID()
    private var request: Request?
    private var followsOwnProfile = false
    private var displayedPath: String?
    private let preferredPointSize: CGFloat
    private var playbackVisible = true
    private var videoFile: URL?
    private var removesVideoFile = true
    private var videoPlayer: AVPlayer?
    private var videoLayer: AVPlayerLayer?
    private var videoReadiness: NSKeyValueObservation?
    private var canPlayAudio = false
    private var videoLoading: Task<Void, Never>?
    private var videoRevision = UUID()
    private var videoAttempted = false
    private var downloadIndicator: IMAvatarDownloadIndicator?
    private let audioSession = JobsAvatarHistoryAudioSession()
    private lazy var sound = UIButton.sys().byBackgroundColor(UIColor.black.withAlphaComponent(0.65))
        .byCornerRadius(22)
        .byTintColor(.white)
        .byHidden(true)
        .byAccessibilityIdentifier("avatar.history.sound")
        .onTap { [weak self] _ in
            guard let self,
                  let player = self.videoPlayer,
                  self.canPlayAudio,
                  self.playbackVisible else {
                return
            }
            if player.isMuted {
                self.enableVideoAudio(player)
            } else {
                self.muteVideoAudio()
            }
            self.refreshSoundButton()
        }

    private init(pointSize: CGFloat) {
        preferredPointSize = pointSize
        super.init(frame: .zero)
        byClipsToBounds(true)
            .byCornerRadius(Self.cornerRadius(for: pointSize))
            .byIsAccessibilityElement(true)
            .byAccessibilityLabel(IMStrings.text("avatar"))
        picture.byAddTo(self) {
            $0.edges.equalToSuperview()
        }
        sound.byAddTo(self) {
            $0.top.trailing.equalToSuperview().inset(12)
            $0.width.height.equalTo(44)
        }
        display(nil,
                path: nil)
        onNotification(IMOwnProfilePresentation.didChange,
                       queue: .main) { [weak self] _ in
            self?.refreshOwnAvatar()
        }
        for name in [UIApplication.didBecomeActiveNotification,
                     UIApplication.willResignActiveNotification,
                     UIAccessibility.reduceMotionStatusDidChangeNotification,] {
            onNotification(name.rawValue,
                           queue: .main) { [weak self] notification in
                self?.updatePlayback(notification)
            }
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    isolated deinit {
        loading?.cancel()
        videoLoading?.cancel()
        stopVideo()
        removeAllNotifications()
    }

    static func make(pointSize: CGFloat = 96) -> IMAvatarView {
        return IMAvatarView(pointSize: pointSize)
    }

    nonisolated static func cornerRadius(for pointSize: CGFloat) -> CGFloat {
        return min(10,
                   pointSize * 0.14)
    }

    static let fallbackImage: UIImage? = {
        guard let logo = UIImage.make(named: "Logo") else {
            return nil
        }
        let bounds = CGRect(origin: .zero,
                            size: CGSize(width: 192,
                                         height: 192))
        return UIGraphicsImageRenderer.make(size: bounds.size)
            .image { context in
                context.cgContext.setFillColor(UIColor.white.cgColor)
                context.cgContext.fill(bounds)
                logo.draw(in: bounds)
            }
    }()

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updatePlayback()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        videoLayer?.frame = bounds
    }

    func setPlaybackVisible(_ visible: Bool) {
        let wasVisible = playbackVisible
        playbackVisible = visible
        if !visible {
            muteVideoAudio()
            if wasVisible {
                videoPlayer?.pause()
                videoPlayer?.seek(to: .zero)
            }
        }
        updatePlayback()
    }

    func show(
        _ profile: IMJSON,
        allowsVideo: Bool = false,
        loopsVideoPreview: Bool = false,
        showsPlaceholder: Bool = true,
        ownHistory: Bool = false,
        showsContactInitial: Bool = false
    ) {
        let session = IMSession.shared
        followsOwnProfile = !ownHistory && !profile["id"].text.isEmpty && profile["id"] == session.user["id"]
        let source = followsOwnProfile ? session.displayedUser : profile
        let contactInitial = showsContactInitial
            ? JobsAvatarInitials.text(for: source.firstText("displayName",
                                                            "title",
                                                            "username")) : nil
        let contactColorSeed = showsContactInitial
            ? source.firstText("username",
                               "displayName",
                               "title",
                               "id") : nil
        byCornerRadius(showsContactInitial ? preferredPointSize / 2 : Self.cornerRadius(for: preferredPointSize))
        let root = source["avatarURL"].text
        let thumbnail = source["avatarThumbnailURL"].text
        let namespace = session.namespace
        let family = session.currentCredentialPair?.familyID
        let cacheFamily = ownHistory || followsOwnProfile ? session.ownProfilePresentation.cacheFamily(in: namespace) : nil
        let own = followsOwnProfile || ownHistory
        let assetID = root.hasPrefix("/api/avatars/") ? String(root.dropFirst("/api/avatars/".count)) : ""
        let localMovie = IMAvatarLocalMedia.movie(assetID,
                                                  namespace: namespace,
                                                  family: cacheFamily)
        let hasOriginal = localMovie.map {
            FileManager.default.fileExists(atPath: $0.path)
        } == true
        let contentType = source["contentType"].text
        let isVideo = contentType == "video/mp4" || hasOriginal
        // 个人资料可能先于历史媒体类型到达。此阶段只取小封面。
        let awaitsHistoryType = own && (allowsVideo || loopsVideoPreview) && contentType.isEmpty
            && !thumbnail.isEmpty && !IMAvatarLoader.containsOwnFile(root,
                                                                     namespace: namespace)
        let paths = (isVideo || awaitsHistoryType ? [thumbnail] : [root,
                                                                   thumbnail]).filter {
                                                                       !$0.isEmpty
                                                                   }
        let next = Request(namespace: namespace,
                           family: family,
                           paths: paths,
                           videoPath: allowsVideo && isVideo ? root : nil,
                           gifPath: loopsVideoPreview && isVideo && own ? root : nil,
                           assetID: assetID.isEmpty ? nil : assetID,
                           allowsVideo: allowsVideo,
                           loopsVideoPreview: loopsVideoPreview,
                           showsPlaceholder: showsPlaceholder,
                           contactInitial: contactInitial,
                           contactColorSeed: contactColorSeed,
                           own: own)
        if request == next,
           loading != nil || videoLoading != nil || videoPlayer != nil
            || displayedPath != nil {
            updatePlayback()
            return
        }
        loading?.cancel()
        loading = nil
        revision = UUID()
        let needsClear = request != next || window == nil
        request = next
        if needsClear {
            stopVideoDownload()
            stopVideo()
        }
        let side = max(bounds.width,
                       bounds.height)
        let points = side > 0 ? side : preferredPointSize
        let pixels = min(512,
                         max(32,
                             Int(points * traitCollection.displayScale)))
        if needsClear {
            if next.own,
               let path = paths.first(where: {
                   IMAvatarLoader.containsOwnFile($0,
                                                  namespace: next.namespace)
               }),
               let image = IMAvatarLoader.cachedOwnImage(path,
                                                         namespace: next.namespace,
                                                         maxPixelSize: pixels) {
                display(image,
                        path: path)
            } else {
                display(nil,
                        path: nil)
            }
        }
        guard !paths.isEmpty || next.gifPath != nil else {
            updatePlayback()
            return
        }
        let stamp = revision
        loading = Task { [weak self] in
            defer {
                if let self,
                   self.revision == stamp {
                    self.loading = nil
                    self.updatePlayback()
                }
            }
            var foundImage = next.own && self?.displayedPath != nil
            for path in paths where !foundImage {
                let image = await IMAvatarLoader.image(path,
                                                       namespace: next.namespace,
                                                       maxPixelSize: pixels,
                                                       own: next.own)
                guard let self,
                      !Task.isCancelled,
                      self.revision == stamp else {
                    return
                }
                guard next.belongsToCurrentSession else {
                    self.display(nil,
                                 path: nil)
                    return
                }
                if let image {
                    if self.displayedPath != path {
                        self.display(image,
                                     path: path)
                    }
                    foundImage = true
                    break
                }
            }
            if !foundImage {
                self?.display(nil,
                              path: nil)
            }
            guard let path = next.gifPath,
                  let assetID = next.assetID else {
                return
            }
            if let cached = IMAvatarLocalMedia.preview(assetID,
                                                       namespace: next.namespace,
                                                       family: cacheFamily),
               let image = UIImage.makeAvatar(contentsOfFile: cached.path,
                                              maxPixelSize: pixels),
               let self,
               next.belongsToCurrentSession,
               self.revision == stamp {
                self.display(image,
                             path: path)
                return
            }
            let file: URL
            let removeWhenFinished: Bool
            if hasOriginal,
               let localMovie {
                file = localMovie
                removeWhenFinished = false
            } else if let downloaded = await IMAvatarLoader.localFile(path,
                                                                      namespace: next.namespace,
                                                                      video: true,
                                                                      own: next.own) {
                file = downloaded
                removeWhenFinished = true
            } else {
                return
            }
            defer {
                if removeWhenFinished {
                    try? FileManager.default.removeItem(at: file)
                }
            }
            guard let cached = IMAvatarLocalMedia.preview(assetID,
                                                          namespace: next.namespace,
                                                          family: cacheFamily),
                  await IMAvatarGIFRenderer.shared.render(movie: file,
                                                          to: cached),
                  let self,
                  !Task.isCancelled,
                  self.revision == stamp,
                  next.belongsToCurrentSession,
                  let image = UIImage.makeAvatar(contentsOfFile: cached.path,
                                                 maxPixelSize: pixels) else {
                return
            }
            self.display(image,
                         path: path)
        }
        updatePlayback()
    }

    private func startVisibleVideoDownload() {
        guard !videoAttempted,
              videoPlayer == nil,
              let next = request,
              next.belongsToCurrentSession,
              let path = next.videoPath,
              let assetID = next.assetID else {
            return
        }
        let cacheFamily = next.own ? IMSession.shared.ownProfilePresentation.cacheFamily(in: next.namespace) : nil
        let original = IMAvatarLocalMedia.movie(assetID,
                                                namespace: next.namespace,
                                                family: cacheFamily)
        let hasOriginal = original.map {
            FileManager.default.fileExists(atPath: $0.path)
        } == true
        let hasCachedPlayback = next.own
            && IMAvatarLoader.containsOwnFile(path,
                                              namespace: next.namespace,
                                              privatePlayback: true)
        // 已缓存视频可以直接播放，远端视频先让轻量首帧完成显示。
        guard loading == nil || displayedPath != nil || hasOriginal || hasCachedPlayback else {
            return
        }
        videoAttempted = true
        let stamp = videoRevision
        videoLoading = Task(priority: .utility) { [weak self] in
            defer {
                if let self,
                   self.videoRevision == stamp {
                    self.videoLoading = nil
                    self.downloadIndicator?.hide()
                    self.refreshSoundButton()
                }
            }
            let file: URL
            let temporary: Bool
            if let original,
               hasOriginal {
                file = original
                temporary = false
            } else if let downloaded = await IMAvatarLoader.localFile(path,
                                                                      namespace: next.namespace,
                                                                      video: true,
                                                                      own: next.own,
                                                                      privatePlayback: next.own,
                                                                      progress: { [weak self] fraction in
                                                                          guard let self,
                                                                                self.videoRevision == stamp,
                                                                                self.videoLoading != nil,
                                                                                next.belongsToCurrentSession,
                                                                                self.playbackVisible else {
                                                                              return
                                                                          }
                                                                          self.showVideoProgress(fraction)
                                                                      }) {
                file = downloaded
                temporary = true
            } else {
                return
            }
            let asset = AVURLAsset.make(url: file)
            let hasAudio = (try? await asset.loadTracks(withMediaType: .audio))?.isEmpty == false
            guard let self,
                  !Task.isCancelled,
                  self.videoRevision == stamp,
                  next.belongsToCurrentSession else {
                if temporary {
                    try? FileManager.default.removeItem(at: file)
                }
                return
            }
            self.playVideo(file,
                           removeWhenFinished: temporary,
                           hasAudio: hasAudio)
        }
    }

    private func showVideoProgress(_ fraction: Double?) {
        let indicator: IMAvatarDownloadIndicator
        if let downloadIndicator {
            indicator = downloadIndicator
        } else {
            indicator = IMAvatarDownloadIndicator(frame: .zero)
                .byAddTo(self) { make in
                    make.center.equalToSuperview()
                    make.leading.greaterThanOrEqualToSuperview().inset(12)
                    make.trailing.lessThanOrEqualToSuperview().inset(12)
                }
            downloadIndicator = indicator
        }
        indicator.show(fraction)
        refreshSoundButton()
    }

    private func stopVideoDownload() {
        if videoLoading != nil {
            videoRevision = UUID()
            videoLoading?.cancel()
            videoLoading = nil
        }
        videoAttempted = false
        downloadIndicator?.hide()
    }

    private func refreshOwnAvatar() {
        guard let previous = request else {
            return
        }
        guard previous.belongsToCurrentSession else {
            show(.null,
                 showsPlaceholder: previous.showsPlaceholder)
            return
        }
        guard followsOwnProfile else {
            return
        }
        show(IMSession.shared.displayedUser,
             allowsVideo: previous.allowsVideo,
             loopsVideoPreview: previous.loopsVideoPreview,
             showsPlaceholder: previous.showsPlaceholder,
             showsContactInitial: previous.contactInitial != nil)
    }

    private func playVideo(
        _ url: URL,
        removeWhenFinished: Bool,
        hasAudio: Bool
    ) {
        stopVideo()
        let player = AVPlayer.make(url: url)
            .byMuted(true)
        let playerLayer = AVPlayerLayer.make(player: player)
            .byVideoGravity(.resizeAspectFill)
            .byHidden(true)
        playerLayer.frame = bounds
        layer.addSublayer(playerLayer)
        videoPlayer = player
        videoLayer = playerLayer
        videoReadiness = playerLayer.observe(\.isReadyForDisplay,
                                             options: [.initial, .new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.updatePlayback()
            }
        }
        videoFile = url
        removesVideoFile = removeWhenFinished
        canPlayAudio = hasAudio
        bringSubviewToFront(sound)
        onNotification(Notification.Name.AVPlayerItemDidPlayToEndTime.rawValue,
                       object: player.currentItem,
                       queue: .main) { [weak self] notification in
            self?.loopAvatarVideo(notification)
        }
        updatePlayback()
    }

    private func stopVideo() {
        videoReadiness?.invalidate()
        videoReadiness = nil
        if let item = videoPlayer?.currentItem {
            removeNotification(Notification.Name.AVPlayerItemDidPlayToEndTime.rawValue,
                               object: item)
        }
        muteVideoAudio()
        videoPlayer?.pause()
        videoPlayer = nil
        videoLayer?.removeFromSuperlayer()
        videoLayer = nil
        if let videoFile,
           removesVideoFile {
            try? FileManager.default.removeItem(at: videoFile)
        }
        videoFile = nil
        canPlayAudio = false
        refreshSoundButton()
    }

    private func loopAvatarVideo(_ notification: Notification) {
        guard let item = notification.object as? AVPlayerItem,
              item === videoPlayer?.currentItem else {
            return
        }
        videoPlayer?.seek(to: .zero)
        updatePlayback()
    }

    private func display(
        _ image: UIImage?,
        path: String?
    ) {
        displayedPath = path
        let frames = image?.images
        let showsPlaceholder = request?.showsPlaceholder != false
        let initial = image == nil && showsPlaceholder ? request?.contactInitial : nil
        picture.backgroundColor = initial.flatMap { _ in
            request?.contactColorSeed
        }
            .map {
                JobsAvatarInitials.backgroundColor(for: $0)
            } ?? .clear
        if let initial {
            if contactInitialLabel == nil {
                contactInitialLabel = IMUI.label("",
                                                 style: .title3)
                    .byTextAlignment(.center)
                    .byTextColor(.white)
                    .byAddTo(self) { make in
                        make.edges.equalToSuperview().inset(4)
                    }
                contactInitialLabel?.adjustsFontSizeToFitWidth = true
                contactInitialLabel?.minimumScaleFactor = 0.5
                contactInitialLabel?.isAccessibilityElement = false
            }
            contactInitialLabel?.byText(initial)
                .byHidden(false)
        } else {
            contactInitialLabel?.byHidden(true)
        }
        let placeholder = showsPlaceholder && initial == nil ? Self.fallbackImage : nil
        picture.stopAnimation().byImage(frames?.first ?? image ?? placeholder)
            .byAnimationImages(frames)
            .byAnimationDuration(image?.duration ?? 0)
        if path != nil {
            accessibilityIdentifier = "avatar.remote"
        } else {
            accessibilityIdentifier = showsPlaceholder ? "avatar.fallback" : nil
        }
        picture.accessibilityIdentifier = accessibilityIdentifier
        picture.accessibilityLabel = accessibilityLabel
        if frames != nil {
            updatePlayback()
        }
    }

    private func enableVideoAudio(_ player: AVPlayer) {
        audioSession.enable { [weak self, weak player] enabled in
            guard let self,
                  let player,
                  player === self.videoPlayer else {
                return
            }
            player.byMuted(!enabled)
            self.refreshSoundButton()
        }
    }

    private func muteVideoAudio() {
        videoPlayer?.byMuted(true)
        audioSession.disable()
    }

    private func refreshSoundButton() {
        let available = canPlayAudio && playbackVisible && window != nil
            && UIApplication.shared.applicationState == .active && !UIAccessibility.isReduceMotionEnabled
        sound.byHidden(!available)
        let downloading = downloadIndicator?.isHidden == false
        isAccessibilityElement = !(available || downloading)
        picture.isAccessibilityElement = available
        guard available else {
            return
        }
        let muted = videoPlayer?.isMuted != false
        sound.byImage(UIImage.make(symbol: muted ? "speaker.slash.fill" : "speaker.wave.2.fill"))
            .byAccessibilityLabel(IMStrings.text(muted ? "avatarSoundOn" : "avatarSoundOff"))
    }

    private func updatePlayback(_ notification: Notification? = nil) {
        if let request,
           !request.belongsToCurrentSession {
            stopVideoDownload()
            stopVideo()
            if displayedPath != nil {
                display(nil,
                        path: nil)
            }
            return
        }
        let permitsOwnVideo = request?.own != true || request?.videoPath == nil
            || IMSession.shared.ownProfilePresentation.cacheFamily(in: IMSession.shared.namespace) != nil
        if !permitsOwnVideo {
            stopVideoDownload()
            stopVideo()
            return
        }
        let active = playbackVisible && window != nil
            && notification?.name != UIApplication.willResignActiveNotification
            && UIApplication.shared.applicationState == .active && !UIAccessibility.isReduceMotionEnabled
        videoLayer?.byHidden(!active || videoLayer?.isReadyForDisplay != true)
        if active {
            startVisibleVideoDownload()
            videoPlayer?.play()
        } else {
            stopVideoDownload()
            videoPlayer?.pause()
            muteVideoAudio()
        }
        refreshSoundButton()
        let shouldPlay = picture.animationImages?.isEmpty == false && active
        if shouldPlay,
           !picture.isAnimating {
            picture.startAnimation()
        } else if !shouldPlay,
                  picture.isAnimating {
            picture.stopAnimation()
        }
    }
}
