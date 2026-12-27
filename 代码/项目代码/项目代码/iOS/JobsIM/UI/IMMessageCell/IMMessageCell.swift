//
//  IMMessageCell.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import SnapKit               // 自动布局约束
import Kingfisher            // 网络图片下载与缓存
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsVoicePlayback     // 语音播放与波形
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMMessageCell: UITableViewCell,
                           UIContextMenuInteractionDelegate {

    var onAvatar: ((IMJSON) -> Void)?
    var onVoice: (() -> Void)?
    var onContactCard: (() -> Void)?
    var onPlayVideo: (() -> Void)?
    var onVideoUpload: (() -> Void)?
    var onSendRetry: (() -> Void)?
    var onSelectMessage: (() -> Void)?
    private var representedSender: IMJSON = .null
    private var own = false
    private(set) var voiceID: String?
    private var bubbleMenuID: String?
    private var makeBubbleMenu: (() -> UIMenu?)?
    private var bubbleMenuVisibility: ((UIContextMenuConfiguration, UIContextMenuInteraction?) -> Void)?
    private var isSelectingMessage = false
    private var selectionEnabled = false
    private var avatarLeading: Constraint?
    private var avatarTrailing: Constraint?
    private var columnMinimumLeading: Constraint?
    private var timestamp = ""
    private var statusDetail = ""
    private var bodyText = ""
    private var callMessage: IMCallMessage?
    private var displayedReceipt = ""
    private var displayedCard: IMContactCard?
    private var dayVisible = false
    private var showsRecallNotice = false
    private var onReeditRecall: (() -> Void)?
    private var waveformTask: Task<Void, Never>?
    private var waveformSamples: JobsVoiceWaveformView.Samples?
    private var voiceDurationHint: TimeInterval?
    private var voiceFraction = 0.0
    private var displayedVoiceState: JobsVoicePlayback.State?
    private var renderedVoicePlaying: Bool?
    private static let animations = NSHashTable<AnimatedImageView>.weakObjects()
    private var previewInput: (media: InlineMediaKind, message: IMJSON, file: URL?, namespace: IMNamespace, family: String?)?
    private var previewTask: Task<Void, Never>?
    private var previewRevision = UUID()
    private var previewWidth: Constraint?
    private var showsInlineMedia = false
    private var voiceWidth: Constraint?
    private var cardWidth: Constraint?

    private lazy var avatar: IMAvatarView = {
        let view = IMAvatarView.make(pointSize: 46)
        let tap = UITapGestureRecognizer.byConfig { [weak self] (_: UITapGestureRecognizer) in
            self?.openAvatar()
        }
        return view.byUserInteractionEnabled(true)
            .jobs_addGestureRetView(tap)
            .byAccessibilityTraits(view.accessibilityTraits.union(.button))
    }()
    private lazy var messageSelection = UIButton.sys().byHidden(true)
        .byAccessibilityIdentifier("chat.messageSelection")
        .onTap { [weak self] _ in
            self?.onSelectMessage?()
        }
    private lazy var senderName = IMUI.label("",
                                             style: .caption1)
        .byNumberOfLines(1)
    private lazy var bubble = UIView.jobsMake { view in
        view.byCornerRadius(16)
    }
    private lazy var body = IMUI.label("",
                                       style: .body)
    private lazy var bodyAccessibility = makeTextAccessibilityElement()
    private lazy var metadataAccessibility = makeTextAccessibilityElement(identifier: "message.metadata")
    private lazy var cardAvatar = IMAvatarView.make(pointSize: 34)
    private lazy var cardName = IMUI.label("",
                                           style: .subheadline).byNumberOfLines(1)
    private lazy var cardUsername = IMUI.label("",
                                               style: .caption1).byNumberOfLines(1)
    private lazy var cardButton = UIButton.sys().byHidden(true)
        .byAccessibilityIdentifier("chat.contactCard")
        .onTap { [weak self] _ in
            self?.onContactCard?()
        }
    private lazy var voiceButton = UIButton.sys().byAccessibilityIdentifier("message.voice")
        .onTap { [weak self] _ in
            self?.onVoice?()
        }
    private lazy var waveform = JobsVoiceWaveformView(frame: .zero)
        .byAccessibilityIdentifier("message.voice.waveform")
    private lazy var voiceDuration = IMUI.label("",
                                                style: .caption2).byNumberOfLines(1)
        .byAdjustsFontSizeToFitWidth(true)
        .byMinimumScaleFactor(0.72)
        .byAccessibilityIdentifier("message.voice.duration")
    private lazy var voiceMetadata = IMUI.label("",
                                                style: .caption2).byNumberOfLines(1)
        .byAdjustsFontSizeToFitWidth(true)
        .byMinimumScaleFactor(0.72)
        .byTextAlignment(.right)
        .byAccessibilityIdentifier("message.metadata")
    private lazy var voiceFooter = IMUI.stack(spacing: 8).byAxis(.horizontal)
        .byAlignment(.firstBaseline)
        .byAddArrangedSubviews([voiceDuration,
                                voiceMetadata])
    private lazy var voiceTrack = IMUI.stack(spacing: 1)
        .byAddArrangedSubviews([waveform,
                                voiceFooter])
    private lazy var voiceControls = IMUI.stack(spacing: 8)
        .byAxis(.horizontal)
        .byAlignment(.center)
        .byAddArrangedSubviews([voiceButton,
                                voiceTrack])
        .byHidden(true)
    private lazy var mediaContainer = UIView.jobsMake { view in
        view.byBackgroundColor(IMUI.panel)
            .byClipsToBounds(true)
            .byCornerRadius(12)
    }
        .byHidden(true)
    private lazy var preview: AnimatedImageView = {
        let view = AnimatedImageView(frame: .zero)
        view.framePreloadCount = 2
        return view.byContentMode(.scaleAspectFit)
            .byClipsToBounds(true)
            .byAccessibilityIdentifier("message.image")
            .byAccessibilityLabel(IMStrings.text("image"))
    }()
    private lazy var imagePlaceholder = UIImageView.jobsMake { view in
        view.byImage(UIImage.make(symbol: "photo"))
            .byTintColor(IMUI.secondary)
            .byContentMode(.scaleAspectFit)
    }
    private lazy var videoButton = UIButton.sys().byImage(UIImage.make(symbol: "play.circle.fill")?
        .withConfiguration(UIImage.SymbolConfiguration(pointSize: 39,
                                                       weight: .medium)))
        .byTintColor(JobsCor.white)
        .byAccessibilityIdentifier("message.video.play")
        .byAccessibilityLabel(IMStrings.text("video"))
        .onTap { [weak self] _ in
            guard let self else {
                return
            }
            if self.isSelectingMessage {
                self.onSelectMessage?()
            } else {
                self.onPlayVideo?()
            }
        }
    private lazy var videoUpload = IMVideoUploadControl(frame: .zero)
        .byHidden(true)
        .onTap { [weak self] _ in
            self?.onVideoUpload?()
        }
    private lazy var videoInterrupted = IMUI.label("!",
                                                   style: .subheadline,
                                                   color: .white)
        .byTextAlignment(.center)
        .byBackgroundColor(IMUI.destructiveFill)
        .byCornerRadius(11)
        .byClipsToBounds(true)
        .byAccessibilityIdentifier("message.video.interrupted")
        .byAccessibilityLabel(IMStrings.text("chatVideoInterrupted",
                                             fallback: "Video upload interrupted"))
        .byHidden(true)
    private lazy var detail = IMUI.label("",
                                         style: .caption2)
        .byTextAlignment(.right)
        .byAccessibilityIdentifier("message.metadata")
    private lazy var dateLabel = IMUI.label("",
                                            style: .caption1).byNumberOfLines(1)
        .byAccessibilityIdentifier("chat.timeline.date")
    private lazy var dateMarker = UIView.jobsMake { marker in
        marker.byBackgroundColor(IMUI.panel)
            .byCornerRadius(11)
    }
    private lazy var recallNotice = IMUI.label("",
                                               style: .footnote,
                                               color: IMUI.secondary)
        .byTextAlignment(.center)
        .byAccessibilityIdentifier("chat.recallNotice")
    private lazy var reeditRecall = IMUI.button(IMStrings.text("reeditRecalledMessage")) { [weak self] in
        self?.onReeditRecall?()
    }
    .byTitleFont(IMUI.font(.footnote))
        .byAccessibilityIdentifier("chat.reeditRecalledMessage")
    private lazy var recallRow = IMUI.stack(spacing: 8)
        .byAxis(.horizontal)
        .byAlignment(.center)
        .byAddArrangedSubviews([recallNotice,
                                reeditRecall])
        .byHidden(true)
    private lazy var sendRetry = UIButton.sys().byTitle(IMStrings.text("resendFromBubble"))
        .byTitleFont(IMUI.font(.caption2))
        .byTitleColor(IMUI.destructiveText)
        .byTintColor(IMUI.destructiveText)
        .byContentHorizontalAlignment(.trailing)
        .byAccessibilityIdentifier("message.sendRetry")
        .byHidden(true)
        .onTap { [weak self] _ in
            self?.onSendRetry?()
        }
    private lazy var messageColumn = IMUI.stack(spacing: 5)
        .byAddArrangedSubviews([senderName,
                                bubble,
                                sendRetry,
                                recallRow])

    override init(
        style: UITableViewCell.CellStyle,
        reuseIdentifier: String?
    ) {
        super.init(style: style,
                   reuseIdentifier: reuseIdentifier)
        byBackgroundColor(JobsCor.clear)
            .bySelectionStyle(.none)
        avatar.byAddTo(contentView)
        dateMarker.byAddTo(contentView) { make in
            make.top.equalToSuperview().inset(7)
            make.centerX.equalToSuperview()
            make.width.lessThanOrEqualToSuperview().inset(12)
        }
        dateLabel.byAddTo(dateMarker) { make in
            make.edges.equalToSuperview().inset(UIEdgeInsets(top: 3,
                                                             left: 10,
                                                             bottom: 3,
                                                             right: 10))
        }
        messageColumn.byAddTo(contentView)
        sendRetry.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(44).priority(999)
            make.width.greaterThanOrEqualTo(44).priority(999)
        }
        reeditRecall.setContentHuggingPriority(.required,
                                               for: .horizontal)
        reeditRecall.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(44).priority(.high)
        }
        messageSelection.byAddTo(contentView) { make in
            make.leading.equalToSuperview().inset(3)
            make.centerY.equalTo(self.avatar)
            make.width.height.equalTo(44).priority(999)
        }
        let stack = IMUI.stack(spacing: 5)
            .byAlignment(.fill)
            .byAddArrangedSubviews([mediaContainer,
                                    body,
                                    cardButton,
                                    voiceControls,
                                    detail])
        body.isAccessibilityElement = false
        // 时长只需比右侧回执更晚拉伸。必选宽度会让隐藏的语音行锁死整个文字气泡。
        voiceDuration.setContentHuggingPriority(UILayoutPriority(251),
                                                for: .horizontal)
        voiceDuration.setContentCompressionResistancePriority(UILayoutPriority(751),
                                                              for: .horizontal)
        let cardLabels = IMUI.stack(spacing: 2).byAddArrangedSubviews([cardName,
                                                                       cardUsername])
        let cardContents = IMUI.stack(spacing: 10).byAxis(.horizontal)
            .byAlignment(.top)
            .byUserInteractionEnabled(false)
            .byAddArrangedSubviews([cardAvatar,
                                    cardLabels])
        cardContents.accessibilityElementsHidden = true
        cardContents.byAddTo(cardButton) { make in
            make.top.leading.trailing.equalToSuperview().inset(2)
            make.bottom.equalToSuperview().inset(2).priority(.high)
        }
        cardAvatar.snp.makeConstraints {
            $0.height.width.equalTo(34)
        }
        cardLabels.snp.makeConstraints { make in
            cardWidth = make.width.greaterThanOrEqualTo(90).priority(749).constraint
        }
        cardWidth?.deactivate()
        cardButton.snp.makeConstraints {
            $0.height.greaterThanOrEqualTo(44).priority(999)
        }
        voiceButton.snp.makeConstraints { make in
            make.height.width.equalTo(44).priority(999)
        }
        voiceControls.snp.makeConstraints { make in
            voiceWidth = make.width.greaterThanOrEqualTo(180).priority(999).constraint
        }
        voiceWidth?.deactivate()
        waveform.snp.makeConstraints { make in
            make.height.equalTo(23).priority(999)
        }
        waveform.addInteraction(UIContextMenuInteraction(delegate: self))
        voiceButton.addInteraction(UIContextMenuInteraction(delegate: self))
        cardButton.addInteraction(UIContextMenuInteraction(delegate: self))
        mediaContainer.snp.makeConstraints { make in
            previewWidth = make.width.equalTo(190).priority(.high).constraint
            make.height.equalTo(150).priority(999)
        }
        preview.byAddTo(mediaContainer) { make in
            make.edges.equalToSuperview()
        }
        imagePlaceholder.byAddTo(mediaContainer) { make in
            make.center.equalToSuperview()
            make.width.height.equalTo(36)
        }
        videoButton.byAddTo(mediaContainer) { make in
            make.center.equalToSuperview()
            make.width.height.equalTo(54)
        }
        videoUpload.byAddTo(mediaContainer) { make in
            make.center.equalToSuperview()
            make.width.height.equalTo(52)
        }
        videoInterrupted.byAddTo(mediaContainer) { make in
            make.leading.bottom.equalToSuperview().inset(5)
            make.width.height.equalTo(22)
        }
        previewWidth?.deactivate()
        stack.byAddTo(bubble) { make in
            make.edges.equalToSuperview().inset(UIEdgeInsets(top: 8,
                                                             left: 12,
                                                             bottom: 7,
                                                             right: 12))
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if !body.isHidden {
            bodyAccessibility.accessibilityFrameInContainerSpace = body.bounds
            let lastLineHeight = metadataFont.lineHeight
            metadataAccessibility.accessibilityFrameInContainerSpace = CGRect(x: 0,
                                                                              y: max(0,
                                                                                     body.bounds.height - lastLineHeight),
                                                                              width: body.bounds.width,
                                                                              height: min(lastLineHeight,
                                                                                          body.bounds.height))
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory {
            updateReceipt(displayedReceipt)
        }
    }

    private func makeTextAccessibilityElement(identifier: String? = nil) -> UIAccessibilityElement {
        let element = UIAccessibilityElement(accessibilityContainer: body)
        element.accessibilityIdentifier = identifier
        element.accessibilityTraits = .staticText
        return element
    }

    func isAvatarPoint(
        _ point: CGPoint,
        in view: UIView
    ) -> Bool {
        avatar.bounds.contains(avatar.convert(point,
                                              from: view))
    }

    func excludesMessageMenu(
        at point: CGPoint,
        in view: UIView
    ) -> Bool {
        let insideVoiceControls = bubbleMenuID != nil && !voiceControls.isHidden
            && (voiceButton.bounds.contains(voiceButton.convert(point,
                                                                from: view))
                || waveform.bounds.contains(waveform.convert(point,
                                                             from: view)))
        let insideCard = bubbleMenuID != nil && !cardButton.isHidden
            && cardButton.bounds.contains(cardButton.convert(point,
                                                             from: view))
        return isAvatarPoint(point,
                             in: view)
            || dayVisible && dateMarker.convert(point,
                                                from: view).y <= dateMarker.bounds.maxY
            || insideVoiceControls || insideCard
    }

    var observableMessageView: UIView {
        return bubble
    }

    func configureVoiceSeek(_ seek: ((Double) -> Void)?) {
        waveform.accessibilityLabel = IMStrings.text("voiceSeek")
        waveform.onSeek = seek
    }

    func configureBubbleMenu(
        _ id: String?,
        makeMenu: (() -> UIMenu?)? = nil,
        visibility: ((UIContextMenuConfiguration, UIContextMenuInteraction?) -> Void)? = nil
    ) {
        bubbleMenuID = id
        makeBubbleMenu = makeMenu
        bubbleMenuVisibility = visibility
    }

    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        configurationForMenuAtLocation location: CGPoint
    ) -> UIContextMenuConfiguration? {
        guard !isSelectingMessage,
              let bubbleMenuID,
              let makeBubbleMenu else {
            return nil
        }
        return UIContextMenuConfiguration.make(identifier: bubbleMenuID as NSString) { _ in
            makeBubbleMenu()
        }
    }

    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        willDisplayMenuFor configuration: UIContextMenuConfiguration,
        animator: (any UIContextMenuInteractionAnimating)?
    ) {
        bubbleMenuVisibility?(configuration,
                              interaction)
    }

    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        willEndFor configuration: UIContextMenuConfiguration,
        animator: (any UIContextMenuInteractionAnimating)?
    ) {
        bubbleMenuVisibility?(configuration,
                              nil)
    }

    private func openAvatar() {
        guard !representedSender["id"].text.isEmpty else {
            return
        }
        onAvatar?(representedSender)
    }

    private func configureContactCard(
        _ card: IMContactCard?,
        own: Bool
    ) {
        displayedCard = card
        cardButton.byHidden(card == nil)
        guard let card else {
            cardWidth?.deactivate()
            cardName.byText("")
                .byHidden(true)
            cardUsername.byText("")
                .byHidden(true)
            cardAvatar.show(.null)
            return
        }
        cardWidth?.activate()
        cardAvatar.show(card.sender)
        let username = card.username.isEmpty ? "" : "@" + card.username
        cardName.byText(card.nickname)
            .byHidden(card.nickname.isEmpty)
            .byNumberOfLines(1)
            .byTextColor(own ? JobsCor.white : IMUI.foreground)
        cardUsername.byText(username)
            .byHidden(username.isEmpty)
            .byNumberOfLines(0)
    }

    func emphasizeLocation() {
        guard !UIAccessibility.isReduceMotionEnabled else {
            return
        }
        contentView.byBackgroundColor(IMUI.selection)
        UIView.jobsAnimate(0.75) { [weak self] in
            self?.contentView.byBackgroundColor(JobsCor.clear)
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        resetRecallNotice()
        representedSender = .null
        contentView.byBackgroundColor(JobsCor.clear)
        avatar.show(.null)
        onAvatar = nil
        onVoice = nil
        onContactCard = nil
        onPlayVideo = nil
        onVideoUpload = nil
        onSendRetry = nil
        sendRetry.byHidden(true)
        onSelectMessage = nil
        showMessageSelection(active: false,
                             selected: false,
                             enabled: false,
                             animated: false)
        configureContactCard(nil,
                             own: own)
        voiceID = nil
        voiceFraction = 0
        waveformTask?.cancel()
        waveformSamples = nil
        voiceDurationHint = nil
        renderedVoicePlaying = nil
        bodyText = ""
        callMessage = nil
        timestamp = ""
        statusDetail = ""
        displayedReceipt = ""
        body.accessibilityElements = nil
        body.attributedText = nil
        configurePreview(nil,
                         message: .null,
                         localFile: nil)
        configureBubbleMenu(nil)
        configureVoiceSeek(nil)
        showVoiceState(nil)
    }

    func configure(
        _ item: IMJSON,
        own: Bool,
        sender: IMJSON = .null,
        day: Date? = nil,
        receipt: String = "",
        localMediaFile: URL? = nil,
        voiceDuration: TimeInterval? = nil
    ) {
        configure(item,
                  own: own,
                  sender: sender,
                  day: day,
                  receipt: receipt,
                  transcript: false,
                  duration: voiceDuration,
                  localMediaFile: localMediaFile)
    }

    func configureForwardHistory(
        _ item: IMJSON,
        own: Bool,
        sender: IMJSON,
        day: Date?,
        duration: TimeInterval?
    ) {
        configure(item,
                  own: own,
                  sender: sender,
                  day: day,
                  receipt: "",
                  transcript: true,
                  duration: duration)
    }

    private func configure(
        _ item: IMJSON,
        own: Bool,
        sender: IMJSON,
        day: Date?,
        receipt: String,
        transcript: Bool,
        duration: TimeInterval?,
        localMediaFile: URL? = nil
    ) {
        resetRecallNotice()
        self.own = own
        representedSender = sender
        voiceDurationHint = duration
        timestamp = Self.messageTimestamp(item["createdAt"].text)
        dayVisible = day != nil
        dateLabel.byText(day.map(Self.dayTimestamp) ?? "")
        dateMarker.byHidden(!dayVisible)
        let displayName = sender.firstText("displayName",
                                           "username")
        senderName.byText(displayName)
            .byHidden(own || displayName.isEmpty)
        let canRetry = own && !transcript && item["localSendRetry"] == .bool(true)
        sendRetry.byHidden(!canRetry)
        avatar.show(sender)
        avatar.byUserInteractionEnabled(!transcript)
        if transcript {
            avatar.accessibilityTraits.remove(.button)
        } else {
            avatar.accessibilityTraits.insert(.button)
        }
        placeMessage(own: own)
        let deleted = item["deleted"] == .bool(true)
        let type = item["type"].text
        let voice = Self.isPlayableVoice(item)
        voiceID = voice ? item["id"].text : nil
        if !voice {
            onVoice = nil
        }
        showVoiceState(nil)
        let mediaAttachment = transcript ? nil : Self.attachmentKind(item)
        let media = transcript ? nil : Self.inlineMediaKind(item)
        configurePreview(media,
                         message: item,
                         localFile: localMediaFile)
        var text = item["text"].text
        let bundle = Self.isOpenableForwardBundle(item)
        if deleted {
            text = IMStrings.text("delete")
        } else if bundle,
                  let count = Int(item["forwardBundleCount"].text) {
            text = IMStrings.text("forwardChatHistory") + "\n" + String(format: IMStrings.text("forwardHistoryCount"),
                                                                        count)
        } else if item["contentUnavailable"] == .bool(true)
                    || (mediaAttachment != nil && media == nil && item["status"].text != "frozen") {
            if IMForwardService.isForward(item) {
                let key = IMSession.invalidatesCachedForward(item) ? "forwardUnavailable" : "loadingMessages"
                text = IMStrings.text(key)
            } else {
                text = IMStrings.text("contentUnavailable")
            }
        } else if type == "audio" {
            text = voice ? "" : IMStrings.text("contentUnavailable")
        } else if item["type"].text == "forward" {
            text = IMStrings.text("forwardUnknown")
        } else if mediaAttachment != nil {
            text = ""
        } else if type != "text" {
            text =
                IMStrings.text(["image": "image", "video": "video", "audio": "audio"][type] ?? "file") + "\n"
                + text
        }
        if !item["replyToId"].text.isEmpty && !deleted {
            text = text.isEmpty ? IMStrings.text("reply") : IMStrings.text("reply") + "\n" + text
        }
        let card = IMContactCard.message(item,
                                         sender: sender)
        configureContactCard(card,
                             own: own)
        callMessage = IMCallMessage(item)
        bodyText = callMessage?.detail ?? text
        bodyAccessibility.accessibilityIdentifier = callMessage != nil ? "chat.callMessage" : (bundle ? "chat.forwardBundle" : nil)
        body.byHidden(voice || card != nil || (text.isEmpty && mediaAttachment != nil))
        bubble.byBackgroundColor(own ? IMUI.greenFill : IMUI.incomingMessageFill)
        let status = item["status"].text
        let translated: String
        switch status {
        /// 发送被冻结时显示暂停提示。
        case "frozen":
            translated = IMStrings.text("sendAdmissionPaused")
        /// 本地消息尚未进入发送队列。
        case "queued" where item["dispatchState"].text == "notQueued":
            translated = IMStrings.text("localSendNotQueued")
        /// 已排队的消息仍在等待发送。
        case "queued" where item["dispatchState"].text == "unsent":
            translated = IMStrings.text("queued")
        /// 附件已上传，等待发布消息。
        case "queued" where item["dispatchState"].text == "uploaded":
            translated = IMStrings.text("uploadAwaitingPublish")
        /// 发送或上传结果未确认时显示状态未知。
        case "queued" where ["unknown",
                             "uploadUnknown"].contains(item["dispatchState"].text):
            translated = IMStrings.text("unknown")
        /// 无法重试的其余排队消息显示状态未知。
        case "queued" where !canRetry:
            translated = IMStrings.text("unknown")
        /// 服务端已接收消息，等待同步确认。
        case "acceptedPendingSync":
            translated = IMStrings.text("accepted")
        /// 显示服务端拒绝消息的提示。
        case "rejected":
            translated = IMStrings.text("messageRejected",
                                        fallback: "Message rejected")
        /// 其他状态不附加发送提示。
        default:
            translated = ""
        }
        let reactions = item["reactions"].list.map {
            $0.firstText("emoji")
        }.joined(separator: " ")
        statusDetail = [translated,
                        reactions,
                        item["forwarded"] == .bool(true) ? IMStrings.text("forwarded") : "",
                        item["mentionedMe"] == .bool(true) && !deleted && item["contentUnavailable"] != .bool(true)
                ? IMStrings.text("mentionedYou") : "",].filter {
                    !$0.isEmpty
                }.joined(separator: "  ")
        updateReceipt(receipt)
        if item["localVideoUpload"] == .bool(true) {
            detail.byHidden(true)
        }
    }

    private func resetRecallNotice() {
        guard showsRecallNotice else {
            return
        }
        showsRecallNotice = false
        onReeditRecall = nil
        recallRow.byHidden(true)
        avatar.byHidden(false)
        bubble.byHidden(false)
    }

    func showRecallNotice(
        own: Bool,
        reedit: (() -> Void)?
    ) {
        showsRecallNotice = true
        onReeditRecall = reedit
        recallNotice.byText(IMStrings.text(own ? "recalledByYou" : "recalledMessage"))
        reeditRecall.byHidden(reedit == nil)
        recallRow.byAxis(traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal)
            .byHidden(false)
        senderName.byHidden(true)
        avatar.byHidden(true)
        bubble.byHidden(true)
        placeMessage(own: own)
    }

    enum InlineMediaKind: Equatable {

        case image
        case video
    }

    private static func attachmentKind(_ item: IMJSON) -> InlineMediaKind? {
        switch item["type"].text {
        /// 图片和动图共用图片展示方式。
        case "image", "gif":
            return .image
        /// 视频消息采用视频展示方式。
        case "video":
            return .video
        /// 缺少类型标识时尝试用附件的媒体类型判断。
        case "":
            // A legacy projection may have the MIME but no message type.
            let mime = item.firstText("attachmentContentType",
                                      "contentType",
                                      "mimeType").lowercased()
            if mime.hasPrefix("image/") {
                return .image
            }
            if mime.hasPrefix("video/") {
                return .video
            }
            return nil
        /// 不支持的类型不生成媒体预览。
        default:
            return nil
        }
    }

    static func inlineMediaKind(_ item: IMJSON) -> InlineMediaKind? {
        guard !item["attachmentId"].text.isEmpty || !item["attachmentURL"].text.isEmpty,
              item["deleted"] != .bool(true),
              item["contentUnavailable"] != .bool(true),
              item["forwardUnavailable"] != .bool(true),
              item["forwardProjectionUnknown"] != .bool(true),
              item["status"].text != "frozen" else {
            return nil
        }
        return attachmentKind(item)
    }

    private func configurePreview(
        _ media: InlineMediaKind?,
        message: IMJSON,
        localFile: URL?
    ) {
        endPreview()
        previewInput = nil
        showsInlineMedia = media != nil
        mediaContainer.byHidden(media == nil)
        imagePlaceholder.byHidden(media != .image)
        let localUpload = message["localVideoUpload"] == .bool(true)
        videoButton.byHidden(media != .video || localUpload)
        videoUpload.byHidden(true)
        videoInterrupted.byHidden(true)
        guard let media else {
            previewWidth?.deactivate()
            return
        }
        previewWidth?.activate()
        previewInput = (media, message, localFile, IMSession.shared.namespace, IMSession.shared.currentCredentialPair?.familyID)
        if window != nil {
            displayPreview()
        }
    }

    func displayPreview() {
        guard let input = previewInput,
              previewTask == nil,
              preview.image == nil,
              input.namespace == IMSession.shared.namespace,
              input.family == IMSession.shared.currentCredentialPair?.familyID else {
            return
        }
        let stamp = previewRevision
        previewTask = Task { [weak self] in
            let image = await IMMediaLoader.preview(input.message,
                                                    video: input.media == .video && input.message["localVideoUpload"] != .bool(true),
                                                    namespace: input.namespace,
                                                    localFile: input.file)
            guard let self,
                  !Task.isCancelled,
                  self.previewRevision == stamp else {
                return
            }
            self.previewTask = nil
            guard let image else {
                return
            }
            self.imagePlaceholder.byHidden(true)
            if image.kf.frameSource != nil,
               Self.animations.count >= 3 {
                self.preview.byImage(image.cgImage.map {
                    UIImage(cgImage: $0)
                })
            } else {
                if image.kf.frameSource != nil {
                    Self.animations.add(self.preview)
                }
                self.preview.byImage(image)
            }
            self.preview.isAccessibilityElement = input.media == .image
        }
    }

    func endPreview() {
        previewTask?.cancel()
        previewTask = nil
        previewRevision = UUID()
        Self.animations.remove(preview)
        preview.stopAnimating()
        preview.byImage(nil)
        preview.isAccessibilityElement = false
        imagePlaceholder.byHidden(previewInput?.media != .image)
        waveformTask?.cancel()
    }

    func trimPreview() {
        guard preview.image?.kf.frameSource != nil else {
            return
        }
        let frame = preview.image?.cgImage
        endPreview()
        if let frame {
            preview.byImage(UIImage(cgImage: frame))
            preview.isAccessibilityElement = true
            imagePlaceholder.byHidden(true)
        }
    }

    func showVideoUpload(_ state: IMChatVideoUploads.Presentation) {
        videoButton.byHidden(true)
        switch state {
        /// 更新视频上传进度并隐藏中断提示。
        case .uploading(let progress):
            videoUpload.show(progress,
                             paused: false)
            videoUpload.byHidden(false)
            videoInterrupted.byHidden(true)
        /// 保留当前上传进度并标记为已暂停。
        case .paused(let progress):
            videoUpload.show(progress,
                             paused: true)
            videoUpload.byHidden(false)
            videoInterrupted.byHidden(true)
        /// 上传中断时隐藏进度条，改为显示中断提示。
        case .interrupted:
            videoUpload.byHidden(true)
            videoInterrupted.byHidden(false)
        }
    }

    static func isOpenableForwardBundle(_ item: IMJSON) -> Bool {
        return (Int(item["forwardBundleCount"].text) ?? 0) > 0 && item["deleted"] != .bool(true)
            && item["forwardUnavailable"] != .bool(true) && item["forwardProjectionUnknown"] != .bool(true)
            && item["status"].text != "frozen"
    }

    static func isPlayableVoice(_ item: IMJSON) -> Bool {
        return item["type"].text == "audio" && !item["id"].text.isEmpty && !item["attachmentId"].text.isEmpty
            && item["deleted"] != .bool(true) && item["contentUnavailable"] != .bool(true)
            && item["status"].text != "frozen"
    }

    func loadVoiceWaveform(
        from file: URL,
        for id: String
    ) {
        guard voiceID == id,
              waveformSamples == nil else {
            return
        }
        waveformTask?.cancel()
        waveformTask = Task { [weak self] in
            let decoder = Task.detached(priority: .utility) {
                JobsVoiceWaveformView.samples(in: file)
            }
            let samples = await withTaskCancellationHandler {
                await decoder.value
            } onCancel: {
                decoder.cancel()
            }
            guard let self,
                  !Task.isCancelled,
                  self.voiceID == id else {
                return
            }
            self.waveformSamples = samples
            self.showVoiceState(self.displayedVoiceState)
        }
    }

    func showVoiceState(
        _ state: JobsVoicePlayback.State?,
        fraction: Double? = nil
    ) {
        displayedVoiceState = state
        if voiceControls.isHidden != (voiceID == nil) {
            voiceControls.byHidden(voiceID == nil)
            if voiceID == nil {
                voiceWidth?.deactivate()
            } else {
                voiceWidth?.activate()
            }
        }
        guard let voiceID else {
            return
        }
        let active = state?.id == voiceID ? state : nil
        let playing = active?.isPlaying == true
        let foreground = own ? JobsCor.white : IMUI.foreground
        if renderedVoicePlaying != playing || voiceButton.tintColor != foreground {
            voiceButton.byImage((playing ? "pause.circle.fill" : "play.circle.fill").sysImg(pointSize: 31))
                .byTintColor(foreground)
                .byAccessibilityLabel(IMStrings.text(playing ? "voicePause" : "voicePlay") + " · " + IMStrings.text("audio"))
            renderedVoicePlaying = playing
        }
        voiceFraction = active.map {
            $0.elapsed / max($0.duration,
                             0.001)
        } ?? fraction ?? voiceFraction
        let duration = active?.duration ?? waveformSamples?.duration ?? voiceDurationHint
        let time = duration.map(JobsVoicePlaybackBar.clock) ?? "–:––"
        let timeColor = foreground.withAlphaComponent(0.85)
        if voiceDuration.text != time || voiceDuration.textColor != timeColor {
            voiceDuration.byText(time)
                .byTextColor(timeColor)
        }
        waveform.show(amplitudes: waveformSamples?.amplitudes ?? [],
                      progress: voiceFraction,
                      played: foreground,
                      remaining: foreground.withAlphaComponent(0.42))
    }

    private func placeMessage(own: Bool) {
        avatarLeading = nil
        avatarTrailing = nil
        columnMinimumLeading = nil
        messageColumn.byAlignment(showsRecallNotice ? .center : own ? .trailing : .leading)
        // 收到的消息同时显示昵称和气泡，两者都要进入辅助功能的阅读顺序。
        messageColumn.accessibilityElements = messageColumn.arrangedSubviews.filter {
            !$0.isHidden
        }
        avatar.snp.remakeConstraints { make in
            if dayVisible {
                make.top.equalTo(dateMarker.snp.bottom).offset(6)
            } else {
                make.top.equalToSuperview().inset(7)
            }
            make.width.height.equalTo(46)
            make.bottom.lessThanOrEqualToSuperview().inset(8).priority(999)
            if own {
                avatarTrailing = make.trailing.equalToSuperview().inset(isSelectingMessage ? 6 : 10).constraint
            } else {
                avatarLeading = make.leading.equalToSuperview().inset(isSelectingMessage ? 46 : 10).constraint
            }
        }
        messageColumn.snp.remakeConstraints { make in
            make.top.equalTo(avatar)
            make.bottom.lessThanOrEqualToSuperview().inset(8).priority(999)
            make.width.lessThanOrEqualTo(480)
            if showsRecallNotice {
                make.centerX.equalToSuperview()
                make.leading.greaterThanOrEqualToSuperview().inset(16)
                make.trailing.lessThanOrEqualToSuperview().inset(16)
            } else if own {
                make.trailing.equalTo(avatar.snp.leading).offset(-6)
                columnMinimumLeading = make.leading.greaterThanOrEqualToSuperview()
                    .inset(isSelectingMessage ? 48 : 12).constraint
            } else {
                make.leading.equalTo(avatar.snp.trailing).offset(6)
                make.trailing.lessThanOrEqualToSuperview().inset(12)
            }
        }
    }

    func showMessageSelection(
        active: Bool,
        selected: Bool,
        enabled: Bool,
        animated: Bool
    ) {
        let layoutChanged = isSelectingMessage != active
        isSelectingMessage = active
        selectionEnabled = enabled
        let icon = selected ? "checkmark.circle.fill" : "circle"
        messageSelection.byImage(icon.sysImg(pointSize: 24))
            .byEnabled(enabled)
            .byTintColor(selected ? IMUI.green : IMUI.secondary)
            .byAccessibilityLabel(IMStrings.text("selectMessages"))
        messageSelection.accessibilityTraits = selected ? [.button, .selected] : .button
        avatar.byUserInteractionEnabled(!active)
        voiceControls.byUserInteractionEnabled(!active)
        cardButton.byUserInteractionEnabled(!active)
        reeditRecall.byEnabled(!active)
        if active {
            messageSelection.byHidden(false)
        }
        avatarLeading?.update(inset: active ? 46 : 10)
        avatarTrailing?.update(inset: active ? 6 : 10)
        columnMinimumLeading?.update(inset: active ? 48 : 12)
        let update = {
            self.messageSelection.byAlpha(active ? (self.selectionEnabled ? 1 : 0.4) : 0)
            self.contentView.layoutIfNeeded()
        }
        if animated,
           layoutChanged,
           window != nil,
           !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.23,
                           animations: update) { [weak self] _ in
                guard let self,
                      !self.isSelectingMessage else {
                    return
                }
                self.messageSelection.byHidden(true)
            }
        } else {
            if window != nil {
                update()
            } else {
                messageSelection.byAlpha(active ? (enabled ? 1 : 0.4) : 0)
            }
            messageSelection.byHidden(!active)
        }
    }

    private var metadataFont: UIFont {
        return UIFontMetrics(forTextStyle: .caption2)
            .scaledFont(for: IMUI.baseFont(.caption2),
                        compatibleWith: traitCollection)
    }

    private func textWithMetadata(
        _ text: String,
        style: UIFont.TextStyle,
        color: UIColor,
        footer: NSAttributedString
    ) -> NSAttributedString {
        let font = UIFontMetrics(forTextStyle: style)
            .scaledFont(for: IMUI.baseFont(style),
                        compatibleWith: traitCollection)
        // Keep the time with the previous word when a line can contain them together.
        let needsSpacing = text.last?.isWhitespace == false && footer.length > 0
        let content = NSMutableAttributedString(string: text + (needsSpacing ? "\u{00A0}\u{00A0}" : ""),
                                                attributes: [.font: font, .foregroundColor: color])
        if let callMessage,
           let image = UIImage(systemName: callMessage.video ? "video" : "phone",
                               withConfiguration: UIImage.SymbolConfiguration(font: font)) {
            let glyph = NSTextAttachment()
            glyph.image = image.withTintColor(color,
                                              renderingMode: .alwaysOriginal)
            let icon = NSAttributedString(attachment: glyph)
            let space = NSAttributedString(string: "\u{00A0}",
                                           attributes: [.font: font])
            if own {
                content.insert(space,
                               at: text.utf16.count)
                content.insert(icon,
                               at: text.utf16.count + 1)
            } else {
                content.insert(space,
                               at: 0)
                content.insert(icon,
                               at: 0)
            }
        }
        content.append(footer)
        return content
    }

    func updateReceipt(_ receipt: String) {
        displayedReceipt = receipt
        let voice = voiceID != nil
        let foreground = own ? JobsCor.white : IMUI.foreground
        let captionColor = foreground.withAlphaComponent(0.94)
        let status = voice && !own ? "" : statusDetail
        let timeFields = [timestamp,
                          receipt].filter {
                              !$0.isEmpty
                          }
        let spoken = ([status] + timeFields).filter {
            !$0.isEmpty
        }.joined(separator: "  ")
        let time = timeFields.joined(separator: "\u{00A0}\u{00A0}")
        let visible = [status,
                       time].filter {
                           !$0.isEmpty
                       }.joined(separator: "  ")
        let footer = NSMutableAttributedString(string: visible,
                                               attributes: [
                                                   .font: metadataFont, .foregroundColor: captionColor,
                                               ])
        if receipt == "✓" {
            footer.addAttribute(.foregroundColor,
                                value: foreground.withAlphaComponent(0.68),
                                range: NSRange(location: footer.length - receipt.utf16.count,
                                               length: receipt.utf16.count))
        }

        if own {
            // Keep time and delivery marks together below every outgoing content type.
            voiceMetadata.byHidden(true)
            detail.byAccessibilityIdentifier("message.metadata")
                .byAttributedString(footer)
                .byHidden(footer.length == 0)
                .byAccessibilityLabel(spoken)
            if let card = displayedCard {
                cardButton.byAccessibilityLabel([IMStrings.text("composerContactCard"),
                                                 card.nickname,
                                                 card.username]
                    .filter {
                        !$0.isEmpty
                    }
                    .joined(separator: "，"))
            } else if !body.isHidden {
                body.byAttributedString(textWithMetadata(bodyText,
                                                         style: .body,
                                                         color: foreground,
                                                         footer: NSAttributedString(string: "")))
                bodyAccessibility.accessibilityLabel = callMessage?.preview ?? bodyText
                body.accessibilityElements = bodyText.isEmpty ? [] : [bodyAccessibility]
            }
        } else if voice {
            voiceMetadata.byAttributedString(footer)
                .byHidden(footer.length == 0)
                .byAccessibilityLabel(spoken)
            detail.byAccessibilityIdentifier("message.status")
                .byText(statusDetail)
                .byTextColor(captionColor)
                .byHidden(statusDetail.isEmpty)
        } else if let card = displayedCard {
            detail.byHidden(true)
            let username = card.username.isEmpty ? "" : "@" + card.username
            if username.isEmpty {
                cardName.byAttributedString(textWithMetadata(card.nickname,
                                                             style: .subheadline,
                                                             color: foreground,
                                                             footer: footer))
                    .byNumberOfLines(0)
                    .byHidden(card.nickname.isEmpty && footer.length == 0)
            } else {
                let usernameColor = own ? JobsCor.white.withAlphaComponent(0.86) : IMUI.secondary
                cardUsername.byAttributedString(textWithMetadata(username,
                                                                 style: .caption1,
                                                                 color: usernameColor,
                                                                 footer: footer))
            }
            let words = [IMStrings.text("composerContactCard"),
                         card.nickname,
                         username,
                         spoken].filter {
                             !$0.isEmpty
                         }
            cardButton.byAccessibilityLabel(words.joined(separator: "，"))
        } else if showsInlineMedia || body.isHidden {
            detail.byAccessibilityIdentifier("message.metadata")
                .byAttributedString(footer)
                .byHidden(footer.length == 0)
                .byAccessibilityLabel(spoken)
            body.byAttributedString(textWithMetadata(bodyText,
                                                     style: .body,
                                                     color: foreground,
                                                     footer: NSAttributedString(string: "")))
            bodyAccessibility.accessibilityLabel = bodyText
            body.accessibilityElements = bodyText.isEmpty ? [] : [bodyAccessibility]
        } else {
            detail.byHidden(true)
            body.byAttributedString(textWithMetadata(bodyText,
                                                     style: .body,
                                                     color: foreground,
                                                     footer: footer))
            bodyAccessibility.accessibilityLabel = callMessage?.preview ?? bodyText
            metadataAccessibility.accessibilityLabel = spoken
            var elements = [UIAccessibilityElement]()
            if !bodyText.isEmpty {
                elements.append(bodyAccessibility)
            }
            if footer.length > 0 {
                elements.append(metadataAccessibility)
            }
            body.accessibilityElements = elements
        }
    }

    private static var timeLanguage = ""
    private static let timeFormatter = DateFormatter.make { _ in }
    private static let dayFormatter = DateFormatter.make { _ in }

    static func messageTimestamp(_ value: String) -> String {
        configureFormatters()
        guard let date = IMSyncProtocol.date(value) else {
            return ""
        }
        timeFormatter.timeZone = .autoupdatingCurrent
        return timeFormatter.string(from: date)
    }

    private static func configureFormatters() {
        let language = IMStrings.effectiveLanguage
        if language != timeLanguage {
            let locale = Locale(identifier: language)
            timeFormatter.locale = locale
            timeFormatter.dateFormat = "HH:mm"
            dayFormatter.locale = locale
            dayFormatter.calendar = Calendar(identifier: .gregorian)
            if language.hasPrefix("zh") {
                dayFormatter.dateFormat = "yyyy年M月d日"
            } else {
                dayFormatter.setLocalizedDateFormatFromTemplate("yMMMd")
            }
            timeLanguage = language
        }
    }

    private static func dayTimestamp(_ value: Date) -> String {
        dayFormatter.timeZone = .autoupdatingCurrent
        return dayFormatter.string(from: value)
    }
}
