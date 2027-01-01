//
//  IMChatVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import PhotosUI
import QuickLook
import AVFoundation
import UniformTypeIdentifiers
import SnapKit               // 自动布局约束
import GKNavigationBarSwift  // 自定义导航栏与页面转场
import JobsToast             // 短时提示
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftTools        // 通用应用工具
import JobsIMTransport       // 即时通讯请求与实例信任
import JobsVoicePlayback     // 语音播放与波形
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMChatVC: IMBaseVC,
                      UITableViewDataSource,
                      UITableViewDelegate,
                      UITextViewDelegate,
                      UIDocumentPickerDelegate,
                      PHPickerViewControllerDelegate,
                      QLPreviewControllerDataSource {

    private static let mentionEveryoneID = "jobsim-mention-all"
    private static let composerRadius: CGFloat = 14
    private static let composerPanelHeight: CGFloat = 252

    override var usesConversationAppearance: Bool {
        return true
    }

    override var hidesNavigationSeparator: Bool {
        return true
    }

    private var conversation: IMJSON
    private var focusMessageID: String?
    private static let historyPage = 120
    private let usesWindow = !ProcessInfo.processInfo.arguments.contains("--im-full-history")
    private let usesRowUpdates = !ProcessInfo.processInfo.arguments.contains("--im-full-reload")
    private var historySize = IMChatVC.historyPage
    private var requestedHistory: Int? {
        return usesWindow && selectedMessageIDs == nil ? historySize : nil
    }

    private var preservingID: String? {
        if let focusMessageID {
            return focusMessageID
        }
        guard !items.isEmpty,
              !needsInitialViewport,
              isViewLoaded else {
            return nil
        }
        if !isAtLatest || table.isTracking || table.isDecelerating {
            return readingAnchors().first?.0
        }
        return nil
    }
    private var items: [IMJSON] = []
    #if DEBUG
        private(set) var historyCellBindings = 0
    #endif
    private var selectedMessageIDs: Set<String>?
    private var normalLeftItem: UIBarButtonItem?
    private var isForwardingSelection = false
    private var dayMarkers: [Int: Date] = [:]
    private var timelineTimeZone: TimeZone?
    private var needsInitialViewport = true
    private var listenedFractions: [String: Double] = [:]
    private var confirmedPeerReadIDs = Set<String>()
    private var latestNoticeIDs = Set<String>()
    private var applyingMessages = false
    private weak var activeRecallMenu: UIContextMenuConfiguration?
    private var recallMenuUpdates: Task<Void, Never>?
    // The original text stays in this authorized chat view until the user chooses to edit it.
    private var recalledText: [String: String] = [:]
    private var polling: Task<Void, Never>?
    private var activityPolling: Task<Void, Never>?
    private var locationPolling: Task<Void, Never>?
    private var peerLocation: String?
    private var peerOnline: Bool?
    private var typingUntil: ContinuousClock.Instant?
    private var activeUploads = 0
    private var lastDraft: IMJSON?
    private struct AttachmentDraft {

        let requestID: String
        let mentions: [String]
        let all: Bool
        let draft: IMJSON?
    }
    private var leftConversation = false
    private var deferredFiles: [String: () -> Void] = [:]
    private var deferredCleanup: [String: URL] = [:]
    private var advertisedActivity = ""
    private var activitySentAt: ContinuousClock.Instant?
    private var cloudHistoryUnavailable = false {
        didSet {
            if cloudHistoryUnavailable {
                submittedComposerIDs.removeAll()
                localComposerShares.removeAll()
                clearDeferredFiles()
                privateHistoryRequest = nil
                freshPrivateHistory = []
            }
        }
    }
    private var freshPrivateHistory: [IMJSON] = []
    private var privateHistoryRequest: UUID?
    private var chatActivity = ""
    private var pinnedMessages: [IMJSON] = []
    private var pinChangeGeneration = 0
    private var pinWriting = false
    private var hasPinSnapshot = false
    private var previewsPin = false
    private let parking = IMChatParkingGesture()
    var parkableRoom: IMJSON? {
        guard hasCurrentConversationIdentity,
              !readOnly,
              !cloudHistoryUnavailable,
              selectedMessageIDs == nil,
              recordingHold == nil,
              !isForwardingSelection,
              presentedViewController == nil,
              ["direct",
               "group"].contains(conversation["kind"].text) else {
            return nil
        }
        return conversation
    }
    private var observationTask: Task<Void, Never>?
    private var replyID: String?
    private var replyReference = IMJSON.null
    private var selectedMentionIDs: [String] = []
    private var inlineMentions: [IMChatMentionDraft.Occurrence] = []
    private var inlineMentionText = ""
    private var pendingInlineEdit: (text: String, occurrences: [IMChatMentionDraft.Occurrence])?
    private var mentionRoster: [IMJSON]?
    private var mentionRosterTask: Task<Void, Never>?
    private var visibleMentionSuggestions: [IMJSON] = []
    private var mentionSuggestionsHeight: Constraint?
    private var mentionAll = false
    private var featureFlags: IMJSON = .null {
        didSet {
            if isViewLoaded,
               oldValue["video_calls"] != featureFlags["video_calls"]
                || oldValue["audio_calls"] != featureFlags["audio_calls"] {
                composerPanel.prepareTools(composerTools)
            }
        }
    }
    private var capabilitiesPolling: Task<Void, Never>?
    private var presencePolling: Task<Void, Never>?
    private var memberProfiles: [IMJSON] = []
    private var previewMessageID: String?
    private var previewURL: URL?
    private var submittingText = false
    private var submittedComposerIDs = Set<String>()
    private var localComposerShares: [String: IMJSON] = [:]
    private var preparingComposerShares = Set<String>()
    private var readOnly = false {
        didSet {
            if oldValue != readOnly,
               isViewLoaded {
                composerPanel.prepareTools(composerTools)
            }
        }
    }
    private var nextAdmissionCheck: ContinuousClock.Instant?
    private var activeComposerPanel: IMChatComposerPanels.Kind?
    private var composerPanelRevealHeight: Constraint?
    private var voiceInput = false
    private var recording = IMChatRecordingHold()
    private var recordingHold: UUID? {
        return recording.id
    }
    private var recordingAmplitudes: [CGFloat] = []
    private lazy var recordingFeedback = UIImpactFeedbackGenerator(style: .light)
    private var composerLocationTask: Task<Void, Never>?
    private var emojiInsertion: NSRange?
    private var replacingDraft = false {
        didSet {
            if isViewLoaded,
               replacingDraft != oldValue {
                updateSendButton()
            }
        }
    }
    private lazy var dismissKeyboardTap = UITapGestureRecognizer.byConfig { [weak self] (gesture: UITapGestureRecognizer) in
        guard let self,
              !self.compose.bounds.contains(gesture.location(in: self.compose)),
              !self.composerPanelClip.bounds.contains(gesture.location(in: self.composerPanelClip)) else {
            return
        }
        self.setComposerPanel(nil)
        var touched = self.view.hitTest(gesture.location(in: self.view),
                                        with: nil)
        while let current = touched {
            // Moving the keyboard before a button's touch-up can cancel its action.
            if current is UIControl {
                return
            }
            touched = current.superview
        }
        self.view.byEndEditing(true)
    }
        .byCancelsTouchesInView(false)
    private var voiceLoading: Task<Void, Never>?
    private var voiceWaveformPreparation: Task<Void, Never>?
    private var preparingVoiceID: String?
    private var attemptedVoiceWaveforms: Set<String> = []
    private var recordedVoiceDurations: [String: TimeInterval] = [:]
    private var pendingVoiceID: String?
    private var voiceRequest = UUID()
    private let boundNamespace: IMNamespace
    private let boundFamily: String?
    private lazy var videoUploads = IMChatVideoUploads(namespace: boundNamespace,
                                                       family: boundFamily,
                                                       conversation: conversationID,
                                                       canSend: { [weak self] in
                                                           self?.canSendFromComposer == true
                                                       },
                                                       projectionChanged: { [weak self] in
                                                           self?.localVideoProjectionChanged()
                                                       },
                                                       progressChanged: { [weak self] id in
                                                           self?.updateVideoProgress(id)
                                                       })
    private lazy var table = UITableView.make()
        .byEmptyAutoDisabled(true)
        .byRegisterCellOnID(CellCls: IMMessageCell.self,
                            ID: "message")
        .byDataSource(self)
        .byDelegate(self)
        .byRowHeight(UITableView.automaticDimension)
        .byEstimatedRowHeight(76)
        .bySeparatorStyle(.none)
        .byBackgroundColor(JobsCor.clear)
        .byKeyboardDismissMode(.interactive)
    private lazy var input: IMChatComposerTextView = {
        let input = IMChatComposerTextView { [weak self] in
            return self?.confirmLatestRecall() == true
        }
        input.setContentCompressionResistancePriority(.defaultLow,
                                                      for: .horizontal)
        return input.byBackgroundColor(JobsCor.clear)
            .byTextColor(IMUI.foreground)
            .byTextAlignment(.natural)
            .byAccessibilityLabel(IMStrings.text("typeMessage"))
            .byAccessibilityIdentifier("chat.input")
    }()
    private lazy var inputCapsule = UIView.jobsMake { view in
        view.byBackgroundColor(IMUI.composerFill)
            .byBorderWidth(1)
            .byCornerRadius(Self.composerRadius)
    }
    private lazy var compose = UIView.jobsMake { view in
        view.byBackgroundColor(IMUI.conversationCanvas)
    }
    private lazy var composerRow = UIView()
    private lazy var mentionSuggestions = UIScrollView().byHidden(true)
        .byAccessibilityIdentifier("chat.mentionSuggestions")
    private lazy var mentionSuggestionStack = IMUI.stack(spacing: 2)
    private lazy var composerPanelClip = UIView.jobsMake { view in
        view.byClipsToBounds(true)
            .byUserInteractionEnabled(false)
        view.accessibilityElementsHidden = true
    }
    private lazy var composerPanel = IMChatComposerPanels.make(namespace: boundNamespace)
        .byOnEmoji { [weak self] emoji in
            self?.insertEmoji(emoji)
        }
        .byOnTool { [weak self] id in
            self?.openComposerTool(id)
        }
    private lazy var attachmentButton: UIButton = composerIcon("plus.circle",
                                                               key: "attach",
                                                               id: "chat.composerTools") { [weak self] in
        self?.toggleComposerPanel(.tools)
    }
    private lazy var sendButton: UIButton = {
        let title = IMStrings.text("send")
        let button = IMUI.button(title,
                                 primary: true) { [weak self] in
            self?.sendText()
        }
        button.byBackgroundColor(IMUI.sendFill)
            .byCornerRadius(Self.composerRadius)
            .byContentInsets(.init(top: 4,
                                   leading: 12,
                                   bottom: 4,
                                   trailing: 12))
            .byAccessibilityLabel(title)
            .byAccessibilityIdentifier("chat.send")
            .byHidden(true)
        button.titleLabel?.byAdjustsFontSizeToFitWidth(true)
            .byMinimumScaleFactor(0.75)
        button.snp.makeConstraints { make in
            make.width.equalTo(88)
            make.height.greaterThanOrEqualTo(44)
        }
        return button
    }()
    private lazy var emojiButton = composerIcon("face.smiling",
                                                key: "composerEmoji",
                                                id: "chat.composerEmoji") { [weak self] in
        self?.toggleComposerPanel(.emoji)
    }
    private lazy var voiceSwitch = composerIcon("waveform.circle",
                                                key: "composerVoiceInput",
                                                id: "chat.composerMode") { [weak self] in
        guard let self else {
            return
        }
        self.setVoiceInput(!self.voiceInput,
                           bringKeyboard: self.voiceInput)
    }
    private lazy var voiceHold: UIButton = {
        let recordPress = UILongPressGestureRecognizer.byConfig { [weak self] (gesture: UILongPressGestureRecognizer) in
            self?.handleRecordPress(gesture)
        }
        return IMUI.button(IMStrings.text("composerHoldToTalk")) {}
            .byAccessibilityIdentifier("chat.composerHold")
            .byHidden(true)
            .jobs_addGestureRetView(recordPress)
    }()
    private lazy var recordingTime = IMUI.label("",
                                                style: .headline,
                                                color: JobsCor.white)
        .byNumberOfLines(1)
        .byAccessibilityIdentifier("chat.recordingTime")
    private lazy var recordingWaveform = JobsVoiceWaveformView(frame: .zero)
        .byAccessibilityIdentifier("chat.recordingWaveform")
    private lazy var recordingHUD = UIView.jobsMake { view in
        view.byBackgroundColor(IMUI.greenFill)
            .byCornerRadius(16)
            .byUserInteractionEnabled(false)
            .byAccessibilityIdentifier("chat.recordingHUD")
            .byHidden(true)
    }
    private lazy var note = IMUI.label("",
                                       style: .caption1,
                                       color: IMUI.green)
        .byNumberOfLines(1)
        .byHidden(true)
    private lazy var statusNote = IMUI.label("",
                                             style: .caption1,
                                             color: IMUI.secondary)
        .byTextAlignment(.center)
        .byAccessibilityIdentifier("chat.activity")
        .byNumberOfLines(0)
        .byHidden(true)
    private var pendingRead: IMJSON?
    private lazy var retryRead: UIButton = IMUI.button(IMStrings.text("retryChatRead")) { [weak self] in
        guard let self,
              let original = self.pendingRead,
              self.hasCurrentConversationIdentity,
              self.session.activeConversation == self.conversationID,
              self.conversation["membershipGeneration"] == original["body"]["membershipGeneration"] else {
            return
        }
        self.retryRead.isEnabled = false
        self.perform { [weak self] in
            guard let self,
                  self.hasCurrentConversationIdentity else {
                return
            }
            defer {
                self.retryRead.isEnabled = true
            }
            let service = IMPersonalStateService(session: self.session)
            _ = try await service.resume(original,
                                         retry: true)
            try service.requireCurrent()
            self.pendingRead = nil
            self.retryRead.byHidden(true)
            await self.session.synchronizeAuthoritatively()
            self.observeVisibleRows()
        }
    }.byTitleFont(IMUI.font(.caption1))
        .byAccessibilityIdentifier("chat.retryRead")
        .byHidden(true)
    private lazy var retryConnection = IMUI.button(IMStrings.text("messagesConnectionRetry")) {
        IMSyncCoordinator.shared.retryConnection()
    }.byTitleFont(IMUI.font(.caption1))
        .byAccessibilityIdentifier("chat.retryConnection")
        .byHidden(true)
    private lazy var pinBar = IMChatPinBar(frame: .zero)
        .byMakeConstraints { make in
            make.height.equalTo(58)
                .priority(999)
        }
        .byLocate { [weak self] message in
            self?.locatePin(message)
        }
        .byChooseUnpin { [weak self] message, source in
            self?.choosePinScope(message,
                                 unpinOnly: true,
                                 source: source)
        }
    private lazy var groupInvitationNotices = IMUI.label("",
                                                         style: .caption1,
                                                         color: IMUI.secondary)
        .byTextAlignment(.center)
        .byNumberOfLines(4)
        .byHidden(true)
    private lazy var voiceBar = JobsVoicePlaybackBar(frame: .zero)
        .byColors(panel: IMUI.panel,
                  primary: IMUI.foreground,
                  secondary: IMUI.secondary,
                  accent: IMUI.green)
        .byPlayLabel(IMStrings.text("voicePlay"))
        .byPauseLabel(IMStrings.text("voicePause"))
        .byRateLabel(IMStrings.text("voiceRate"))
        .byCloseLabel(IMStrings.text("close"))
        .byOnToggle { [weak self] in
            self?.voicePlayback.toggle()
        }
        .byOnChangeRate { [weak self] in
            self?.voicePlayback.cycleRate()
        }
        .byOnClose { [weak self] in
            self?.stopVoice()
        }
        .byMakeConstraints { make in
            make.height.greaterThanOrEqualTo(52).priority(999)
        }
    private lazy var voicePlayback = JobsVoicePlayback().byOnChange { [weak self] state in
        self?.showVoiceState(state)
    }
    private lazy var titleText = IMUI.label("",
                                            style: .headline,
                                            color: IMUI.foreground)
        .byNumberOfLines(1)
        .byTextAlignment(.center)
    private lazy var locationText = IMUI.label("",
                                               style: .caption2,
                                               color: IMUI.secondary)
        .byNumberOfLines(1)
    private lazy var titlePresence = IMUI.label("",
                                                style: .caption2)
        .byNumberOfLines(1)
        .byHidden(true)
        .byAccessibilityIdentifier("chat.peerPresence")
    private lazy var titleLocation = UIStackView.jobsMake { row in
        let marker = UIView.jobsMake { _ in }
        UIView.jobsMake {
            $0.byBackgroundColor(IMUI.secondary)
                .byCornerRadius(1)
        }
            .byAddTo(marker) { make in
                make.centerX.bottom.equalToSuperview()
                make.width.equalTo(2)
                make.height.equalTo(7)
            }
        UIView.jobsMake {
            $0.byBackgroundColor(.systemRed)
                .byCornerRadius(4)
        }
            .byAddTo(marker) { make in
                make.top.centerX.equalToSuperview()
                make.width.height.equalTo(8)
            }
        row.byAxis(.horizontal)
            .byAlignment(.center)
            .bySpacing(4)
            .byAddArrangedSubviews([marker,
                                    locationText])
        marker.snp.makeConstraints { make in
            make.width.equalTo(9)
            make.height.equalTo(13)
        }
    }
        .byHidden(true)
    private lazy var conversationTitle: UIStackView = UIStackView.jobsMake { column in
        let subtitle = UIStackView.jobsMake { row in
            row.byAxis(.horizontal)
                .byAlignment(.center)
                .bySpacing(7)
                .byAddArrangedSubviews([titlePresence,
                                        titleLocation])
        }
        let titleHold = UILongPressGestureRecognizer.byConfig { [weak self] (gesture: UILongPressGestureRecognizer) in
            guard gesture.state == .began else {
                return
            }
            self?.showChatMenu()
        }
        let settingsAction = UIAccessibilityCustomAction(name: IMStrings.text("chatSettings")) { [weak self] _ in
            guard let self else {
                return false
            }
            self.showChatMenu()
            return true
        }
        gk_navTitleView = column.byAxis(.vertical)
            .byAlignment(.center)
            .bySpacing(2)
            .byAddArrangedSubviews([titleText,
                                    subtitle])
            .byAccessibilityIdentifier("chat.title")
            .byUserInteractionEnabled(true)
            .jobs_addGestureRetView(titleHold)
            .byIsAccessibilityElement(true)
            .byAccessibilityTraits(.header)
            .byAccessibilityCustomActions([settingsAction])
    }
    private lazy var latestNotice = UIButton.sys().byHidden(true)
        .byAccessibilityIdentifier("chat.latestNotice")
        .onTap { [weak self] _ in
            guard let self,
                  self.hasCurrentConversationIdentity else {
                return
            }
            self.scrollToLatest()
            self.observeVisibleRows()
        }
    private var conversationID: String {
        conversation["id"].text
    }
    private lazy var cancelMessageSelectionItem = UIBarButtonItem.make(title: IMStrings.text("cancel"))
        .onTap { [weak self] _ in
            self?.setMessageSelection(nil)
        }
    private lazy var forwardSelectionItem = UIBarButtonItem.make(title: IMStrings.text("forward"))
        .onTap { [weak self] _ in
            self?.chooseForwardMode()
        }
    private lazy var groupSettingsItem: UIBarButtonItem = {
        let button = UIButton.sys().byImage(UIImage(systemName: "gearshape"))
            .byTintColor(IMUI.foreground)
            .byAccessibilityLabel(IMStrings.text("chatSettings"))
            .byAccessibilityIdentifier("group.settings.open")
            .onTap { [weak self] _ in
                self?.showChatSettings()
            }
        button.snp.makeConstraints { make in
            make.size.equalTo(44)
        }
        return UIBarButtonItem.make(customView: button)
    }()
    private var localSearchResult: IMJSON?
    private var hasCurrentConversationIdentity: Bool {
        return session.namespace == boundNamespace && session.currentCredentialPair?.familyID == boundFamily
    }

    private var canEditComposerDraft: Bool {
        return hasCurrentConversationIdentity && !replacingDraft
    }

    private var canSendFromComposer: Bool {
        return canEditComposerDraft && !readOnly
    }

    init(
        conversation: IMJSON,
        focusMessageID: String? = nil
    ) {
        self.conversation = conversation
        self.focusMessageID = focusMessageID
        boundNamespace = IMSession.shared.namespace
        boundFamily = IMSession.shared.currentCredentialPair?.familyID
        readOnly = conversation["readOnly"] == .bool(true)
        super.init(nibName: nil,
                   bundle: nil)
        if #unavailable(iOS 18) {
            hidesBottomBarWhenPushed = true
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = Self.displayTitle(conversation: conversation,
                                        members: conversation["members"].list,
                                        currentUserID: session.user["id"].text)
        super.viewDidLoad()
        normalLeftItem = gk_navLeftBarButtonItem
        if conversation["kind"].text == "group" {
            gk_navRightBarButtonItem = groupSettingsItem
        }
        updateConversationTitle()
        assemble()
        onNotification(IMOwnProfilePresentation.didChange,
                       queue: .main) { [weak self] _ in
            self?.ownProfileChanged()
        }
        onNotification(IMSyncCoordinator.connectionStatusDidChange.rawValue,
                       queue: .main) { [weak self] _ in
            self?.updateActivityLabel()
            self?.voiceConnectionChanged()
        }
        let draft = (try? session.store.list("drafts",
                                             namespace: boundNamespace))?.first {
                                                 $0["id"].text == conversationID
                                             }
        lastDraft = draft
        let draftText = draft?["text"].text ?? ""
        input.byText(draftText)
        let storedInlineTokens = draft?["inlineMentionTokens"].fields.mapValues(\.text) ?? [:]
        let storedOccurrences = draft?["inlineMentions"].list ?? []
        let restoredMentions = storedOccurrences.compactMap { row -> IMChatMentionDraft.Occurrence? in
            guard let location = Int(row["location"].text) else {
                return nil
            }
            return .init(userID: row["userId"].text,
                         token: row["token"].text,
                         location: location)
        }
        let legacyMentions = storedInlineTokens.compactMap { userID, token in
            IMChatMentionDraft.restoreLegacy(userID: userID,
                                             token: token,
                                             in: draftText)
        }
        setInlineMentions(restoredMentions + legacyMentions,
                          text: draftText)
        let inlineIDs = Set(storedInlineTokens.keys).union(storedOccurrences.map {
            $0["userId"].text
        })
        selectedMentionIDs =
            draft?["mentionedUserIds"].list.map(\.text).filter {
                $0 != boundNamespace.account && !inlineIDs.contains($0)
            } ?? []
        mentionAll = draft?["mentionAll"] == .bool(true)
        input.byDelegate(self as UITextViewDelegate)
        onNotification(UIApplication.willResignActiveNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.cancelVoiceRecording()
        }
        onNotification(UIApplication.willResignActiveNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.cancelVoiceWaveformPreparation()
        }
        onNotification(UIApplication.didEnterBackgroundNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.videoUploads.enterBackground()
        }
        onNotification(UIApplication.didBecomeActiveNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.videoUploads.enterForeground()
            self?.prepareVisibleVoiceWaveforms()
        }
        onNotification(IMPresence.didPublish.rawValue,
                       queue: .main) { [weak self] _ in
            guard let self,
                  self.viewIfLoaded?.window != nil else {
                return
            }
            self.startPresencePolling()
        }
        onNotification(UIApplication.willResignActiveNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.stopRecallMenuUpdates()
        }
        onNotification(UIApplication.didEnterBackgroundNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.cancelComposerLocation()
        }
        onNotification(AVAudioSession.interruptionNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.cancelVoiceRecording()
        }
        updateSendButton()
    }

    static func displayTitle(
        conversation: IMJSON,
        members: [IMJSON],
        currentUserID: String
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
            for peer in [latest ?? .null,
                         known] {
                let name = peer.firstText("displayName",
                                          "username")
                if !name.isEmpty {
                    return name
                }
            }
        }
        return conversation.groupDisplayTitle ?? conversation.firstText("title",
                                                                        "displayName",
                                                                        "id")
    }

    private func updateConversationTitle() {
        let fallback = Self.displayTitle(conversation: conversation,
                                         members: memberProfiles,
                                         currentUserID: session.user["id"].text)
        let peer = conversation["peer"]
        let latest = memberProfiles.first { member in
            let id = member["id"].text
            return !id.isEmpty && (peer["id"].text.isEmpty ? id != session.user["id"].text : id == peer["id"].text)
        }
        let username = (latest ?? peer)["username"].text
        let ownName = conversation["kind"].text == "self" ? session.displayedUser.firstText("displayName",
                                                                                            "username") : ""
        if !ownName.isEmpty {
            screenTitle = ownName
        } else {
            screenTitle = conversation["kind"].text == "direct" && !username.isEmpty ? username : fallback
        }
        if let selectedMessageIDs {
            let title = String(format: IMStrings.text("forwardSelectedCount"),
                               selectedMessageIDs.count)
            titleText.byText(title)
            locationText.byText("")
            titleLocation.byHidden(true)
            titlePresence.byHidden(true)
            conversationTitle.byAccessibilityLabel(title)
            return
        }
        titleText.byText(screenTitle)
        locationText.byText(peerLocation ?? "")
        titleLocation.byHidden(peerLocation == nil)
        let presence = peerOnline.map(IMPresence.title)
        titlePresence.byText(presence ?? "")
            .byHidden(presence == nil)
        if let peerOnline {
            titlePresence.byTextColor(IMPresence.color(peerOnline))
        }
        let spokenTitle = [screenTitle,
                           presence,
                           peerLocation].compactMap {
                               $0
                           }.joined(separator: ", ")
        conversationTitle.byAccessibilityLabel(spokenTitle)
    }

    private func ownProfileChanged() {
        guard hasCurrentConversationIdentity,
              conversation["kind"].text == "self" else {
            return
        }
        updateConversationTitle()
    }

    private weak var chatTabs: IMRootVC?

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        IMMediaLoader.trimPreviews()
        if isViewLoaded {
            for case let cell as IMMessageCell in table.visibleCells {
                cell.trimPreview()
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        chatTabs = tabBarController as? IMRootVC
        chatTabs?.suppressTabBarForChat()
        session.activeConversation = conversationID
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
        startCapabilityPolling()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        for case let cell as IMMessageCell in table.visibleCells {
            cell.displayPreview()
        }
        // UIKit can restore the tab bar while popping several settings pages.
        chatTabs?.suppressTabBarForChat()
        if needsInitialViewport,
           !items.isEmpty {
            applyMessages(items,
                          trackNewMessages: false,
                          senderProfilesChanged: true)
        }
        if let localSearchResult,
           hasCurrentConversationIdentity {
            self.localSearchResult = nil
            applyMessages(displayedHistory(),
                          trackNewMessages: false)
            _ = scrollToPinnedMessage(localSearchResult)
        }
        if let chatTabs,
           let parkableRoom {
            chatTabs.parkedChats.remove(parkableRoom["id"].text)
            parking.install(on: self,
                            in: chatTabs)
        }
        observeVisibleRows(immediate: true)
        startLocationPolling()
        startPresencePolling()
        prepareVisibleVoiceWaveforms()
        if !input.isFirstResponder {
            becomeFirstResponder()
        }
    }

    override var canBecomeFirstResponder: Bool {
        true
    }

    override func motionEnded(
        _ motion: UIEvent.EventSubtype,
        with event: UIEvent?
    ) {
        if motion != .motionShake || !confirmLatestRecall() {
            super.motionEnded(motion,
                              with: event)
        }
    }

    private func confirmLatestRecall() -> Bool {
        if chatTabs?.parkedChats.clearOnShake() == true {
            return true
        }
        guard UIApplication.shared.applicationState == .active,
              view.window != nil,
              navigationController?.topViewController === self,
              presentedViewController == nil,
              selectedMessageIDs == nil,
              !isForwardingSelection,
              let latest = items.last(where: canRecall) else {
            return false
        }
        confirmRecall(latest,
                      fromShake: true)
        return true
    }

    override func accessibilityPerformEscape() -> Bool {
        guard selectedMessageIDs != nil else {
            return super.accessibilityPerformEscape()
        }
        setMessageSelection(nil)
        return true
    }

    override func applyNavigationAppearance() {
        super.applyNavigationAppearance()
        if selectedMessageIDs != nil {
            updateMessageSelectionControls()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        for case let cell as IMMessageCell in table.visibleCells {
            cell.endPreview()
        }
        parking.uninstall()
        if isMovingFromParent || navigationController?.isBeingDismissed == true {
            videoUploads.leaveConversation()
            leftConversation = true
            clearDeferredFiles()
        }
        stopRecallMenuUpdates()
        chatTabs?.restoreTabBarAfterChat()
        observationTask?.cancel()
        activityPolling?.cancel()
        activityPolling = nil
        capabilitiesPolling?.cancel()
        capabilitiesPolling = nil
        presencePolling?.cancel()
        presencePolling = nil
        locationPolling?.cancel()
        locationPolling = nil
        peerLocation = nil
        peerOnline = nil
        privateHistoryRequest = nil
        freshPrivateHistory = []
        updateConversationTitle()
        stopVoice()
        cancelVoiceWaveformPreparation()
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
        endComposerInteraction()
        cancelComposerLocation()
        saveDraft()
        resetMentionSuggestions()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        inputCapsule.byBorderColor(IMUI.composerOutline.resolvedColor(with: traitCollection))
        if previousTraitCollection?.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory {
            applyComposerTypography()
        }
    }

    private func applyComposerTypography() {
        let font = IMUI.font(.body)
        input.updateTypography(font: font,
                               placeholder: IMStrings.text("typeMessage"),
                               color: IMUI.composerPlaceholder)
        if input.superview != nil {
            sendButton.byTitleFont(IMUI.font(.headline))
        }
    }

    private func assembleComposer() {
        compose.byAddTo(content) { [unowned self] make in
            make.leading.trailing.equalToSuperview()
            make.bottom.lessThanOrEqualTo(view.keyboardLayoutGuide.snp.top)
        }
        composerPanelClip.byAddTo(content) { [unowned self] make in
            make.leading.trailing.equalToSuperview()
            make.top.equalTo(compose.snp.bottom)
            make.bottom.equalTo(view.safeAreaLayoutGuide.snp.bottom).priority(.high)
            composerPanelRevealHeight = make.height.equalTo(0).constraint
        }
        // 折叠时只裁切可见区域，面板和工具页始终以完整尺寸布局。
        composerPanel.prepareTools(composerTools)
        composerPanel.byAddTo(composerPanelClip) { make in
            make.top.leading.trailing.equalToSuperview()
            make.height.equalTo(Self.composerPanelHeight)
        }
        let stack = IMUI.stack(spacing: 0).byAddArrangedSubviews([mentionSuggestions,
                                                                  composerRow])
        stack.byAddTo(compose) { make in
            make.edges.equalToSuperview()
        }
        mentionSuggestions.snp.makeConstraints { make in
            mentionSuggestionsHeight = make.height.equalTo(0).priority(999).constraint
        }
        mentionSuggestionStack.byAddTo(mentionSuggestions) { make in
            make.edges.equalTo(self.mentionSuggestions.contentLayoutGuide).inset(UIEdgeInsets(top: 4,
                                                                                              left: 8,
                                                                                              bottom: 4,
                                                                                              right: 8))
            make.width.equalTo(self.mentionSuggestions.frameLayoutGuide).offset(-16)
        }
        voiceSwitch.byAddTo(composerRow) { make in
            make.leading.equalToSuperview().inset(5)
            make.centerY.equalToSuperview()
            make.width.height.equalTo(44)
        }
        let trailingActions = UIStackView.jobsMake { stack in
            stack.byAxis(.horizontal)
                .byAlignment(.center)
                .byAddArrangedSubviews([emojiButton,
                                        attachmentButton,
                                        sendButton])
        }
            .byAddTo(composerRow) { make in
                make.trailing.equalToSuperview().inset(5)
                make.centerY.equalToSuperview()
                make.top.greaterThanOrEqualToSuperview().inset(8)
            }
        for icon in [emojiButton,
                     attachmentButton] {
            icon.snp.makeConstraints { make in
                make.width.equalTo(44).priority(999)
                make.height.equalTo(44)
            }
        }
        inputCapsule.byBorderColor(IMUI.composerOutline.resolvedColor(with: traitCollection))
            .byAddTo(composerRow) { make in
                make.leading.equalTo(self.voiceSwitch.snp.trailing)
                make.trailing.equalTo(trailingActions.snp.leading).offset(-5)
                make.top.bottom.equalToSuperview().inset(8)
                make.height.greaterThanOrEqualTo(44)
            }
        input.byAddTo(inputCapsule) { make in
            make.leading.trailing.equalToSuperview().inset(10)
            make.top.bottom.equalToSuperview().inset(3)
        }
        voiceHold.byAddTo(inputCapsule) { make in
            make.edges.equalToSuperview()
        }
        applyComposerTypography()
    }

    private func composerIcon(
        _ icon: String,
        key: String,
        id: String,
        action: @escaping () -> Void
    ) -> UIButton {
        return IMUI.button("",
                           action: action)
            .byImage(icon.sysImg(pointSize: 22))
            .byTintColor(IMUI.foreground)
            .byAccessibilityLabel(IMStrings.text(key))
            .byAccessibilityIdentifier(id)
    }

    private func setVoiceInput(
        _ enabled: Bool,
        bringKeyboard: Bool = false
    ) {
        guard canEditComposerDraft,
              !enabled || canSendFromComposer else {
            return
        }
        setComposerPanel(nil)
        finishRecording(send: false)
        voiceInput = enabled
        input.byHidden(enabled)
        voiceHold.byHidden(!enabled)
        voiceSwitch.byImage((enabled ? "keyboard" : "waveform.circle").sysImg(pointSize: 22))
            .byAccessibilityLabel(IMStrings.text(enabled ? "composerTextInput" : "composerVoiceInput"))
        updateSendButton()
        if enabled {
            input.resignFirstResponder()
        } else if bringKeyboard {
            input.becomeFirstResponder()
        }
    }

    func textViewDidBeginEditing(_ textView: UITextView) {
        setComposerPanel(nil)
        updateMentionSuggestions()
    }

    func textViewDidEndEditing(_ textView: UITextView) {
        updateMentionSuggestions()
    }

    private func endComposerInteraction() {
        setComposerPanel(nil,
                         animated: false)
        cancelVoiceRecording()
    }

    private func cancelVoiceRecording() {
        recording.revokePendingSends()
        finishRecording(send: false)
    }

    private func toggleComposerPanel(_ kind: IMChatComposerPanels.Kind) {
        guard canEditComposerDraft,
              recordingHold == nil,
              kind != .tools || canSendFromComposer else {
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
                let start = input.offset(from: input.beginningOfDocument,
                                         to: range.start)
                let length = input.offset(from: range.start,
                                          to: range.end)
                emojiInsertion = NSRange(location: start,
                                         length: length)
            } else {
                emojiInsertion = nil
            }
        }
        input.resignFirstResponder()
        setComposerPanel(kind)
    }

    private func setComposerPanel(
        _ kind: IMChatComposerPanels.Kind?,
        animated: Bool = true
    ) {
        guard activeComposerPanel != kind else {
            return
        }
        let resizesTimeline = (activeComposerPanel == nil) != (kind == nil)
        activeComposerPanel = kind
        if kind != .emoji {
            emojiInsertion = nil
        }
        if let kind {
            composerPanel.show(kind)
        }
        guard resizesTimeline else {
            return
        }

        let followsLatest = isAtLatest && !table.isTracking && !table.isDecelerating
        let anchors = followsLatest ? [] : readingAnchors()
        composerPanelClip.byUserInteractionEnabled(kind != nil)
        composerPanelClip.accessibilityElementsHidden = kind == nil
        composerPanelRevealHeight?.update(offset: kind == nil ? 0 : Self.composerPanelHeight)
        let update = {
            self.view.byLayoutIfNeeded()
            if followsLatest {
                self.scrollToLatest()
            } else if !self.table.isTracking && !self.table.isDecelerating {
                self.restoreReadingAnchor(anchors)
            }
        }
        let resetToolPage = { [weak self] (finished: Bool) in
            if let self,
               finished,
               self.activeComposerPanel == nil {
                self.composerPanel.resetToolPage()
            }
        }
        if animated,
           view.window != nil,
           !UIAccessibility.isReduceMotionEnabled {
            UIView.jobsAnimateWithOptions(0.21,
                                          options: [.beginFromCurrentState, .allowUserInteraction],
                                          animations: update,
                                          completion: resetToolPage)
        } else {
            update()
            resetToolPage(true)
        }
    }

    private func insertEmoji(_ emoji: String) {
        guard canEditComposerDraft,
              activeComposerPanel == .emoji else {
            return
        }
        let text = input.text ?? ""
        let end = (text as NSString).length
        let range = emojiInsertion.flatMap {
            Range($0,
                  in: text)
        } ?? text.endIndex..<text.endIndex
        let replaced = text.replacingCharacters(in: range,
                                                with: emoji)
        let nextOffset = min(emojiInsertion?.location ?? end,
                             end) + (emoji as NSString).length
        let edited = IMChatMentionDraft.afterEdit(inlineMentions,
                                                  replacing: NSRange(range,
                                                                     in: text),
                                                  with: emoji)
        setInlineMentions(edited,
                          text: replaced)
        input.byText(replaced)
        emojiInsertion = NSRange(location: nextOffset,
                                 length: 0)
        if let position = input.position(from: input.beginningOfDocument,
                                         offset: nextOffset) {
            input.selectedTextRange = input.textRange(from: position,
                                                      to: position)
        }
        composerChanged()
    }

    private func assemble() {
        IMChatWallpaper(frame: .zero).byAddTo(content) { make in
            make.edges.equalToSuperview()
        }
        assembleComposer()
        let header = IMUI.stack(spacing: 2)
            .byAddArrangedSubviews([voiceBar,
                                    statusNote,
                                    retryConnection,
                                    retryRead,
                                    note,
                                    pinBar,
                                    groupInvitationNotices])
            .byAddTo(content) { make in
                make.top.equalToSuperview()
                make.leading.trailing.equalToSuperview().inset(10)
            }
        table.byAddTo(content) { [unowned self] make in
            make.top.equalTo(header.snp.bottom)
            make.leading.trailing.equalToSuperview()
            make.bottom.equalTo(compose.snp.top)
        }
        latestNotice.byAddTo(content) { [unowned self] make in
            make.bottom.equalTo(compose.snp.top).offset(-8)
            make.trailing.equalToSuperview().inset(14)
            make.leading.greaterThanOrEqualToSuperview().inset(14)
            make.height.greaterThanOrEqualTo(44)
        }
        recordingHUD.byAddTo(view) { [unowned self] make in
            let safeArea = self.view.safeAreaLayoutGuide
            make.center.equalTo(safeArea)
            make.leading.greaterThanOrEqualTo(safeArea).inset(16)
            make.trailing.lessThanOrEqualTo(safeArea).inset(16)
        }
        IMUI.stack(spacing: 12)
            .byAxis(.horizontal)
            .byAlignment(.center)
            .byAddArrangedSubviews([recordingWaveform,
                                    recordingTime])
            .byAddTo(recordingHUD) { make in
                make.edges.equalToSuperview().inset(12)
            }
        recordingWaveform.snp.makeConstraints { make in
            make.width.equalTo(96).priority(.high)
            make.height.equalTo(22)
        }
        view.jobs_addGestureRetView(dismissKeyboardTap)
    }

    private func updateSendButton() {
        let hasText = !(input.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let showsSend = !voiceInput && hasText
        let canSend = canSendFromComposer
        let isRecording = recordingHold != nil
        if input.superview != nil {
            sendButton.byHidden(!showsSend)
                .byEnabled(showsSend && canSend && !submittingText)
            attachmentButton.byHidden(showsSend)
                .byEnabled(canSend && !isRecording)
        }
        emojiButton.byEnabled(canEditComposerDraft && !isRecording)
        voiceSwitch.byEnabled(canSend || (voiceInput && canEditComposerDraft))
        voiceHold.byEnabled(canSend)
        let panelRequiresSend = activeComposerPanel == .tools
        if (!canEditComposerDraft && activeComposerPanel != nil) || (!canSend && (panelRequiresSend || isRecording)) {
            endComposerInteraction()
        }
        if !canSend && composerLocationTask != nil {
            cancelComposerLocation()
        }
        updateMentionSuggestions()
    }

    private var composerMentionIDs: [String] {
        let inlineIDs = Set(inlineMentions.map(\.userID)).subtracting(selectedMentionIDs + [Self.mentionEveryoneID])
        return selectedMentionIDs + inlineIDs.sorted()
    }

    private func saveDraft() {
        updateSendButton()
        guard hasCurrentConversationIdentity else {
            return
        }
        let text = input.text ?? ""
        if text.isEmpty && composerMentionIDs.isEmpty && !mentionAll {
            lastDraft = nil
            try? session.store.remove(conversationID,
                                      collection: "drafts",
                                      namespace: boundNamespace)
            return
        }
        let draft: IMJSON = .object([
            "id": .string(conversationID), "text": .string(text),
            "revision": .string(UUID().uuidString),
            "mentionedUserIds": .array(composerMentionIDs.map(IMJSON.string)),
            "inlineMentions": .array(inlineMentions.map { mention in
                .object(["userId": .string(mention.userID), "token": .string(mention.token),
                         "location": .number(Decimal(mention.location))])
            }),
            "mentionAll": .bool(mentionAll)
        ])
        lastDraft = draft
        try? session.store.save([draft],
                                collection: "drafts",
                                namespace: boundNamespace)
    }

    private func editorSnapshot() throws -> IMPersonalEditorSnapshot {
        var reference = IMJSON.null
        if let replyID {
            if replyReference["messageId"].text == replyID {
                reference = replyReference
            } else if let source = items.first(where: {
                $0["id"].text == replyID
            }),
                      source["deleted"] != .bool(true),
                      source["contentUnavailable"] != .bool(true),
                      (try? IMSyncProtocol.counter(source["contentVersion"])) != nil {
                reference = .object(["messageId": .string(replyID), "sourceVersion": source["contentVersion"]])
            } else {
                try IMSyncProtocol.refuse("DRAFT_SOURCE_CHANGED")
            }
        }
        return IMPersonalEditorSnapshot(text: input.text ?? "",
                                        reply: reference,
                                        mentionIDs: composerMentionIDs,
                                        mentionAll: mentionAll)
    }

    private func showCloudDrafts() {
        guard hasCurrentConversationIdentity,
              session.personalStatesEnabled else {
            return
        }
        do {
            let original = try editorSnapshot()
            let family = session.currentCredentialPair?.familyID
            let controller = IMCloudDraftsVC(conversation: conversationID,
                                             editor: original) { [weak self] text, reply in
                guard let self,
                      self.session.namespace == self.boundNamespace,
                      self.session.currentCredentialPair?.familyID == family else {
                    throw IMSession.SessionError.noInstance
                }
                try original.requireUnchanged(self.editorSnapshot())
                self.input.byText(text)
                self.replyID = reply == .null ? nil : reply["messageId"].text
                self.replyReference = reply
                self.selectedMentionIDs = []
                self.setInlineMentions([],
                                       text: text)
                self.mentionAll = false
                self.updateComposerNote()
                self.saveDraft()
            }
            byIMPush(controller)
        } catch {
            IMUI.alert(self,
                       message: error.localizedDescription)
        }
    }

    private func updateConversationPreference(_ change: [String: IMJSON]) {
        guard hasCurrentConversationIdentity,
              session.personalStatesEnabled else {
            return
        }
        let service = IMPersonalStateService()
        perform { [weak self] in
            guard let self,
                  self.hasCurrentConversationIdentity else {
                return
            }
            let observed = try await service.read("view",
                                                  conversation: self.conversationID)
            _ = try await service.changeView(change,
                                             conversation: self.conversationID,
                                             expected: observed)
            await self.session.synchronizeAuthoritatively()
        }
    }

    private func refresh(synchronize: Bool = true) async {
        guard hasCurrentConversationIdentity,
              !Task.isCancelled else {
            return
        }
        if !session.demo,
           IMSyncCoordinator.shared.connectionStatus != .connected {
            await refreshPrivateHistoryIfNeeded()
            syncProjectionChanged()
            return
        }
        let cachedMetadata = (try? session.store.list("conversations",
                                                      namespace: boundNamespace))?.first {
                                                          $0["id"].text == conversationID
                                                      }
        let now = ContinuousClock.now
        let needsAdmissionCheck = cachedMetadata.map {
            $0["readOnly"] != .bool(true) && $0["sendAdmission"].text.isEmpty
        } == true && now >= (nextAdmissionCheck ?? now)
        if !session.demo,
           cachedMetadata == nil || focusMessageID != nil || cloudHistoryUnavailable || needsAdmissionCheck {
            nextAdmissionCheck = now.advanced(by: .seconds(12))
            do {
                _ = try await IMMessageListService().conversation(conversationID)
                guard hasCurrentConversationIdentity,
                      !Task.isCancelled else {
                    return
                }
                cloudHistoryUnavailable = false
                syncProjectionChanged()
            } catch {
                guard hasCurrentConversationIdentity,
                      !Task.isCancelled else {
                    return
                }
                if let denied = error as? IMAPIError,
                   [403,
                    404].contains(denied.status) {
                    try? session.store.remove(conversationID,
                                              collection: "conversations",
                                              namespace: boundNamespace)
                    cloudHistoryUnavailable = true
                    syncProjectionChanged()
                    updateActivityLabel()
                    return
                }
            }
        }
        guard hasCurrentConversationIdentity,
              !Task.isCancelled else {
            return
        }
        _ = await session.messageHistory(conversationID,
                                         synchronize: synchronize,
                                         refreshOnly: true,
                                         limit: requestedHistory,
                                         preservingID: preservingID)
        guard hasCurrentConversationIdentity,
              !Task.isCancelled else {
            return
        }
        let profiles: [IMJSON]
        if session.demo {
            let peerID = conversation["peer"]["id"].text
            let visibleIDs: Set<String> = conversation["kind"].text == "direct"
                ? [peerID.isEmpty ? conversationID : peerID] : Set(displayedHistory().map {
                    $0["senderId"].text
                })
            let contacts = (try? session.store.list("contacts",
                                                    namespace: boundNamespace)) ?? []
            profiles = contacts.filter {
                visibleIDs.contains($0["id"].text)
            }
        } else {
            profiles = await session.list("conversations/" + conversationID + "/members")
        }
        guard hasCurrentConversationIdentity,
              !Task.isCancelled else {
            return
        }
        await refreshPrivateHistoryIfNeeded()
        guard hasCurrentConversationIdentity,
              !Task.isCancelled else {
            return
        }
        let updated = displayedHistory()
        if let id = previewMessageID,
           !previewsPin {
            let value = updated.first(where: {
                $0["id"].text == id
            })
            if value == nil || value?["deleted"] == .bool(true) || value?["contentUnavailable"] == .bool(true) {
                previewURL = nil
                previewMessageID = nil
                if presentedViewController is QLPreviewController {
                    dismiss(animated: true)
                }
            }
        }
        let status = session.historyStatus[boundNamespace.key + ":" + conversationID] ?? 0
        var stillVisible = session.demo
        if let metadata = (try? session.store.list("conversations",
                                                   namespace: boundNamespace))?.first(
            where: {
                $0["id"].text == conversationID
            }) {
            stillVisible = ![403,
                             404].contains(status)
            readOnly = metadata["readOnly"] == .bool(true)
        }
        let visibleProfiles = stillVisible ? profiles : []
        let senderProfilesChanged = visibleProfiles != memberProfiles
        memberProfiles = visibleProfiles
        if senderProfilesChanged,
           mentionRoster != nil {
            resetMentionSuggestions()
        }
        if !stillVisible {
            peerLocation = nil
        }
        updateConversationTitle()
        applyMessages(updated,
                      trackNewMessages: stillVisible,
                      senderProfilesChanged: senderProfilesChanged)
        readOnly = readOnly || [403,
                                404].contains(status)
        updateSendButton()
        updateMentionSuggestions()
        if !session.demo {
            cloudHistoryUnavailable = [403,
                                       404].contains(status)
        }
        updateActivityLabel()
        updateComposerNote()
        if stillVisible {
            observeVisibleRows()
            await refreshPins()
            await refreshPeerReceipts()
            await refreshGroupInvitationNotices()
        } else {
            pinnedMessages = []
            updatePinBar()
            applyPeerReadIDs([])
            groupInvitationNotices.byHidden(true)
            resetMentionSuggestions()
        }
    }

    private func refreshGroupInvitationNotices() async {
        guard !session.demo,
              conversation["kind"].text == "group",
              hasCurrentConversationIdentity else {
            return
        }
        let pending = try? await IMGroupInviteConfirmation.notices(in: conversationID)
        guard hasCurrentConversationIdentity,
              !Task.isCancelled else {
            return
        }
        let contacts = (try? session.store.list("contacts",
                                                namespace: boundNamespace)) ?? []
        let titles = Dictionary(contacts.map {
            ($0["id"].text, $0.firstText("displayName",
                                         "username"))
        },
                                uniquingKeysWith: { first, _ in
                                    first
                                })
        let lines = (pending ?? []).prefix(4).map { item in
            let name = titles[item["recipientId"].text]
            return String(format: IMStrings.text("groupInvitationPendingLine"),
                          name ?? IMStrings.text("member"))
        }
        groupInvitationNotices.byText(lines.joined(separator: "\n"))
            .byHidden(lines.isEmpty)
    }

    override func syncProjectionChanged() {
        guard hasCurrentConversationIdentity,
              session.demo || session.currentCredentialPair != nil else {
            privateHistoryRequest = nil
            freshPrivateHistory = []
            recalledText.removeAll()
            if selectedMessageIDs != nil {
                setMessageSelection(nil)
            }
            groupInvitationNotices.byHidden(true)
            peerLocation = nil
            updateConversationTitle()
            pinnedMessages = []
            applyPeerReadIDs([])
            updatePinBar()
            applyMessages([],
                          trackNewMessages: false)
            updateSendButton()
            updateActivityLabel()
            return
        }
        let updated = displayedHistory()
        let metadata = try? session.store.record(conversationID,
                                                 collection: "conversations",
                                                 namespace: boundNamespace)
        let trackNewMessages = metadata != nil
        if let metadata,
           conversation["membershipGeneration"].text.isEmpty,
           !metadata["membershipGeneration"].text.isEmpty {
            conversation = conversation.setting("membershipGeneration",
                                                metadata["membershipGeneration"])
        }
        if let metadata,
           conversation["kind"].text == "group",
           metadata != conversation {
            conversation = metadata
            updateConversationTitle()
        }
        readOnly = cloudHistoryUnavailable || (metadata ?? conversation)["readOnly"] == .bool(true)
        videoUploads.resumeAfterSync()
        let senderProfilesChanged = metadata == nil && !memberProfiles.isEmpty
        if metadata == nil {
            recalledText.removeAll()
            groupInvitationNotices.byHidden(true)
            memberProfiles = []
            peerLocation = nil
            applyPeerReadIDs([])
            updateConversationTitle()
            pinnedMessages = []
            updatePinBar()
        }
        if let id = previewMessageID,
           !previewsPin {
            let value = updated.first {
                $0["id"].text == id
            }
            if value == nil || value?["deleted"] == .bool(true) || value?["contentUnavailable"] == .bool(true) {
                previewURL = nil
                previewMessageID = nil
                if presentedViewController is QLPreviewController {
                    dismiss(animated: true)
                }
            }
        }
        if let navigation = presentedViewController as? UINavigationController,
           let card = navigation.viewControllers.first as? IMContactCardDetailVC,
           !updated.contains(where: {
               $0["id"].text == card.messageID
               && $0["deleted"] != .bool(true) && $0["contentUnavailable"] != .bool(true)
           }) {
            card.invalidate()
        }
        updateSendButton()
        updateActivityLabel()
        applyMessages(updated,
                      trackNewMessages: trackNewMessages,
                      senderProfilesChanged: senderProfilesChanged)
    }

    private func refreshPrivateHistoryIfNeeded() async {
        guard !session.demo,
              conversation["kind"].text == "self",
              !session.permitsCachedHistory(in: boundNamespace),
              !cloudHistoryUnavailable else {
            return
        }
        let request = UUID()
        privateHistoryRequest = request
        do {
            let messages = try await IMMessageListService(session: session).privateSelfHistory(conversation: conversationID)
            guard privateHistoryRequest == request,
                  hasCurrentConversationIdentity,
                  !Task.isCancelled else {
                return
            }
            freshPrivateHistory = messages
        } catch {
            guard privateHistoryRequest == request,
                  hasCurrentConversationIdentity,
                  !Task.isCancelled else {
                return
            }
            freshPrivateHistory = []
            if let error = error as? IMAPIError,
               [403,
                404].contains(error.status) {
                cloudHistoryUnavailable = true
                readOnly = true
            }
        }
    }

    private func displayedHistory() -> [IMJSON] {
        guard hasCurrentConversationIdentity,
              !cloudHistoryUnavailable else {
            return []
        }
        let history: [IMJSON]
        if conversation["kind"].text == "self",
           !session.permitsCachedHistory(in: boundNamespace) {
            history = freshPrivateHistory
        } else {
            let anchor = preservingID
            let tail = anchor == nil && !items.isEmpty && needsInitialViewport == false
            history = session.cachedMessages(conversationID,
                                             groupMembership: nil,
                                             limit: requestedHistory,
                                             preservingID: anchor ?? (tail ? items.first?["id"].text : nil),
                                             extendingTail: tail,
                                             anchorRow: focusMessageID == nil ? table.indexPathsForVisibleRows?.min()?.row ?? 16 : 16)
        }
        let submitted = session.currentComposerMessages(conversationID,
                                                        submitted: submittedComposerIDs)
        let persisted = Set(submitted.map {
            $0["clientMsgId"].text
        })
        let unsubmitted = localComposerShares.filter {
            !persisted.contains($0.key)
        }.map(\.value)
        let outgoing = requestedHistory != nil && session.permitsCachedHistory(in: boundNamespace)
            ? submitted.filter {
                !$0["status"].text.isEmpty
            } : submitted
        return Self.mergeComposerMessages(history,
                                          outgoing: outgoing + unsubmitted)
    }

    static func mergeComposerMessages(
        _ history: [IMJSON],
        outgoing: [IMJSON]
    ) -> [IMJSON] {
        var received = Set(history.map(composerMessageKey))
        let appended = outgoing.sorted {
            return ($0["createdAt"].text, $0["id"].text) < ($1["createdAt"].text, $1["id"].text)
        }
            .filter {
                received.insert(composerMessageKey($0)).inserted
            }
        return history + appended
    }

    private static func composerMessageKey(_ item: IMJSON) -> String {
        return item["senderId"].text + ":" + item.firstText("clientMsgId",
                                                            "id")
    }

    private func exposeComposerMessage(_ clientID: String) {
        guard hasCurrentConversationIdentity else {
            return
        }
        submittedComposerIDs.insert(clientID)
        localComposerShares.removeValue(forKey: clientID)
        applyMessages(displayedHistory(),
                      trackNewMessages: false)
        scrollToLatest()
    }

    private func refreshComposerMessages() {
        guard hasCurrentConversationIdentity else {
            return
        }
        applyMessages(displayedHistory(),
                      trackNewMessages: true)
    }

    private func canRetrySend(_ item: IMJSON) -> Bool {
        let id = item["clientMsgId"].text
        return canSendFromComposer && !cloudHistoryUnavailable && !id.isEmpty
            && item["status"].text == "queued" && item["type"].text != "forward"
            && (item["originFamilyId"].text.isEmpty || item["originFamilyId"].text == boundFamily)
            && item["senderId"].text == boundNamespace.account
            && item["deleted"] != .bool(true) && item["contentUnavailable"] != .bool(true)
            && !preparingComposerShares.contains(id) && !session.isSendingOriginal(id)
    }

    private func retrySend(_ item: IMJSON) {
        guard canRetrySend(item) else {
            return
        }
        let id = item["clientMsgId"].text
        if let retry = deferredFiles[id] {
            retry()
            return
        }
        if localComposerShares[id] != nil {
            submitLocalComposerShare(id)
            return
        }
        perform { [weak self] in
            guard let self,
                  self.canRetrySend(item) else {
                return
            }
            do {
                try await self.session.retryOriginalMessage(id)
            } catch {
                try self.handleSendFailure(error,
                                           clientID: id)
                return
            }
            self.refreshComposerMessages()
        }
    }

    private func handleSendFailure(
        _ error: Error,
        clientID: String
    ) throws {
        guard hasCurrentConversationIdentity else {
            return
        }
        if let failure = error as? IMAPIError,
           ["NOT_A_MEMBER",
            "HISTORY_NOT_ALLOWED",
            "MEMBERSHIP_CHANGED"].contains(failure.code) {
            cloudHistoryUnavailable = true
            syncProjectionChanged()
        } else {
            refreshComposerMessages()
            // 并发同步可能已完成原单核验。已确认的消息不再报失败，也不回填草稿。
            if submittedComposerIDs.contains(clientID),
               try session.store.originalOutbox(clientID: clientID,
                                                namespace: boundNamespace) == nil {
                return
            }
        }
        throw error
    }

    private func sendText() {
        guard hasCurrentConversationIdentity,
              !voiceInput,
              !submittingText else {
            return
        }
        guard !readOnly,
              !replacingDraft else {
            IMUI.alert(self,
                       message: IMStrings.text("readOnly"))
            return
        }
        input.unmarkText()
        let text = input.text ?? ""
        synchronizeInlineMentions(with: text)
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return
        }
        typingUntil = nil
        let reply = replyID
        let mentioned = composerMentionIDs
        let submittedDraft = lastDraft
        let all = mentionAll
        let clientID = UUID().uuidString
        submittingText = true
        updateSendButton()
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.submittingText = false
                self.updateSendButton()
            }
            guard self.hasCurrentConversationIdentity else {
                return
            }
            do {
                let admission = try await self.session.resolveSendAdmission(self.conversationID)
                guard self.hasCurrentConversationIdentity else {
                    return
                }
                try await self.session.send(text,
                                            conversation: self.conversationID,
                                            reply: reply,
                                            admission: admission,
                                            clientID: clientID,
                                            mentionedUserIDs: mentioned,
                                            mentionAll: all,
                                            consumingDraft: submittedDraft,
                                            didEnqueue: {
                                                guard self.hasCurrentConversationIdentity else {
                                                    return
                                                }
                                                IMUI.playWhoosh()
                                                self.exposeComposerMessage(clientID)
                                                guard self.lastDraft == submittedDraft,
                                                      self.input.text == text,
                                                      self.replyID == reply,
                                                      self.composerMentionIDs == mentioned,
                                                      self.mentionAll == all else {
                                                    return
                                                }
                                                self.input.byText("")
                                                self.replyID = nil
                                                self.replyReference = .null
                                                if self.composerMentionIDs == mentioned && self.mentionAll == all {
                                                    self.selectedMentionIDs = []
                                                    self.mentionAll = false
                                                }
                                                self.setInlineMentions([],
                                                                       text: "")
                                                self.lastDraft = nil
                                                self.updateSendButton()
                                                self.refreshMentionSelection()
                                            })
            } catch {
                try self.handleSendFailure(error,
                                           clientID: clientID)
                return
            }
            self.refreshComposerMessages()
        }
    }

    private func scrollToLatest() {
        historySize = Self.historyPage
        latestNoticeIDs.removeAll()
        updateLatestNotice()
        guard !items.isEmpty,
              table.window != nil else {
            return
        }
        table.byLayoutIfNeeded()
            .byScrollToRow(IndexPath(row: items.count - 1,
                                     section: 0),
                           at: .bottom,
                           animated: false)
    }

    private var isAtLatest: Bool {
        return table.contentSize.height + table.adjustedContentInset.bottom
            - table.contentOffset.y - table.bounds.height <= 32
    }

    static func newMessageIDs(
        previous: [IMJSON],
        current: [IMJSON],
        currentUser: String,
        conversation: String
    ) -> Set<String> {
        func creation(_ row: IMJSON) -> (UInt64, UInt64)? {
            guard let epoch = UInt64(row["creationEpoch"].text),
                  let sequence = UInt64(row["creationSequence"].text),
                  epoch > 0,
                  sequence > 0
            else {
                return nil
            }
            return (epoch, sequence)
        }
        guard let last = previous.compactMap(creation).max(by: {
            $0 < $1
        }) else {
            return []
        }
        let known = Set(previous.map {
            $0["id"].text
        })
        return Set(current.compactMap { row in
            let id = row["id"].text
            guard !id.isEmpty,
                  !known.contains(id),
                  row["conversationId"].text == conversation,
                  row["senderId"].text != currentUser,
                  row["deleted"] != .bool(true),
                  row["contentUnavailable"] != .bool(true),
                  row["forwardUnavailable"] != .bool(true),
                  let order = creation(row),
                  order > last
            else {
                return nil
            }
            return id
        })
    }

    // Bookmark state belongs to the menu. Reusing the bubbles keeps media and scroll anchors intact.
    static func sameMessagePresentation(
        _ previous: [IMJSON],
        _ next: [IMJSON]
    ) -> Bool {
        guard previous.count == next.count else {
            return false
        }
        return zip(previous,
                   next).allSatisfy { old, new in
                       old == new || old.setting("favorite",
                                                 .null) == new.setting("favorite",
                                                                       .null)
                   }
    }

    static func appendRange(
        _ old: [IMJSON],
        updated: [IMJSON]
    ) -> Range<Int>? {
        guard !old.isEmpty,
              updated.count > old.count,
              updated.starts(with: old) else {
            return nil
        }
        return old.count..<updated.count
    }

    private func finishHistoryScroll() {
        guard usesWindow,
              !applyingMessages,
              hasCurrentConversationIdentity,
              !table.isTracking,
              !table.isDecelerating,
              selectedMessageIDs == nil else {
            return
        }
        if isAtLatest {
            historySize = Self.historyPage
        } else if table.contentOffset.y + table.adjustedContentInset.top < 120 {
            historySize = max(historySize,
                              items.count) + Self.historyPage
            applyMessages(displayedHistory(),
                          trackNewMessages: true)
            Task { [weak self] in
                guard let self,
                      self.hasCurrentConversationIdentity else {
                    return
                }
                await IMForwardService(session: self.session).refreshCached(self.conversationID,
                                                                            reusesVerifiedViews: true,
                                                                            limit: self.historySize,
                                                                            preservingID: self.preservingID)
                self.refreshComposerMessages()
            }
        }
    }

    private func applyMessages(
        _ received: [IMJSON],
        trackNewMessages: Bool,
        senderProfilesChanged: Bool = false
    ) {
        let cutoff = IMChatHistoryCutoff.load(conversationID,
                                              namespace: boundNamespace)
        let history = videoUploads.rows(merging: received)
        let afterCutoff = cutoff.map { marker in
            history.filter {
                IMChatHistoryCutoff.includes($0,
                                             after: marker)
            }
        } ?? history
        let updated = IMChatHistoryCutoff.removeDeleted(afterCutoff,
                                                        conversation: conversationID,
                                                        namespace: boundNamespace).map { item in
                                                            if canRetrySend(item) {
                                                                return item.setting("localSendRetry",
                                                                                    .bool(true))
                                                            }
                                                            return item["localSendRetry"] == .bool(true) ? item.setting("localSendRetry",
                                                                                                                        .null) : item
                                                        }
        if let activeID = pendingVoiceID ?? voicePlayback.state?.id,
           !updated.contains(where: {
               $0["id"].text == activeID && IMMessageCell.isPlayableVoice($0)
           }) {
            stopVoice()
        }
        if !trackNewMessages {
            latestNoticeIDs.removeAll()
        }
        let timeZone = TimeZone.current
        if focusMessageID == nil,
           !senderProfilesChanged,
           timeZone == timelineTimeZone,
           !needsInitialViewport || table.window == nil,
           Self.sameMessagePresentation(items,
                                        updated) {
            items = updated
            updateLatestNotice()
            return
        }
        let rowsChanged = updated != items || timeZone != timelineTimeZone

        applyingMessages = true
        defer {
            applyingMessages = false
            updateLatestNotice()
        }
        let followsLatest = needsInitialViewport || items.isEmpty
            || isAtLatest && !table.isTracking && !table.isDecelerating
        let anchors = readingAnchors()
        if trackNewMessages && !followsLatest && focusMessageID == nil {
            let visible = Set(updated.filter {
                $0["deleted"] != .bool(true)
                    && $0["contentUnavailable"] != .bool(true)
                    && $0["forwardUnavailable"] != .bool(true)
            }.map {
                $0["id"].text
            })
            latestNoticeIDs.formIntersection(visible)
            latestNoticeIDs.formUnion(Self.newMessageIDs(previous: items,
                                                         current: updated,
                                                         currentUser: session.user["id"].text,
                                                         conversation: conversationID))
        }
        let appended = usesRowUpdates && !senderProfilesChanged && timeZone == timelineTimeZone
            && focusMessageID == nil && selectedMessageIDs == nil && table.window != nil
            && table.numberOfRows(inSection: 0) == items.count
            ? Self.appendRange(items,
                               updated: updated) : nil
        items = updated
        if let selectedMessageIDs {
            self.selectedMessageIDs = selectedMessageIDs.intersection(
                Set(updated.filter(canSelectForForwarding).map {
                    $0["id"].text
                }))
            updateMessageSelectionControls()
        }
        if rowsChanged {
            let currentIDs = Set(updated.map {
                $0["id"].text
            })
            listenedFractions = listenedFractions.filter {
                currentIDs.contains($0.key)
            }
            confirmedPeerReadIDs.formIntersection(currentIDs)
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            if appended == nil {
                dayMarkers.removeAll(keepingCapacity: true)
            }
            var observedDays = Set(dayMarkers.values)
            for index in appended ?? updated.indices {
                let item = updated[index]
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
        if let appended {
            let rows = appended.map { row in
                return IndexPath(row: row,
                                 section: 0)
            }
            UIView.performWithoutAnimation {
                table.insertRows(at: rows,
                                 with: .none)
            }
        } else {
            table.reloadData()
        }
        guard table.window != nil else {
            return
        }
        needsInitialViewport = false
        if let focus = focusMessageID,
           let row = items.firstIndex(where: {
               $0["id"].text == focus
           }) {
            table.byLayoutIfNeeded()
                .byScrollToRow(IndexPath(row: row,
                                         section: 0),
                               at: .middle,
                               animated: false)
            focusMessageID = nil
        } else if focusMessageID == nil && followsLatest {
            scrollToLatest()
        } else if !table.isTracking && !table.isDecelerating {
            restoreReadingAnchor(anchors)
        }
    }

    private func readingAnchors() -> [(String, CGFloat)] {
        return (table.indexPathsForVisibleRows ?? []).sorted().compactMap { index -> (String, CGFloat)? in
            guard items.indices.contains(index.row) else {
                return nil
            }
            let displacement = table.rectForRow(at: index).minY - table.contentOffset.y
            return (items[index.row]["id"].text, displacement)
        }
    }

    private func restoreReadingAnchor(_ anchors: [(String, CGFloat)]) {
        let positions = Dictionary(items.enumerated().map {
            ($0.element["id"].text, $0.offset)
        },
                                   uniquingKeysWith: { first, _ in
                                       first
                                   })
        for (id, displacement) in anchors {
            guard !id.isEmpty,
                  let row = positions[id] else {
                continue
            }
            let path = IndexPath(row: row,
                                 section: 0)
            // 前插后 UIKit 先以估计行高定位，可见气泡实际测量后再校正偏移。
            for _ in 0..<3 {
                table.byLayoutIfNeeded()
                let top = -table.adjustedContentInset.top
                let bottom = max(top,
                                 table.contentSize.height + table.adjustedContentInset.bottom - table.bounds.height)
                let desired = table.rectForRow(at: path).minY - displacement
                let target = min(max(desired,
                                     top),
                                 bottom)
                if abs(target - table.contentOffset.y) < 0.5 {
                    break
                }
                table.byContentOffsetBy(CGPoint(x: table.contentOffset.x,
                                                y: target))
            }
            break
        }
    }

    private func updateLatestNotice() {
        let count = latestNoticeIDs.count
        guard count > 0,
              hasCurrentConversationIdentity,
              selectedMessageIDs == nil else {
            latestNotice.byHidden(true)
            return
        }
        let title = String(format: IMStrings.text("chatNewMessageCount"),
                           count)
        latestNotice.byConfiguration(UIButton.Configuration.filled().byBaseForegroundColor(JobsCor.white)
            .byBaseBackgroundColor(IMUI.greenFill)
            .byCornerStyle(.capsule)
            .byTitle(title)
            .byContentInsets(NSDirectionalEdgeInsets(top: 8,
                                                     leading: 16,
                                                     bottom: 8,
                                                     trailing: 16)))
            .byTitleFont(IMUI.font(.subheadline))
            .byNumberOfLines(0)
            .byAccessibilityLabel(title + " " + IMStrings.text("chatJumpToLatest"))
            .byHidden(false)
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        items.count
    }

    func tableView(
        _ tableView: UITableView,
        willDisplay cell: UITableViewCell,
        forRowAt indexPath: IndexPath
    ) {
        (cell as? IMMessageCell)?.displayPreview()
        observeVisibleRows()
        if items.indices.contains(indexPath.row),
           IMMessageCell.isPlayableVoice(items[indexPath.row]) {
            prepareVisibleVoiceWaveforms()
        }
    }

    func tableView(
        _ tableView: UITableView,
        didEndDisplaying cell: UITableViewCell,
        forRowAt indexPath: IndexPath
    ) {
        (cell as? IMMessageCell)?.endPreview()
        guard let id = (cell as? IMMessageCell)?.voiceID else {
            return
        }
        attemptedVoiceWaveforms.remove(id)
        if preparingVoiceID == id {
            voiceWaveformPreparation?.cancel()
        }
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if !applyingMessages && isAtLatest && !latestNoticeIDs.isEmpty {
            latestNoticeIDs.removeAll()
            updateLatestNotice()
        }
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        finishHistoryScroll()
        observeVisibleRows()
    }

    func scrollViewDidEndDragging(
        _ scrollView: UIScrollView,
        willDecelerate decelerate: Bool
    ) {
        if !decelerate {
            finishHistoryScroll()
            observeVisibleRows()
        }
    }

    private func observeVisibleRows(immediate: Bool = false) {
        observationTask?.cancel()
        let originalMembership = conversation["membershipGeneration"].text
        observationTask = Task { [weak self] in
            do {
                if !immediate {
                    try await Task.sleep(for: .milliseconds(160))
                }
            } catch {
                return
            }
            guard let self,
                  !Task.isCancelled,
                  self.view.window != nil,
                  UIApplication.shared.applicationState == .active,
                  self.presentedViewController == nil,
                  self.navigationController?.topViewController === self,
                  self.hasCurrentConversationIdentity,
                  self.session.activeConversation == self.conversationID
            else {
                return
            }
            let visible = (self.table.indexPathsForVisibleRows ?? []).compactMap { index -> String? in
                guard self.items.indices.contains(index.row),
                      let cell = self.table.cellForRow(at: index),
                      Self.isActuallyVisible(cell,
                                             table: self.table,
                                             controller: self)
                else {
                    return nil
                }
                let message = self.items[index.row]
                guard message["senderId"] != self.session.user["id"],
                      message["deleted"] != .bool(true),
                      message["contentUnavailable"] != .bool(true),
                      message["forwardUnavailable"] != .bool(true),
                      (try? IMSyncProtocol.id(message["id"])) != nil
                else {
                    return nil
                }
                return message["id"].text
            }
            // Cancel only a pending visibility check, never a validated read operation.
            self.observationTask = nil
            await self.session.observeVisibleMessages(visible,
                                                      conversation: self.conversationID,
                                                      membershipGeneration: originalMembership)
            guard self.hasCurrentConversationIdentity,
                  self.session.personalStatesEnabled,
                  self.session.activeConversation == self.conversationID else {
                return
            }
            // 另一批可见行可能仍在提交同一条原单。收到结果前不显示手动重试。
            guard !self.session.isSubmittingRead(in: self.conversationID) else {
                self.retryRead.byHidden(true)
                return
            }
            let personal = IMPersonalStateService(session: self.session)
            let operations = try? personal.operations(conversation: self.conversationID)
            self.pendingRead = operations?.first {
                $0["state"] == .string("pending") && $0["path"].text.hasSuffix("/read")
                    && IMPersonalStateService.mayRetryObservation($0,
                                                                  visible: Set(visible),
                                                                  membership: .string(originalMembership),
                                                                  epoch: self.boundNamespace.restoreEpoch)
            }
            self.retryRead.byHidden(self.pendingRead == nil)
        }
    }

    static func isActuallyVisible(
        _ cell: UITableViewCell,
        table: UITableView,
        controller: UIViewController
    ) -> Bool {
        guard controller.presentedViewController == nil,
              !cell.isHidden,
              cell.alpha >= 0.99,
              let window = table.window,
              cell.window === window,
              window.isKeyWindow,
              controller.viewIfLoaded?.window === window
        else {
            return false
        }
        let source = (cell as? IMMessageCell)?.observableMessageView ?? cell
        let visible = source.convert(source.bounds,
                                     to: table).intersection(table.bounds)
        guard !visible.isEmpty,
              !visible.isNull else {
            return false
        }
        let point = table.convert(CGPoint(x: visible.midX,
                                          y: visible.midY),
                                  to: window)
        guard let hit = window.hitTest(point,
                                       with: nil) else {
            return false
        }
        return hit === cell || hit.isDescendant(of: cell)
    }

    private func messageSender(_ item: IMJSON) -> IMJSON {
        if item["senderId"] == session.user["id"] {
            return session.displayedUser
        }
        return memberProfiles.first {
            $0["id"] == item["senderId"]
        } ?? .object(["id": item["senderId"]])
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        #if DEBUG
            historyCellBindings += 1
        #endif
        let cell =
            tableView.dequeueReusableCell(withIdentifier: "message",
                                          for: indexPath) as! IMMessageCell
        let item = items[indexPath.row]
        let own = item["senderId"] == session.user["id"]
        let sender = messageSender(item)
        let id = item["id"].text
        let localUpload = item["localVideoUpload"] == .bool(true)
        let localFile: URL?
        if localUpload {
            localFile = try? videoUploads.poster(id)
        } else if session.demo && IMMessageCell.inlineMediaKind(item) != nil {
            localFile = mediaPath(id: item["attachmentId"].text,
                                  filename: item["text"].text)
        } else {
            localFile = nil
        }
        cell.configure(item,
                       own: own,
                       sender: sender,
                       day: dayMarkers[indexPath.row],
                       receipt: receiptMark(item),
                       localMediaFile: localFile,
                       voiceDuration: recordedVoiceDurations[item["attachmentId"].text])
        cell.onSendRetry = { [weak self] in
            self?.retrySend(item)
        }
        if localUpload {
            cell.showVideoUpload(videoUploads.state(id))
            cell.onVideoUpload = { [weak self] in
                self?.videoUploads.toggle(id)
            }
        }
        if item["deleted"] == .bool(true) {
            let reedit: (() -> Void)? = own && !readOnly && recalledText[id] != nil
                ? { [weak self] in
                    self?.beginEditingRecalledMessage(id)
                }
                : nil
            cell.showRecallNotice(own: own,
                                  reedit: reedit)
        }
        cell.onPlayVideo = { [weak self] in
            guard let self,
                  self.hasCurrentConversationIdentity,
                  self.presentedViewController == nil,
                  let current = self.items.first(where: {
                      $0["id"].text == id
                  }),
                  IMMessageCell.inlineMediaKind(current) == .video else {
                return
            }
            self.view.byEndEditing(true)
            self.openAttachment(current)
        }
        cell.onContactCard = { [weak self] in
            self?.openContactCard(id)
        }
        cell.onSelectMessage = { [weak self] in
            self?.toggleMessageSelection(id)
        }
        cell.showMessageSelection(active: selectedMessageIDs != nil,
                                  selected: selectedMessageIDs?.contains(id) == true,
                                  enabled: canSelectForForwarding(item),
                                  animated: false)
        let voice = IMMessageCell.isPlayableVoice(item)
        if localUpload || voice || IMContactCard.message(item,
                                                         sender: sender) != nil {
            cell.configureBubbleMenu(id,
                                     makeMenu: { [weak self] in
                                         return self?.messageMenu(id)
                                     },
                                     visibility: { [weak self] configuration, interaction in
                                         self?.updateRecallMenuVisibility(configuration,
                                                                          interaction: interaction)
                                     })
        } else {
            cell.configureBubbleMenu(nil)
        }
        if voice {
            cell.showVoiceState(voicePlayback.state,
                                fraction: listenedFractions[id] ?? 0)
            if session.demo {
                let file = mediaPath(id: item["attachmentId"].text,
                                     filename: item["text"].text)
                cell.loadVoiceWaveform(from: file,
                                       for: id)
            } else if let file = IMMediaCache.cachedVoiceFile(item,
                                                              namespace: boundNamespace) {
                cell.loadVoiceWaveform(from: file,
                                       for: id)
            }
            cell.onVoice = { [weak self] in
                self?.toggleVoice(item)
            }
            cell.configureVoiceSeek { [weak self] fraction in
                self?.toggleVoice(item,
                                  seekTo: fraction)
            }
        }
        cell.onAvatar = { [weak self] user in
            guard let self,
                  self.hasCurrentConversationIdentity else {
                return
            }
            self.byIMPush(IMUserProfileVC(user: user,
                                          showsAvatarEditor: true))
        }
        return cell
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        guard items.indices.contains(indexPath.row) else {
            return
        }
        let item = items[indexPath.row]
        if selectedMessageIDs != nil {
            toggleMessageSelection(item["id"].text)
            return
        }
        if ["queued",
            "frozen"].contains(item["status"].text) {
            messageActions(item,
                           source: tableView.cellForRow(at: indexPath))
            return
        }
        if item["sealedAttachment"] == .bool(true) {
            perform { [weak self] in
                guard let self, self.hasCurrentConversationIdentity else {
                    return
                }
                let bytes = try await self.session.sealedChat.attachment(item)
                guard self.hasCurrentConversationIdentity else {
                    return
                }
                // 交由用户选择保存位置，不按远端声明的类型打开附件。
                let sheet = UIActivityViewController.make([bytes])
                sheet.popoverPresentationController?.sourceView = self.view
                self.present(sheet,
                             animated: true)
            }
            return
        }
        if IMMessageCell.isPlayableVoice(item) {
            toggleVoice(item)
            return
        }
        if IMContactCard.message(item,
                                 sender: messageSender(item)) != nil {
            openContactCard(item["id"].text)
            return
        }
        if IMMessageCell.isOpenableForwardBundle(item),
           presentedViewController == nil {
            view.byEndEditing(true)
            stopVoice()
            let screen = IMForwardHistoryVC(message: item)
            let navigation = UINavigationController.make(screen)
                .byModalPresentationStyle(.pageSheet)
            navigation.sheetPresentationController?.prefersGrabberVisible = true
            present(navigation,
                    animated: true)
            return
        }
        if (!item["attachmentId"].text.isEmpty || !item["attachmentURL"].text.isEmpty)
            && item["deleted"] != .bool(true)
            && item["contentUnavailable"] != .bool(true) {
            openAttachment(item)
            return
        }
        if item["type"].text == "text",
           canShowMessageMenu(item) {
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

    private func openContactCard(_ id: String) {
        guard hasCurrentConversationIdentity,
              presentedViewController == nil,
              let item = items.first(where: {
                  $0["id"].text == id
              }),
              item["status"].text.isEmpty || session.demo && item["status"].text == "demo",
              let card = IMContactCard.message(item,
                                               sender: messageSender(item)) else {
            return
        }
        view.byEndEditing(true)
        let detail = IMContactCardDetailVC(message: item,
                                           card: card)
        let navigation = UINavigationController.make(detail)
            .byModalPresentationStyle(.pageSheet)
        navigation.sheetPresentationController?.prefersGrabberVisible = true
        present(navigation,
                animated: true)
    }

    private func showUsernames(_ names: [String]) {
        if names.count == 1,
           let name = names.first {
            openUsername(name)
            return
        }
        let options = UIAlertController.make(title: IMStrings.text("username"),
                                             message: nil,
                                             style: .actionSheet)
        for name in names {
            options.addAction(UIAlertAction.make("@" + name) { [weak self] in
                self?.openUsername(name)
            })
        }
        options.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                             style: .cancel) {})
        IMUI.presentDialog(options,
                           on: self)
    }

    private func openUsername(_ name: String) {
        guard hasCurrentConversationIdentity else {
            return
        }
        byIMPush(IMFriendSearchVC(scope: .people,
                                  exactUsername: name))
    }

    func tableView(
        _ tableView: UITableView,
        contextMenuConfigurationForRowAt indexPath: IndexPath,
        point: CGPoint
    ) -> UIContextMenuConfiguration? {
        guard selectedMessageIDs == nil,
              items.indices.contains(indexPath.row) else {
            return nil
        }
        let item = items[indexPath.row]
        if let cell = tableView.cellForRow(at: indexPath) as? IMMessageCell,
           cell.excludesMessageMenu(at: point,
                                    in: tableView) {
            return nil
        }
        guard canShowMessageMenu(item) else {
            return nil
        }
        let id = item["id"].text
        return UIContextMenuConfiguration.make(identifier: id as NSString) { [weak self] _ in
            return self?.messageMenu(id)
        }
    }

    func tableView(
        _ tableView: UITableView,
        willDisplayContextMenu configuration: UIContextMenuConfiguration,
        animator: (any UIContextMenuInteractionAnimating)?
    ) {
        updateRecallMenuVisibility(configuration,
                                   interaction: tableView.contextMenuInteraction)
    }

    func tableView(
        _ tableView: UITableView,
        willEndContextMenuInteraction configuration: UIContextMenuConfiguration,
        animator: (any UIContextMenuInteractionAnimating)?
    ) {
        updateRecallMenuVisibility(configuration,
                                   interaction: nil)
    }

    private func updateRecallMenuVisibility(
        _ configuration: UIContextMenuConfiguration,
        interaction: UIContextMenuInteraction?
    ) {
        guard let interaction else {
            if activeRecallMenu === configuration {
                stopRecallMenuUpdates()
            }
            return
        }
        stopRecallMenuUpdates()
        guard let id = configuration.identifier as? String,
              let original = items.first(where: {
                  $0["id"].text == id
              }),
              let initialSeconds = recallRemainingSeconds(original) else {
            return
        }
        activeRecallMenu = configuration
        // UIKit keeps a snapshot of the visible menu. Rebuild it from current data only while it is visible.
        recallMenuUpdates = Task { [weak self, weak interaction, weak configuration] in
            var lastSeconds: Int? = initialSeconds
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(1))
                } catch {
                    return
                }
                guard let self,
                      let configuration,
                      let interaction,
                      interaction.view?.window != nil,
                      self.activeRecallMenu === configuration else {
                    return
                }
                guard let current = self.items.first(where: {
                    $0["id"].text == id
                }),
                      self.canShowMessageMenu(current) else {
                    interaction.dismissMenu()
                    return
                }
                let seconds = self.recallRemainingSeconds(current)
                if seconds != lastSeconds,
                   let menu = self.messageMenu(id) {
                    interaction.updateVisibleMenu { _ in
                        menu
                    }
                    lastSeconds = seconds
                }
                if seconds == nil {
                    return
                }
            }
        }
    }

    private func stopRecallMenuUpdates() {
        recallMenuUpdates?.cancel()
        recallMenuUpdates = nil
        activeRecallMenu = nil
    }

    private func canShowMessageMenu(_ item: IMJSON) -> Bool {
        return hasCurrentConversationIdentity && item["deleted"] != .bool(true)
            && item["localVideoUpload"] != .bool(true)
            && item["contentUnavailable"] != .bool(true) && item["forwardUnavailable"] != .bool(true)
            && !["frozen",
                 "queued",
                 "rejected",
                 "acceptedPendingSync"].contains(item["status"].text)
    }

    private func hasAcceptedReceipt(_ item: IMJSON) -> Bool {
        let status = item["status"].text
        return conversation["kind"].text != "self" && item["senderId"] == session.user["id"]
            && item["localVideoUpload"] != .bool(true)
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
        guard !session.demo,
              featureFlags["peer_read_receipts"] == .bool(true),
              conversation["kind"].text == "direct",
              !readOnly,
              hasCurrentConversationIdentity,
              view.window != nil,
              UIApplication.shared.applicationState == .active,
              navigationController?.topViewController === self else {
            applyPeerReadIDs([])
            return
        }
        let displayedIDs = (table.indexPathsForVisibleRows ?? []).compactMap { path -> String? in
            guard items.indices.contains(path.row),
                  hasAcceptedReceipt(items[path.row]) else {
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
        guard hasCurrentConversationIdentity,
              !Task.isCancelled,
              view.window != nil,
              UIApplication.shared.applicationState == .active,
              navigationController?.topViewController === self else {
            return
        }
        let returned = result?["readMessageIds"].list.map {
            $0.text
        } ?? []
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

    private func messageMenu(_ id: String) -> UIMenu? {
        guard selectedMessageIDs == nil,
              let item = items.first(where: {
                  $0["id"].text == id
              }) else {
            return nil
        }
        if item["localVideoUpload"] == .bool(true) {
            guard case .interrupted = videoUploads.state(id) else {
                return nil
            }
            let remove = UIAction(title: IMStrings.text("delete"),
                                  image: UIImage.make(symbol: "trash"),
                                  attributes: .destructive) { [weak self] _ in
                self?.videoUploads.remove(id)
            }
            return UIMenu(children: [remove])
        }
        guard canShowMessageMenu(item) else {
            return nil
        }
        let voice = IMMessageCell.isPlayableVoice(item)
        var keys = readOnly ? [] : ["reply"]
        if canPin(item),
           !pinWriting {
            keys.append(canUnpin(item) ? "unpinMessage" : "pin")
        }
        keys.append("delete")
        if !readOnly {
            keys.append("deleteForSelf")
        }
        if !voice {
            keys += ["favorite",
                     "report"]
        }
        if canSelectForForwarding(item) {
            keys += ["selectMessages",
                     "forward"]
        }
        guard !keys.isEmpty else {
            return nil
        }
        let symbols = ["reply": "arrowshape.turn.up.left", "delete": "arrow.uturn.backward", "deleteForSelf": "trash",
                       "pin": "pin", "unpinMessage": "pin.slash", "favorite": "bookmark",
                       "forward": "arrowshape.turn.up.right", "selectMessages": "checklist"]
        let actions = keys.map { key in
            let attributes: UIMenuElement.Attributes
            if key == "delete" && !canRecall(item) {
                attributes = .disabled
            } else {
                attributes = ["delete",
                              "deleteForSelf"].contains(key) ? .destructive : []
            }
            return UIAction.make(title: actionTitle(key,
                                                    item: item),
                                 image: key == "report" ? Self.reportMenuIcon : symbols[key]?.sysImg(),
                                 attributes: attributes) { [weak self] _ in
                Task { @MainActor in
                    guard let self,
                          let current = self.items.first(where: {
                              $0["id"] == item["id"]
                          }),
                          self.canShowMessageMenu(current) else {
                        return
                    }
                    if key == "reply",
                       self.readOnly {
                        return
                    }
                    self.messageAction(key,
                                       item: current)
                }
            }
        }
        return UIMenu.make(children: actions)
    }

    private func canRecall(_ item: IMJSON) -> Bool {
        return recallRemainingSeconds(item) != nil
    }

    private func recallRemainingSeconds(_ item: IMJSON) -> Int? {
        guard hasCurrentConversationIdentity,
              item["senderId"] == session.user["id"],
              item["forwardUnavailable"] != .bool(true),
              item["deleted"] != .bool(true),
              item["contentUnavailable"] != .bool(true),
              item["status"].text.isEmpty || session.demo && item["status"].text == "demo",
              !readOnly,
              !replacingDraft,
              recordingHold == nil else {
            return nil
        }
        return IMMessageRecallWindow.remainingSeconds(for: item)
    }

    private static let reportMenuIcon = IMReportComposerVC.makePoliceIcon(pointSize: 20)

    static func editableRecallText(_ item: IMJSON) -> String? {
        guard item["type"].text == "text",
              item["contactCard"] != .bool(true) else {
            return nil
        }
        let text = item["text"].text
        return text.isEmpty ? nil : text
    }

    private func actionTitle(
        _ key: String,
        item: IMJSON
    ) -> String {
        if key == "selectMessages" {
            return IMStrings.text("multiSelectMessages")
        }
        if key == "delete" {
            let title = IMStrings.text("recallMessage")
            guard let seconds = recallRemainingSeconds(item) else {
                return title
            }
            return title + "  " + String(format: "%d:%02d",
                                         seconds / 60,
                                         seconds % 60)
        }
        if key == "deleteForSelf" {
            return IMStrings.text("deleteAction")
        }
        if key == "favorite",
           item["favorite"] == .bool(true) {
            return IMStrings.text("removeFavorite")
        }
        return IMStrings.text(key)
    }

    private func messageActions(
        _ item: IMJSON,
        source: UIView?
    ) {
        let sheet = UIAlertController.make(title: nil,
                                           message: nil,
                                           style: .actionSheet)
        var keys =
            ["queued",
             "frozen"].contains(item["status"].text)
            ? ["reconcileOriginal"]
            : item["contentUnavailable"] == .bool(true)
                ? ["report"]
                : ["reply",
                   "favorite",
                   "react",
                   "report"]
                    + (canSelectForForwarding(item) ? ["selectMessages",
                                                       "forward"] : [])
        if item["status"].text == "queued",
           item["type"].text != "forward",
           item["originFamilyId"].text.isEmpty || item["originFamilyId"].text == boundFamily {
            keys.append("retryOriginalMessage")
            if ["unsent",
                "uploadUnknown",
                "uploaded",
                "notQueued"].contains(item["dispatchState"].text) {
                keys.append("cancelLocalSend")
            }
            if item["dispatchState"].text == "notQueued" {
                keys.removeAll {
                    $0 == "reconcileOriginal"
                }
            }
        }
        if canPin(item) {
            keys.append("pin")
        }
        if canShowMessageMenu(item) {
            keys.append("delete")
        }
        if canShowMessageMenu(item),
           !readOnly {
            keys.append("deleteForSelf")
        }
        if item["status"].text == "frozen",
           item["type"].text == "forward",
           item["freezeReason"].text == "forward_unknown" {
            keys.append("retryOriginalForward")
        }
        let metadata = (try? session.store.list("conversations",
                                                namespace: boundNamespace))?.first {
                                                    $0["id"].text == conversationID
                                                }
        if featureFlags["announcements"] == .bool(true),
           featureFlags["role_admission"] == .bool(true),
           metadata?["ownerId"] == session.user["id"],
           metadata?["kind"].text == "group",
           !readOnly,
           item["status"].text.isEmpty,
           item["deleted"] != .bool(true),
           item["contentUnavailable"] != .bool(true) {
            keys.append("publishAnnouncement")
        }
        for key in keys {
            let action = UIAlertAction.make(actionTitle(key,
                                                        item: item),
                                            style: ["delete",
                                                    "deleteForSelf"].contains(key) ? .destructive : .default) { [weak self] in
                self?.messageAction(key,
                                    item: item)
            }
            action.isEnabled = key != "delete" || canRecall(item)
            sheet.addAction(action)
        }
        sheet.addAction(
            UIAlertAction.make(IMStrings.text("cancel"),
                               style: .cancel) {
            })
        sheet.popoverPresentationController?.sourceView = source ?? view
        present(sheet,
                animated: true)
    }

    private func messageAction(
        _ key: String,
        item: IMJSON
    ) {
        guard session.namespace == boundNamespace else {
            return
        }
        let path = "messages/" + item["id"].text
        if key == "cancelLocalSend" {
            let id = item["clientMsgId"].text
            guard hasCurrentConversationIdentity,
                  !preparingComposerShares.contains(id) else {
                return
            }
            do {
                if let original = try session.store.originalOutbox(clientID: id,
                                                                   namespace: boundNamespace,
                                                                   pendingOnly: true) {
                    guard original["originFamilyId"].text == boundFamily else {
                        return
                    }
                    try session.store.cancelUnsent(original,
                                                   namespace: boundNamespace)
                }
                submittedComposerIDs.remove(id)
                localComposerShares.removeValue(forKey: id)
                clearDeferredFile(id)
                refreshComposerMessages()
            } catch {
                IMUI.alert(self,
                           message: IMStrings.text("sendAdmissionPaused"))
            }
        } else if key == "retryOriginalMessage" {
            retrySend(item)
        } else if key == "reconcileOriginal" {
            perform { [weak self] in
                guard let self,
                      self.session.namespace == self.boundNamespace else {
                    return
                }
                try await self.session.reconcileOriginalMessage(item["clientMsgId"].text)
                await self.refresh()
            }
        } else if key == "retryOriginalForward" {
            IMUI.confirm(self,
                         title: IMStrings.text("retryOriginalForward"),
                         message: IMStrings.text("forwardUnknown")) { [weak self] in
                self?.perform {
                    guard let self,
                          self.session.namespace == self.boundNamespace else {
                        return
                    }
                    try await IMForwardService().retryOriginal(item["clientMsgId"].text)
                    await self.refresh()
                }
            }
        } else if key == "publishAnnouncement" {
            publishAnnouncement(item)
        } else if key == "report" {
            byIMPush(
                IMReportComposerVC(targetType: "message",
                                   targetID: item["id"].text,
                                   targetUserID: item["senderId"].text,
                                   conversationID: conversationID,
                                   messageIDs: [item["id"].text]))
        } else if key == "selectMessages" {
            if canSelectForForwarding(item) {
                setMessageSelection([item["id"].text])
            }
        } else if key == "reply" {
            replyID = item["id"].text
            replyReference = .object(["messageId": item["id"], "sourceVersion": item["contentVersion"]])
            updateComposerNote()
            input.becomeFirstResponder()
        } else if key == "deleteForSelf" {
            confirmDeleteForSelf(item)
        } else if key == "delete" {
            confirmRecall(item,
                          fromShake: false)
        } else if key == "react" {
            IMUI.prompt(self,
                        title: IMStrings.text(key),
                        value: "👍") { [weak self] text in
                self?.perform {
                    guard let self,
                          self.session.namespace == self.boundNamespace else {
                        return
                    }
                    _ = try await self.session.action(path + "/reactions",
                                                      body: ["emoji": .string(text)])
                    await self.refresh()
                }
            }
        } else if key == "forward" {
            showForward(item)
        } else if key == "pin" || key == "unpinMessage" {
            choosePinScope(item,
                           unpinOnly: key == "unpinMessage",
                           source: view)
        } else {
            perform { [weak self] in
                guard let self,
                      self.session.namespace == self.boundNamespace else {
                    return
                }
                let removing = key == "favorite" && item["favorite"] == .bool(true)
                _ = try await self.session.action(path + "/" + key,
                                                  method: removing ? "DELETE" : "PUT")
                guard self.hasCurrentConversationIdentity else {
                    return
                }
                if key == "favorite" {
                    if let row = self.items.firstIndex(where: {
                        $0["id"] == item["id"]
                    }) {
                        self.items[row] = self.items[row].setting("favorite",
                                                                  .bool(!removing))
                    }
                    if !self.session.demo {
                        await self.session.synchronizeAuthoritatively()
                    }
                } else {
                    await self.refresh()
                }
            }
        }
    }

    private func confirmDeleteForSelf(_ item: IMJSON) {
        guard canShowMessageMenu(item),
              !readOnly else {
            return
        }
        let title = IMStrings.text("deleteAction")
        let alert = UIAlertController.make(title: title,
                                           message: IMStrings.text("deleteForSelfConfirm"),
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        alert.addAction(UIAlertAction.make(title,
                                           style: .destructive) { [weak self] in
            guard let self,
                  self.canShowMessageMenu(item),
                  !self.readOnly,
                  self.items.contains(where: {
                      $0["id"] == item["id"]
                  }) else {
                return
            }
            do {
                try self.session.deleteMessageForSelf(item,
                                                      conversation: self.conversationID,
                                                      namespace: self.boundNamespace)
                self.applyMessages(self.items,
                                   trackNewMessages: false)
                self.updatePinBar()
            } catch {
                IMUI.alert(self,
                           message: error.localizedDescription)
            }
        })
        present(alert,
                animated: true)
    }

    private func confirmRecall(
        _ message: IMJSON,
        fromShake: Bool
    ) {
        guard canRecall(message) else {
            return
        }
        let prompts = [
            "audio": "recallConfirmVoice", "image": "recallConfirmImage",
            "video": "recallConfirmVideo", "file": "recallConfirmFile",
        ]
        let key = prompts[message["type"].text] ?? (fromShake ? "recallConfirmLatest" : "recallConfirmMessage")
        let id = message["id"]
        let dialog = IMChatRecallConfirmationVC(prompt: IMStrings.text(key),
                                                remainingSeconds: { [weak self] in
                                                    guard let self,
                                                          let current = self.items.first(where: {
                                                              $0["id"] == id
                                                          }) else {
                                                        return nil
                                                    }
                                                    return self.recallRemainingSeconds(current)
                                                }) { [weak self] in
            self?.perform { [weak self] in
                guard let self,
                      self.hasCurrentConversationIdentity,
                      !self.readOnly else {
                    return
                }
                guard let current = self.items.first(where: {
                    $0["id"] == id
                }),
                      current["deleted"] != .bool(true),
                      current["contentUnavailable"] != .bool(true) else {
                    return
                }
                guard IMMessageRecallWindow.remainingSeconds(for: current) != nil else {
                    throw IMMessageRecallWindow.expiredError()
                }
                guard self.canRecall(current) else {
                    return
                }
                let originalText = Self.editableRecallText(message)
                try await self.session.recallMessage(message,
                                                     conversationID: self.conversationID)
                guard self.hasCurrentConversationIdentity else {
                    return
                }
                if let originalText {
                    self.recalledText[id.text] = originalText
                    self.table.reloadData()
                }
                await self.refresh()
            }
        }
        view.byEndEditing(true)
        setComposerPanel(nil)
        IMUI.presentDialog(dialog,
                           on: self)
    }

    private func canSelectForForwarding(_ message: IMJSON) -> Bool {
        return (session.demo || featureFlags["forwarding"] == .bool(true)) && canShowMessageMenu(message)
            && !message["id"].text.isEmpty
            && (Int(message["forwardBundleCount"].text) ?? 0) == 0
            && (message["status"].text.isEmpty || session.demo && message["status"].text == "demo")
    }

    private func setMessageSelection(_ selection: Set<String>?) {
        let active = selection != nil
        let changed = active != (selectedMessageIDs != nil)
        selectedMessageIDs = selection
        if active && changed {
            endComposerInteraction()
            view.byEndEditing(true)
            stopVoice()
        }
        updateMessageSelectionControls()
        if changed {
            updateLatestNotice()
        }
        updateVisibleMessageSelections(animated: changed)
    }

    private func updateMessageSelectionControls() {
        let active = selectedMessageIDs != nil
        let left = active ? cancelMessageSelectionItem : normalLeftItem
        let normalRight = conversation["kind"].text == "group" ? groupSettingsItem : nil
        let right = active ? forwardSelectionItem : normalRight
        if gk_navLeftBarButtonItem !== left {
            gk_navLeftBarButtonItem = left
        }
        if gk_navRightBarButtonItem !== right {
            gk_navRightBarButtonItem = right
        }
        forwardSelectionItem.isEnabled = selectedMessageIDs?.isEmpty == false && !isForwardingSelection
        cancelMessageSelectionItem.tintColor = IMUI.foreground
        forwardSelectionItem.tintColor = IMUI.foreground
        updateConversationTitle()
    }

    private func updateVisibleMessageSelections(animated: Bool) {
        for indexPath in table.indexPathsForVisibleRows ?? [] where items.indices.contains(indexPath.row) {
            let message = items[indexPath.row]
            let selected = selectedMessageIDs?.contains(message["id"].text) == true
            (table.cellForRow(at: indexPath) as? IMMessageCell)?
                .showMessageSelection(active: selectedMessageIDs != nil,
                                      selected: selected,
                                      enabled: canSelectForForwarding(message),
                                      animated: animated)
        }
    }

    private func toggleMessageSelection(_ id: String) {
        guard !isForwardingSelection,
              var selectedMessageIDs,
              let message = items.first(where: {
                  $0["id"].text == id
              }),
              canSelectForForwarding(message) else {
            return
        }
        if !selectedMessageIDs.insert(id).inserted {
            selectedMessageIDs.remove(id)
        }
        setMessageSelection(selectedMessageIDs)
    }

    private func chooseForwardMode() {
        guard let selectedMessageIDs,
              !selectedMessageIDs.isEmpty,
              !isForwardingSelection else {
            return
        }
        let messages = items.filter {
            selectedMessageIDs.contains($0["id"].text) && canSelectForForwarding($0)
        }
        guard !messages.isEmpty else {
            return
        }
        let allowsMerge = messages.count <= IMForwardService.maximumBundleSize
            && (session.demo || featureFlags["forward_bundles"] == .bool(true))
        endComposerInteraction()
        view.byEndEditing(true)
        let sheet = IMForwardModeSheetVC(allowsMerge: allowsMerge) { [weak self] merge in
            self?.chooseForwardRecipient(messages,
                                         merged: merge)
        }
        IMUI.presentDialog(sheet,
                           on: self)
    }

    private func showForward(_ displayed: IMJSON) {
        guard canSelectForForwarding(displayed) else {
            return
        }
        chooseForwardRecipient([displayed],
                               merged: false)
    }

    private func chooseForwardRecipient(
        _ messages: [IMJSON],
        merged: Bool
    ) {
        guard hasCurrentConversationIdentity,
              !isForwardingSelection else {
            return
        }
        let selection = selectedMessageIDs
        view.byEndEditing(true)
        isForwardingSelection = true
        if selectedMessageIDs != nil {
            updateMessageSelectionControls()
        }
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.isForwardingSelection = false
                if self.selectedMessageIDs != nil {
                    self.updateMessageSelectionControls()
                }
            }
            let contacts = await self.session.contactsSnapshot()
            let conversations = self.session.cachedConversationSnapshot()
            guard self.hasCurrentConversationIdentity,
                  self.view.window != nil,
                  self.navigationController?.topViewController === self,
                  self.selectedMessageIDs == selection,
                  self.presentedViewController == nil else {
                return
            }
            let own = self.session.displayedUser
            let ownID = own["id"].text
            let people = (ownID.isEmpty ? [] : [own]) + contacts.filter {
                let id = $0["id"].text
                return !id.isEmpty && id != ownID && $0["blocked"] != .bool(true)
            }.sorted { lhs, rhs in
                lhs.firstText("displayName",
                              "username").localizedStandardCompare(
                    rhs.firstText("displayName",
                                  "username")) == .orderedAscending
            }
            let groups = conversations.filter {
                $0["kind"].text == "group" && $0["readOnly"] != .bool(true)
            }
            let screen = IMForwardRecipientVC(contacts: people,
                                              groups: groups,
                                              count: messages.count) { [weak self] recipient in
                self?.sendForward(messages,
                                  to: recipient,
                                  merged: merged)
            }
            let navigation = UINavigationController.make(screen)
                .byModalPresentationStyle(.pageSheet)
            navigation.sheetPresentationController?.prefersGrabberVisible = true
            self.present(navigation,
                         animated: true)
        }
    }

    private func sendForward(
        _ messages: [IMJSON],
        to recipient: IMForwardRecipientVC.Recipient,
        merged: Bool
    ) {
        guard hasCurrentConversationIdentity,
              !isForwardingSelection else {
            return
        }
        isForwardingSelection = true
        if selectedMessageIDs != nil {
            updateMessageSelectionControls()
        }
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.isForwardingSelection = false
                if self.selectedMessageIDs != nil {
                    self.updateMessageSelectionControls()
                }
            }
            let target = recipient.isContact
                ? try await self.session.directConversation(user: recipient.value) : recipient.value
            guard self.hasCurrentConversationIdentity else {
                return
            }
            let targetID = target["id"].text
            let service = IMForwardService()
            if merged {
                try await service.sendBundle(messages,
                                             to: targetID)
            } else {
                let prepared = try await self.prepareIndividualForwards(messages,
                                                                        service: service)
                for source in prepared {
                    guard self.hasCurrentConversationIdentity else {
                        return
                    }
                    if self.session.demo {
                        try await self.session.send(source["text"].text,
                                                    conversation: targetID)
                    } else {
                        try await service.send(source,
                                               to: targetID)
                    }
                    self.selectedMessageIDs?.remove(source["id"].text)
                    self.updateVisibleMessageSelections(animated: false)
                }
            }
            if self.selectedMessageIDs != nil {
                self.setMessageSelection(nil)
            }
            if targetID == self.conversationID {
                self.syncProjectionChanged()
            }
            await self.refresh()
        }
    }

    private func prepareIndividualForwards(
        _ messages: [IMJSON],
        service: IMForwardService
    ) async throws -> [IMJSON] {
        if session.demo {
            return messages
        }
        var prepared: [IMJSON] = []
        for message in messages {
            guard hasCurrentConversationIdentity else {
                throw IMSession.SessionError.noInstance
            }
            prepared.append(try await service.prepare(message))
        }
        return prepared
    }

    private func beginEditingRecalledMessage(_ id: String) {
        guard hasCurrentConversationIdentity,
              !readOnly,
              !replacingDraft,
              selectedMessageIDs == nil,
              let original = recalledText[id],
              items.contains(where: {
                  $0["id"].text == id && $0["senderId"] == session.user["id"] && $0["deleted"] == .bool(true)
              }) else {
            return
        }
        let currentDraft = input.text ?? ""
        let choose: (IMDraftReplacementPolicy) -> Void = { [weak self] policy in
            guard let self,
                  self.hasCurrentConversationIdentity,
                  !self.readOnly,
                  self.recalledText[id] == original,
                  (self.input.text ?? "") == currentDraft else {
                return
            }
            self.replacingDraft = true
            self.perform {
                defer {
                    self.replacingDraft = false
                }
                guard self.hasCurrentConversationIdentity,
                      !self.readOnly,
                      self.recalledText[id] == original,
                      (self.input.text ?? "") == currentDraft else {
                    return
                }
                if policy == .saveCurrent {
                    try self.session.preserveEditingDraft(currentDraft,
                                                          conversationID: self.conversationID,
                                                          sourceMessageID: id)
                }
                self.input.byText(original)
                self.replyID = nil
                self.replyReference = .null
                self.selectedMentionIDs = []
                self.setInlineMentions([],
                                       text: original)
                self.mentionAll = false
                self.updateComposerNote()
                self.saveDraft()
                self.replacingDraft = false
                self.setVoiceInput(false,
                                   bringKeyboard: true)
            }
        }
        guard !currentDraft.isEmpty else {
            choose(.overwrite)
            return
        }
        let alert = UIAlertController.make(title: IMStrings.text("draftConflict"),
                                           message: nil,
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("overwriteDraft"),
                                           style: .destructive) {
            choose(.overwrite)
        })
        alert.addAction(UIAlertAction.make(IMStrings.text("save")) {
            choose(.saveCurrent)
        })
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        IMUI.presentDialog(alert,
                           on: self)
    }

    private func showChatMenu() {
        guard hasCurrentConversationIdentity else {
            return
        }
        view.byEndEditing(true)
        let menu = UIAlertController.make(title: nil,
                                          message: nil,
                                          style: .actionSheet)
        menu.addAction(UIAlertAction.make(IMStrings.text("chatSettings")) { [weak self] in
            self?.showChatSettings()
        })
        if featureFlags["peer_read_receipts"] == .bool(true),
           conversation["kind"].text == "direct",
           !readOnly {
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
            let view = session.personalValue("conversation_view",
                                             conversation: conversationID) ?? .null
            let archived = view["archived"] == .bool(true)
            let muted = IMSyncProtocol.date(view["mutedUntil"].text).map {
                $0 > Date()
            } ?? false
            let hidden = view["hidden"] == .bool(true)
            let manualUnread = view["manualUnread"] == .bool(true)
            let pinned = view["pinnedRank"] != .null
            let changes: [(String, [String: IMJSON])] = [(manualUnread ? "clearManualUnread" : "markManualUnread", ["manualUnread": .bool(!manualUnread)]),
                                                         (pinned ? "unpinChat" : "pinChat", ["pinnedRank": pinned ? .null : .number(0)]),
                                                         (archived ? "unarchiveChat" : "archiveChat", ["archived": .bool(!archived)]),
                                                         (muted ? "unmuteChat" : "muteChat", ["mutedUntil": muted ? .null : .string(Date().addingTimeInterval(86400).ISO8601Format())]),
                                                         (hidden ? "showChat" : "hideChat", ["hidden": .bool(!hidden)]),]
            for (title, change) in changes {
                menu.addAction(UIAlertAction.make(IMStrings.text(title)) { [weak self] in
                    self?.updateConversationPreference(change)
                })
            }
        }
        if !items.isEmpty {
            menu.addAction(UIAlertAction.make(IMStrings.text("clearChatHistory"),
                                              style: .destructive) { [weak self] in
                self?.confirmClearHistory()
            })
        }
        menu.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                          style: .cancel) {})
        menu.popoverPresentationController?.sourceView = conversationTitle
        present(menu,
                animated: true)
    }

    private func showReadSharing() {
        perform { [weak self] in
            guard let self,
                  self.hasCurrentConversationIdentity else {
                return
            }
            let path = "conversations/" + self.conversationID + "/read-sharing"
            let value = try await self.session.action(path,
                                                      method: "GET")
            guard self.hasCurrentConversationIdentity,
                  self.view.window != nil,
                  self.navigationController?.topViewController === self,
                  case let .bool(enabled) = value["enabled"] else {
                return
            }
            let alert = UIAlertController.make(title: IMStrings.text("readSharing"),
                                               message: IMStrings.text("readSharingDetail"),
                                               style: .alert)
            alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                               style: .cancel) {})
            alert.addAction(UIAlertAction.make(IMStrings.text(enabled ? "readSharingOff" : "readSharingOn")) { [weak self] in
                self?.perform {
                    guard let self,
                          self.hasCurrentConversationIdentity else {
                        return
                    }
                    _ = try await self.session.action(path,
                                                      method: "PUT",
                                                      body: ["enabled": .bool(!enabled)])
                }
            })
            self.present(alert,
                         animated: true)
        }
    }

    private func confirmClearHistory() {
        IMUI.confirm(self,
                     title: IMStrings.text("clearChatHistory"),
                     message: IMStrings.text("clearChatHistoryHelp")) { [weak self] in
            guard let self,
                  self.hasCurrentConversationIdentity else {
                return
            }
            do {
                try IMChatHistoryCutoff.clear(self.items,
                                              conversation: self.conversationID,
                                              namespace: self.boundNamespace)
                self.videoUploads.clear()
                self.focusMessageID = nil
                self.latestNoticeIDs.removeAll()
                self.applyMessages([],
                                   trackNewMessages: false)
            } catch {
                IMUI.alert(self,
                           message: error.localizedDescription)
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
        let current = (try? session.store.list("conversations",
                                               namespace: boundNamespace))?.first {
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
                values = try session.store.list("messages:" + conversationID,
                                                namespace: boundNamespace)
                    .filter {
                        $0["pinnedSelf"] == .bool(true) || $0["pinnedShared"] == .bool(true) || $0["pinned"] == .bool(true)
                    }
                    .filter {
                        $0["deleted"] != .bool(true)
                    }
                    .sorted {
                        $0.firstText("demoPinnedAt",
                                     "createdAt") > $1.firstText("demoPinnedAt",
                                                                 "createdAt")
                    }
            } else {
                let response = try await session.action("conversations/" + conversationID + "/pins",
                                                        method: "GET")
                guard case .array(let rows) = response["items"],
                      rows.allSatisfy({
                          $0["conversationId"].text == conversationID && !$0["id"].text.isEmpty
                      })
                else {
                    throw IMSession.SessionError.invalidInstance
                }
                values = rows
            }
            guard hasCurrentConversationIdentity,
                  !Task.isCancelled,
                  generation == pinChangeGeneration else {
                return
            }
            hasPinSnapshot = true
            pinnedMessages = values
        } catch {
            guard hasCurrentConversationIdentity,
                  !Task.isCancelled,
                  generation == pinChangeGeneration else {
                return
            }
            if let failure = error as? IMAPIError,
               failure.status == 0 {
                pinnedMessages = pinnedMessages.map { item in
                    IMForwardService.isForward(item)
                        ? item.setting("contentUnavailable",
                                       .bool(true)).setting("text",
                                                            .null) : item
                }
            } else {
                hasPinSnapshot = false
                pinnedMessages = []
            }
        }
        updatePinBar()
    }

    private func updatePinBar() {
        let visiblePins = IMChatHistoryCutoff.removeDeleted(pinnedMessages,
                                                            conversation: conversationID,
                                                            namespace: boundNamespace)
        let available = visiblePins.filter { message in
            message["pinnedSelf"] == .bool(true)
                || canSharePins && (message["pinnedShared"] == .bool(true) || message["pinned"] == .bool(true))
        }
        pinBar.display(visiblePins,
                       unpinIDs: Set(available.map {
                           $0["id"].text
                       }))
        if previewsPin,
           let id = previewMessageID,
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
        let pin = pinnedMessages.first {
            $0["id"] == message["id"]
        } ?? (hasPinSnapshot ? .null : message)
        return pin["pinnedSelf"] == .bool(true)
            || canSharePins && (pin["pinnedShared"] == .bool(true) || pin["pinned"] == .bool(true))
    }

    private func choosePinScope(
        _ message: IMJSON,
        unpinOnly: Bool,
        source: UIView
    ) {
        guard canPin(message),
              !pinWriting else {
            return
        }
        let pin = pinnedMessages.first {
            $0["id"] == message["id"]
        } ?? (hasPinSnapshot ? .null : message)
        let personal = pin["pinnedSelf"] == .bool(true)
        let shared = pin["pinnedShared"] == .bool(true) || pin["pinned"] == .bool(true)
        if conversation["kind"] == .string("self") {
            if !unpinOnly || personal {
                changePin(message,
                          scope: "self",
                          remove: personal)
            }
            return
        }
        let menu = UIAlertController.make(title: IMStrings.text(unpinOnly ? "unpinMessage" : "pin"),
                                          message: nil,
                                          style: .actionSheet)
        if !unpinOnly || personal {
            menu.addAction(UIAlertAction.make(IMStrings.text(personal ? "unpinOnlyMe" : "pinOnlyMe")) { [weak self] in
                self?.changePin(message,
                                scope: "self",
                                remove: personal)
            })
        }
        if canSharePins && (!unpinOnly || shared) {
            menu.addAction(UIAlertAction.make(IMStrings.text(shared ? "unpinForEveryone" : "pinForEveryone")) { [weak self] in
                self?.changePin(message,
                                scope: "shared",
                                remove: shared)
            })
        }
        menu.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                          style: .cancel) {})
        menu.popoverPresentationController?.sourceView = source
        present(menu,
                animated: true)
    }

    private func changePin(
        _ message: IMJSON,
        scope: String,
        remove: Bool
    ) {
        guard !pinWriting,
              canPin(message) else {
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
                guard var latest = try self.session.store.list(collection,
                                                               namespace: self.boundNamespace)
                    .first(where: {
                        $0["id"].text == id && $0["deleted"] != .bool(true)
                    })
                else {
                    throw IMSession.SessionError.invalidInstance
                }
                latest = latest.setting(scope == "self" ? "pinnedSelf" : "pinnedShared",
                                        .bool(!remove))
                if scope == "shared" {
                    latest = latest.setting("pinned",
                                            .bool(!remove))
                }
                if !remove {
                    latest = latest.setting("demoPinnedAt",
                                            .string(ISO8601DateFormatter.make()
                                                .string(from: Date())))
                }
                try self.session.store.save([latest],
                                            collection: collection,
                                            namespace: self.boundNamespace)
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
              message["contentUnavailable"] != .bool(true),
              message["forwardUnavailable"] != .bool(true)
        else {
            return
        }
        view.byEndEditing(true)
        if scrollToPinnedMessage(message) {
            return
        }
        let cutoff = IMChatHistoryCutoff.load(conversationID,
                                              namespace: boundNamespace)
        if !session.demo,
           cutoff.map({
               IMChatHistoryCutoff.includes(message,
                                            after: $0)
           }) != false {
            perform { [weak self] in
                guard let self,
                      self.hasCurrentConversationIdentity else {
                    return
                }
                let source = try await IMMessageListService().locate(message)
                guard self.hasCurrentConversationIdentity,
                      source.message["deleted"] != .bool(true),
                      source.message["contentUnavailable"] != .bool(true)
                else {
                    return
                }
                self.applyMessages(self.session.cachedMessages(self.conversationID),
                                   trackNewMessages: false)
                if !self.scrollToPinnedMessage(source.message) {
                    self.showPinnedDetail(source.message)
                }
            }
        } else {
            showPinnedDetail(message)
        }
    }

    private func scrollToPinnedMessage(_ message: IMJSON) -> Bool {
        if usesWindow,
           !items.contains(where: {
               $0["id"] == message["id"]
           }),
           !message["id"].text.isEmpty {
            focusMessageID = message["id"].text
            applyMessages(displayedHistory(),
                          trackNewMessages: false)
            focusMessageID = nil
        }
        guard let row = items.firstIndex(where: {
            $0["id"] == message["id"]
        }) else {
            return false
        }
        let path = IndexPath(row: row,
                             section: 0)
        table.byLayoutIfNeeded()
            .byScrollToRow(path,
                           at: .middle,
                           animated: false)
        table.byLayoutIfNeeded()
        (table.cellForRow(at: path) as? IMMessageCell)?.emphasizeLocation()
        return true
    }

    private func showPinnedDetail(_ message: IMJSON) {
        let sheet = UIAlertController.make(title: IMStrings.text("pin"),
                                           message: IMChatPinBar.preview(message),
                                           style: .alert)
        if !message["attachmentId"].text.isEmpty || !message["attachmentURL"].text.isEmpty {
            sheet.addAction(UIAlertAction.make(IMStrings.text("attachment")) { [weak self] in
                self?.openAttachment(message,
                                     fromPin: true)
            })
        }
        sheet.addAction(UIAlertAction.make(IMStrings.text("close"),
                                           style: .cancel) {})
        present(sheet,
                animated: true)
    }

    func textViewDidChange(_ textView: UITextView) {
        composerChanged()
    }

    private func composerChanged() {
        input.updateTextLayout()
        let composerText = input.text ?? ""
        synchronizeInlineMentions(with: composerText)
        saveDraft()
        let text = composerText.trimmingCharacters(in: .whitespacesAndNewlines)
        typingUntil = text.isEmpty ? nil : .now.advanced(by: .seconds(5))
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        updateSendButton()
    }

    func textView(
        _ textView: UITextView,
        shouldChangeTextIn range: NSRange,
        replacementText string: String
    ) -> Bool {
        let text = textView.text ?? ""
        let document = text as NSString
        pendingInlineEdit = nil
        if text == inlineMentionText,
           range.location >= 0,
           range.location <= document.length,
           range.length >= 0,
           range.length <= document.length - range.location {
            pendingInlineEdit = (document.replacingCharacters(in: range,
                                                              with: string),
                                 IMChatMentionDraft.afterEdit(inlineMentions,
                                                              replacing: range,
                                                              with: string))
        }
        return true
    }

    private func setInlineMentions(
        _ occurrences: [IMChatMentionDraft.Occurrence],
        text: String
    ) {
        inlineMentions = occurrences.filter {
            $0.userID != boundNamespace.account && $0.isValid(in: text)
        }
        inlineMentionText = text
        pendingInlineEdit = nil
    }

    private func synchronizeInlineMentions(with text: String) {
        let existing = inlineMentions
        if let pendingInlineEdit,
           pendingInlineEdit.text == text {
            setInlineMentions(pendingInlineEdit.occurrences,
                              text: text)
        } else if text != inlineMentionText {
            setInlineMentions([],
                              text: text)
        } else {
            pendingInlineEdit = nil
        }
        if inlineMentions != existing {
            if existing.contains(where: {
                $0.userID == Self.mentionEveryoneID
            }) {
                mentionAll = inlineMentions.contains {
                    $0.userID == Self.mentionEveryoneID
                }
            }
            refreshMentionSelection()
        }
    }

    private func startLocationPolling() {
        locationPolling?.cancel()
        guard !session.demo,
              conversation["kind"].text == "direct" else {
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
        guard hasCurrentConversationIdentity,
              view.window != nil else {
            peerLocation = nil
            updateConversationTitle()
            return
        }
        let value = try? await IMLocationService().peerLocation(conversationID: conversationID)
        guard !Task.isCancelled,
              hasCurrentConversationIdentity,
              view.window != nil else {
            return
        }
        peerLocation = value
        updateConversationTitle()
    }

    private var directPeer: IMJSON {
        let peer = conversation["peer"]
        let id = peer["id"].text
        return memberProfiles.first {
            let candidate = $0["id"].text
            return !candidate.isEmpty && (id.isEmpty ? candidate != boundNamespace.account : candidate == id)
        } ?? peer
    }

    private func startPresencePolling() {
        presencePolling?.cancel()
        guard !session.demo,
              conversation["kind"].text == "direct" else {
            return
        }
        presencePolling = Task { [weak self] in
            while !Task.isCancelled {
                if UIApplication.shared.applicationState == .active {
                    await self?.refreshPresence()
                }
                do {
                    try await Task.sleep(for: .seconds(5))
                } catch {
                    return
                }
            }
        }
    }

    private func refreshPresence() async {
        let id = directPeer["id"].text.lowercased()
        guard !id.isEmpty,
              hasCurrentConversationIdentity,
              view.window != nil else {
            return
        }
        let result = try? await IMPresence.shared.statuses(for: [id])
        guard !Task.isCancelled,
              hasCurrentConversationIdentity,
              view.window != nil,
              id == directPeer["id"].text.lowercased() else {
            return
        }
        // 未查到租约时不展示未经证实的离线状态。
        peerOnline = result?[id]
        updateConversationTitle()
    }

    // 直接查询当前实例能力，不等待消息同步、历史分页或成员列表。
    private func startCapabilityPolling() {
        capabilitiesPolling?.cancel()
        guard !session.demo,
              let family = session.currentCredentialPair?.familyID else {
            return
        }
        capabilitiesPolling = Task { [weak self, session] in
            while !Task.isCancelled {
                let response = try? await session.action("capabilities",
                                                         method: "GET",
                                                         synchronizationFamily: family)
                guard !Task.isCancelled,
                      self?.hasCurrentConversationIdentity == true,
                      session.currentCredentialPair?.familyID == family else {
                    return
                }
                if let response {
                    self?.featureFlags = response["features"]
                }
                do {
                    try await Task.sleep(for: .seconds(response == nil ? 3 : 15))
                } catch {
                    return
                }
            }
        }
    }

    private func startActivityPolling() {
        activityPolling?.cancel()
        guard !session.demo,
              conversation["kind"] != .string("self") else {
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
        guard hasCurrentConversationIdentity,
              !Task.isCancelled else {
            return
        }
        guard IMSyncCoordinator.shared.connectionStatus == .connected else {
            chatActivity = ""
            updateActivityLabel()
            return
        }
        let now = ContinuousClock.now
        let typing = input.isFirstResponder && typingUntil.map {
            $0 > now
        } == true
        let current = activeUploads > 0 ? "uploading" : typing ? "typing" : ""
        let path = "conversations/" + conversationID + "/activity"
        let renew = !current.isEmpty && activitySentAt.map {
            $0.duration(to: now) >= .seconds(3)
        } == true
        if !readOnly && (current != advertisedActivity || renew) {
            do {
                _ = try await session.action(path,
                                             method: "PUT",
                                             body: ["kind": .string(current)])
                guard hasCurrentConversationIdentity,
                      !Task.isCancelled else {
                    return
                }
                advertisedActivity = current
                activitySentAt = now
            } catch {
                // The server lets old activity expire when a write cannot be delivered.
            }
        }
        do {
            let value = try await session.action(path,
                                                 method: "GET")
            guard hasCurrentConversationIdentity,
                  !Task.isCancelled else {
                return
            }
            chatActivity = value["kind"].text
        } catch {
            guard hasCurrentConversationIdentity,
                  !Task.isCancelled else {
                return
            }
            chatActivity = ""
        }
        updateActivityLabel()
    }

    private var videoCallAvailable: Bool {
        return !session.demo && !readOnly && conversation["kind"].text == "direct"
            && featureFlags["video_calls"] == .bool(true)
    }

    private var audioCallAvailable: Bool {
        return !session.demo && !readOnly && conversation["kind"].text == "direct"
            && featureFlags["audio_calls"] == .bool(true)
    }

    private func updateActivityLabel() {
        let status = IMSyncCoordinator.shared.connectionStatus
        let connection = session.demo ? nil : status.titleKey
        let canRetry = !session.demo && !cloudHistoryUnavailable && status == .failed
        let activity = chatActivity == "typing" ? "chatPeerTyping" : chatActivity == "uploading" ? "chatPeerUploading" : nil
        let connectionKey = cloudHistoryUnavailable ? "cloudUnavailable" : connection
        let key = connectionKey ?? activity
        statusNote.byText(key.map(IMStrings.text) ?? "")
            .byHidden(key == nil || canRetry)
            .byAccessibilityIdentifier(connectionKey != nil ? "chat.connectionStatus" : "chat.activity")
        retryConnection.byHidden(!canRetry)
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
        byIMPush(
            IMChatSettingsVC(user: peer,
                             conversationID: conversationID,
                             recoverDrafts: { [weak self] in
                                 self?.showSavedEditingDrafts()
                             }))
    }

    private func showSavedEditingDrafts() {
        guard session.namespace == boundNamespace,
              let settings = navigationController?.topViewController as? IMChatSettingsVC else {
            return
        }
        let picker = IMSavedEditingDraftsVC(conversationID: conversationID) { [weak self] item in
            guard let self else {
                return
            }
            let restore = { [weak self] in
                guard let self,
                      self.session.namespace == self.boundNamespace else {
                    return
                }
                do {
                    let text = try self.session.restoreEditingDraft(id: item["id"].text,
                                                                    conversationID: self.conversationID)
                    self.setInlineMentions([],
                                           text: text)
                    self.input.byText(text)
                    self.saveDraft()
                    self.refreshMentionSelection()
                    self.navigationController?.popToViewControllerByAnimated(self)
                } catch {
                    IMUI.alert(self,
                               message: error.localizedDescription)
                }
            }
            if (self.input.text ?? "").isEmpty {
                restore()
            } else {
                IMUI.confirm(self.navigationController?.visibleViewController ?? self,
                             title: IMStrings.text("draftConflict"),
                             message: IMStrings.text("restoreEditingDraft"),
                             action: restore)
            }
        }
        settings.byIMPush(picker)
    }

    private func showGroup() {
        guard hasCurrentConversationIdentity else {
            return
        }
        view.byEndEditing(true)
        let settings = IMGroupVC(conversation: conversation) { [weak self] members in
            guard let self,
                  self.hasCurrentConversationIdentity,
                  let presenter = self.navigationController?.topViewController else {
                return
            }
            let search = IMGroupChatSearchVC(conversationID: self.conversationID,
                                             members: members + self.memberProfiles) { [weak self] message in
                guard let self,
                      self.hasCurrentConversationIdentity else {
                    return
                }
                self.localSearchResult = message
                self.navigationController?.popToViewController(self,
                                                               animated: true)
            }
            presenter.byIMPush(search)
        }
        byIMPush(settings)
    }

    private func activeMentionQuery() -> (range: Range<String.Index>, keyword: String)? {
        guard conversation["kind"].text == "group",
              featureFlags["mentions"] == .bool(true),
              hasCurrentConversationIdentity,
              !readOnly,
              !replacingDraft,
              !voiceInput,
              input.isFirstResponder,
              input.markedTextRange == nil,
              let selection = input.selectedTextRange,
              selection.isEmpty
        else {
            return nil
        }
        let caret = input.offset(from: input.beginningOfDocument,
                                 to: selection.start)
        let text = input.text ?? ""
        guard let query = IMChatMentionDraft.query(in: text,
                                                   caret: caret),
              !inlineMentions.contains(where: {
                  $0.range == NSRange(query.range,
                                      in: text)
              })
        else {
            return nil
        }
        return query
    }

    private func updateMentionSuggestions() {
        guard let query = activeMentionQuery() else {
            resetMentionSuggestions()
            return
        }
        loadMentionRoster()
        let options = (mentionRoster ?? []).filter { person in
            let id = person["id"].text
            return !id.isEmpty && id != boundNamespace.account && person["state"].text != "tombstoned"
                && (query.keyword.isEmpty || IMUI.match(query.keyword,
                                                        in: person["displayName"].text) != nil
                    || IMUI.match(query.keyword,
                                  in: person["username"].text) != nil)
        }.sorted {
            $0.firstText("displayName",
                         "username",
                         "id")
                .localizedStandardCompare($1.firstText("displayName",
                                                       "username",
                                                       "id")) == .orderedAscending
        }
        let allTitle = IMStrings.text("mentionAll")
        let mayMentionEveryone = !mentionAll && conversation["ownerId"].text == boundNamespace.account
            && featureFlags["role_admission"] == .bool(true)
            && (query.keyword.isEmpty || IMUI.match(query.keyword,
                                                    in: allTitle) != nil
                || "all".hasPrefix(query.keyword.lowercased()))
        let everyone: IMJSON = .object([
            "id": .string(Self.mentionEveryoneID), "displayName": .string(allTitle), "username": .string("all")
        ])
        renderMentionSuggestions(mayMentionEveryone ? [everyone] + options : options)
    }

    private func resetMentionSuggestions() {
        mentionRosterTask?.cancel()
        mentionRosterTask = nil
        mentionRoster = nil
        renderMentionSuggestions([])
    }

    private func loadMentionRoster() {
        guard mentionRoster == nil,
              mentionRosterTask == nil else {
            return
        }
        mentionRosterTask = Task { [weak self] in
            guard let self else {
                return
            }
            let service = IMGroupGovernanceService(session: self.session)
            var after = ""
            var people: [IMJSON] = []
            var visitedCursors = Set<String>()
            do {
                repeat {
                    let suffix = "members?limit=100" + (after.isEmpty ? "" : "&after=" + after)
                    let page = try await service.read(self.conversationID,
                                                      suffix: suffix)
                    people += page["items"].list
                    after = page["nextCursor"].text
                } while !after.isEmpty && visitedCursors.insert(after).inserted
            } catch {
                people = []
            }
            guard !Task.isCancelled,
                  self.hasCurrentConversationIdentity else {
                return
            }
            var seen = Set<String>()
            self.mentionRoster = people.filter {
                seen.insert($0["id"].text).inserted
            }
            self.mentionRosterTask = nil
            self.updateMentionSuggestions()
        }
    }

    private func renderMentionSuggestions(_ options: [IMJSON]) {
        guard visibleMentionSuggestions != options else {
            return
        }
        let atLatest = isAtLatest
        visibleMentionSuggestions = options
        for row in mentionSuggestionStack.arrangedSubviews {
            row.removeFromSuperview()
        }
        for person in options {
            let name = person.firstText("displayName",
                                        "username",
                                        "id")
            let handle = person["username"].text
            let title = handle.isEmpty || handle == name ? name : name + "  @" + handle
            let row = IMUI.button(title) { [weak self] in
                self?.insertMention(person)
            }.byAccessibilityIdentifier("chat.mention." + person["id"].text)
                .byContentHorizontalAlignment(.leading)
            row.snp.makeConstraints { make in
                make.height.greaterThanOrEqualTo(44)
            }
            mentionSuggestionStack.addArrangedSubview(row)
        }
        mentionSuggestions.setContentOffset(.zero,
                                            animated: false)
        mentionSuggestionsHeight?.update(offset: min(180,
                                                     8 + CGFloat(options.count * 46)))
        mentionSuggestions.byHidden(options.isEmpty)
        view.layoutIfNeeded()
        if atLatest {
            scrollToLatest()
        }
    }

    private func insertMention(_ person: IMJSON) {
        guard let query = activeMentionQuery(),
              visibleMentionSuggestions.contains(person) else {
            return
        }
        let id = person["id"].text
        let token = "@" + person.firstText("username",
                                           "displayName",
                                           "id")
        let replacement = token + " "
        let text = input.text ?? ""
        let range = NSRange(query.range,
                            in: text)
        let replaced = text.replacingCharacters(in: query.range,
                                                with: replacement)
        let caret = range.location + replacement.utf16.count
        let shifted = IMChatMentionDraft.afterEdit(inlineMentions,
                                                   replacing: range,
                                                   with: replacement)
        selectedMentionIDs.removeAll {
            $0 == id
        }
        setInlineMentions(shifted + [.init(userID: id,
                                           token: token,
                                           location: range.location)],
                          text: replaced)
        mentionAll = inlineMentions.contains {
            $0.userID == Self.mentionEveryoneID
        }
        input.byText(replaced)
        if let position = input.position(from: input.beginningOfDocument,
                                         offset: caret) {
            input.selectedTextRange = input.textRange(from: position,
                                                      to: position)
        }
        refreshMentionSelection()
        composerChanged()
    }

    private func refreshMentionSelection() {
        updateComposerNote()
    }

    private func updateComposerNote() {
        let message: String
        if let replyID {
            let quoted = items.first {
                $0["id"].text == replyID
            }?["text"].text ?? ""
            message = quoted.isEmpty ? IMStrings.text("reply") : IMStrings.text("reply") + " · " + quoted
        } else if mentionAll {
            message = IMStrings.text("mentionAll")
        } else {
            message = selectedMentionIDs.map { id in
                memberProfiles.first {
                    $0["id"].text == id
                }?.firstText("displayName",
                             "username")
                    ?? IMStrings.text("member")
            }.joined(separator: ", ")
        }
        note.byText(message)
            .byHidden(message.isEmpty)
    }

    private func publishAnnouncement(_ source: IMJSON) {
        perform { [weak self] in
            guard let self,
                  self.session.namespace == self.boundNamespace else {
                return
            }
            let service = IMAnnouncementService()
            let current = try await service.load(self.conversationID)
            guard self.session.namespace == self.boundNamespace else {
                return
            }
            IMUI.confirm(self,
                         title: IMStrings.text("publishAnnouncement"),
                         message: IMStrings.text("announcementReference") + "\n"
                             + String(source["text"].text.prefix(200))) { [weak self] in
                self?.perform { [weak self] in
                    guard let self,
                          self.session.namespace == self.boundNamespace else {
                        return
                    }
                    _ = try await service.publish(source,
                                                  expectedVersion: current["version"].text)
                    await self.refresh()
                }
            }
        }
    }

    private var composerTools: [IMChatComposerPanels.Tool] {
        let tools = [("photos", "composerPhotos", "photo"),
                     ("camera", "composerCamera", "camera"),
                     ("call", "composerVideoCall", "video"),
                     ("audioCall", "composerAudioCall", "phone"),
                     ("location", "composerLocation", "mappin.and.ellipse"),
                     ("transfer", "composerTransfer", "arrow.left.arrow.right"),
                     ("saved", "saved", "bookmark"),
                     ("card", "composerContactCard", "person.crop.rectangle"),
                     ("file", "file", "doc"),
                     ("video", "composerLibraryVideo", "film"),]
        return tools.filter { tool in
            return (tool.0 != "call" || videoCallAvailable)
                && (tool.0 != "audioCall" || audioCallAvailable)
        }.map {
            return .init(id: $0.0,
                         title: IMStrings.text($0.1),
                         icon: $0.2)
        }
    }

    private func openComposerTool(_ id: String) {
        guard hasCurrentConversationIdentity,
              !readOnly,
              !replacingDraft else {
            return
        }
        if id == "transfer" {
            JobsToast.show(text: IMStrings.text("composerTransferComingSoon"),
                           in: view.window,
                           config: JobsToast.Config().byDuration(1.6)
                               .byBackgroundColor(IMUI.greenFill))
            return
        }
        setComposerPanel(nil,
                         animated: false)
        switch id {
        /// 仅当前私聊允许使用服务端支持的通话模式。
        case "call", "audioCall":
            let mode: IMVideoCallVC.Mode = id == "audioCall" ? .audio : .video
            if mode == .audio ? audioCallAvailable : videoCallAvailable,
               presentedViewController == nil,
               let destination = IMVideoCallVC(conversation: conversationID,
                                               mode: mode,
                                               peer: directPeer) {
                present(destination,
                        animated: true)
            }
        /// Import a photo or a video through the system photo picker.
        case "photos", "video":
            let config = PHPickerConfiguration.make(filter: id == "video" ? .videos : .any(of: [.images,
                                                                                                .videos]))
                .byPreferredAssetRepresentationMode(.current)
            let photo = PHPickerViewController.make(configuration: config)
                .byDelegate(self)
            present(photo,
                    animated: true)
        /// Capture a photo with the shared camera permission and picker flow.
        case "camera":
            captureComposerPhoto()
        /// Open the scoped system document picker.
        case "file":
            present(UIDocumentPickerViewController.makeImporting(delegate: self),
                    animated: true)
        /// Share one location after the sender confirms.
        case "location":
            shareComposerLocation()
        /// Revalidate a favorite before forwarding it.
        case "saved":
            pickComposerFavorite()
        /// Send the filled-in personal card to this conversation.
        case "card":
            sendContactCard()
        /// Unknown identifiers do not invoke an action.
        default:
            return
        }
    }

    private func captureComposerPhoto() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            IMUI.alert(self,
                       message: IMStrings.text("avatarCameraUnavailable"))
            return
        }
        MediaPickerService.pickFromCamera(from: self) { [weak self] image in
            guard let self,
                  self.hasCurrentConversationIdentity,
                  let bytes = image.jpegData(compressionQuality: 0.88) else {
                return
            }
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
            do {
                try bytes.write(to: file,
                                options: .atomic)
                self.sendFile(file,
                              type: "image",
                              deleteSource: true)
            } catch {
                IMUI.alert(self,
                           message: error.localizedDescription)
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
                guard !Task.isCancelled,
                      let self else {
                    return
                }
                self.composerLocationTask = nil
                guard self.canPresentComposerLocation else {
                    return
                }
                self.confirmComposerShare(location.absoluteString,
                                          title: IMStrings.text("composerLocation"))
            } catch {
                guard !Task.isCancelled,
                      let self else {
                    return
                }
                self.composerLocationTask = nil
                if self.canPresentComposerLocation {
                    IMUI.alert(self,
                               message: error.localizedDescription)
                }
            }
        }
    }

    private var canPresentComposerLocation: Bool {
        return hasCurrentConversationIdentity && !readOnly && !replacingDraft
            && navigationController?.topViewController === self && viewIfLoaded?.window != nil
            && presentedViewController == nil && UIApplication.shared.applicationState == .active
    }

    private func cancelComposerLocation() {
        composerLocationTask?.cancel()
        composerLocationTask = nil
    }

    private func confirmComposerShare(
        _ text: String,
        title: String
    ) {
        let alert = UIAlertController.make(title: title,
                                           message: text,
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("send")) { [weak self] in
            self?.sendComposerShare(text)
        })
        IMUI.presentDialog(alert,
                           on: self)
    }

    private func sendContactCard() {
        let card = IMContactCard.own(session.displayedUser)
        guard !card.text.isEmpty,
              card.sender["id"] == session.user["id"] else {
            return
        }
        sendComposerShare(card.text,
                          contactCardDetails: true)
    }

    private func sendComposerShare(
        _ text: String,
        contactCardDetails: Bool? = nil
    ) {
        guard canSendFromComposer else {
            return
        }
        let id = UUID().uuidString
        var fields: [String: IMJSON] = [
            "id": .string(id), "clientMsgId": .string(id), "senderId": session.user["id"],
            "conversationId": .string(conversationID), "type": .string("text"), "text": .string(text),
            "createdAt": .string(ISO8601DateFormatter.make()
                .string(from: Date())),
            "status": .string("queued"), "localComposerShare": .bool(true)
        ]
        if let contactCardDetails {
            fields["contactCard"] = .bool(true)
            fields["contactCardDetails"] = .bool(contactCardDetails)
        }
        localComposerShares[id] = .object(fields)
        submitLocalComposerShare(id)
    }

    private func submitLocalComposerShare(_ id: String) {
        guard canSendFromComposer,
              let share = localComposerShares[id],
              preparingComposerShares.insert(id).inserted else {
            return
        }
        refreshComposerMessages()
        scrollToLatest()
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.preparingComposerShares.remove(id)
                self.refreshComposerMessages()
            }
            do {
                let card = share["contactCard"] == .bool(true) ? share["contactCardDetails"] == .bool(true) : nil
                try await Self.submitComposerShare(share["text"].text,
                                                   conversation: self.conversationID,
                                                   session: self.session,
                                                   contactCardDetails: card,
                                                   clientID: id,
                                                   canSend: {
                                                       self.canSendFromComposer
                                                   },
                                                   didEnqueue: {
                                                       self.exposeComposerMessage(id)
                                                   })
            } catch {
                if self.submittedComposerIDs.contains(id) {
                    return
                }
                if let failure = error as? IMAPIError,
                   [0,
                    408,
                    429,
                    500,
                    502,
                    503,
                    504].contains(failure.status),
                   failure.transportFailure != .certificate {
                    return
                }
                self.localComposerShares.removeValue(forKey: id)
                throw error
            }
        }
    }

    static func submitComposerShare(
        _ text: String,
        conversation: String,
        session: IMSession,
        contactCardDetails: Bool? = nil,
        clientID: String = UUID().uuidString,
        canSend: () -> Bool,
        didEnqueue: (() -> Void)? = nil
    ) async throws {
        guard canSend() else {
            throw CancellationError()
        }
        let admission = try await session.resolveSendAdmission(conversation)
        try Task.checkCancellation()
        guard canSend() else {
            throw CancellationError()
        }
        try await session.send(text,
                               conversation: conversation,
                               admission: admission,
                               clientID: clientID,
                               contactCardDetails: contactCardDetails,
                               didEnqueue: didEnqueue)
    }

    private func pickComposerFavorite() {
        let page = IMListVC(kind: .saved,
                            pickSaved: { [weak self] source in
                                guard let self,
                                      self.hasCurrentConversationIdentity,
                                      let picker = self.navigationController?.topViewController as? IMListVC else {
                                    return
                                }
                                picker.byIMPop(animated: false)
                                IMUI.confirm(self,
                                             title: IMStrings.text("forward"),
                                             message: source["text"].text) { [weak self] in
                                    self?.perform { [weak self] in
                                        guard let self,
                                              self.hasCurrentConversationIdentity,
                                              !self.readOnly else {
                                            return
                                        }
                                        if self.session.demo {
                                            try await self.session.send(source["text"].text,
                                                                        conversation: self.conversationID)
                                        } else {
                                            let service = IMForwardService()
                                            let prepared = try await service.prepare(source)
                                            try await service.send(prepared,
                                                                   to: self.conversationID)
                                        }
                                        await self.refresh()
                                        self.scrollToLatest()
                                    }
                                }
                            })
        byIMPush(page.byHidesBottomBarWhenPushed(true))
    }

    func documentPicker(
        _ controller: UIDocumentPickerViewController,
        didPickDocumentsAt urls: [URL]
    ) {
        guard let url = urls.first else {
            return
        }
        sendFile(url,
                 type: "file")
    }

    func picker(
        _ picker: PHPickerViewController,
        didFinishPicking results: [PHPickerResult]
    ) {
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider else {
            return
        }
        guard let type = IMChatPhotoSelection.preferredType(provider.registeredTypeIdentifiers) else {
            IMUI.alert(self,
                       message: IMStrings.text("contentUnavailable"))
            return
        }
        let name = provider.suggestedName
        Task { @MainActor [weak self] in
            do {
                let selected: IMChatPhotoSelection = try await withCheckedThrowingContinuation { continuation in
                    provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { url, error in
                        guard let url else {
                            continuation.resume(throwing: error ?? CocoaError(.fileReadUnknown))
                            return
                        }
                        do {
                            // Photos only lends this URL while the callback is running.
                            let staged = try IMChatPhotoSelection.stage(url,
                                                                        type: type,
                                                                        suggestedName: name)
                            continuation.resume(returning: staged)
                        } catch {
                            continuation.resume(throwing: error)
                        }
                    }
                }
                guard let self,
                      self.hasCurrentConversationIdentity else {
                    try? FileManager.default.removeItem(at: selected.directory)
                    return
                }
                if selected.messageType == "video", self.session.demo {
                    try await self.videoUploads.start(selected,
                                                      mentions: self.selectedMentionIDs,
                                                      mentionAll: self.mentionAll)
                    self.scrollToLatest()
                } else {
                    self.sendFile(selected.file,
                                  type: selected.messageType,
                                  cleanupSource: selected.directory)
                }
            } catch {
                guard let self,
                      self.hasCurrentConversationIdentity else {
                    return
                }
                IMUI.alert(self,
                           message: error.localizedDescription)
            }
        }
    }

    private func localVideoProjectionChanged() {
        guard hasCurrentConversationIdentity else {
            return
        }
        applyMessages(displayedHistory(),
                      trackNewMessages: false)
    }

    private func updateVideoProgress(_ id: String) {
        guard hasCurrentConversationIdentity,
              let row = items.firstIndex(where: {
                  $0["id"].text == id
              }),
              items[row]["localVideoUpload"] == .bool(true) else {
            return
        }
        let cell = table.cellForRow(at: IndexPath(row: row,
                                                  section: 0)) as? IMMessageCell
        cell?.showVideoUpload(videoUploads.state(id))
    }

    private func clearDeferredFile(_ id: String) {
        deferredFiles.removeValue(forKey: id)
        if let source = deferredCleanup.removeValue(forKey: id) {
            try? FileManager.default.removeItem(at: source)
        }
    }

    private func clearDeferredFiles() {
        for id in Array(deferredFiles.keys) {
            clearDeferredFile(id)
        }
    }

    private func sendFile(
        _ url: URL,
        type: String,
        deleteSource: Bool = false,
        cleanupSource: URL? = nil,
        voiceDuration: TimeInterval? = nil,
        clientID: String = UUID().uuidString.lowercased(),
        deferred: AttachmentDraft? = nil
    ) {
        guard !leftConversation,
              preparingComposerShares.insert(clientID).inserted else {
            return
        }
        let intent = deferred ?? AttachmentDraft(requestID: UUID().uuidString.lowercased(),
                                                 mentions: selectedMentionIDs,
                                                 all: mentionAll,
                                                 draft: lastDraft)
        let mentioned = intent.mentions
        let all = intent.all
        let originalDraft = intent.draft
        let cleanup = cleanupSource ?? (deleteSource ? url : nil)
        perform { [weak self] in
            guard let self,
                  self.hasCurrentConversationIdentity else {
                if let cleanup {
                    try? FileManager.default.removeItem(at: cleanup)
                }
                return
            }
            var enqueued = false
            defer {
                self.preparingComposerShares.remove(clientID)
                if !enqueued,
                   !self.leftConversation,
                   self.hasCurrentConversationIdentity,
                   !self.cloudHistoryUnavailable {
                    // 原件尚未进入持久队列。保留本页可重试的输入，绝不把它显示成已提交。
                    self.deferredCleanup[clientID] = cleanup
                    self.deferredFiles[clientID] = { [weak self] in
                        self?.sendFile(url,
                                       type: type,
                                       cleanupSource: cleanup,
                                       voiceDuration: voiceDuration,
                                       clientID: clientID,
                                       deferred: intent)
                    }
                    self.localComposerShares[clientID] = .object([
                        "id": .string(clientID), "clientMsgId": .string(clientID),
                        "senderId": .string(self.boundNamespace.account), "conversationId": .string(self.conversationID),
                        "type": .string(type), "text": .string(url.lastPathComponent), "status": .string("queued"),
                        "dispatchState": .string("notQueued"), "createdAt": .string(ISO8601DateFormatter.make()
                            .string(from: Date()))
                    ])
                } else if let cleanup {
                    try? FileManager.default.removeItem(at: cleanup)
                }
                self.refreshComposerMessages()
            }
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            let values = try url.resourceValues(forKeys: [.fileSizeKey,
                                                          .isRegularFileKey])
            if !self.session.demo, (values.fileSize ?? 0) > 262_144 {
                throw IMSealFailure.tooLarge
            }
            let limit = (type == "image" ? 20 : type == "audio" ? 8 : 64) * 1024 * 1024
            guard values.isRegularFile == true,
                  let size = values.fileSize,
                  size > 0,
                  size <= limit else {
                throw IMAPIError(status: 413,
                                 code: "MEDIA_LIMIT",
                                 message: "Image ≤ 20 MiB · Audio ≤ 8 MiB · File ≤ 64 MiB")
            }
            let admission = try await self.session.resolveSendAdmission(self.conversationID)
            guard self.canSendFromComposer else {
                return
            }
            let name = url.lastPathComponent.precomposedStringWithCanonicalMapping.trimmingCharacters(in: .whitespacesAndNewlines)
            let mime = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
            let original: IMDurableAttachment?
            var attachment: String?
            if self.session.demo {
                original = nil
                let id = UUID().uuidString
                let destination = self.mediaPath(id: id,
                                                 filename: name)
                try FileManager.default.copyItem(at: url,
                                                 to: destination)
                attachment = id
            } else {
                guard let family = self.boundFamily else {
                    throw IMSession.SessionError.noInstance
                }
                original = try await IMDurableAttachment.prepare(url,
                                                                 type: type,
                                                                 mime: mime,
                                                                 namespace: self.boundNamespace,
                                                                 family: family,
                                                                 requestID: intent.requestID)
            }
            guard self.canSendFromComposer else {
                return
            }
            self.activeUploads += 1
            defer {
                self.activeUploads -= 1
            }
            try await self.session.send(name,
                                        conversation: self.conversationID,
                                        type: type,
                                        attachment: attachment,
                                        admission: admission,
                                        clientID: clientID,
                                        mentionedUserIDs: mentioned,
                                        mentionAll: all,
                                        originalFile: original,
                                        didEnqueue: { [weak self] in
                                            enqueued = true
                                            guard let self,
                                                  self.hasCurrentConversationIdentity else {
                                                return
                                            }
                                            self.preparingComposerShares.remove(clientID)
                                            self.clearDeferredFile(clientID)
                                            self.exposeComposerMessage(clientID)
                                            guard self.lastDraft == originalDraft,
                                                  self.selectedMentionIDs == mentioned,
                                                  self.mentionAll == all else {
                                                return
                                            }
                                            self.selectedMentionIDs = []
                                            self.mentionAll = false
                                            self.saveDraft()
                                        })
            guard self.hasCurrentConversationIdentity else {
                return
            }
            if let voiceDuration,
               voiceDuration.isFinite,
               voiceDuration > 0,
               let id = attachment ?? self.items.first(where: {
                   $0["clientMsgId"].text == clientID
               })?["attachmentId"].text,
               !id.isEmpty {
                self.recordedVoiceDurations[id] = voiceDuration
            }
            await self.refresh()
            if type == "audio" {
                self.scrollToLatest()
            }
        }
    }

    private func mediaPath(
        id: String,
        filename: String
    ) -> URL {
        let folder = FileManager.default.urls(for: .cachesDirectory,
                                              in: .userDomainMask)[0]
            .appendingPathComponent(boundNamespace.key)
        try? FileManager.default.createDirectory(at: folder,
                                                 withIntermediateDirectories: true)
        return folder.appendingPathComponent(
            id + "-" + URL(fileURLWithPath: filename).lastPathComponent)
    }

    private func openAttachment(
        _ item: IMJSON,
        fromPin: Bool = false
    ) {
        perform { [weak self] in
            guard let self else {
                return
            }
            let file: URL
            if self.session.demo {
                file = self.mediaPath(id: item["attachmentId"].text,
                                      filename: item["text"].text)
            } else {
                file = try await IMMediaCache.file(item,
                                                   namespace: self.boundNamespace)
            }
            guard self.session.namespace == self.boundNamespace else {
                return
            }
            self.previewMessageID = item["id"].text
            self.previewsPin = fromPin
            self.previewURL = file
            let controller = QLPreviewController.make(dataSource: self)
            self.present(controller,
                         animated: true)
        }
    }

    private func voiceConnectionChanged() {
        if IMSyncCoordinator.shared.connectionStatus == .connected {
            prepareVisibleVoiceWaveforms()
        } else {
            cancelVoiceWaveformPreparation()
        }
    }

    private func cancelVoiceWaveformPreparation() {
        attemptedVoiceWaveforms.removeAll()
        voiceWaveformPreparation?.cancel()
    }

    private func prepareVisibleVoiceWaveforms() {
        guard voiceWaveformPreparation == nil,
              canPrepareVoiceWaveforms else {
            return
        }
        voiceWaveformPreparation = Task { [weak self] in
            while !Task.isCancelled,
                  let item = self?.nextVisibleVoiceWaveform {
                await self?.prepareVoiceWaveform(item)
            }
            guard let self else {
                return
            }
            self.voiceWaveformPreparation = nil
            if Task.isCancelled,
               self.nextVisibleVoiceWaveform != nil {
                self.prepareVisibleVoiceWaveforms()
            }
        }
    }

    private var canPrepareVoiceWaveforms: Bool {
        return hasCurrentConversationIdentity && !session.demo && boundFamily != nil && table.window != nil
            && navigationController?.topViewController === self && presentedViewController == nil
            && UIApplication.shared.applicationState == .active
            && IMSyncCoordinator.shared.connectionStatus == .connected
    }

    private var nextVisibleVoiceWaveform: IMJSON? {
        guard canPrepareVoiceWaveforms else {
            return nil
        }
        let visibleRows = table.indexPathsForVisibleRows ?? []
        return visibleRows.compactMap {
            items.indices.contains($0.row) ? items[$0.row] : nil
        }
            .first { item in
                let id = item["id"].text
                return IMMessageCell.isPlayableVoice(item) && !IMForwardService.isForward(item)
                    && item["status"].text != "queued" && id != pendingVoiceID
                    && !attemptedVoiceWaveforms.contains(id)
                    && recordedVoiceDurations[item["attachmentId"].text] == nil
                    && IMMediaCache.cachedVoiceFile(item,
                                                    namespace: boundNamespace) == nil
            }
    }

    private func prepareVoiceWaveform(_ item: IMJSON) async {
        let id = item["id"].text
        attemptedVoiceWaveforms.insert(id)
        preparingVoiceID = id
        defer {
            preparingVoiceID = nil
        }
        guard
            let file = try? await IMMediaCache.file(item,
                                                    namespace: boundNamespace,
                                                    synchronizationFamily: boundFamily),
            !Task.isCancelled,
            canPrepareVoiceWaveforms,
            let path = table.indexPathsForVisibleRows?.first(where: { path in
                return items.indices.contains(path.row)
                    && items[path.row]["id"].text == id
                    && items[path.row]["attachmentId"] == item["attachmentId"]
                    && IMMessageCell.isPlayableVoice(items[path.row])
            }),
            let cell = table.cellForRow(at: path) as? IMMessageCell
        else {
            return
        }
        cell.loadVoiceWaveform(from: file,
                               for: id)
    }

    private func showVoiceState(_ state: JobsVoicePlayback.State?) {
        if let state {
            listenedFractions[state.id] = min(1,
                                              max(0,
                                                  state.elapsed / max(state.duration,
                                                                      0.001)))
        }
        let item = items.first {
            $0["id"].text == state?.id
        }
        let sender = item?["senderId"] == session.user["id"] ? session.user : memberProfiles.first {
            $0["id"] == item?["senderId"]
        }
        let title = sender?.firstText("displayName",
                                      "username") ?? ""
        voiceBar.show(state,
                      title: title.isEmpty ? IMStrings.text("audio") : title)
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

    private func toggleVoice(
        _ item: IMJSON,
        seekTo fraction: Double? = nil
    ) {
        guard hasCurrentConversationIdentity,
              recordingHold == nil,
              IMMessageCell.isPlayableVoice(item) else {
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
        if pendingVoiceID == messageID,
           fraction == nil {
            stopVoice()
            return
        }
        stopVoice()
        let request = voiceRequest
        pendingVoiceID = messageID
        if preparingVoiceID == messageID {
            voiceWaveformPreparation?.cancel()
        }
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
                    file = self.mediaPath(id: item["attachmentId"].text,
                                          filename: item["text"].text)
                } else {
                    file = try await IMMediaCache.file(item,
                                                       namespace: self.boundNamespace)
                }
                guard !Task.isCancelled,
                      self.voiceRequest == request,
                      self.hasCurrentConversationIdentity,
                      self.view.window != nil,
                      UIApplication.shared.applicationState == .active,
                      self.items.contains(where: {
                          $0["id"].text == messageID && $0["attachmentId"] == item["attachmentId"]
                          && IMMessageCell.isPlayableVoice($0)
                      }) else {
                    return
                }
                if let row = self.items.firstIndex(where: {
                    $0["id"].text == messageID
                }) {
                    let path = IndexPath(row: row,
                                         section: 0)
                    (self.table.cellForRow(at: path) as? IMMessageCell)?.loadVoiceWaveform(from: file,
                                                                                           for: messageID)
                }
                try await self.voicePlayback.play(file,
                                                  id: messageID,
                                                  from: fraction ?? 0)
            } catch {
                if !(error is CancellationError),
                   !Task.isCancelled,
                   self.voiceRequest == request,
                   self.hasCurrentConversationIdentity {
                    IMUI.alert(self,
                               message: error.localizedDescription)
                }
            }
        }
    }

    private func handleRecordPress(_ gesture: UILongPressGestureRecognizer) {
        let point = gesture.location(in: voiceHold)
        switch gesture.state {
        /// 按下录音按钮时记录起点并开始录音。
        case .began:
            beginRecordingHold(at: point)
        /// 拖动时检查手指是否进入取消区域。
        case .changed:
            if let cancelled = recording.move(to: point,
                                              in: voiceHold.bounds) {
                completeRecording(cancelled)
            }
        /// 松手时根据最终位置决定发送或丢弃录音。
        case .ended:
            if let finished = recording.release(at: point,
                                                in: voiceHold.bounds) {
                completeRecording(finished)
            }
        /// 手势取消或识别失败时丢弃录音。
        case .cancelled, .failed:
            finishRecording(send: false)
        /// 其他手势状态不改变录音流程。
        default:
            break
        }
    }

    private func beginRecordingHold(at point: CGPoint) {
        guard canStartVoiceSample,
              let hold = recording.begin(at: point,
                                         in: voiceHold.bounds) else {
            return
        }
        setComposerPanel(nil)
        updateSendButton()
        recordingAmplitudes = Array(repeating: 0,
                                    count: 28)
        renderRecordingMeter(time: 0)
        recordingFeedback.prepare()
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
            guard let self,
                  self.recordingHold == hold else {
                return
            }
            guard self.canStartVoiceSample else {
                self.finishRecording(send: false)
                return
            }
            guard allowed else {
                self.finishRecording(send: false)
                IMUI.alert(self,
                           message: IMStrings.text("voicePermission"))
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
                self.recording.prepareFile(file,
                                           for: hold)
                let onSample: @MainActor @Sendable (TimeInterval?, CGFloat) -> Void = { [weak self] time, amplitude in
                    self?.updateRecordingMeter(hold,
                                               time: time,
                                               amplitude: amplitude)
                }
                try await JobsVoicePlayback.startRecording(hold,
                                                           to: file,
                                                           allowsHaptics: true) { url in
                    return try IMChatRecordingRecorder(url: url,
                                                       onSample: onSample)
                }
                guard self.recordingHold == hold else {
                    return
                }
                guard self.canStartVoiceSample else {
                    self.finishRecording(send: false)
                    return
                }
                self.recording.didStart(hold)
                self.updateRecordingMeter(hold,
                                          time: 0,
                                          amplitude: 0)
                self.setVoiceHoldTitle("composerReleaseToSend")
                self.recordingFeedback.impactOccurred()
            } catch {
                guard self.recordingHold == hold else {
                    return
                }
                self.finishRecording(send: false)
                if !(error is CancellationError),
                   self.canStartVoiceSample {
                    IMUI.alert(self,
                               message: error.localizedDescription)
                }
            }
        }
    }

    private var canStartVoiceSample: Bool {
        return hasCurrentConversationIdentity && voiceInput && !readOnly && !replacingDraft
            && selectedMessageIDs == nil
            && viewIfLoaded?.window != nil && navigationController?.topViewController === self
            && UIApplication.shared.applicationState == .active
    }

    private func updateRecordingMeter(
        _ hold: UUID,
        time: TimeInterval?,
        amplitude: CGFloat
    ) {
        guard recordingHold == hold,
              recording.started else {
            return
        }
        guard let time,
              canStartVoiceSample else {
            finishRecording(send: false)
            return
        }
        recordingAmplitudes.removeFirst()
        recordingAmplitudes.append(amplitude)
        renderRecordingMeter(time: time)
    }

    private func renderRecordingMeter(time: TimeInterval) {
        let clock = JobsVoicePlaybackBar.clock(time)
        recordingTime.byText(clock)
        recordingWaveform.show(amplitudes: recordingAmplitudes,
                               progress: 1,
                               played: JobsCor.white,
                               remaining: JobsCor.white)
        recordingHUD.byHidden(false)
    }

    private func setVoiceHoldTitle(_ key: String) {
        let title = IMStrings.text(key)
        voiceHold.byTitle(title)
            .byAccessibilityLabel(title)
    }

    private func finishRecording(send: Bool) {
        guard let finished = recording.finish(send: send) else {
            return
        }
        completeRecording(finished)
    }

    private func completeRecording(_ finished: IMChatRecordingHold.Finished) {
        recordingHUD.byHidden(true)
        recordingAmplitudes.removeAll()
        setVoiceHoldTitle("composerHoldToTalk")
        updateSendButton()
        JobsVoicePlayback.finishRecording(finished.id) { [weak self] duration in
            let maySend = self?.recording.takeSendPermission(finished.id) == true
            guard let url = finished.file else {
                return
            }
            if let self,
               maySend,
               duration >= 0.12,
               self.hasCurrentConversationIdentity,
               !self.readOnly,
               !self.replacingDraft {
                self.sendFile(url,
                              type: "audio",
                              deleteSource: true,
                              voiceDuration: duration)
            } else {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
        previewURL == nil ? 0 : 1
    }

    func previewController(
        _ controller: QLPreviewController,
        previewItemAt index: Int
    )
        -> QLPreviewItem {
        previewURL! as NSURL
    }
}
