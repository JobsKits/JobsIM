//
//  IMForwardHistoryVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import UIKit
import QuickLook
import SnapKit               // 自动布局约束
import GKNavigationBarSwift  // 自定义导航栏与页面转场
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsIMTransport       // 即时通讯请求与实例信任
import JobsVoicePlayback     // 语音播放与波形

@MainActor
final class IMForwardHistoryVC: IMBaseVC,
                                UITableViewDataSource,
                                UITableViewDelegate,
                                UIGestureRecognizerDelegate,
                                QLPreviewControllerDataSource,
                                @preconcurrency QLPreviewControllerDelegate {

    override var usesConversationAppearance: Bool {
        true
    }

    private let message: IMJSON
    private let namespace = IMSession.shared.namespace
    private let family = IMSession.shared.currentCredentialPair?.familyID
    private let identity = IMSession.shared.user["id"]
    private var refreshTask: Task<Void, Never>?
    private var bundleExpiryTask: Task<Void, Never>?
    private var attachmentTask: Task<Void, Never>?
    private var previewFile: URL?
    private var previewRow: IMForwardHistoryRow?
    private weak var attachmentPreview: QLPreviewController?
    private var previewIdentity: ObjectIdentifier?
    private var rows: [IMForwardHistoryRow] = []
    private var voiceTask: Task<Void, Never>?
    private var voiceDownloads: [String: (request: UUID, task: Task<URL, Error>)] = [:]
    private var voiceFiles: [String: URL] = [:]
    private var voicePreparation: Task<Void, Never>?
    private var attemptedWaveforms = Set<String>()
    private var voiceProgress: [String: Double] = [:]
    private var voiceRequest = UUID()
    private var pendingVoiceID: String?
    private var isSettlingDismissal = false

    private lazy var table = UITableView.jobsMake { table in
        table.byBackgroundColor(.clear)
            .byAccessibilityIdentifier("chat.forwardHistory")
            .bySeparatorStyle(.none)
            .byRegisterCellOnID(CellCls: IMMessageCell.self,
                                ID: "forwardHistory")
            .byRowHeight(UITableView.automaticDimension)
            .byEstimatedRowHeight(78)
            .byDataSource(self)
            .byDelegate(self)
            .byContentInset(.init(top: 8,
                                  left: 0,
                                  bottom: 16,
                                  right: 0))
    }
    private lazy var status = IMUI.label(IMStrings.text("loadingMessages"),
                                         style: .subheadline,
                                         color: IMUI.secondary)
        .byTextAlignment(.center)
        .byAccessibilityIdentifier("chat.forwardHistory.status")
    private lazy var layout = IMUI.stack(spacing: 0)
    private lazy var range = IMUI.label("",
                                        style: .caption1,
                                        color: IMUI.secondary)
        .byTextAlignment(.center)
        .byHidden(true)
    private lazy var closeItem = UIBarButtonItem.make(title: IMStrings.text("close"))
        .onTap { [weak self] _ in
            self?.dismiss(animated: true)
        }
    private lazy var dismissPan = UIPanGestureRecognizer.byConfig { [weak self] (pan: UIPanGestureRecognizer) in
        self?.dragSheet(pan)
    }
        .byDelegate(self)
        .byMaxTouches(1)
    private lazy var voicePlayer = JobsVoicePlayback().byOnChange { [weak self] state in
        self?.showVoiceState(state)
    }

    init(message: IMJSON) {
        self.message = message
        super.init(nibName: nil,
                   bundle: nil)
        screenTitle = IMStrings.text("forwardChatHistory")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    isolated deinit {
        refreshTask?.cancel()
        bundleExpiryTask?.cancel()
        attachmentTask?.cancel()
        voiceTask?.cancel()
        voicePreparation?.cancel()
        voiceDownloads.values.forEach {
            $0.task.cancel()
        }
        voiceFiles.values.forEach(Self.removeTemporaryFile)
        if let previewFile {
            Self.removeTemporaryFile(previewFile)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        layout.byAddTo(content) { make in
            make.edges.equalToSuperview()
        }
            .byAddArrangedSubviews([range,
                                    table])
        status.byAddTo(content) { make in
            make.centerY.equalToSuperview()
            make.leading.trailing.equalToSuperview().inset(20)
        }
        view.addGestureRecognizer(dismissPan)
        table.panGestureRecognizer.require(toFail: dismissPan)
        onNotification(UIApplication.willResignActiveNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.clearForBackground()
        }
        onNotification(UIApplication.didBecomeActiveNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.startRefresh()
        }
        if let cached = try? IMForwardService().cachedBundleEntries(message) {
            show(cached,
                 statusText: IMStrings.text("forwardUnavailable"))
            extendBundleVisibility(for: .seconds(4))
        }
    }

    override func applyNavigationAppearance() {
        super.applyNavigationAppearance()
        gk_navLeftBarButtonItem = closeItem
        gk_navTitle = screenTitle
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        startRefresh()
        prepareVisibleWaveforms()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if attachmentPreview == nil || isBeingDismissed || navigationController?.isBeingDismissed == true {
            clearForBackground()
        }
    }

    override func syncProjectionChanged() {
        guard hasCurrentIdentity else {
            invalidate()
            return
        }
        guard !session.demo else {
            return
        }
        let newest = session.cachedMessages(message["conversationId"].text)
            .first {
                $0["id"] == message["id"]
            }
        guard let newest,
              IMMessageCell.isOpenableForwardBundle(newest),
              newest["contentVersion"] == message["contentVersion"] else {
            invalidate()
            return
        }
    }

    private var hasCurrentIdentity: Bool {
        return session.namespace == namespace && session.currentCredentialPair?.familyID == family
            && session.user["id"] == identity
    }

    private var activeSender: IMJSON {
        let forwarder = message["senderId"]
        return forwarder.text.isEmpty ? identity : forwarder
    }

    private func clearForBackground() {
        refreshTask?.cancel()
        refreshTask = nil
        show(nil,
             statusText: IMStrings.text("loadingMessages"))
    }

    private func invalidate() {
        refreshTask?.cancel()
        refreshTask = nil
        show(nil,
             statusText: IMStrings.text("forwardUnavailable"))
    }

    private func startRefresh() {
        guard refreshTask == nil,
              hasCurrentIdentity,
              view.window != nil else {
            return
        }
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                do {
                    try await Task.sleep(for: .seconds(3))
                } catch {
                    return
                }
            }
        }
    }

    private func refresh() async {
        let service = IMForwardService()
        do {
            let newest = try await service.bundleEntries(message)
            guard !Task.isCancelled,
                  hasCurrentIdentity,
                  view.window != nil else {
                return
            }
            show(newest,
                 statusText: IMStrings.text("forwardUnavailable"))
            extendBundleVisibility(for: .seconds(12))
        } catch {
            guard !Task.isCancelled,
                  hasCurrentIdentity else {
                return
            }
            let forbidden = (error as? IMAPIError).map {
                [401,
                 403,
                 404,
                 409,
                 503].contains($0.status)
            } ?? false
            if forbidden || (try? service.cachedBundleEntries(message)) == nil {
                show(nil,
                     statusText: IMStrings.text("forwardUnavailable"))
            }
        }
    }

    private func extendBundleVisibility(for duration: Duration) {
        guard !session.demo,
              !rows.isEmpty else {
            return
        }
        bundleExpiryTask?.cancel()
        bundleExpiryTask = Task { [weak self] in
            do {
                try await Task.sleep(for: duration)
            } catch {
                return
            }
            self?.show(nil,
                       statusText: IMStrings.text("forwardUnavailable"))
        }
    }

    private func show(
        _ values: [IMJSON]?,
        statusText: String
    ) {
        let updated = (values ?? []).enumerated().map { position, entry in
            return IMForwardHistoryRow(position: position,
                                       entry: entry)
        }
        status.byText(statusText)
            .byHidden(!updated.isEmpty)
        if updated.isEmpty {
            bundleExpiryTask?.cancel()
            bundleExpiryTask = nil
        }
        guard !updated.isEmpty || !rows.isEmpty else {
            return
        }
        updateTitle(using: updated)
        guard updated != rows else {
            return
        }
        if let previewRow,
           !updated.contains(where: {
               $0.sameMedia(as: previewRow)
           }) {
            closeAttachment()
        }
        if let playing = voicePlayer.state?.id ?? pendingVoiceID,
           let previous = rows.first(where: {
               $0.id == playing
           }),
           !updated.contains(where: {
               $0.sameMedia(as: previous)
           }) {
            stopVoice()
        }
        let discarded = rows.filter { row in
            row.isVoice && !updated.contains(where: {
                $0.sameMedia(as: row)
            })
        }
        for row in discarded {
            voiceDownloads.removeValue(forKey: row.id)?.task.cancel()
            if let file = voiceFiles.removeValue(forKey: row.id) {
                Self.removeTemporaryFile(file)
            }
            attemptedWaveforms.remove(row.id)
            voiceProgress.removeValue(forKey: row.id)
        }
        if updated.isEmpty {
            voicePreparation?.cancel()
        }
        rows = updated
        table.reloadData()
        let dates = updated.compactMap(\.date)
        guard let first = dates.first,
              let last = dates.last else {
            range.byText("")
                .byHidden(true)
            return
        }
        let formatter = DateIntervalFormatter.make(locale: Locale(identifier: IMStrings.effectiveLanguage),
                                                   dateStyle: .medium,
                                                   timeStyle: .none)
        range.byText(formatter.string(from: first,
                                      to: last))
            .byHidden(false)
    }

    private func updateTitle(using rows: [IMForwardHistoryRow]) {
        let source = rows.first?.entry["sourceConversationTitle"].text.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let group = rows.first?.entry["sourceConversationKind"].text == "group"
        // Older records only identify the original authors whose messages are present.
        let containsViewer = rows.contains {
            $0.isFrom(identity)
        }
        let anchor = containsViewer ? identity : activeSender
        let peers = rows.filter {
            !$0.isFrom(anchor)
        }
        let candidates = peers.isEmpty && !containsViewer ? rows : peers
        let peer = candidates.first?.senderID ?? .null
        let fallback = candidates.allSatisfy {
            $0.isFrom(peer)
        }
            ? candidates.first {
                !$0.senderName.isEmpty
            }?.senderName ?? "" : ""
        let name = source.isEmpty ? fallback : source
        let title = name.isEmpty ? IMStrings.text("forwardChatHistory")
            : String(format: IMStrings.text(group ? "forwardGroupHistoryTitle" : "forwardDirectHistoryTitle"),
                     name)
        guard title != screenTitle else {
            return
        }
        screenTitle = title
        gk_navTitle = title
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return rows.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "forwardHistory",
                                                 for: indexPath)
        guard let cell = cell as? IMMessageCell else {
            return cell
        }
        let row = rows[indexPath.row]
        let outgoing = row.isFrom(activeSender)
        let day = row.date.flatMap { date -> Date? in
            if indexPath.row > 0,
               let prior = rows[indexPath.row - 1].date,
               Calendar.autoupdatingCurrent.isDate(date,
                                                   inSameDayAs: prior) {
                return nil
            }
            return date
        }
        let profile = row.sender(fallback: row.isFrom(identity) ? session.user : .null)
        cell.configureForwardHistory(row.message,
                                     own: outgoing,
                                     sender: profile,
                                     day: day,
                                     duration: row.voiceDuration)
        cell.observableMessageView.byAccessibilityIdentifier(
            outgoing ? "chat.forwardHistory.outgoing" : "chat.forwardHistory.incoming")
        if row.isVoice {
            cell.onVoice = { [weak self] in
                self?.toggleVoice(row)
            }
            cell.configureVoiceSeek { [weak self] fraction in
                self?.toggleVoice(row,
                                  seekTo: fraction)
            }
            cell.showVoiceState(voicePlayer.state,
                                fraction: voiceProgress[row.id] ?? 0)
            if let file = voiceFiles[row.id] {
                cell.loadVoiceWaveform(from: file,
                                       for: row.id)
            }
        }
        return cell
    }

    func tableView(
        _ tableView: UITableView,
        willDisplay cell: UITableViewCell,
        forRowAt indexPath: IndexPath
    ) {
        guard rows.indices.contains(indexPath.row),
              rows[indexPath.row].isVoice else {
            return
        }
        prepareVisibleWaveforms()
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        guard rows.indices.contains(indexPath.row) else {
            return
        }
        let row = rows[indexPath.row]
        if row.isVoice {
            toggleVoice(row)
        } else if row.hasAttachment {
            openAttachment(row)
        }
    }

    private func canUse(_ row: IMForwardHistoryRow) -> Bool {
        return hasCurrentIdentity && view.window != nil && UIApplication.shared.applicationState == .active
            && rows.contains(where: {
                $0.sameMedia(as: row)
            })
    }

    private func prepareVisibleWaveforms() {
        guard voicePreparation == nil else {
            return
        }
        voicePreparation = Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.voicePreparation = nil
                if Task.isCancelled,
                   self.nextVoiceWaveform != nil {
                    self.prepareVisibleWaveforms()
                }
            }
            while !Task.isCancelled,
                  let row = self.nextVoiceWaveform {
                self.attemptedWaveforms.insert(row.id)
                _ = try? await self.voiceFile(for: row)
            }
        }
    }

    private var nextVoiceWaveform: IMForwardHistoryRow? {
        guard table.window != nil,
              UIApplication.shared.applicationState == .active else {
            return nil
        }
        let visible = table.indexPathsForVisibleRows ?? []
        return visible.compactMap {
            rows.indices.contains($0.row) ? rows[$0.row] : nil
        }
            .first {
                $0.isVoice && voiceFiles[$0.id] == nil && !attemptedWaveforms.contains($0.id)
            }
    }

    private func voiceFile(for row: IMForwardHistoryRow) async throws -> URL {
        if let file = voiceFiles[row.id] {
            return file
        }
        if let download = voiceDownloads[row.id] {
            return try await download.task.value
        }
        let request = UUID()
        let message = message
        let download = Task { [weak self] in
            let file = try await IMForwardService().bundleAttachment(row.entry,
                                                                     from: message)
            guard let self,
                  !Task.isCancelled,
                  self.canUse(row) else {
                Self.removeTemporaryFile(file)
                throw CancellationError()
            }
            self.voiceFiles[row.id] = file
            if let index = self.rows.firstIndex(where: {
                $0.id == row.id
            }),
               let cell = self.table.cellForRow(at: IndexPath(row: index,
                                                              section: 0)) as? IMMessageCell {
                cell.loadVoiceWaveform(from: file,
                                       for: row.id)
            }
            return file
        }
        voiceDownloads[row.id] = (request, download)
        defer {
            if voiceDownloads[row.id]?.request == request {
                voiceDownloads.removeValue(forKey: row.id)
            }
        }
        return try await download.value
    }

    private func showVoiceState(_ state: JobsVoicePlayback.State?) {
        if let state {
            voiceProgress[state.id] = min(1,
                                          max(0,
                                              state.elapsed / max(state.duration,
                                                                  0.001)))
        }
        for cell in table.visibleCells {
            (cell as? IMMessageCell)?.showVoiceState(state)
        }
    }

    private func stopVoice() {
        voiceRequest = UUID()
        voiceTask?.cancel()
        voiceTask = nil
        pendingVoiceID = nil
        voicePlayer.stop()
    }

    private func toggleVoice(
        _ row: IMForwardHistoryRow,
        seekTo fraction: Double? = nil
    ) {
        guard row.isVoice,
              canUse(row) else {
            return
        }
        if voicePlayer.state?.id == row.id {
            if let fraction {
                voicePlayer.seek(to: fraction)
            } else {
                voicePlayer.toggle()
            }
            return
        }
        let cancelled = pendingVoiceID == row.id && fraction == nil
        stopVoice()
        guard !cancelled else {
            return
        }
        let request = voiceRequest
        pendingVoiceID = row.id
        voiceTask = Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                if self.voiceRequest == request {
                    self.voiceTask = nil
                    self.pendingVoiceID = nil
                }
            }
            do {
                let file = try await self.voiceFile(for: row)
                guard !Task.isCancelled,
                      self.voiceRequest == request,
                      self.canUse(row) else {
                    return
                }
                try await self.voicePlayer.play(file,
                                                id: row.id,
                                                from: fraction ?? 0)
            } catch {
                guard !Task.isCancelled,
                      !(error is CancellationError),
                      self.voiceRequest == request,
                      self.canUse(row) else {
                    return
                }
                IMUI.alert(self,
                           message: error.localizedDescription)
            }
        }
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === dismissPan,
              !isSettlingDismissal,
              presentedViewController == nil else {
            return false
        }
        let velocity = dismissPan.velocity(in: view)
        return velocity.x > abs(velocity.y)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        var touched = touch.view
        while let candidate = touched {
            if candidate is JobsVoiceWaveformView || candidate is UIControl {
                return false
            }
            touched = candidate.superview
        }
        return true
    }

    private func dragSheet(_ gesture: UIPanGestureRecognizer) {
        guard let sheet = navigationController?.view,
              let container = sheet.superview else {
            return
        }
        let translation = max(0,
                              gesture.translation(in: container).x)
        let distance = max(1,
                           sheet.bounds.height)
        switch gesture.state {
        /// 把横向拖动距离换算为面板下移距离。
        case .began, .changed:
            sheet.transform = CGAffineTransform(translationX: 0,
                                                y: min(distance,
                                                       translation * 1.35))
        /// 根据手势结果、速度和位移决定关闭面板或使其复位。
        case .ended, .cancelled, .failed:
            let velocity = gesture.velocity(in: container).x
            let threshold = min(180,
                                container.bounds.width * 0.30)
            let shouldDismiss = gesture.state == .ended && velocity > -120
                && (translation >= threshold || translation >= 35 && velocity > 700)
            isSettlingDismissal = true
            let duration = UIAccessibility.isReduceMotionEnabled ? 0 : 0.24
            UIView.animate(withDuration: duration,
                           delay: 0,
                           options: [.beginFromCurrentState, .curveEaseOut]) {
                sheet.transform = shouldDismiss ? CGAffineTransform(translationX: 0,
                                                                    y: distance) : .identity
            } completion: { [weak self] _ in
                self?.isSettlingDismissal = false
                if shouldDismiss {
                    self?.dismiss(animated: false)
                }
            }
        /// 忽略未触发面板位移的手势状态。
        default:
            break
        }
    }

    private func openAttachment(_ row: IMForwardHistoryRow) {
        guard attachmentTask == nil,
              canUse(row) else {
            return
        }
        stopVoice()
        previewRow = row
        attachmentTask = Task { [weak self] in
            defer {
                if !Task.isCancelled,
                   self?.previewRow == row {
                    self?.attachmentTask = nil
                    if self?.attachmentPreview == nil {
                        self?.previewRow = nil
                    }
                }
            }
            do {
                let file = try await IMForwardService().bundleAttachment(row.entry,
                                                                         from: self?.message ?? .null)
                guard let self,
                      !Task.isCancelled,
                      self.canUse(row),
                      self.presentedViewController == nil,
                      self.previewRow == row else {
                    Self.removeTemporaryFile(file)
                    return
                }
                self.previewFile = file
                let preview = QLPreviewController.make(dataSource: self)
                    .byModalPresentationStyle(.pageSheet)
                preview.delegate = self
                self.attachmentPreview = preview
                self.previewIdentity = ObjectIdentifier(preview)
                self.present(preview,
                             animated: true)
            } catch {
                guard let self,
                      !Task.isCancelled,
                      self.canUse(row) else {
                    return
                }
                IMUI.alert(self,
                           message: error.localizedDescription)
            }
        }
    }

    private func closeAttachment() {
        attachmentTask?.cancel()
        attachmentTask = nil
        previewRow = nil
        let file = previewFile
        if let preview = attachmentPreview {
            preview.dismiss(animated: true) {
                if let file {
                    Self.removeTemporaryFile(file)
                }
            }
        } else if let file {
            Self.removeTemporaryFile(file)
        }
        previewFile = nil
        attachmentPreview = nil
        previewIdentity = nil
    }

    private nonisolated static func removeTemporaryFile(_ file: URL) {
        try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
    }

    func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
        return previewFile == nil ? 0 : 1
    }

    func previewController(
        _ controller: QLPreviewController,
        previewItemAt index: Int
    ) -> QLPreviewItem {
        return (previewFile ?? FileManager.default.temporaryDirectory) as NSURL
    }

    func previewControllerDidDismiss(_ controller: QLPreviewController) {
        guard previewIdentity == ObjectIdentifier(controller) else {
            return
        }
        attachmentPreview = nil
        closeAttachment()
    }
}
