//
//  IMMessageCell.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import JobsByUIKit
import JobsIMCore
import JobsSwiftBaseDefines
import JobsSwiftDSL
import JobsVoicePlayback
import SnapKit
import UIKit

private extension UIButton {
    func byMessageMenu(_ menu: UIMenu?) -> Self {
        self.menu = menu
        return self
    }
}

@MainActor
final class IMMessageCell: UITableViewCell, UIContextMenuInteractionDelegate {

    private static let incomingFill = UIColor.make(light: 0xFF79D0, dark: 0x7A285C)
    private static let incomingText = UIColor.make(light: 0x20111B, dark: 0xFFF3FB)

    var onAvatar: ((IMJSON) -> Void)?
    var onVoice: (() -> Void)?
    private var representedSender: IMJSON = .null
    private var own = false
    private var voiceID: String?
    private var voiceMenu: UIMenu?
    private var timestamp = ""
    private var statusDetail = ""
    private var receiptMark = ""
    private var dayVisible = false
    private var waveformTask: Task<Void, Never>?
    private var waveformSamples: JobsVoiceWaveformView.Samples?
    private var voiceFraction = 0.0
    private var displayedVoiceState: JobsVoicePlayback.State?
    private var renderedVoicePlaying: Bool?
    private var previewTask: Task<Void, Never>?
    private var previewRevision = UUID()
    private var previewWidth: Constraint?

    private lazy var avatar = IMAvatarView.make(pointSize: 46)
    private lazy var senderName = IMUI.label("", style: .caption1)
        .byDynamicFont(JobsFont.systemFont(ofSize: IMUI.font(.caption1).pointSize, weight: .semibold), style: .caption1)
        .byNumberOfLines(1)
    private lazy var bubble = UIView.jobsMake { view in
        view.byCornerRadius(16)
    }
    private lazy var body = IMUI.label("", style: .headline)
    private lazy var voiceButton = UIButton.sys().byAccessibilityIdentifier("message.voice")
        .onTap { [weak self] _ in self?.onVoice?() }
    private lazy var waveform = JobsVoiceWaveformView(frame: .zero)
        .byAccessibilityIdentifier("message.voice.waveform")
    private lazy var voiceDuration = IMUI.label("", style: .caption2).byNumberOfLines(1)
        .byAccessibilityIdentifier("message.voice.duration")
    private lazy var voiceTrack = IMUI.stack(spacing: 1)
        .byAddArrangedSubviews([waveform, voiceDuration])
    private lazy var voiceControls = IMUI.stack(spacing: 8)
        .byAxis(.horizontal).byAlignment(.center)
        .byAddArrangedSubviews([voiceButton, voiceTrack])
        .byHidden(true)
    private lazy var preview = UIImageView.jobsMake { view in
        view.byContentMode(.scaleAspectFill).byClipsToBounds(true).byCornerRadius(12)
    }
    private lazy var detail = IMUI.label("", style: .caption2)
        .byTextAlignment(.right).byNumberOfLines(1)
        .byAccessibilityIdentifier("message.metadata")
    private lazy var dateLabel = IMUI.label("", style: .caption1).byNumberOfLines(1)
        .byAccessibilityIdentifier("chat.timeline.date")
    private lazy var dateMarker = UIView.jobsMake { marker in
        marker.byBackgroundColor(IMUI.panel).byCornerRadius(11)
    }
    private lazy var messageColumn = IMUI.stack(spacing: 5)
        .byAddArrangedSubviews([senderName, bubble])

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        byBackgroundColor(JobsCor.clear).bySelectionStyle(.none)
        avatar.byUserInteractionEnabled(true).jobs_addGestureRetView(
            UITapGestureRecognizer.byConfig { [weak self] (_: UITapGestureRecognizer) in
                self?.openAvatar()
            }
        ).byAddTo(contentView)
        avatar.accessibilityTraits.insert(.button)
        dateMarker.byAddTo(contentView) { make in
            make.top.equalToSuperview().inset(7)
            make.centerX.equalToSuperview()
            make.width.lessThanOrEqualToSuperview().inset(12)
        }
        dateLabel.byAddTo(dateMarker) { make in
            make.edges.equalToSuperview().inset(UIEdgeInsets(top: 3, left: 10, bottom: 3, right: 10))
        }
        messageColumn.byAddTo(contentView)
        let stack = IMUI.stack(spacing: 8)
            .byAlignment(.fill)
            .byAddArrangedSubviews([preview, body, voiceControls, detail])
        voiceButton.snp.makeConstraints { make in
            make.height.width.equalTo(44).priority(999)
        }
        voiceControls.snp.makeConstraints { make in
            make.width.greaterThanOrEqualTo(154).priority(999)
        }
        waveform.snp.makeConstraints { make in
            make.height.equalTo(23).priority(999)
        }
        waveform.addInteraction(UIContextMenuInteraction(delegate: self))
        preview.snp.makeConstraints { make in
            previewWidth = make.width.equalTo(190).priority(.high).constraint
            make.height.equalTo(150).priority(999)
        }
        previewWidth?.deactivate()
        stack.byAddTo(bubble) { make in
            make.edges.equalToSuperview().inset(UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10))
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    func isAvatarPoint(_ point: CGPoint, in view: UIView) -> Bool {
        avatar.bounds.contains(avatar.convert(point, from: view))
    }

    func excludesMessageMenu(at point: CGPoint, in view: UIView) -> Bool {
        return isAvatarPoint(point, in: view)
            || dayVisible && dateMarker.convert(point, from: view).y <= dateMarker.bounds.maxY
            || voiceButton.menu != nil && voiceButton.bounds.contains(voiceButton.convert(point, from: view))
            || voiceMenu != nil && waveform.bounds.contains(waveform.convert(point, from: view))
    }

    var observableMessageView: UIView {
        return bubble
    }

    func configureVoiceSeek(_ seek: ((Double) -> Void)?) {
        waveform.accessibilityLabel = IMStrings.text("voiceSeek")
        waveform.onSeek = seek
    }

    func configureVoiceMenu(_ menu: UIMenu?) {
        voiceMenu = menu
        voiceButton.byMessageMenu(menu)
    }

    func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
                                configurationForMenuAtLocation location: CGPoint) -> UIContextMenuConfiguration? {
        guard let voiceMenu else {
            return nil
        }
        return UIContextMenuConfiguration.make { _ in voiceMenu }
    }

    private func openAvatar() {
        guard !representedSender["id"].text.isEmpty else {
            return
        }
        onAvatar?(representedSender)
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
        previewTask?.cancel()
        previewRevision = UUID()
        representedSender = .null
        contentView.byBackgroundColor(JobsCor.clear)
        avatar.show(.null)
        onAvatar = nil
        onVoice = nil
        voiceID = nil
        voiceFraction = 0
        waveformTask?.cancel()
        waveformSamples = nil
        renderedVoicePlaying = nil
        configureVoiceMenu(nil)
        configureVoiceSeek(nil)
        showVoiceState(nil)
    }

    func configure(_ item: IMJSON, own: Bool, sender: IMJSON = .null, day: Date? = nil, receipt: String = "") {
        self.own = own
        representedSender = sender
        timestamp = Self.messageTimestamp(item["createdAt"].text)
        dayVisible = day != nil
        dateLabel.byText(day.map(Self.dayTimestamp) ?? "")
        dateMarker.byHidden(!dayVisible)
        let displayName = sender.firstText("displayName", "username")
        senderName.byText(displayName).byHidden(own || displayName.isEmpty)
        avatar.show(sender)
        placeMessage(own: own)
        let deleted = item["deleted"] == .bool(true)
        let type = item["type"].text
        let voice = Self.isPlayableVoice(item)
        voiceID = voice ? item["id"].text : nil
        if !voice {
            onVoice = nil
        }
        showVoiceState(nil)
        previewTask?.cancel()
        previewRevision = UUID()
        previewWidth?.deactivate()
        preview.byImage(nil).byHidden(true)
        if type == "image", !deleted, item["contentUnavailable"] != .bool(true),
            item["status"].text != "frozen"
        {
            let stamp = previewRevision
            let ns = IMSession.shared.namespace
            previewTask = Task { [weak self] in
                guard let image = await IMMediaLoader.image(item, namespace: ns), let self,
                    self.previewRevision == stamp
                else {
                    return
                }
                self.previewWidth?.activate()
                self.preview.byImage(image).byHidden(false).byAccessibilityIdentifier("message.image")
                    .byAccessibilityLabel(IMStrings.text("image"))
                self.preview.isAccessibilityElement = true
                // 图片到达后让自动高度重新计算，不改列表身份或滚动位置。
                if let table = self.superview as? UITableView, table.window != nil {
                    table.beginUpdates()
                    table.endUpdates()
                }
            }
        }
        var text = item["text"].text
        if deleted {
            text = IMStrings.text("delete")
        } else if item["contentUnavailable"] == .bool(true) {
            text = IMStrings.text(
                IMForwardService.isForward(item) ? "forwardUnavailable" : "contentUnavailable")
        } else if type == "audio" {
            text = voice ? "" : IMStrings.text("contentUnavailable")
        } else if item["type"].text == "forward" {
            text = IMStrings.text("forwardUnknown")
        } else if type != "text" {
            text =
                IMStrings.text(["image": "image", "video": "video", "audio": "audio"][type] ?? "file") + "\n"
                + text
        }
        if !item["replyToId"].text.isEmpty && !deleted {
            text = IMStrings.text("reply") + "\n" + text
        }
        body
            .byText(text)
            .byTextColor(own ? JobsCor.white : Self.incomingText)
            .byHidden(voice)
        bubble.byBackgroundColor(own ? IMUI.greenFill : Self.incomingFill)
        let status = item["status"].text
        let translated =
            status == "frozen"
            ? IMStrings.text("sendAdmissionPaused")
            : status == "queued"
                ? IMStrings.text("unknown")
                : status == "rejected" ? IMStrings.text("error") : ""
        let reactions = item["reactions"].list.map {
            $0.firstText("emoji")
        }.joined(separator: " ")
        statusDetail = [
            translated, reactions,
            item["forwarded"] == .bool(true) ? IMStrings.text("forwarded") : "",
            item["mentionedMe"] == .bool(true) && !deleted && item["contentUnavailable"] != .bool(true)
                ? IMStrings.text("mentionedYou") : "",
        ].filter {
            !$0.isEmpty
        }.joined(separator: "  ")
        updateReceipt(receipt)
    }

    static func isPlayableVoice(_ item: IMJSON) -> Bool {
        return item["type"].text == "audio" && !item["id"].text.isEmpty && !item["attachmentId"].text.isEmpty
            && item["deleted"] != .bool(true) && item["contentUnavailable"] != .bool(true)
            && item["status"].text != "frozen"
    }

    func loadVoiceWaveform(from file: URL, for id: String) {
        guard voiceID == id, waveformSamples == nil else {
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
            guard let self, !Task.isCancelled, self.voiceID == id else {
                return
            }
            self.waveformSamples = samples
            self.showVoiceState(self.displayedVoiceState)
        }
    }

    func showVoiceState(_ state: JobsVoicePlayback.State?, fraction: Double? = nil) {
        displayedVoiceState = state
        if voiceControls.isHidden != (voiceID == nil) {
            voiceControls.byHidden(voiceID == nil)
        }
        guard let voiceID else {
            return
        }
        let active = state?.id == voiceID ? state : nil
        let playing = active?.isPlaying == true
        let foreground = own ? JobsCor.white : Self.incomingText
        if renderedVoicePlaying != playing || voiceButton.tintColor != foreground {
            voiceButton.byImage((playing ? "pause.circle.fill" : "play.circle.fill").sysImg(pointSize: 31))
                .byTintColor(foreground)
                .byAccessibilityLabel(IMStrings.text(playing ? "voicePause" : "voicePlay") + " · " + IMStrings.text("audio"))
            renderedVoicePlaying = playing
        }
        voiceFraction = active.map { $0.elapsed / max($0.duration, 0.001) } ?? fraction ?? voiceFraction
        let duration = active?.duration ?? waveformSamples?.duration
        let time = duration.map(JobsVoicePlaybackBar.clock) ?? "–:––"
        let timeColor = foreground.withAlphaComponent(0.85)
        if voiceDuration.text != time || voiceDuration.textColor != timeColor {
            voiceDuration.byText(time).byTextColor(timeColor)
        }
        waveform.show(amplitudes: waveformSamples?.amplitudes ?? [], progress: voiceFraction,
                      played: foreground, remaining: foreground.withAlphaComponent(0.42))
    }

    private func placeMessage(own: Bool) {
        messageColumn.byAlignment(own ? .trailing : .leading)
        avatar.snp.remakeConstraints { make in
            if dayVisible {
                make.top.equalTo(dateMarker.snp.bottom).offset(6)
            } else {
                make.top.equalToSuperview().inset(7)
            }
            make.width.height.equalTo(46)
            make.bottom.lessThanOrEqualToSuperview().inset(8).priority(999)
            if own {
                make.trailing.equalToSuperview().inset(10)
            } else {
                make.leading.equalToSuperview().inset(10)
            }
        }
        messageColumn.snp.remakeConstraints { make in
            make.top.equalTo(avatar)
            make.bottom.lessThanOrEqualToSuperview().inset(8).priority(999)
            make.width.lessThanOrEqualTo(480)
            if own {
                make.trailing.equalTo(avatar.snp.leading).offset(-6)
                make.leading.greaterThanOrEqualToSuperview().inset(12)
            } else {
                make.leading.equalTo(avatar.snp.trailing).offset(6)
                make.trailing.lessThanOrEqualToSuperview().inset(12)
            }
        }
    }

    func updateReceipt(_ receipt: String) {
        receiptMark = receipt
        let footer = [statusDetail, timestamp, receiptMark].filter {
            !$0.isEmpty
        }.joined(separator: "  ")
        detail.byText(footer).byHidden(footer.isEmpty)
            .byTextColor((own ? JobsCor.white : Self.incomingText).withAlphaComponent(0.88))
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
            timeFormatter.dateFormat = "HH:mm:ss"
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
