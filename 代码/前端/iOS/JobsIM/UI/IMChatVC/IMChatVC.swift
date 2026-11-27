//
//  IMChatVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import AVFoundation
import GKNavigationBarSwift
import JobsByUIKit
import JobsIMCore
import JobsIMTransport
import JobsSwiftBaseDefines
import JobsSwiftDSL
import JobsSwiftTools
import JobsToast
import JobsVoicePlayback
import PhotosUI
import QuickLook
import SnapKit
import UIKit
import UniformTypeIdentifiers

@MainActor
final class IMChatVC: IMBaseVC, UITableViewDataSource, UITableViewDelegate,
    UIDocumentPickerDelegate,
    PHPickerViewControllerDelegate, QLPreviewControllerDataSource
{

    private static let composerFill = UIColor.make(light: 0xF1F1F4, dark: 0x222826)
    private static let composerOutline = UIColor.make(light: 0xA6A6AC, dark: 0x68716B)
    private static let composerPlaceholder = UIColor.make(light: 0x5F6863, dark: 0xABB7AE)
    private static let sendFill = UIColor.make(light: 0x0757BF, dark: 0x185ABC)
    private static let disabledSendFill = UIColor.make(light: 0xDFE2E6, dark: 0x29292C)
    private static let disabledSendTitle = UIColor.make(light: 0x545C65, dark: 0xB9B9BD)
    private static let composerRadius: CGFloat = 14

    override var usesConversationAppearance: Bool {
        return true
    }

    private let conversation: IMJSON
    private var focusMessageID: String?
    private var items: [IMJSON] = []
    private var dayMarkers: [Int: Date] = [:]
    private var timelineTimeZone: TimeZone?
    private var needsInitialViewport = true
    private var listenedFractions: [String: Double] = [:]
    private var confirmedPeerReadIDs = Set<String>()
    private var latestNoticeIDs = Set<String>()
    private var applyingMessages = false
    private var polling: Task<Void, Never>?
    private var activityPolling: Task<Void, Never>?
    private var locationPolling: Task<Void, Never>?
    private var peerLocation: String?
    private var typingUntil: ContinuousClock.Instant?
    private var activeUploads = 0
    private var advertisedActivity = ""
    private var activitySentAt: ContinuousClock.Instant?
    private var cloudHistoryUnavailable = false
    private var chatActivity = ""
    private var pinnedMessages: [IMJSON] = []
    private var pinChangeGeneration = 0
    private var pinWriting = false
    private var hasPinSnapshot = false
    private var previewsPin = false
    private var observationTask: Task<Void, Never>?
    private var replyID: String?
    private var replyReference = IMJSON.null
    private var selectedMentionIDs: [String] = []
    private var mentionAll = false
    private var featureFlags: IMJSON = .null
    private var memberProfiles: [IMJSON] = []
    private var previewMessageID: String?
    private var previewURL: URL?
    private var readOnly = false
    private weak var sendButton: UIButton?
    private weak var attachmentButton: UIButton?
    private var activeComposerPanel: IMChatComposerPanels.Kind?
    private var voiceInput = false
    private var recordingHold: UUID?
    private var recordingSampleStarted = false
    private var composerLocationTask: Task<Void, Never>?
    private var emojiInsertion: NSRange?
    private var replacingDraft = false
    private lazy var dismissKeyboardTap = UITapGestureRecognizer.byConfig {
        [weak self] (gesture: UITapGestureRecognizer) in
        guard let self, !self.compose.bounds.contains(gesture.location(in: self.compose)) else {
            return
        }
        self.setComposerPanel(nil)
        var touched = self.view.hitTest(gesture.location(in: self.view), with: nil)
        while let current = touched {
            // Moving the keyboard before a button's touch-up can cancel its action.
            if current is UIControl {
                return
            }
            touched = current.superview
        }
        self.view.byEndEditing(true)
    }.byCancelsTouchesInView(false)
    private var recordURL: URL?
    private var voiceLoading: Task<Void, Never>?
    private var pendingVoiceID: String?
    private var voiceRequest = UUID()
    private let boundNamespace: IMNamespace
    private let boundFamily: String?
    private lazy var table = UITableView.make()
        .byDataSource(self)
        .byDelegate(self)
        .byRowHeight(UITableView.automaticDimension)
        .byEstimatedRowHeight(76)
        .bySeparatorStyle(.none)
        .byBackgroundColor(JobsCor.clear)
        .byKeyboardDismissMode(.interactive)
    private lazy var input = IMUI.field(IMStrings.text("typeMessage"))
        .byBackgroundColor(JobsCor.clear)
        .byTextAlignment(.natural)
    private lazy var inputCapsule = UIView.jobsMake { view in
        view.byBackgroundColor(Self.composerFill).byBorderWidth(1).byCornerRadius(Self.composerRadius)
    }
    private lazy var compose = UIView.jobsMake { view in
        view.byBackgroundColor(IMUI.conversationCanvas)
    }
    private lazy var composerRow = UIView.jobsMake { _ in }
    private lazy var composerPanel = IMChatComposerPanels.make(namespace: boundNamespace).byHidden(true)
    private lazy var emojiButton = composerIcon("face.smiling", key: "composerEmoji", id: "chat.composerEmoji") { [weak self] in
        self?.toggleComposerPanel(.emoji)
    }
    private lazy var voiceSwitch = composerIcon("waveform.circle", key: "composerVoiceInput", id: "chat.composerMode") { [weak self] in
        guard let self else {
            return
        }
        self.setVoiceInput(!self.voiceInput, bringKeyboard: self.voiceInput)
    }
    private lazy var voiceHold = IMUI.button(IMStrings.text("composerHoldToTalk")) {}
        .byAccessibilityIdentifier("chat.composerHold")
        .byHidden(true)
    private lazy var recordPress = UILongPressGestureRecognizer.byConfig {
        [weak self] (gesture: UILongPressGestureRecognizer) in
        self?.handleRecordPress(gesture)
    }
    private lazy var note = IMUI.label("", style: .caption1, color: IMUI.green)
        .byHidden(true)
    private lazy var statusNote = IMUI.label("", style: .caption1, color: IMUI.secondary)
        .byTextAlignment(.center)
        .byAccessibilityIdentifier("chat.activity")
        .byHidden(true)
    private lazy var retryConnection = IMUI.button(IMStrings.text("retryConnection")) {
        IMSyncCoordinator.shared.retryConnection()
    }.byAccessibilityIdentifier("chat.retryConnection").byHidden(true)
    private lazy var pinBar = IMChatPinBar(frame: .zero)
    private lazy var groupInvitationNotices = IMUI.label("", style: .caption1, color: IMUI.secondary)
        .byTextAlignment(.center)
        .byNumberOfLines(4)
        .byHidden(true)
    private lazy var voiceBar = JobsVoicePlaybackBar(frame: .zero)
    private lazy var voicePlayback: JobsVoicePlayback = {
        let player = JobsVoicePlayback()
        player.onChange = { [weak self] state in
            self?.showVoiceState(state)
        }
        return player
    }()
    private lazy var titleText = IMUI.label("", style: .headline, color: IMUI.foreground)
        .byNumberOfLines(1).byTextAlignment(.center)
    private lazy var locationText = IMUI.label("", style: .caption2, color: IMUI.secondary)
        .byNumberOfLines(1)
    private lazy var titleLocation = UIStackView.jobsMake { row in
        let marker = UIView.jobsMake { _ in }
        UIView.jobsMake { $0.byBackgroundColor(IMUI.secondary).byCornerRadius(1) }
            .byAddTo(marker) { make in
                make.centerX.bottom.equalToSuperview()
                make.width.equalTo(2)
                make.height.equalTo(7)
            }
        UIView.jobsMake { $0.byBackgroundColor(.systemRed).byCornerRadius(4) }
            .byAddTo(marker) { make in
                make.top.centerX.equalToSuperview()
                make.width.height.equalTo(8)
            }
        row.byAxis(.horizontal).byAlignment(.center).bySpacing(4).byAddArrangedSubviews([marker, locationText])
        marker.snp.makeConstraints { make in
            make.width.equalTo(9)
            make.height.equalTo(13)
        }
    }.byHidden(true)
    private lazy var conversationTitle = UIStackView.jobsMake { column in
        column.byAxis(.vertical).byAlignment(.center).bySpacing(2)
            .byAddArrangedSubviews([titleText, titleLocation])
    }.byAccessibilityIdentifier("chat.title")
    private lazy var mentionButton = IMUI.button(IMStrings.text("mention")) { [weak self] in
        self?.showMentions()
    }.byTitleFont(IMUI.font(.subheadline))
    private lazy var latestNotice = UIButton.sys()
        .byHidden(true)
        .byAccessibilityIdentifier("chat.latestNotice")
        .onTap { [weak self] _ in
            guard let self, self.hasCurrentConversationIdentity else {
                return
            }
            self.scrollToLatest()
            self.observeVisibleRows()
        }
    private var conversationID: String {
        conversation["id"].text
    }
    private var hasCurrentConversationIdentity: Bool {
        return session.namespace == boundNamespace && session.currentCredentialPair?.familyID == boundFamily
    }

    init(conversation: IMJSON, focusMessageID: String? = nil) {
        self.conversation = conversation
        self.focusMessageID = focusMessageID
        boundNamespace = IMSession.shared.namespace
        boundFamily = IMSession.shared.currentCredentialPair?.familyID
        readOnly = conversation["readOnly"] == .bool(true)
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = Self.displayTitle(
            conversation: conversation, members: conversation["members"].list,
            currentUserID: session.user["id"].text)
        super.viewDidLoad()
        let titleHold = UILongPressGestureRecognizer.byConfig { [weak self] (gesture: UILongPressGestureRecognizer) in
            guard gesture.state == .began else {
                return
            }
            self?.showChatMenu()
        }
        conversationTitle.byUserInteractionEnabled(true).jobs_addGestureRetView(titleHold)
        conversationTitle.isAccessibilityElement = true
        conversationTitle.accessibilityTraits = .header
        conversationTitle.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: IMStrings.text("chatSettings")) { [weak self] _ in
                self?.showChatMenu()
                return true
            },
        ]
        gk_navTitleView = conversationTitle
        updateConversationTitle()
        assemble()
        onSelector(IMOwnProfilePresentation.didChange, selector: #selector(ownProfileChanged))
        NotificationCenter.default.addObserver(self, selector: #selector(updateActivityLabel),
                                               name: IMSyncCoordinator.connectionStatusDidChange, object: nil)
        let draft = (try? session.store.list("drafts", namespace: boundNamespace))?.first {
            $0["id"].text == conversationID
        }
        input.byText(draft?["text"].text ?? "")
        selectedMentionIDs =
            draft?["mentionedUserIds"].list.map {
                $0.text
            } ?? []
        mentionAll = draft?["mentionAll"] == .bool(true)
        input.addTarget(self, action: #selector(composerChanged), for: .editingChanged)
        input.addTarget(self, action: #selector(beginTyping), for: .editingDidBegin)
        onSelector(UIApplication.willResignActiveNotification.rawValue, selector: #selector(cancelVoiceRecording))
        onSelector(UIApplication.didEnterBackgroundNotification.rawValue, selector: #selector(cancelComposerLocation))
        onSelector(AVAudioSession.interruptionNotification.rawValue, selector: #selector(cancelVoiceRecording))
        updateSendButton()
    }

    static func displayTitle(
        conversation: IMJSON, members: [IMJSON], currentUserID: String
    ) -> String {
        let kind = conversation["kind"].text
        if kind == "direct" || kind == "self" {
            let known = conversation["peer"]
            let peerID = known["id"].text
            let latest = members.first { member in
                let id = member["id"].text
                guard !id.isEmpty else {
                    return false
                }
                if !peerID.isEmpty {
                    return id == peerID
                }
                return kind == "self" ? id == currentUserID : id != currentUserID
            }
            // 只使用已获权的资料，不为显示标题额外读取用户档案。
            for peer in [latest ?? .null, known] {
                let name = peer.firstText("displayName", "username")
                if !name.isEmpty {
                    return name
                }
            }
        }
        return conversation.firstText("title", "displayName", "id")
    }

    private func updateConversationTitle() {
        let fallback = Self.displayTitle(
            conversation: conversation, members: memberProfiles,
            currentUserID: session.user["id"].text)
        let peer = conversation["peer"]
        let latest = memberProfiles.first { member in
            let id = member["id"].text
            return !id.isEmpty && (peer["id"].text.isEmpty ? id != session.user["id"].text : id == peer["id"].text)
        }
        let username = (latest ?? peer)["username"].text
        let ownName = conversation["kind"].text == "self" ? session.displayedUser.firstText("displayName", "username") : ""
        if !ownName.isEmpty {
            screenTitle = ownName
        } else {
            screenTitle = conversation["kind"].text == "direct" && !username.isEmpty ? username : fallback
        }
        titleText.byText(screenTitle)
        locationText.byText(peerLocation ?? "")
        titleLocation.byHidden(peerLocation == nil)
        conversationTitle.accessibilityLabel = [screenTitle, peerLocation].compactMap { $0 }.joined(separator: ", ")
    }

    @objc private func ownProfileChanged() {
        guard hasCurrentConversationIdentity, conversation["kind"].text == "self" else {
            return
        }
        updateConversationTitle()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        session.activeConversation = conversationID
        session.markLocalRead(conversationID)
        syncProjectionChanged()
        updateActivityLabel()
        polling?.cancel()
        polling = Task { [weak self] in
            await self?.refresh()
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(3))
                } catch {
                    return
                }
                if UIApplication.shared.applicationState == .active {
                    await self?.refresh(synchronize: !IMSyncCoordinator.shared.hasLiveConnection)
                }
            }
        }
        startActivityPolling()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if needsInitialViewport, !items.isEmpty {
            applyMessages(items, trackNewMessages: false, senderProfilesChanged: true)
        }
        startLocationPolling()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if activeComposerPanel != nil {
            updateComposerOverlayObstruction()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        observationTask?.cancel()
        activityPolling?.cancel()
        activityPolling = nil
        locationPolling?.cancel()
        locationPolling = nil
        peerLocation = nil
        updateConversationTitle()
        stopVoice()
        applyPeerReadIDs([])
        typingUntil = nil
        chatActivity = ""
        updateActivityLabel()
        // 媒体预览也继续验权，已观察到转发失效时须关闭仍打开的旧副本。
        if !(presentedViewController is QLPreviewController) {
            polling?.cancel()
            latestNoticeIDs.removeAll()
            updateLatestNotice()
            if session.activeConversation == conversationID {
                session.activeConversation = nil
            }
        }
        if UIApplication.shared.applicationState == .active {
            endComposerInteraction()
        } else {
            cancelVoiceRecording()
        }
        cancelComposerLocation()
        saveDraft()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        inputCapsule.byBorderColor(Self.composerOutline.resolvedColor(with: traitCollection))
        if previousTraitCollection?.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory {
            applyComposerTypography()
        }
    }

    private func applyComposerTypography() {
        let font = IMUI.font(.body)
        input
            .byFont(font)
            .byAttributedPlaceholder(.make(
                string: IMStrings.text("typeMessage"),
                attributes: [.foregroundColor: Self.composerPlaceholder, .font: font]))
        sendButton?.byTitleFont(IMUI.font(.headline))
    }

    private func assembleComposer() {
        compose.byAddTo(content) {
            [unowned self] make in
            make.leading.trailing.equalToSuperview()
            make.bottom.equalTo(view.keyboardLayoutGuide.snp.top)
        }
        let stack = IMUI.stack(spacing: 0).byAddArrangedSubviews([composerRow, composerPanel])
        stack.byAddTo(compose) { make in
            make.edges.equalToSuperview()
        }
        composerPanel.snp.makeConstraints { make in
            make.height.equalTo(252).priority(999)
        }
        composerPanel.onEmoji = { [weak self] emoji in
            self?.insertEmoji(emoji)
        }
        composerPanel.onTool = { [weak self] id in
            self?.openComposerTool(id)
        }
        let attach = composerIcon("plus.circle", key: "attach", id: "chat.composerTools") { [weak self] in
            self?.toggleComposerPanel(.tools)
        }
        attachmentButton = attach
        voiceSwitch.byAddTo(composerRow) { make in
            make.leading.equalToSuperview().inset(5)
            make.centerY.equalToSuperview()
            make.width.height.equalTo(44)
        }
        attach.byAddTo(composerRow) { make in
            make.trailing.equalToSuperview().inset(5)
            make.centerY.equalToSuperview()
            make.width.height.equalTo(44)
        }
        emojiButton.byAddTo(composerRow) { make in
            make.trailing.equalTo(attach.snp.leading)
            make.centerY.equalToSuperview()
            make.width.height.equalTo(44)
        }
        let sendTitle = IMStrings.text("send")
        let send = IMUI.button("", primary: true) { [weak self] in
            self?.sendText()
        }
        sendButton = send
        send
            .byImage("arrow.up".sysImg(pointSize: 18))
            .byTintColor(Self.disabledSendTitle)
            .byBackgroundColor(Self.disabledSendFill)
            .byCornerRadius(Self.composerRadius)
            .byAccessibilityLabel(sendTitle)
        inputCapsule
            .byBorderColor(Self.composerOutline.resolvedColor(with: traitCollection))
            .byAddTo(composerRow) { make in
                make.leading.equalTo(self.voiceSwitch.snp.trailing)
                make.trailing.equalTo(self.emojiButton.snp.leading)
                make.top.bottom.equalToSuperview().inset(8)
                make.height.greaterThanOrEqualTo(44)
            }
        send.byAddTo(inputCapsule) { make in
            make.trailing.top.bottom.equalToSuperview()
            make.width.equalTo(44)
        }
        input.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        input.byAddTo(inputCapsule) { make in
            make.leading.equalToSuperview().inset(10)
            make.top.bottom.equalToSuperview().inset(3)
            make.trailing.equalTo(send.snp.leading).offset(-5)
        }
        voiceHold.byAddTo(inputCapsule) { make in
            make.edges.equalToSuperview()
        }
        voiceHold.jobs_addGestureRetView(recordPress)
        applyComposerTypography()
    }

    private func composerIcon(_ icon: String, key: String, id: String, action: @escaping () -> Void) -> UIButton {
        return IMUI.button("", action: action)
            .byImage(icon.sysImg(pointSize: 22))
            .byTintColor(IMUI.foreground)
            .byAccessibilityLabel(IMStrings.text(key))
            .byAccessibilityIdentifier(id)
    }

    private func setVoiceInput(_ enabled: Bool, bringKeyboard: Bool = false) {
        guard hasCurrentConversationIdentity, !readOnly, !replacingDraft else {
            return
        }
        setComposerPanel(nil)
        finishRecording(send: false)
        voiceInput = enabled
        input.byHidden(enabled)
        sendButton?.byHidden(enabled)
        voiceHold.byHidden(!enabled)
        voiceSwitch
            .byImage((enabled ? "keyboard" : "waveform.circle").sysImg(pointSize: 22))
            .byAccessibilityLabel(IMStrings.text(enabled ? "composerTextInput" : "composerVoiceInput"))
        if enabled {
            input.resignFirstResponder()
        } else if bringKeyboard {
            input.becomeFirstResponder()
        }
    }

    @objc private func beginTyping() {
        setComposerPanel(nil)
    }

    @objc private func endComposerInteraction() {
        setComposerPanel(nil, animated: false)
        cancelVoiceRecording()
    }

    @objc private func cancelVoiceRecording() {
        finishRecording(send: false)
    }

    private func toggleComposerPanel(_ kind: IMChatComposerPanels.Kind) {
        guard hasCurrentConversationIdentity, !readOnly, !replacingDraft, recordingHold == nil else {
            return
        }
        if activeComposerPanel == kind {
            setComposerPanel(nil)
            return
        }
        if kind == .emoji {
            if voiceInput {
                setVoiceInput(false)
            }
            input.unmarkText()
            if let range = input.selectedTextRange {
                let start = input.offset(from: input.beginningOfDocument, to: range.start)
                let length = input.offset(from: range.start, to: range.end)
                emojiInsertion = NSRange(location: start, length: length)
            } else {
                emojiInsertion = nil
            }
        }
        input.resignFirstResponder()
        setComposerPanel(kind)
    }

    private func setComposerPanel(_ kind: IMChatComposerPanels.Kind?, animated: Bool = true) {
        guard activeComposerPanel != kind else {
            return
        }
        let atLatest = isViewLoaded && isAtLatest
        activeComposerPanel = kind
        if let kind {
            composerPanel.show(kind, tools: kind == .tools ? composerTools : [])
        }
        let update = {
            self.composerPanel.byHidden(kind == nil)
            self.view.byLayoutIfNeeded()
            self.updateComposerOverlayObstruction()
            if atLatest {
                self.scrollToLatest()
            }
        }
        if animated, !UIAccessibility.isReduceMotionEnabled {
            UIView.jobsAnimateWithCompletion(0.21, animations: {
                update()
            }, completion: { [weak self] _ in
                self?.updateComposerOverlayObstruction()
            })
        } else {
            update()
        }
    }

    private func updateComposerOverlayObstruction() {
        (UIApplication.shared.delegate as? AppDelegate)?
            .setDemoOverlayBottomObstruction(activeComposerPanel == nil ? nil : composerPanel)
    }

    private func insertEmoji(_ emoji: String) {
        guard hasCurrentConversationIdentity, !readOnly, !replacingDraft, activeComposerPanel == .emoji else {
            return
        }
        let text = input.text ?? ""
        let end = (text as NSString).length
        let range = emojiInsertion.flatMap { Range($0, in: text) } ?? text.endIndex..<text.endIndex
        let replaced = text.replacingCharacters(in: range, with: emoji)
        let nextOffset = min(emojiInsertion?.location ?? end, end) + (emoji as NSString).length
        input.byText(replaced)
        emojiInsertion = NSRange(location: nextOffset, length: 0)
        if let position = input.position(from: input.beginningOfDocument, offset: nextOffset) {
            input.selectedTextRange = input.textRange(from: position, to: position)
        }
        composerChanged()
    }

    private func assemble() {
        IMChatWallpaper(frame: .zero).byAddTo(content) { make in
            make.edges.equalToSuperview()
        }
        assembleComposer()
        let context = UIStackView.jobsMake { row in
            row
                .byAxis(.horizontal)
                .byAlignment(.center)
                .bySpacing(12)
                .byAddArrangedSubviews([note, mentionButton])
        }
        note.byNumberOfLines(1)
        statusNote.byNumberOfLines(1)
        mentionButton.byHidden(true)
        mentionButton.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(44).priority(999)
        }
        pinBar.snp.makeConstraints { make in
            make.height.equalTo(58).priority(999)
        }
        pinBar.locate = { [weak self] message in
            self?.locatePin(message)
        }
        pinBar.chooseUnpin = { [weak self] message, source in
            self?.choosePinScope(message, unpinOnly: true, source: source)
        }
        voiceBar.setColors(panel: IMUI.panel, primary: IMUI.foreground, secondary: IMUI.secondary, accent: IMUI.green)
        voiceBar.playLabel = IMStrings.text("voicePlay")
        voiceBar.pauseLabel = IMStrings.text("voicePause")
        voiceBar.rateLabel = IMStrings.text("voiceRate")
        voiceBar.closeLabel = IMStrings.text("close")
        voiceBar.onToggle = { [weak self] in self?.voicePlayback.toggle() }
        voiceBar.onChangeRate = { [weak self] in self?.voicePlayback.cycleRate() }
        voiceBar.onClose = { [weak self] in self?.stopVoice() }
        voiceBar.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(52).priority(999)
        }
        let status = UIStackView.jobsMake { [unowned self] stack in
            stack.byAxis(.horizontal).byAlignment(.center).bySpacing(8)
                .byAddArrangedSubviews([self.statusNote, self.retryConnection])
        }
        let header = IMUI.stack(spacing: 2)
            .byAddArrangedSubviews([voiceBar, status, context, pinBar, groupInvitationNotices])
            .byAddTo(content) { make in
                make.top.equalToSuperview().inset(4)
                make.leading.trailing.equalToSuperview().inset(10)
            }
        table.byAddTo(content) {
            [unowned self] make in
            make.top.equalTo(header.snp.bottom).offset(8)
            make.leading.trailing.equalToSuperview()
            make.bottom.equalTo(compose.snp.top)
        }
        latestNotice.byAddTo(content) {
            [unowned self] make in
            make.bottom.equalTo(compose.snp.top).offset(-8)
            make.trailing.equalToSuperview().inset(14)
            make.leading.greaterThanOrEqualToSuperview().inset(14)
            make.height.greaterThanOrEqualTo(44)
        }
        table.register(IMMessageCell.self, forCellReuseIdentifier: "message")
        table.byEmptyButtonProvider { [weak self] in
            IMUI.emptyButton {
                self?.perform { [weak self] in
                    await self?.refresh()
                }
            }
        }
        view.jobs_addGestureRetView(dismissKeyboardTap)
    }

    private func updateSendButton() {
        let hasText = !(input.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let canCompose = hasCurrentConversationIdentity && !readOnly && !replacingDraft
        let ready = canCompose && hasText
        sendButton?.byEnabled(ready)
            .byTintColor(ready ? JobsCor.white : Self.disabledSendTitle)
            .byBackgroundColor(ready ? Self.sendFill : Self.disabledSendFill)
        voiceSwitch.byEnabled(canCompose)
        voiceHold.byEnabled(canCompose)
        emojiButton.byEnabled(canCompose)
        attachmentButton?.byEnabled(canCompose)
        if !canCompose && (activeComposerPanel != nil || recordingHold != nil) {
            endComposerInteraction()
        }
        if !canCompose && composerLocationTask != nil {
            cancelComposerLocation()
        }
    }

    private func saveDraft() {
        updateSendButton()
        guard hasCurrentConversationIdentity else {
            return
        }
        let text = input.text ?? ""
        if text.isEmpty && selectedMentionIDs.isEmpty && !mentionAll {
            try? session.store.remove(conversationID, collection: "drafts", namespace: boundNamespace)
            return
        }
        try? session.store.save([
                .object([
                    "id": .string(conversationID), "text": .string(text),
                    "mentionedUserIds": .array(selectedMentionIDs.map(IMJSON.string)),
                    "mentionAll": .bool(mentionAll),
                ])
            ],
            collection: "drafts", namespace: boundNamespace)
    }

    private func editorSnapshot() throws -> IMPersonalEditorSnapshot {
        var reference = IMJSON.null
        if let replyID {
            if replyReference["messageId"].text == replyID {
                reference = replyReference
            } else if let source = items.first(where: { $0["id"].text == replyID }),
                      source["deleted"] != .bool(true), source["contentUnavailable"] != .bool(true),
                      (try? IMSyncProtocol.counter(source["contentVersion"])) != nil {
                reference = .object(["messageId": .string(replyID), "sourceVersion": source["contentVersion"]])
            } else {
                try IMSyncProtocol.refuse("DRAFT_SOURCE_CHANGED")
            }
        }
        return IMPersonalEditorSnapshot(text: input.text ?? "", reply: reference,
                                        mentionIDs: selectedMentionIDs, mentionAll: mentionAll)
    }

    private func showCloudDrafts() {
        guard hasCurrentConversationIdentity, session.personalStatesEnabled else {
            return
        }
        do {
            let original = try editorSnapshot()
            let family = session.currentCredentialPair?.familyID
            let controller = IMCloudDraftsVC(conversation: conversationID, editor: original) { [weak self] text, reply in
                guard let self, self.session.namespace == self.boundNamespace,
                      self.session.currentCredentialPair?.familyID == family else {
                    throw IMSession.SessionError.noInstance
                }
                try original.requireUnchanged(self.editorSnapshot())
                self.input.byText(text)
                self.replyID = reply == .null ? nil : reply["messageId"].text
                self.replyReference = reply
                self.selectedMentionIDs = []
                self.mentionAll = false
                self.updateComposerNote()
                self.saveDraft()
            }
            navigationController?.pushViewController(controller, animated: true)
        } catch {
            IMUI.alert(self, message: error.localizedDescription)
        }
    }

    private func updateConversationPreference(_ change: [String: IMJSON]) {
        guard hasCurrentConversationIdentity, session.personalStatesEnabled else {
            return
        }
        let service = IMPersonalStateService()
        perform { [weak self] in
            guard let self, self.hasCurrentConversationIdentity else {
                return
            }
            let observed = try await service.read("view", conversation: self.conversationID)
            _ = try await service.changeView(change, conversation: self.conversationID, expected: observed)
            await self.session.synchronizeAuthoritatively()
        }
    }

    private func refresh(synchronize: Bool = true) async {
        guard hasCurrentConversationIdentity, !Task.isCancelled else {
            return
        }
        if !session.demo, IMSyncCoordinator.shared.connectionStatus != .connected {
            syncProjectionChanged()
            return
        }
        let metadataExists =
            (try? session.store.list("conversations", namespace: boundNamespace))?.contains {
                $0["id"].text == conversationID
            } ?? false
        if !session.demo, !metadataExists || focusMessageID != nil || cloudHistoryUnavailable {
            do {
                _ = try await IMMessageListService().conversation(conversationID)
                guard hasCurrentConversationIdentity, !Task.isCancelled else {
                    return
                }
                cloudHistoryUnavailable = false
            } catch {
                guard hasCurrentConversationIdentity, !Task.isCancelled else {
                    return
                }
                if let denied = error as? IMAPIError, [403, 404].contains(denied.status) {
                    try? session.store.remove(conversationID, collection: "conversations", namespace: boundNamespace)
                    cloudHistoryUnavailable = true
                    syncProjectionChanged()
                    updateActivityLabel()
                    return
                }
            }
        }
        guard hasCurrentConversationIdentity, !Task.isCancelled else {
            return
        }
        await session.flushPending()
        let history = await session.messageHistory(conversationID, synchronize: synchronize)
        guard hasCurrentConversationIdentity, !Task.isCancelled else {
            return
        }
        let profiles: [IMJSON]
        if session.demo {
            let peerID = conversation["peer"]["id"].text
            let visibleIDs: Set<String> = conversation["kind"].text == "direct"
                ? [peerID.isEmpty ? conversationID : peerID] : Set(history.map { $0["senderId"].text })
            let contacts = (try? session.store.list("contacts", namespace: boundNamespace)) ?? []
            profiles = contacts.filter { visibleIDs.contains($0["id"].text) }
        } else {
            profiles = await session.list("conversations/" + conversationID + "/members")
        }
        guard hasCurrentConversationIdentity, !Task.isCancelled else {
            return
        }
        let updated = session.demo ? history : session.cachedMessages(conversationID)
        if let id = previewMessageID, !previewsPin {
            let value = updated.first(where: {
                $0["id"].text == id
            })
            if value == nil || value?["deleted"] == .bool(true) || value?["contentUnavailable"] == .bool(true)
            {
                previewURL = nil
                previewMessageID = nil
                if presentedViewController is QLPreviewController {
                    dismiss(animated: true)
                }
            }
        }
        let status = session.historyStatus[boundNamespace.key + ":" + conversationID] ?? 0
        var stillVisible = session.demo
        if let metadata = (try? session.store.list("conversations", namespace: boundNamespace))?.first(
            where: {
                $0["id"].text == conversationID
            })
        {
            stillVisible = ![403, 404].contains(status)
            readOnly =
                metadata["readOnly"] == .bool(true)
                || !session.demo && metadata["sendAdmission"].text.isEmpty
        }
        let visibleProfiles = stillVisible ? profiles : []
        let senderProfilesChanged = visibleProfiles != memberProfiles
        memberProfiles = visibleProfiles
        if !stillVisible {
            peerLocation = nil
        }
        updateConversationTitle()
        applyMessages(updated, trackNewMessages: stillVisible, senderProfilesChanged: senderProfilesChanged)
        readOnly = readOnly || [403, 404].contains(status)
        updateSendButton()
        if !session.demo {
            let capabilities = try? await session.action("capabilities", method: "GET")
            guard hasCurrentConversationIdentity, !Task.isCancelled else {
                return
            }
            featureFlags = capabilities?["features"] ?? .null
        }
        mentionButton
            .byHidden(conversation["kind"].text != "group" || featureFlags["mentions"] != .bool(true))
            .byEnabled(!readOnly && !replacingDraft)
            .byTitle(
                IMStrings.text("mention")
                    + (selectedMentionIDs.isEmpty ? "" : " (" + String(selectedMentionIDs.count) + ")"))
        if !session.demo {
            cloudHistoryUnavailable = [403, 404].contains(status)
            updateActivityLabel()
        }
        updateComposerNote()
        if stillVisible {
            await refreshPins()
            await refreshPeerReceipts()
            await refreshGroupInvitationNotices()
        } else {
            pinnedMessages = []
            updatePinBar()
            applyPeerReadIDs([])
            groupInvitationNotices.byHidden(true)
        }
    }

    private func refreshGroupInvitationNotices() async {
        guard !session.demo, conversation["kind"].text == "group", hasCurrentConversationIdentity else {
            return
        }
        let pending = try? await IMGroupInviteConfirmation.notices(in: conversationID)
        guard hasCurrentConversationIdentity, !Task.isCancelled else {
            return
        }
        let contacts = (try? session.store.list("contacts", namespace: boundNamespace)) ?? []
        let titles = Dictionary(contacts.map { ($0["id"].text, $0.firstText("displayName", "username")) },
                                uniquingKeysWith: { first, _ in first })
        let lines = (pending ?? []).prefix(4).map { item in
            let name = titles[item["recipientId"].text]
            return String(format: IMStrings.text("groupInvitationPendingLine"), name ?? IMStrings.text("member"))
        }
        groupInvitationNotices.byText(lines.joined(separator: "\n")).byHidden(lines.isEmpty)
    }

    override func syncProjectionChanged() {
        guard hasCurrentConversationIdentity, session.demo || session.currentCredentialPair != nil else {
            groupInvitationNotices.byHidden(true)
            peerLocation = nil
            updateConversationTitle()
            pinnedMessages = []
            applyPeerReadIDs([])
            updatePinBar()
            applyMessages([], trackNewMessages: false)
            return
        }
        let updated = session.cachedMessages(conversationID)
        let metadata = (try? session.store.list("conversations", namespace: boundNamespace))?.first {
            $0["id"].text == conversationID
        }
        let trackNewMessages = metadata != nil
        readOnly = metadata == nil || metadata?["readOnly"] == .bool(true)
            || (!session.demo && metadata?["sendAdmission"].text.isEmpty != false)
        let senderProfilesChanged = metadata == nil && !memberProfiles.isEmpty
        if metadata == nil {
            groupInvitationNotices.byHidden(true)
            memberProfiles = []
            peerLocation = nil
            applyPeerReadIDs([])
            updateConversationTitle()
            pinnedMessages = []
            updatePinBar()
        }
        if let id = previewMessageID, !previewsPin {
            let value = updated.first {
                $0["id"].text == id
            }
            if value == nil || value?["deleted"] == .bool(true) || value?["contentUnavailable"] == .bool(true)
            {
                previewURL = nil
                previewMessageID = nil
                if presentedViewController is QLPreviewController {
                    dismiss(animated: true)
                }
            }
        }
        updateSendButton()
        applyMessages(updated, trackNewMessages: trackNewMessages, senderProfilesChanged: senderProfilesChanged)
    }

    private func sendText() {
        guard !readOnly, !replacingDraft else {
            IMUI.alert(self, message: IMStrings.text("readOnly"))
            return
        }
        input.unmarkText()
        let text = input.text ?? ""
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return
        }
        typingUntil = nil
        let reply = replyID
        let mentioned = selectedMentionIDs
        let all = mentionAll
        let clientID = UUID().uuidString
        perform { [weak self] in
            guard let self, self.session.namespace == self.boundNamespace else {
                return
            }
            do {
                try await self.session.send(
                    text, conversation: self.conversationID, reply: reply, clientID: clientID,
                    mentionedUserIDs: mentioned, mentionAll: all,
                    didEnqueue: {
                        guard self.session.namespace == self.boundNamespace, self.input.text == text else {
                            return
                        }
                        self.input.byText("")
                        self.replyID = nil
                        self.replyReference = .null
                        if self.selectedMentionIDs == mentioned && self.mentionAll == all {
                            self.selectedMentionIDs = []
                            self.mentionAll = false
                        }
                        self.saveDraft()
                    })
            } catch {
                let persisted =
                    (try? self.session.store.list(
                        "messages:" + self.conversationID, namespace: self.boundNamespace))?.contains {
                        $0["clientMsgId"].text == clientID
                    } ?? false
                if !persisted && self.session.namespace == self.boundNamespace
                    && (self.input.text ?? "").isEmpty
                {
                    self.input.byText(text)
                    self.saveDraft()
                }
                await self.refresh()
                throw error
            }
            await self.refresh()
            self.scrollToLatest()
        }
    }

    private func scrollToLatest() {
        latestNoticeIDs.removeAll()
        updateLatestNotice()
        guard !items.isEmpty, table.window != nil else {
            return
        }
        table.byLayoutIfNeeded()
            .byScrollToRow(IndexPath(row: items.count - 1, section: 0), at: .bottom, animated: false)
    }

    private var isAtLatest: Bool {
        return table.contentSize.height + table.adjustedContentInset.bottom
            - table.contentOffset.y - table.bounds.height <= 32
    }

    static func newMessageIDs(
        previous: [IMJSON], current: [IMJSON], currentUser: String, conversation: String
    ) -> Set<String> {
        func creation(_ row: IMJSON) -> (UInt64, UInt64)? {
            guard let epoch = UInt64(row["creationEpoch"].text), let sequence = UInt64(row["creationSequence"].text),
                epoch > 0, sequence > 0
            else {
                return nil
            }
            return (epoch, sequence)
        }
        guard let last = previous.compactMap(creation).max(by: { $0 < $1 }) else {
            return []
        }
        let known = Set(previous.map { $0["id"].text })
        return Set(current.compactMap { row in
            let id = row["id"].text
            guard !id.isEmpty, !known.contains(id), row["conversationId"].text == conversation,
                row["senderId"].text != currentUser,
                row["deleted"] != .bool(true), row["contentUnavailable"] != .bool(true),
                row["forwardUnavailable"] != .bool(true),
                let order = creation(row), order > last
            else {
                return nil
            }
            return id
        })
    }

    private func applyMessages(
        _ received: [IMJSON], trackNewMessages: Bool, senderProfilesChanged: Bool = false
    ) {
        let cutoff = IMChatHistoryCutoff.load(conversationID, namespace: boundNamespace)
        let afterCutoff = cutoff.map { marker in
            received.filter { IMChatHistoryCutoff.includes($0, after: marker) }
        } ?? received
        let updated = IMChatHistoryCutoff.removeDeleted(afterCutoff, conversation: conversationID,
                                                       namespace: boundNamespace)
        if let activeID = pendingVoiceID ?? voicePlayback.state?.id,
           !updated.contains(where: { $0["id"].text == activeID && IMMessageCell.isPlayableVoice($0) }) {
            stopVoice()
        }
        if !trackNewMessages {
            latestNoticeIDs.removeAll()
        }
        let timeZone = TimeZone.current
        let rowsChanged = updated != items || timeZone != timelineTimeZone
        guard rowsChanged || focusMessageID != nil || senderProfilesChanged else {
            updateLatestNotice()
            return
        }

        applyingMessages = true
        defer {
            applyingMessages = false
            updateLatestNotice()
        }
        let followsLatest = needsInitialViewport || items.isEmpty
            || isAtLatest && !table.isTracking && !table.isDecelerating
        let anchors = (table.indexPathsForVisibleRows ?? []).sorted().compactMap { index -> (String, CGFloat)? in
            guard items.indices.contains(index.row) else {
                return nil
            }
            let displacement = table.rectForRow(at: index).minY - table.contentOffset.y
            return (items[index.row]["id"].text, displacement)
        }
        if trackNewMessages && !followsLatest && focusMessageID == nil {
            let visible = Set(updated.filter {
                $0["deleted"] != .bool(true)
                    && $0["contentUnavailable"] != .bool(true)
                    && $0["forwardUnavailable"] != .bool(true)
            }.map { $0["id"].text })
            latestNoticeIDs.formIntersection(visible)
            latestNoticeIDs.formUnion(Self.newMessageIDs(
                previous: items, current: updated, currentUser: session.user["id"].text, conversation: conversationID))
        }
        items = updated
        if rowsChanged {
            let currentIDs = Set(updated.map { $0["id"].text })
            listenedFractions = listenedFractions.filter { currentIDs.contains($0.key) }
            confirmedPeerReadIDs.formIntersection(currentIDs)
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            var observedDays = Set<Date>()
            dayMarkers = [:]
            for (index, item) in updated.enumerated() {
                guard let date = IMSyncProtocol.date(item["createdAt"].text) else {
                    continue
                }
                let day = calendar.startOfDay(for: date)
                if observedDays.insert(day).inserted {
                    dayMarkers[index] = day
                }
            }
            timelineTimeZone = timeZone
        }
        table.reloadData()
        table.byReloadEmptyViewAuto()
        guard table.window != nil else {
            return
        }
        needsInitialViewport = false
        if let focus = focusMessageID, let row = items.firstIndex(where: { $0["id"].text == focus }) {
            table.byLayoutIfNeeded()
                .byScrollToRow(IndexPath(row: row, section: 0), at: .middle, animated: false)
            focusMessageID = nil
        } else if focusMessageID == nil && followsLatest {
            scrollToLatest()
        } else if !table.isTracking && !table.isDecelerating {
            restoreReadingAnchor(anchors)
        }
    }

    private func restoreReadingAnchor(_ anchors: [(String, CGFloat)]) {
        let positions = Dictionary(items.enumerated().map { ($0.element["id"].text, $0.offset) },
                                   uniquingKeysWith: { first, _ in first })
        for (id, displacement) in anchors {
            guard !id.isEmpty, let row = positions[id] else {
                continue
            }
            table.byLayoutIfNeeded()
            let top = -table.adjustedContentInset.top
            let bottom = max(top, table.contentSize.height + table.adjustedContentInset.bottom - table.bounds.height)
            let y = table.rectForRow(at: IndexPath(row: row, section: 0)).minY - displacement
            table.byContentOffsetBy(CGPoint(x: table.contentOffset.x, y: min(max(y, top), bottom)))
            break
        }
    }

    private func updateLatestNotice() {
        let count = latestNoticeIDs.count
        guard count > 0, hasCurrentConversationIdentity else {
            latestNotice.byHidden(true)
            return
        }
        let title = String(format: IMStrings.text("chatNewMessageCount"), count)
        latestNotice
            .byConfiguration(UIButton.Configuration.filled()
                .byBaseForegroundColor(JobsCor.white)
                .byBaseBackgroundColor(IMUI.greenFill)
                .byCornerStyle(.capsule)
                .byTitle(title)
                .byContentInsets(NSDirectionalEdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16)))
            .byTitleFont(IMUI.font(.subheadline))
            .byNumberOfLines(0)
            .byAccessibilityLabel(title + " " + IMStrings.text("chatJumpToLatest"))
            .byHidden(false)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        items.count
    }

    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath)
    {
        observeVisibleRows()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if !applyingMessages && isAtLatest && !latestNoticeIDs.isEmpty {
            latestNoticeIDs.removeAll()
            updateLatestNotice()
        }
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        observeVisibleRows()
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate {
            observeVisibleRows()
        }
    }

    private func observeVisibleRows() {
        observationTask?.cancel()
        let originalMembership = conversation["membershipGeneration"].text
        observationTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(250))
            } catch {
                return
            }
            guard let self, !Task.isCancelled,
                self.view.window != nil, UIApplication.shared.applicationState == .active,
                self.presentedViewController == nil,
                self.navigationController?.topViewController === self,
                self.hasCurrentConversationIdentity,
                self.session.activeConversation == self.conversationID
            else {
                return
            }
            let visible = (self.table.indexPathsForVisibleRows ?? []).compactMap {
                index -> String? in
                guard self.items.indices.contains(index.row),
                    let cell = self.table.cellForRow(at: index),
                    Self.isActuallyVisible(cell, table: self.table, controller: self)
                else {
                    return nil
                }
                let message = self.items[index.row]
                guard message["senderId"] != self.session.user["id"],
                    message["deleted"] != .bool(true), message["contentUnavailable"] != .bool(true),
                    (try? IMSyncProtocol.id(message["id"])) != nil
                else {
                    return nil
                }
                return message["id"].text
            }
            await self.session.observeVisibleMessages(
                visible, conversation: self.conversationID,
                membershipGeneration: originalMembership)
        }
    }

    static func isActuallyVisible(
        _ cell: UITableViewCell, table: UITableView,
        controller: UIViewController
    ) -> Bool {
        guard controller.presentedViewController == nil, !cell.isHidden, cell.alpha >= 0.99,
            let window = table.window, cell.window === window, window.isKeyWindow,
            controller.viewIfLoaded?.window === window
        else {
            return false
        }
        let source = (cell as? IMMessageCell)?.observableMessageView ?? cell
        let visible = source.convert(source.bounds, to: table).intersection(table.bounds)
        guard !visible.isEmpty, !visible.isNull else {
            return false
        }
        let point = table.convert(CGPoint(x: visible.midX, y: visible.midY), to: window)
        guard let hit = window.hitTest(point, with: nil) else {
            return false
        }
        return hit === cell || hit.isDescendant(of: cell)
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell =
            tableView.dequeueReusableCell(withIdentifier: "message", for: indexPath) as! IMMessageCell
        let item = items[indexPath.row]
        let own = item["senderId"] == session.user["id"]
        let sender = own ? session.displayedUser : (memberProfiles.first { $0["id"] == item["senderId"] }
            ?? .object(["id": item["senderId"]]))
        cell.configure(item, own: own, sender: sender, day: dayMarkers[indexPath.row], receipt: receiptMark(item))
        if IMMessageCell.isPlayableVoice(item) {
            let id = item["id"].text
            cell.showVoiceState(voicePlayback.state, fraction: listenedFractions[id] ?? 0)
            cell.configureVoiceMenu(messageMenu(item))
            if session.demo {
                let file = mediaPath(id: item["attachmentId"].text, filename: item["text"].text)
                cell.loadVoiceWaveform(from: file, for: id)
            } else if let file = IMMediaCache.cachedVoiceFile(item, namespace: boundNamespace) {
                cell.loadVoiceWaveform(from: file, for: id)
            }
            cell.onVoice = { [weak self] in self?.toggleVoice(item) }
            cell.configureVoiceSeek { [weak self] fraction in
                self?.toggleVoice(item, seekTo: fraction)
            }
        }
        cell.onAvatar = {
            [weak self] user in
            guard let self, self.hasCurrentConversationIdentity else {
                return
            }
            self.navigationController?.pushViewController(
                IMUserProfileVC(user: user, showsAvatarEditor: true), animated: true)
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let item = items[indexPath.row]
        if item["status"].text == "frozen" {
            messageActions(item, source: tableView.cellForRow(at: indexPath))
            return
        }
        if IMMessageCell.isPlayableVoice(item) {
            toggleVoice(item)
            return
        }
        if (!item["attachmentId"].text.isEmpty || !item["attachmentURL"].text.isEmpty)
            && item["deleted"] != .bool(true)
            && item["contentUnavailable"] != .bool(true)
        {
            openAttachment(item)
            return
        }
        if item["type"].text == "text", canShowMessageMenu(item) {
            if let map = IMLocationService.sharedMapLink(in: item["text"].text) {
                UIApplication.shared.open(map)
                return
            }
            let names = IMProfileDiscoveryService.usernames(in: item["text"].text)
            if !names.isEmpty {
                view.byEndEditing(true)
                showUsernames(names)
                return
            }
        }
        view.byEndEditing(true)
    }

    private func showUsernames(_ names: [String]) {
        if names.count == 1, let name = names.first {
            openUsername(name)
            return
        }
        let options = UIAlertController.make(title: IMStrings.text("username"), message: nil, style: .actionSheet)
        for name in names {
            options.addAction(UIAlertAction.make("@" + name) { [weak self] in
                self?.openUsername(name)
            })
        }
        options.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        IMUI.presentDialog(options, on: self)
    }

    private func openUsername(_ name: String) {
        guard hasCurrentConversationIdentity else {
            return
        }
        navigationController?.pushViewController(IMFriendSearchVC(scope: .people, exactUsername: name), animated: true)
    }

    func tableView(
        _ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath, point: CGPoint
    ) -> UIContextMenuConfiguration? {
        let item = items[indexPath.row]
        if let cell = tableView.cellForRow(at: indexPath) as? IMMessageCell,
            cell.excludesMessageMenu(at: point, in: tableView)
        {
            return nil
        }
        guard canShowMessageMenu(item) else {
            return nil
        }
        return UIContextMenuConfiguration.make { [weak self] _ in
            self?.messageMenu(item)
        }
    }

    private func canShowMessageMenu(_ item: IMJSON) -> Bool {
        return hasCurrentConversationIdentity && item["deleted"] != .bool(true)
            && item["contentUnavailable"] != .bool(true) && item["forwardUnavailable"] != .bool(true)
            && !["frozen", "queued", "rejected"].contains(item["status"].text)
    }

    private func hasAcceptedReceipt(_ item: IMJSON) -> Bool {
        let status = item["status"].text
        return conversation["kind"].text != "self" && item["senderId"] == session.user["id"]
            && item["deleted"] != .bool(true) && item["contentUnavailable"] != .bool(true)
            && (status.isEmpty || session.demo && status == "demo")
    }

    private func receiptMark(_ item: IMJSON) -> String {
        guard hasAcceptedReceipt(item) else {
            return ""
        }
        let read = session.demo ? item["demoPeerRead"] == .bool(true)
            : confirmedPeerReadIDs.contains(item["id"].text)
        return read ? "✓✓" : "✓"
    }

    private func refreshPeerReceipts() async {
        guard !session.demo, featureFlags["peer_read_receipts"] == .bool(true),
              conversation["kind"].text == "direct", !readOnly,
              hasCurrentConversationIdentity, view.window != nil,
              UIApplication.shared.applicationState == .active,
              navigationController?.topViewController === self else {
            applyPeerReadIDs([])
            return
        }
        let displayedIDs = (table.indexPathsForVisibleRows ?? []).compactMap { path -> String? in
            guard items.indices.contains(path.row), hasAcceptedReceipt(items[path.row]) else {
                return nil
            }
            return try? IMSyncProtocol.id(items[path.row]["id"])
        }
        let ids = Set(displayedIDs.prefix(200))
        guard !ids.isEmpty else {
            applyPeerReadIDs([])
            return
        }
        let result = try? await session.action("conversations/" + conversationID + "/read-receipts",
                                               body: ["messageIds": .array(ids.sorted().map(IMJSON.string))])
        guard hasCurrentConversationIdentity, !Task.isCancelled, view.window != nil,
              UIApplication.shared.applicationState == .active,
              navigationController?.topViewController === self else {
            return
        }
        let returned = result?["readMessageIds"].list.map { $0.text } ?? []
        let confirmed = Set(returned)
        applyPeerReadIDs(confirmed.isSubset(of: ids) ? confirmed : [])
    }

    private func applyPeerReadIDs(_ ids: Set<String>) {
        guard ids != confirmedPeerReadIDs else {
            return
        }
        confirmedPeerReadIDs = ids
        for path in table.indexPathsForVisibleRows ?? [] where items.indices.contains(path.row) {
            (table.cellForRow(at: path) as? IMMessageCell)?.updateReceipt(receiptMark(items[path.row]))
        }
    }

    private func messageMenu(_ displayed: IMJSON) -> UIMenu? {
        guard let item = items.first(where: { $0["id"] == displayed["id"] }), canShowMessageMenu(item) else {
            return nil
        }
        let voice = IMMessageCell.isPlayableVoice(item)
        var keys = readOnly ? [] : ["reply"]
        if canPin(item), !pinWriting {
            keys.append(canUnpin(item) ? "unpinMessage" : "pin")
        }
        if canRecall(item) {
            keys.append("delete")
        }
        if !readOnly {
            keys.append("deleteForSelf")
        }
        if !voice {
            keys += ["favorite", "report", "selectMessages"]
            if canEdit(item) {
                keys.append("edit")
            }
            if (session.demo || featureFlags["forwarding"] == .bool(true)), item["status"].text.isEmpty {
                keys.append("forward")
            }
        }
        guard !keys.isEmpty else {
            return nil
        }
        let symbols = ["reply": "arrowshape.turn.up.left", "delete": "arrow.uturn.backward", "deleteForSelf": "trash",
                       "pin": "pin", "unpinMessage": "pin.slash"]
        let actions = keys.map { key in
            UIAction.make(
                title: actionTitle(key, item: item),
                image: symbols[key]?.sysImg(),
                attributes: ["delete", "deleteForSelf"].contains(key) ? .destructive : []
            ) { [weak self] _ in
                Task { @MainActor in
                    guard let self, let current = self.items.first(where: { $0["id"] == item["id"] }),
                          self.canShowMessageMenu(current) else {
                        return
                    }
                    if key == "reply", self.readOnly {
                        return
                    }
                    self.messageAction(key, item: current)
                }
            }
        }
        return UIMenu.make(children: actions)
    }

    private func canRecall(_ item: IMJSON) -> Bool {
        return item["senderId"] == session.user["id"]
            && item["deleted"] != .bool(true) && item["contentUnavailable"] != .bool(true)
            && (item["status"].text.isEmpty || session.demo && item["status"].text == "demo") && !readOnly
            && !replacingDraft && recordingHold == nil
    }

    private func canEdit(_ item: IMJSON) -> Bool {
        return canRecall(item) && item["type"].text == "text" && !item["text"].text.isEmpty
    }

    private func actionTitle(_ key: String, item: IMJSON) -> String {
        if key == "delete" {
            return IMStrings.text("recallMessage")
        }
        if key == "deleteForSelf" {
            return IMStrings.text("deleteAction")
        }
        if key == "edit" {
            return IMStrings.text("recallAndEdit")
        }
        if key == "favorite", item["favorite"] == .bool(true) {
            return IMStrings.text("removeFavorite")
        }
        return IMStrings.text(key)
    }

    private func messageActions(_ item: IMJSON, source: UIView?) {
        let sheet = UIAlertController.make(title: nil, message: nil, style: .actionSheet)
        var keys =
            item["status"].text == "frozen"
            ? ["reconcileOriginal"]
            : item["contentUnavailable"] == .bool(true)
                ? ["report"]
                : ["reply", "favorite", "react", "report", "selectMessages"]
                    + ((session.demo || featureFlags["forwarding"] == .bool(true))
                        && item["deleted"] != .bool(true) && item["status"].text.isEmpty ? ["forward"] : [])
        if canPin(item) {
            keys.append("pin")
        }
        if canEdit(item) {
            keys.append("edit")
        }
        if canRecall(item) {
            keys.append("delete")
        }
        if canShowMessageMenu(item), !readOnly {
            keys.append("deleteForSelf")
        }
        if item["status"].text == "frozen", item["type"].text == "forward",
            item["freezeReason"].text == "forward_unknown"
        {
            keys.append("retryOriginalForward")
        }
        let metadata = (try? session.store.list("conversations", namespace: boundNamespace))?.first {
            $0["id"].text == conversationID
        }
        if featureFlags["announcements"] == .bool(true), featureFlags["role_admission"] == .bool(true),
            metadata?["ownerId"] == session.user["id"],
            metadata?["kind"].text == "group", !readOnly, item["status"].text.isEmpty,
            item["deleted"] != .bool(true), item["contentUnavailable"] != .bool(true)
        {
            keys.append("publishAnnouncement")
        }
        for key in keys {
            sheet.addAction(
                UIAlertAction.make(
                    actionTitle(key, item: item), style: ["delete", "deleteForSelf"].contains(key) ? .destructive : .default
                ) { [weak self] in
                    self?.messageAction(key, item: item)
                })
        }
        sheet.addAction(
            UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {
            })
        sheet.popoverPresentationController?.sourceView = source ?? view
        present(sheet, animated: true)
    }

    private func messageAction(_ key: String, item: IMJSON) {
        guard session.namespace == boundNamespace else {
            return
        }
        let path = "messages/" + item["id"].text
        if key == "reconcileOriginal" {
            perform { [weak self] in
                guard let self, self.session.namespace == self.boundNamespace else {
                    return
                }
                try await self.session.reconcileOriginalMessage(item["clientMsgId"].text)
                await self.refresh()
            }
        } else if key == "retryOriginalForward" {
            IMUI.confirm(
                self, title: IMStrings.text("retryOriginalForward"), message: IMStrings.text("forwardUnknown")
            ) { [weak self] in
                self?.perform {
                    guard let self, self.session.namespace == self.boundNamespace else {
                        return
                    }
                    try await IMForwardService().retryOriginal(item["clientMsgId"].text)
                    await self.refresh()
                }
            }
        } else if key == "publishAnnouncement" {
            publishAnnouncement(item)
        } else if key == "report" {
            navigationController?.pushViewController(
                IMReportComposerVC(
                    targetType: "message", targetID: item["id"].text, targetUserID: item["senderId"].text,
                    conversationID: conversationID, messageIDs: [item["id"].text]), animated: true)
        } else if key == "selectMessages" {
            navigationController?.pushViewController(
                IMReportComposerVC(
                    targetType: "conversation", targetID: conversationID, conversationID: conversationID),
                animated: true)
        } else if key == "reply" {
            replyID = item["id"].text
            replyReference = .object(["messageId": item["id"], "sourceVersion": item["contentVersion"]])
            updateComposerNote()
            input.becomeFirstResponder()
        } else if key == "edit" {
            beginEditing(item)
        } else if key == "deleteForSelf" {
            confirmDeleteForSelf(item)
        } else if key == "delete" {
            guard canRecall(item) else {
                return
            }
            IMUI.confirm(self, title: IMStrings.text("recallMessage"), message: item["text"].text) {
                [weak self] in
                self?.perform {
                    guard let self, self.session.namespace == self.boundNamespace else {
                        return
                    }
                    try await self.session.recallMessage(item, conversationID: self.conversationID)
                    await self.refresh()
                }
            }
        } else if key == "react" {
            IMUI.prompt(self, title: IMStrings.text(key), value: "👍") {
                [weak self] text in
                self?.perform {
                    guard let self, self.session.namespace == self.boundNamespace else {
                        return
                    }
                    _ = try await self.session.action(path + "/reactions", body: ["emoji": .string(text)])
                    await self.refresh()
                }
            }
        } else if key == "forward" {
            showForward(item)
        } else if key == "pin" || key == "unpinMessage" {
            choosePinScope(item, unpinOnly: key == "unpinMessage", source: view)
        } else {
            perform { [weak self] in
                guard let self, self.session.namespace == self.boundNamespace else {
                    return
                }
                _ = try await self.session.action(
                    path + "/" + key,
                    method: key == "favorite" && item["favorite"] == .bool(true) ? "DELETE" : "PUT")
                await self.refresh()
            }
        }
    }

    private func confirmDeleteForSelf(_ item: IMJSON) {
        guard canShowMessageMenu(item), !readOnly else {
            return
        }
        let title = IMStrings.text("deleteAction")
        let alert = UIAlertController.make(title: title, message: IMStrings.text("deleteForSelfConfirm"), style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(UIAlertAction.make(title, style: .destructive) { [weak self] in
            guard let self, self.canShowMessageMenu(item), !self.readOnly,
                  self.items.contains(where: { $0["id"] == item["id"] }) else {
                return
            }
            do {
                try self.session.deleteMessageForSelf(item, conversation: self.conversationID,
                                                      namespace: self.boundNamespace)
                self.applyMessages(self.items, trackNewMessages: false)
                self.updatePinBar()
            } catch {
                IMUI.alert(self, message: error.localizedDescription)
            }
        })
        present(alert, animated: true)
    }

    private func showForward(_ displayed: IMJSON) {
        perform { [weak self] in
            guard let self, self.session.namespace == self.boundNamespace else {
                return
            }
            let source: IMJSON
            do {
                source = self.session.demo ? displayed : try await IMForwardService().prepare(displayed)
            } catch {
                await self.refresh()
                throw error
            }
            let conversations = await self.session.conversationSnapshot()
            guard self.session.namespace == self.boundNamespace else {
                return
            }
            let targets = conversations.filter {
                $0["readOnly"] != .bool(true)
            }
            let picker = UIAlertController.make(
                title: IMStrings.text("forward"),
                message: targets.isEmpty ? IMStrings.text("empty") : nil, style: .actionSheet)
            if targets.isEmpty {
                picker.addAction(
                    UIAlertAction.make(IMStrings.text("reload")) { [weak self] in
                        self?.showForward(displayed)
                    })
            }
            for target in targets {
                picker.addAction(
                    UIAlertAction.make(target.firstText("title", "displayName", "id")) { [weak self] in
                        self?.perform {
                            guard let self, self.session.namespace == self.boundNamespace else {
                                return
                            }
                            if self.session.demo {
                                try await self.session.send(
                                    source["text"].text, conversation: target["id"].text)
                            } else {
                                try await IMForwardService().send(source, to: target["id"].text)
                            }
                            await self.refresh()
                        }
                    })
            }
            picker.addAction(
                UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {
                })
            picker.popoverPresentationController?.sourceView = self.view
            self.present(picker, animated: true)
        }
    }

    private func beginEditing(_ item: IMJSON) {
        guard canEdit(item) else {
            return
        }
        let current = input.text ?? ""
        let choose: (IMDraftReplacementPolicy) -> Void = {
            [weak self] policy in
            guard let self, (self.input.text ?? "") == current else {
                return
            }
            self.replacingDraft = true
            self.input.byEnabled(false)
            self.updateSendButton()
            self.mentionButton.byEnabled(false)
            self.perform {
                defer {
                    self.replacingDraft = false
                    self.input.byEnabled(!self.readOnly)
                    self.updateSendButton()
                    self.mentionButton.byEnabled(!self.readOnly)
                }
                guard self.session.namespace == self.boundNamespace else {
                    throw IMSession.SessionError.noInstance
                }
                let original = try await self.session.recallForEditing(
                    item, conversationID: self.conversationID, currentDraft: current, policy: policy)
                guard self.session.namespace == self.boundNamespace, (self.input.text ?? "") == current else {
                    return
                }
                self.input.byText(original)
                self.replyID = nil
                self.replyReference = .null
                self.selectedMentionIDs = []
                self.mentionAll = false
                self.updateComposerNote()
                self.saveDraft()
                await self.refresh()
                self.input.becomeFirstResponder()
            }
        }
        if current.isEmpty {
            IMUI.confirm(
                self, title: IMStrings.text("recallAndEdit"), message: IMStrings.text("recallEditWarning")
            ) {
                choose(.overwrite)
            }
        } else {
            let alert = UIAlertController.make(
                title: IMStrings.text("draftConflict"), message: IMStrings.text("recallEditWarning"),
                style: .alert)
            alert.addAction(
                UIAlertAction.make(IMStrings.text("overwriteDraft"), style: .destructive) {
                    choose(.overwrite)
                })
            alert.addAction(
                UIAlertAction.make(IMStrings.text("save")) {
                    choose(.saveCurrent)
                })
            IMUI.presentDialog(alert, on: self)
        }
    }

    private func showChatMenu() {
        guard hasCurrentConversationIdentity else {
            return
        }
        view.byEndEditing(true)
        let menu = UIAlertController.make(title: nil, message: nil, style: .actionSheet)
        menu.addAction(UIAlertAction.make(IMStrings.text("chatSettings")) { [weak self] in
            self?.showChatSettings()
        })
        if featureFlags["peer_read_receipts"] == .bool(true), conversation["kind"].text == "direct", !readOnly {
            menu.addAction(UIAlertAction.make(IMStrings.text("readSharing")) { [weak self] in
                self?.showReadSharing()
            })
        }
        if session.personalStatesEnabled {
            if featureFlags["cloud_drafts"] == .bool(true) {
                menu.addAction(UIAlertAction.make(IMStrings.text("cloudDraft")) { [weak self] in
                    self?.showCloudDrafts()
                })
            }
            let view = session.personalValue("conversation_view", conversation: conversationID) ?? .null
            let archived = view["archived"] == .bool(true)
            let muted = IMSyncProtocol.date(view["mutedUntil"].text).map { $0 > Date() } ?? false
            let hidden = view["hidden"] == .bool(true)
            let manualUnread = view["manualUnread"] == .bool(true)
            let pinned = view["pinnedRank"] != .null
            let changes: [(String, [String: IMJSON])] = [
                (manualUnread ? "clearManualUnread" : "markManualUnread", ["manualUnread": .bool(!manualUnread)]),
                (pinned ? "unpinChat" : "pinChat", ["pinnedRank": pinned ? .null : .number(0)]),
                (archived ? "unarchiveChat" : "archiveChat", ["archived": .bool(!archived)]),
                (muted ? "unmuteChat" : "muteChat", ["mutedUntil": muted ? .null : .string(Date().addingTimeInterval(86400).ISO8601Format())]),
                (hidden ? "showChat" : "hideChat", ["hidden": .bool(!hidden)]),
            ]
            for (title, change) in changes {
                menu.addAction(UIAlertAction.make(IMStrings.text(title)) { [weak self] in
                    self?.updateConversationPreference(change)
                })
            }
        }
        if !items.isEmpty {
            menu.addAction(UIAlertAction.make(IMStrings.text("clearChatHistory"), style: .destructive) { [weak self] in
                self?.confirmClearHistory()
            })
        }
        menu.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        menu.popoverPresentationController?.sourceView = conversationTitle
        present(menu, animated: true)
    }

    private func showReadSharing() {
        perform { [weak self] in
            guard let self, self.hasCurrentConversationIdentity else {
                return
            }
            let path = "conversations/" + self.conversationID + "/read-sharing"
            let value = try await self.session.action(path, method: "GET")
            guard self.hasCurrentConversationIdentity, self.view.window != nil,
                  self.navigationController?.topViewController === self,
                  case let .bool(enabled) = value["enabled"] else {
                return
            }
            let alert = UIAlertController.make(title: IMStrings.text("readSharing"),
                                               message: IMStrings.text("readSharingDetail"), style: .alert)
            alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
            alert.addAction(UIAlertAction.make(IMStrings.text(enabled ? "readSharingOff" : "readSharingOn")) { [weak self] in
                self?.perform {
                    guard let self, self.hasCurrentConversationIdentity else {
                        return
                    }
                    _ = try await self.session.action(path, method: "PUT", body: ["enabled": .bool(!enabled)])
                }
            })
            self.present(alert, animated: true)
        }
    }

    private func confirmClearHistory() {
        IMUI.confirm(self, title: IMStrings.text("clearChatHistory"), message: IMStrings.text("clearChatHistoryHelp")) {
            [weak self] in
            guard let self, self.hasCurrentConversationIdentity else {
                return
            }
            do {
                try IMChatHistoryCutoff.clear(self.items, conversation: self.conversationID, namespace: self.boundNamespace)
                self.focusMessageID = nil
                self.latestNoticeIDs.removeAll()
                self.applyMessages([], trackNewMessages: false)
            } catch {
                IMUI.alert(self, message: error.localizedDescription)
            }
        }
    }

    private func canPin(_ message: IMJSON) -> Bool {
        let status = message["status"].text
        return hasCurrentConversationIdentity && (session.demo || boundFamily != nil)
            && (status.isEmpty || session.demo && status == "demo")
            && message["deleted"] != .bool(true) && message["contentUnavailable"] != .bool(true)
            && message["forwardUnavailable"] != .bool(true)
            && !message["id"].text.isEmpty
    }

    private var canSharePins: Bool {
        if conversation["kind"] == .string("direct") {
            return !readOnly
        }
        guard conversation["kind"] == .string("group") else {
            return false
        }
        let current = (try? session.store.list("conversations", namespace: boundNamespace))?.first {
            $0["id"].text == conversationID
        }
        let owner = current?["ownerId"].text ?? conversation["ownerId"].text
        return !owner.isEmpty && owner == session.user["id"].text
    }

    private func refreshPins() async {
        let generation = pinChangeGeneration
        do {
            let values: [IMJSON]
            if session.demo {
                values = try session.store.list("messages:" + conversationID, namespace: boundNamespace)
                    .filter { $0["pinnedSelf"] == .bool(true) || $0["pinnedShared"] == .bool(true) || $0["pinned"] == .bool(true) }
                    .filter { $0["deleted"] != .bool(true) }
                    .sorted { $0.firstText("demoPinnedAt", "createdAt") > $1.firstText("demoPinnedAt", "createdAt") }
            } else {
                let response = try await session.action("conversations/" + conversationID + "/pins", method: "GET")
                guard case .array(let rows) = response["items"],
                    rows.allSatisfy({ $0["conversationId"].text == conversationID && !$0["id"].text.isEmpty })
                else {
                    throw IMSession.SessionError.invalidInstance
                }
                values = rows
            }
            guard hasCurrentConversationIdentity, !Task.isCancelled, generation == pinChangeGeneration else {
                return
            }
            hasPinSnapshot = true
            pinnedMessages = values
        } catch {
            guard hasCurrentConversationIdentity, !Task.isCancelled, generation == pinChangeGeneration else {
                return
            }
            if let failure = error as? IMAPIError, failure.status == 0 {
                pinnedMessages = pinnedMessages.map { item in
                    IMForwardService.isForward(item)
                        ? item.setting("contentUnavailable", .bool(true)).setting("text", .null) : item
                }
            } else {
                hasPinSnapshot = false
                pinnedMessages = []
            }
        }
        updatePinBar()
    }

    private func updatePinBar() {
        let visiblePins = IMChatHistoryCutoff.removeDeleted(pinnedMessages, conversation: conversationID,
                                                            namespace: boundNamespace)
        let available = visiblePins.filter { message in
            message["pinnedSelf"] == .bool(true)
                || canSharePins && (message["pinnedShared"] == .bool(true) || message["pinned"] == .bool(true))
        }
        pinBar.display(visiblePins, unpinIDs: Set(available.map { $0["id"].text }))
        for path in table.indexPathsForVisibleRows ?? [] where items.indices.contains(path.row) {
            let item = items[path.row]
            if IMMessageCell.isPlayableVoice(item) {
                (table.cellForRow(at: path) as? IMMessageCell)?.configureVoiceMenu(messageMenu(item))
            }
        }
        if previewsPin, let id = previewMessageID,
            !pinnedMessages.contains(where: {
                $0["id"].text == id && $0["deleted"] != .bool(true) && $0["contentUnavailable"] != .bool(true)
                    && $0["forwardUnavailable"] != .bool(true)
            }) {
            previewsPin = false
            previewMessageID = nil
            previewURL = nil
            if presentedViewController is QLPreviewController {
                dismiss(animated: true)
            }
        }
    }

    private func canUnpin(_ message: IMJSON) -> Bool {
        let pin = pinnedMessages.first { $0["id"] == message["id"] } ?? (hasPinSnapshot ? .null : message)
        return pin["pinnedSelf"] == .bool(true)
            || canSharePins && (pin["pinnedShared"] == .bool(true) || pin["pinned"] == .bool(true))
    }

    private func choosePinScope(_ message: IMJSON, unpinOnly: Bool, source: UIView) {
        guard canPin(message), !pinWriting else {
            return
        }
        let pin = pinnedMessages.first { $0["id"] == message["id"] } ?? (hasPinSnapshot ? .null : message)
        let personal = pin["pinnedSelf"] == .bool(true)
        let shared = pin["pinnedShared"] == .bool(true) || pin["pinned"] == .bool(true)
        let menu = UIAlertController.make(title: IMStrings.text(unpinOnly ? "unpinMessage" : "pin"),
                                          message: nil, style: .actionSheet)
        if !unpinOnly || personal {
            menu.addAction(UIAlertAction.make(IMStrings.text(personal ? "unpinOnlyMe" : "pinOnlyMe")) { [weak self] in
                self?.changePin(message, scope: "self", remove: personal)
            })
        }
        if canSharePins && (!unpinOnly || shared) {
            menu.addAction(UIAlertAction.make(IMStrings.text(shared ? "unpinForEveryone" : "pinForEveryone")) { [weak self] in
                self?.changePin(message, scope: "shared", remove: shared)
            })
        }
        menu.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        menu.popoverPresentationController?.sourceView = source
        present(menu, animated: true)
    }

    private func changePin(_ message: IMJSON, scope: String, remove: Bool) {
        guard !pinWriting, canPin(message) else {
            return
        }
        pinWriting = true
        pinChangeGeneration += 1
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.pinWriting = false
                self.updatePinBar()
            }
            guard self.hasCurrentConversationIdentity else {
                return
            }
            let id = message["id"].text
            if self.session.demo {
                let collection = "messages:" + self.conversationID
                guard var latest = try self.session.store.list(collection, namespace: self.boundNamespace)
                    .first(where: { $0["id"].text == id && $0["deleted"] != .bool(true) })
                else {
                    throw IMSession.SessionError.invalidInstance
                }
                latest = latest.setting(scope == "self" ? "pinnedSelf" : "pinnedShared", .bool(!remove))
                if scope == "shared" {
                    latest = latest.setting("pinned", .bool(!remove))
                }
                if !remove {
                    latest = latest.setting("demoPinnedAt", .string(ISO8601DateFormatter.make().string(from: Date())))
                }
                try self.session.store.save([latest], collection: collection, namespace: self.boundNamespace)
            } else {
                _ = try await self.session.action("messages/" + id + "/pin?scope=" + scope,
                                                  method: remove ? "DELETE" : "PUT")
            }
            self.pinChangeGeneration += 1
            await self.refreshPins()
        }
    }

    private func locatePin(_ message: IMJSON) {
        guard hasCurrentConversationIdentity,
            message["contentUnavailable"] != .bool(true), message["forwardUnavailable"] != .bool(true)
        else {
            return
        }
        view.byEndEditing(true)
        if scrollToPinnedMessage(message) {
            return
        }
        let cutoff = IMChatHistoryCutoff.load(conversationID, namespace: boundNamespace)
        if !session.demo, cutoff.map({ IMChatHistoryCutoff.includes(message, after: $0) }) != false {
            perform { [weak self] in
                guard let self, self.hasCurrentConversationIdentity else {
                    return
                }
                let source = try await IMMessageListService().locate(message)
                guard self.hasCurrentConversationIdentity,
                    source.message["deleted"] != .bool(true), source.message["contentUnavailable"] != .bool(true)
                else {
                    return
                }
                self.applyMessages(self.session.cachedMessages(self.conversationID), trackNewMessages: false)
                if !self.scrollToPinnedMessage(source.message) {
                    self.showPinnedDetail(source.message)
                }
            }
        } else {
            showPinnedDetail(message)
        }
    }

    private func scrollToPinnedMessage(_ message: IMJSON) -> Bool {
        guard let row = items.firstIndex(where: { $0["id"] == message["id"] }) else {
            return false
        }
        let path = IndexPath(row: row, section: 0)
        table.byLayoutIfNeeded().byScrollToRow(path, at: .middle, animated: false)
        table.byLayoutIfNeeded()
        (table.cellForRow(at: path) as? IMMessageCell)?.emphasizeLocation()
        return true
    }

    private func showPinnedDetail(_ message: IMJSON) {
        let sheet = UIAlertController.make(title: IMStrings.text("pin"),
                                           message: IMChatPinBar.preview(message), style: .alert)
        if !message["attachmentId"].text.isEmpty || !message["attachmentURL"].text.isEmpty {
            sheet.addAction(UIAlertAction.make(IMStrings.text("attachment")) { [weak self] in
                self?.openAttachment(message, fromPin: true)
            })
        }
        sheet.addAction(UIAlertAction.make(IMStrings.text("close"), style: .cancel) {})
        present(sheet, animated: true)
    }

    @objc private func composerChanged() {
        saveDraft()
        let text = (input.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        typingUntil = text.isEmpty ? nil : .now.advanced(by: .seconds(5))
    }

    private func startLocationPolling() {
        locationPolling?.cancel()
        guard !session.demo, conversation["kind"].text == "direct" else {
            return
        }
        locationPolling = Task { [weak self] in
            while !Task.isCancelled {
                if UIApplication.shared.applicationState == .active {
                    await self?.refreshPeerLocation()
                }
                do {
                    try await Task.sleep(for: .seconds(12))
                } catch {
                    return
                }
            }
        }
    }

    private func refreshPeerLocation() async {
        guard hasCurrentConversationIdentity, view.window != nil else {
            peerLocation = nil
            updateConversationTitle()
            return
        }
        let value = try? await IMLocationService().peerLocation(conversationID: conversationID)
        guard !Task.isCancelled, hasCurrentConversationIdentity, view.window != nil else {
            return
        }
        peerLocation = value
        updateConversationTitle()
    }

    private func startActivityPolling() {
        activityPolling?.cancel()
        guard !session.demo, conversation["kind"] != .string("self") else {
            return
        }
        activityPolling = Task { [weak self] in
            while !Task.isCancelled {
                if UIApplication.shared.applicationState == .active {
                    await self?.refreshActivity()
                }
                do {
                    try await Task.sleep(for: .seconds(2))
                } catch {
                    return
                }
            }
        }
    }

    private func refreshActivity() async {
        guard hasCurrentConversationIdentity, !Task.isCancelled else {
            return
        }
        guard IMSyncCoordinator.shared.connectionStatus == .connected else {
            chatActivity = ""
            updateActivityLabel()
            return
        }
        let now = ContinuousClock.now
        let typing = input.isFirstResponder && typingUntil.map { $0 > now } == true
        let current = activeUploads > 0 ? "uploading" : typing ? "typing" : ""
        let path = "conversations/" + conversationID + "/activity"
        let renew = !current.isEmpty && activitySentAt.map { $0.duration(to: now) >= .seconds(3) } == true
        if !readOnly && (current != advertisedActivity || renew) {
            do {
                _ = try await session.action(path, method: "PUT", body: ["kind": .string(current)])
                guard hasCurrentConversationIdentity, !Task.isCancelled else {
                    return
                }
                advertisedActivity = current
                activitySentAt = now
            } catch {
                // The server lets old activity expire when a write cannot be delivered.
            }
        }
        do {
            let value = try await session.action(path, method: "GET")
            guard hasCurrentConversationIdentity, !Task.isCancelled else {
                return
            }
            chatActivity = value["kind"].text
        } catch {
            guard hasCurrentConversationIdentity, !Task.isCancelled else {
                return
            }
            chatActivity = ""
        }
        updateActivityLabel()
    }

    @objc private func updateActivityLabel() {
        let status = IMSyncCoordinator.shared.connectionStatus
        let connection = session.demo ? nil : status.titleKey
        let key = (cloudHistoryUnavailable ? "cloudUnavailable" : connection) ?? (chatActivity == "typing" ? "chatPeerTyping"
                                      : chatActivity == "uploading" ? "chatPeerUploading" : nil)
        statusNote.byText(key.map(IMStrings.text) ?? "").byHidden(key == nil)
            .byAccessibilityIdentifier(connection != nil || cloudHistoryUnavailable ? "chat.connectionStatus" : "chat.activity")
        retryConnection.byHidden(session.demo || cloudHistoryUnavailable || status != .failed)
    }

    private func showChatSettings() {
        if conversation["kind"].text == "group" {
            showGroup()
            return
        }
        guard session.namespace == boundNamespace else {
            return
        }
        let knownPeer = conversation["peer"]
        guard
            let peer = !knownPeer["id"].text.isEmpty
                ? knownPeer
                : memberProfiles.first(where: {
                    !$0["id"].text.isEmpty && $0["id"] != session.user["id"]
                })
        else {
            perform { [weak self] in
                await self?.refresh()
            }
            return
        }
        navigationController?.pushViewController(
            IMChatSettingsVC(
                user: peer, conversationID: conversationID,
                recoverDrafts: { [weak self] in
                    self?.showSavedEditingDrafts()
                }), animated: true)
    }

    private func showSavedEditingDrafts() {
        guard session.namespace == boundNamespace else {
            return
        }
        let picker = IMSavedEditingDraftsVC(conversationID: conversationID) {
            [weak self] item in
            guard let self else {
                return
            }
            let restore = { [weak self] in
                guard let self, self.session.namespace == self.boundNamespace else {
                    return
                }
                do {
                    let text = try self.session.restoreEditingDraft(
                        id: item["id"].text, conversationID: self.conversationID)
                    self.input.byText(text)
                    self.saveDraft()
                    self.navigationController?.popToViewController(self, animated: true)
                } catch {
                    IMUI.alert(self, message: error.localizedDescription)
                }
            }
            if (self.input.text ?? "").isEmpty {
                restore()
            } else {
                IMUI.confirm(
                    self.navigationController?.visibleViewController ?? self,
                    title: IMStrings.text("draftConflict"),
                    message: IMStrings.text("restoreEditingDraft"), action: restore)
            }
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    private func showGroup() {
        navigationController?.pushViewController(IMGroupVC(conversation: conversation), animated: true)
    }

    private func showMentions() {
        perform { [weak self] in
            guard let self, self.session.namespace == self.boundNamespace, !self.readOnly else {
                return
            }
            let metadata = try await IMMessageListService().conversation(self.conversationID)
            let response = try await self.session.action(
                "conversations/" + self.conversationID + "/members", method: "GET")
            guard self.session.namespace == self.boundNamespace else {
                return
            }
            self.memberProfiles = response["items"].list
            let sheet = UIAlertController.make(
                title: IMStrings.text("mention"), message: nil, style: .actionSheet)
            if metadata["ownerId"] == self.session.user["id"],
                self.featureFlags["role_admission"] == .bool(true)
            {
                sheet.addAction(
                    UIAlertAction.make(IMStrings.text("mentionAll")) { [weak self] in
                        self?.selectedMentionIDs = []
                        self?.mentionAll = true
                        self?.saveDraft()
                        self?.refreshMentionSelection()
                    })
            }
            for person in self.memberProfiles
            where person["id"] != self.session.user["id"] && person["state"].text != "tombstoned" {
                let id = person["id"].text
                let selected = self.selectedMentionIDs.contains(id)
                let title =
                    IMStrings.text(selected ? "removeMention" : "mention") + " "
                    + person.firstText("displayName", "username", "id")
                sheet.addAction(
                    UIAlertAction.make(title) { [weak self] in
                        guard let self else {
                            return
                        }
                        self.mentionAll = false
                        if selected {
                            self.selectedMentionIDs.removeAll {
                                $0 == id
                            }
                        } else {
                            self.selectedMentionIDs.append(id)
                        }
                        self.saveDraft()
                        self.refreshMentionSelection()
                    })
            }
            sheet.addAction(
                UIAlertAction.make(IMStrings.text("clearMentions")) { [weak self] in
                    self?.selectedMentionIDs = []
                    self?.mentionAll = false
                    self?.saveDraft()
                    self?.refreshMentionSelection()
                })
            sheet.addAction(
                UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {
                })
            sheet.popoverPresentationController?.sourceView = self.mentionButton
            self.present(sheet, animated: true)
        }
    }

    private func refreshMentionSelection() {
        mentionButton.byTitle(
            IMStrings.text("mention")
                + (selectedMentionIDs.isEmpty ? "" : " (" + String(selectedMentionIDs.count) + ")"))
        updateComposerNote()
    }

    private func updateComposerNote() {
        let message: String
        if let replyID {
            let quoted = items.first { $0["id"].text == replyID }?["text"].text ?? ""
            message = quoted.isEmpty ? IMStrings.text("reply") : IMStrings.text("reply") + " · " + quoted
        } else if mentionAll {
            message = IMStrings.text("mentionAll")
        } else {
            message = selectedMentionIDs.map { id in
                memberProfiles.first { $0["id"].text == id }?.firstText("displayName", "username")
                    ?? IMStrings.text("member")
            }.joined(separator: ", ")
        }
        note.byText(message).byHidden(message.isEmpty)
    }

    private func publishAnnouncement(_ source: IMJSON) {
        perform { [weak self] in
            guard let self, self.session.namespace == self.boundNamespace else {
                return
            }
            let service = IMAnnouncementService()
            let current = try await service.load(self.conversationID)
            guard self.session.namespace == self.boundNamespace else {
                return
            }
            IMUI.confirm(
                self, title: IMStrings.text("publishAnnouncement"),
                message: IMStrings.text("announcementReference") + "\n"
                    + String(source["text"].text.prefix(200))
            ) { [weak self] in
                self?.perform { [weak self] in
                    guard let self, self.session.namespace == self.boundNamespace else {
                        return
                    }
                    _ = try await service.publish(source, expectedVersion: current["version"].text)
                    await self.refresh()
                }
            }
        }
    }

    private var composerTools: [IMChatComposerPanels.Tool] {
        let tools = [
            ("photos", "composerPhotos", "photo"),
            ("camera", "composerCamera", "camera"),
            ("call", "composerVideoCall", "video"),
            ("location", "composerLocation", "mappin.and.ellipse"),
            ("transfer", "composerTransfer", "arrow.left.arrow.right"),
            ("saved", "saved", "bookmark"),
            ("card", "composerContactCard", "person.crop.rectangle"),
            ("file", "file", "doc"),
            ("video", "composerLibraryVideo", "film"),
        ]
        return tools.map {
            return .init(id: $0.0, title: IMStrings.text($0.1), icon: $0.2)
        }
    }

    private func openComposerTool(_ id: String) {
        guard hasCurrentConversationIdentity, !readOnly, !replacingDraft else {
            return
        }
        if id == "transfer" || id == "call" {
            let key = id == "transfer" ? "composerTransferComingSoon" : "composerCallUnavailable"
            JobsToast.show(text: IMStrings.text(key), in: view.window,
                           config: JobsToast.Config().byDuration(1.6).byBackgroundColor(IMUI.greenFill))
            return
        }
        setComposerPanel(nil, animated: false)
        switch id {
        /// Import a photo or a video through the system photo picker.
        case "photos", "video":
            let config = PHPickerConfiguration.make(filter: id == "video" ? .videos : .images)
                .byPreferredAssetRepresentationMode(.compatible)
            let photo = PHPickerViewController.make(configuration: config).byDelegate(self)
            present(photo, animated: true)
        /// Capture a photo with the shared camera permission and picker flow.
        case "camera":
            captureComposerPhoto()
        /// Open the scoped system document picker.
        case "file":
            present(UIDocumentPickerViewController.makeImporting(delegate: self), animated: true)
        /// Share one location after the sender confirms.
        case "location":
            shareComposerLocation()
        /// Revalidate a favorite before forwarding it.
        case "saved":
            pickComposerFavorite()
        /// Share the sender's name and searchable username.
        case "card":
            let user = session.displayedUser
            let username = user["username"].text
            guard !username.isEmpty else {
                return
            }
            let card = user.firstText("displayName", "username") + "\n@" + username
            confirmComposerShare(card, title: IMStrings.text("composerContactCard"))
        /// Unknown identifiers do not invoke an action.
        default:
            return
        }
    }

    private func captureComposerPhoto() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            IMUI.alert(self, message: IMStrings.text("avatarCameraUnavailable"))
            return
        }
        MediaPickerService.pickFromCamera(from: self) { [weak self] image in
            guard let self, self.hasCurrentConversationIdentity, let bytes = image.jpegData(compressionQuality: 0.88) else {
                return
            }
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
            do {
                try bytes.write(to: file, options: .atomic)
                self.sendFile(file, type: "image", deleteSource: true)
            } catch {
                IMUI.alert(self, message: error.localizedDescription)
            }
        }
    }

    private func shareComposerLocation() {
        guard composerLocationTask == nil else {
            return
        }
        composerLocationTask = Task { [weak self] in
            do {
                let location = try await IMLocationService().oneTimeMapLink()
                guard !Task.isCancelled, let self else {
                    return
                }
                self.composerLocationTask = nil
                guard self.canPresentComposerLocation else {
                    return
                }
                self.confirmComposerShare(location.absoluteString, title: IMStrings.text("composerLocation"))
            } catch {
                guard !Task.isCancelled, let self else {
                    return
                }
                self.composerLocationTask = nil
                if self.canPresentComposerLocation {
                    IMUI.alert(self, message: error.localizedDescription)
                }
            }
        }
    }

    private var canPresentComposerLocation: Bool {
        return hasCurrentConversationIdentity && !readOnly && !replacingDraft
            && navigationController?.topViewController === self && viewIfLoaded?.window != nil
            && presentedViewController == nil && UIApplication.shared.applicationState == .active
    }

    @objc private func cancelComposerLocation() {
        composerLocationTask?.cancel()
        composerLocationTask = nil
    }

    private func confirmComposerShare(_ text: String, title: String) {
        let alert = UIAlertController.make(title: title, message: text, style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("send")) { [weak self] in
            self?.perform { [weak self] in
                guard let self, self.hasCurrentConversationIdentity, !self.readOnly else {
                    return
                }
                try await self.session.send(text, conversation: self.conversationID)
                await self.refresh()
                self.scrollToLatest()
            }
        })
        IMUI.presentDialog(alert, on: self)
    }

    private func pickComposerFavorite() {
        let page = IMListVC(kind: .saved, pickSaved: { [weak self] source in
            guard let self, self.hasCurrentConversationIdentity else {
                return
            }
            self.navigationController?.popViewController(animated: false)
            IMUI.confirm(self, title: IMStrings.text("forward"), message: source["text"].text) { [weak self] in
                self?.perform { [weak self] in
                    guard let self, self.hasCurrentConversationIdentity, !self.readOnly else {
                        return
                    }
                    if self.session.demo {
                        try await self.session.send(source["text"].text, conversation: self.conversationID)
                    } else {
                        let service = IMForwardService()
                        let prepared = try await service.prepare(source)
                        try await service.send(prepared, to: self.conversationID)
                    }
                    await self.refresh()
                    self.scrollToLatest()
                }
            }
        })
        navigationController?.pushViewController(page.byHidesBottomBarWhenPushed(true), animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else {
            return
        }
        sendFile(url, type: "file")
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider else {
            return
        }
        let type = provider.registeredTypeIdentifiers.first ?? UTType.data.identifier
        Task {
            @MainActor [weak self] in
            do {
                let copy: URL = try await withCheckedThrowingContinuation {
                    continuation in
                    provider.loadFileRepresentation(forTypeIdentifier: type) {
                        url, error in
                        guard let url else {
                            continuation.resume(throwing: error ?? CocoaError(.fileReadUnknown))
                            return
                        }
                        let copy = FileManager.default.temporaryDirectory.appendingPathComponent(
                            UUID().uuidString + "-" + url.lastPathComponent)
                        do {
                            try FileManager.default.copyItem(at: url, to: copy)
                            continuation.resume(returning: copy)
                        } catch {
                            continuation.resume(throwing: error)
                        }
                    }
                }
                guard let self, self.hasCurrentConversationIdentity else {
                    try? FileManager.default.removeItem(at: copy)
                    return
                }
                self.sendFile(copy, type: UTType(type)?.conforms(to: .movie) == true ? "video" : "image", deleteSource: true)
            } catch {
                guard let self else {
                    return
                }
                IMUI.alert(self, message: error.localizedDescription)
            }
        }
    }

    private func sendFile(_ url: URL, type: String, deleteSource: Bool = false) {
        perform { [weak self] in
            defer {
                if deleteSource {
                    try? FileManager.default.removeItem(at: url)
                }
            }
            guard let self, self.hasCurrentConversationIdentity else {
                return
            }
            let admission = try self.session.admissionSnapshot(self.conversationID)
            let mentioned = self.selectedMentionIDs
            let all = self.mentionAll
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
            let limit = type == "image" ? 20 * 1024 * 1024 : 64 * 1024 * 1024
            guard values.isRegularFile == true, let size = values.fileSize, size > 0, size <= limit else {
                throw IMAPIError(
                    status: 413, code: "MEDIA_LIMIT", message: "Image ≤ 20 MiB · File ≤ 64 MiB")
            }
            guard !self.readOnly else {
                throw IMAPIError(
                    status: 403, code: "CONVERSATION_READ_ONLY", message: IMStrings.text("readOnly"))
            }
            let mime =
                UTType(filenameExtension: url.pathExtension)?.preferredMIMEType
                ?? "application/octet-stream"
            let attachment: IMJSON
            if self.session.demo {
                let id = UUID().uuidString
                attachment = .object(["id": .string(id), "name": .string(url.lastPathComponent)])
                let destination = self.mediaPath(id: id, filename: url.lastPathComponent)
                try FileManager.default.copyItem(at: url, to: destination)
            } else {
                _ = try await self.session.verifyRestoreEpoch()
                guard self.hasCurrentConversationIdentity else {
                    return
                }
                self.activeUploads += 1
                defer {
                    self.activeUploads -= 1
                }
                attachment = try await self.session.authorized {
                    api, token in
                    return try await api.upload(url, mimeType: mime, token: token)
                }
            }
            guard self.hasCurrentConversationIdentity else {
                return
            }
            try await self.session.send(
                url.lastPathComponent, conversation: self.conversationID, type: type,
                attachment: attachment["id"].text, admission: admission,
                mentionedUserIDs: mentioned, mentionAll: all,
                didEnqueue: { [weak self] in
                    guard let self, self.hasCurrentConversationIdentity,
                        self.selectedMentionIDs == mentioned, self.mentionAll == all
                    else {
                        return
                    }
                    self.selectedMentionIDs = []
                    self.mentionAll = false
                    self.saveDraft()
                })
            await self.refresh()
            if type == "audio" {
                self.scrollToLatest()
            }
        }
    }

    private func mediaPath(id: String, filename: String) -> URL {
        let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(boundNamespace.key)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent(
            id + "-" + URL(fileURLWithPath: filename).lastPathComponent)
    }

    private func openAttachment(_ item: IMJSON, fromPin: Bool = false) {
        perform { [weak self] in
            guard let self else {
                return
            }
            let file: URL
            if self.session.demo {
                file = self.mediaPath(id: item["attachmentId"].text, filename: item["text"].text)
            } else {
                file = try await IMMediaCache.file(item, namespace: self.boundNamespace)
            }
            guard self.session.namespace == self.boundNamespace else {
                return
            }
            self.previewMessageID = item["id"].text
            self.previewsPin = fromPin
            self.previewURL = file
            let controller = QLPreviewController.make(dataSource: self)
            self.present(controller, animated: true)
        }
    }

    private func showVoiceState(_ state: JobsVoicePlayback.State?) {
        if let state {
            listenedFractions[state.id] = min(1, max(0, state.elapsed / max(state.duration, 0.001)))
        }
        let item = items.first { $0["id"].text == state?.id }
        let sender = item?["senderId"] == session.user["id"] ? session.user : memberProfiles.first {
            $0["id"] == item?["senderId"]
        }
        let title = sender?.firstText("displayName", "username") ?? ""
        voiceBar.show(state, title: title.isEmpty ? IMStrings.text("audio") : title)
        for cell in table.visibleCells {
            (cell as? IMMessageCell)?.showVoiceState(state)
        }
    }

    private func stopVoice() {
        voiceRequest = UUID()
        voiceLoading?.cancel()
        voiceLoading = nil
        pendingVoiceID = nil
        voicePlayback.stop()
    }

    private func toggleVoice(_ item: IMJSON, seekTo fraction: Double? = nil) {
        guard hasCurrentConversationIdentity, recordingHold == nil, IMMessageCell.isPlayableVoice(item) else {
            return
        }
        let messageID = item["id"].text
        if voicePlayback.state?.id == messageID {
            if let fraction {
                voicePlayback.seek(to: fraction)
            } else {
                voicePlayback.toggle()
            }
            return
        }
        if pendingVoiceID == messageID, fraction == nil {
            stopVoice()
            return
        }
        stopVoice()
        let request = voiceRequest
        pendingVoiceID = messageID
        voiceLoading = Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                if self.voiceRequest == request {
                    self.pendingVoiceID = nil
                    self.voiceLoading = nil
                }
            }
            do {
                let file: URL
                if self.session.demo {
                    file = self.mediaPath(id: item["attachmentId"].text, filename: item["text"].text)
                } else {
                    file = try await IMMediaCache.file(item, namespace: self.boundNamespace)
                }
                guard !Task.isCancelled, self.voiceRequest == request, self.hasCurrentConversationIdentity,
                      self.view.window != nil, UIApplication.shared.applicationState == .active,
                      self.items.contains(where: {
                          $0["id"].text == messageID && $0["attachmentId"] == item["attachmentId"]
                          && IMMessageCell.isPlayableVoice($0)
                      }) else {
                    return
                }
                if let row = self.items.firstIndex(where: { $0["id"].text == messageID }) {
                    let path = IndexPath(row: row, section: 0)
                    (self.table.cellForRow(at: path) as? IMMessageCell)?.loadVoiceWaveform(from: file, for: messageID)
                }
                try await self.voicePlayback.play(file, id: messageID, from: fraction ?? 0)
            } catch {
                if !(error is CancellationError), !Task.isCancelled,
                   self.voiceRequest == request, self.hasCurrentConversationIdentity {
                    IMUI.alert(self, message: error.localizedDescription)
                }
            }
        }
    }

    private func handleRecordPress(_ gesture: UILongPressGestureRecognizer) {
        switch gesture.state {
        /// Start sampling only after the recognizer has entered its held state.
        case .began:
            beginRecordingHold()
        /// Lifting the finger ends the sample.
        case .ended:
            finishRecording(send: true)
        /// System cancellation and interruption discard the sample.
        case .cancelled, .failed:
            finishRecording(send: false)
        /// Moving the held finger leaves sampling active.
        default:
            break
        }
    }

    private func beginRecordingHold() {
        guard voiceInput, hasCurrentConversationIdentity, !readOnly, !replacingDraft, recordingHold == nil else {
            return
        }
        setComposerPanel(nil)
        let hold = UUID()
        recordingHold = hold
        Task { [weak self] in
            let allowed: Bool
            if #available(iOS 17.0, *) {
                allowed = await AVAudioApplication.requestRecordPermission()
            } else {
                allowed = await withCheckedContinuation { continuation in
                    AVAudioSession.sharedInstance().requestRecordPermission { @Sendable granted in
                        continuation.resume(returning: granted)
                    }
                }
            }
            guard let self, self.recordingHold == hold else {
                return
            }
            guard self.canStartVoiceSample else {
                self.finishRecording(send: false)
                return
            }
            guard allowed else {
                self.finishRecording(send: false)
                IMUI.alert(self, message: IMStrings.text("voicePermission"))
                return
            }
            do {
                self.stopVoice()
                try await JobsVoicePlayback.activateRecording(hold)
                guard self.recordingHold == hold else {
                    JobsVoicePlayback.deactivateRecording(hold)
                    return
                }
                guard self.canStartVoiceSample else {
                    self.finishRecording(send: false)
                    return
                }
                let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
                self.recordURL = file
                try await JobsVoicePlayback.startRecording(hold, to: file) { url in
                    return try AVAudioRecorder.make(url: url)
                }
                if self.recordingHold == hold {
                    self.recordingSampleStarted = true
                    self.voiceHold.byTitle(IMStrings.text("composerReleaseToSend"))
                }
            } catch {
                guard self.recordingHold == hold else {
                    return
                }
                self.finishRecording(send: false)
                if !(error is CancellationError), self.canStartVoiceSample {
                    IMUI.alert(self, message: error.localizedDescription)
                }
            }
        }
    }

    private var canStartVoiceSample: Bool {
        return hasCurrentConversationIdentity && voiceInput && !readOnly && !replacingDraft
            && viewIfLoaded?.window != nil && navigationController?.topViewController === self
            && UIApplication.shared.applicationState == .active
    }

    private func finishRecording(send: Bool) {
        let hold = recordingHold
        recordingHold = nil
        let requestedSample = send && recordingSampleStarted
        recordingSampleStarted = false
        voiceHold.byTitle(IMStrings.text("composerHoldToTalk"))
        let url = recordURL
        recordURL = nil
        guard let hold else {
            return
        }
        JobsVoicePlayback.finishRecording(hold) { [weak self] duration in
            guard let url else {
                return
            }
            if let self, requestedSample, duration >= 0.12, self.hasCurrentConversationIdentity,
               !self.readOnly, !self.replacingDraft {
                self.sendFile(url, type: "audio", deleteSource: true)
            } else {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
        previewURL == nil ? 0 : 1
    }

    func previewController(_ controller: QLPreviewController, previewItemAt index: Int)
        -> QLPreviewItem
    {
        previewURL! as NSURL
    }
}
