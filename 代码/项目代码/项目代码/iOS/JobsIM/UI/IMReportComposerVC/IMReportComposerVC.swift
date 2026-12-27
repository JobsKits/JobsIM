//
//  IMReportComposerVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit
import PhotosUI
import UniformTypeIdentifiers
import SnapKit               // 自动布局约束
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMReportComposerVC: IMBaseVC,
                                PHPickerViewControllerDelegate,
                                UITextViewDelegate {

    private static let evidenceLimit = 10
    private static let columns = 3
    private let targetType: String
    private let targetID: String
    private let targetUserID: String?
    private let conversationID: String?
    private let originalNamespace: IMNamespace
    private var messageIDs: [String]
    private var evidence: [IMReportMediaTile] = []
    private var busy = false
    private var submitting = false
    private var submitted = false
    private var closing = false
    private var gridRows: [UIStackView] = []
    private var gridSpacers: [UIView] = []
    private var mediaTiles: [UIButton] = []
    private weak var draggedTile: UIButton?
    private var dragOrigin: CGPoint = .zero
    private lazy var navigationTitle = IMUI.label("🚨 " + screenTitle,
                                                  style: .headline)
        .byNumberOfLines(1)
        .byAccessibilityLabel(screenTitle)
    private lazy var doneEditing = UIBarButtonItem.make(title: IMStrings.text("done"))
        .onTap { [weak self] _ in
            self?.reason.resignFirstResponder()
        }
    private lazy var reasonContainer = UIView.jobsMake { _ in }
    private lazy var reason = UITextView.jobsMake { view in
        view.byFont(IMUI.font(.body))
            .byTextColor(IMUI.foreground)
            .byBackgroundColor(IMUI.panel)
            .byCornerRadius(12)
            .byDelegate(self)
            .byAccessibilityLabel(IMStrings.text("reportReason"))
            .byAccessibilityIdentifier("report.reason")
    }
    private lazy var placeholder = IMUI.label(IMStrings.text("reportReason"),
                                              style: .body,
                                              color: IMUI.secondary)
        .byNumberOfLines(0)
        .byUserInteractionEnabled(false)
        .byAccessibilityIdentifier("report.reason.placeholder")
    private lazy var grid = IMUI.stack(spacing: 6)
        .byAccessibilityIdentifier("report.media.grid")
    private lazy var messagesButton = IMUI.button(IMStrings.text("selectReportMessages")) { [weak self] in
        self?.chooseMessages()
    }
    private lazy var addButton = UIButton.sys().byImage("plus".sysImg(pointSize: 27,
                                                                      weight: .regular))
        .byTintColor(IMUI.secondary)
        .byBackgroundColor(IMUI.panel)
        .byConfiguration { configuration in
            configuration.byCornerStyle(.fixed)
                .byBackground(configuration.background.byCornerRadius(0))
        }
        .byAccessibilityLabel(IMStrings.text("addReportMedia"))
        .byAccessibilityIdentifier("report.media.add")
        .onTap { [weak self] _ in
            self?.chooseMedia()
        }
    private lazy var submit = IMUI.button(IMStrings.text("submitReport"),
                                          primary: true) { [weak self] in
        self?.submitReport()
    }.byImage(Self.makePoliceIcon())
        .byImagePlacement(.leading,
                          padding: 8)
        .byTintColor(JobsCor.white)
        .byAccessibilityIdentifier("report.submit")
    private lazy var stack = IMUI.stack(spacing: 16)
    private lazy var scroll = UIScrollView.jobsMake { view in
        view.byKeyboardDismissMode(.interactive)
    }
    private lazy var dropIcon = UIImageView.jobsMake { icon in
        icon.byImage(UIImage.make(symbol: "trash.fill"))
            .byTintColor(JobsCor.white)
            .byContentMode(.scaleAspectFit)
    }
    private lazy var dropLabel = IMUI.label(IMStrings.text("contactVerificationDragDelete"),
                                            style: .subheadline,
                                            color: JobsCor.white)
        .byTextAlignment(.center)
        .byNumberOfLines(0)
    private lazy var dropContent = IMUI.stack(spacing: 5).byAlignment(.center)
        .byAddArrangedSubviews([dropIcon,
                                dropLabel])
    private lazy var dropZone = UIView.jobsMake { zone in
        zone.byBackgroundColor(IMUI.reportDropFill)
            .byHidden(true)
            .byUserInteractionEnabled(false)
            .byAccessibilityIdentifier("report.media.drop")
    }
    private lazy var dragGhost = UIImageView.jobsMake { ghost in
        ghost.byContentMode(.scaleAspectFill)
            .byBackgroundColor(IMUI.panel)
            .byClipsToBounds(true)
            .byUserInteractionEnabled(false)
            .byHidden(true)
    }

    init(
        targetType: String,
        targetID: String,
        targetUserID: String? = nil,
        conversationID: String? = nil,
        messageIDs: [String] = []
    ) {
        self.targetType = targetType
        self.targetID = targetID
        self.targetUserID = targetUserID
        self.conversationID = conversationID
        self.messageIDs = Array(messageIDs.prefix(50))
        self.originalNamespace = IMSession.shared.namespace
        super.init(nibName: nil,
                   bundle: nil)
        hidesBottomBarWhenPushed = true
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }
    override func viewDidLoad() {
        screenTitle = IMStrings.text("report")
        super.viewDidLoad()
        navigationTitle.accessibilityTraits.insert(.header)
        IMRootVC.installNavigationTitle(navigationTitle,
                                        on: self)
        scroll.byAddTo(content) { [unowned self] make in
            make.top.leading.trailing.equalToSuperview()
            make.bottom.equalTo(view.keyboardLayoutGuide.snp.top)
        }
        stack.byAddArrangedSubviews([reasonContainer,
                                     grid,
                                     messagesButton,
                                     submit,])
            .byAddTo(scroll) { make in
                make.edges.equalTo(self.scroll.contentLayoutGuide).inset(20)
                make.width.equalTo(self.scroll.frameLayoutGuide).offset(-40)
            }
        reason.byAddTo(reasonContainer) { make in
            make.edges.equalToSuperview()
            make.height.equalTo(120)
        }
        placeholder.isAccessibilityElement = false
        placeholder.byAddTo(reasonContainer) { [unowned self] make in
            let inset = reason.textContainerInset
            let padding = reason.textContainer.lineFragmentPadding
            make.top.equalToSuperview().inset(inset.top)
            make.leading.equalToSuperview().inset(inset.left + padding)
            make.trailing.equalToSuperview().inset(inset.right + padding)
        }
        for button in [messagesButton,
                       submit] {
            button.snp.makeConstraints {
                $0.height.greaterThanOrEqualTo(44)
            }
        }
        assembleDropZone()
        messagesButton.byHidden(conversationID == nil)
        refreshSelection()
    }
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        resetDrag()
        if isMovingFromParent || isBeingDismissed || navigationController?.isBeingDismissed == true {
            closing = true
            for item in evidence {
                removeOwnedDraftCopy(item.evidence.url)
            }
        }
    }

    func textViewDidBeginEditing(_ textView: UITextView) {
        gk_navRightBarButtonItem = doneEditing
    }

    func textViewDidEndEditing(_ textView: UITextView) {
        gk_navRightBarButtonItem = nil
    }

    func textViewDidChange(_ textView: UITextView) {
        refreshReason()
    }

    static func makePoliceIcon(pointSize: CGFloat = 23) -> UIImage {
        let symbol = "🚨" as NSString
        let attributes: [NSAttributedString.Key: Any] = [.font: JobsFont.systemFont(ofSize: pointSize)]
        let textSize = symbol.size(withAttributes: attributes)
        let size = CGSize(width: ceil(textSize.width),
                          height: ceil(textSize.height))
        return UIGraphicsImageRenderer.make(size: size)
            .image { _ in
                symbol.draw(at: .zero,
                            withAttributes: attributes)
            }.withRenderingMode(.alwaysOriginal)
    }

    private func checkDraftContext() throws {
        guard !closing,
              session.namespace == originalNamespace,
              session.demo == originalNamespace.demo,
              try !session.store.accountIsErased(profile: originalNamespace.profile,
                                                 deployment: originalNamespace.deploymentID,
                                                 user: originalNamespace.account)
        else {
            throw IMSession.SessionError.noInstance
        }
    }

    private var draftNamespaceRoot: URL {
        FileManager.default.urls(for: .applicationSupportDirectory,
                                 in: .userDomainMask)[0]
            .appendingPathComponent("JobsIM/ReportDrafts",
                                    isDirectory: true)
            .appendingPathComponent(originalNamespace.key,
                                    isDirectory: true)
    }

    private func prepareDraftFolder(_ id: String) throws -> URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory,
                                               in: .userDomainMask)[0]
        let paths = [support.appendingPathComponent("JobsIM",
                                                    isDirectory: true),
                     support.appendingPathComponent("JobsIM/ReportDrafts",
                                                    isDirectory: true),
                     draftNamespaceRoot,
                     draftNamespaceRoot.appendingPathComponent(id,
                                                               isDirectory: true),]
        for folder in paths {
            if FileManager.default.fileExists(atPath: folder.path) {
                let values = try folder.resourceValues(forKeys: [.isDirectoryKey,
                                                                 .isSymbolicLinkKey])
                guard values.isDirectory == true,
                      values.isSymbolicLink != true else {
                    throw CocoaError(.fileWriteNoPermission)
                }
            } else {
                try FileManager.default.createDirectory(at: folder,
                                                        withIntermediateDirectories: false,
                                                        attributes: [.posixPermissions: 0o700])
            }
        }
        return paths[3]
    }

    func stagePickedEvidence(
        from url: URL,
        folderID: String,
        limit: Int64
    ) throws -> URL {
        var copied: URL?
        do {
            try checkDraftContext()
            let attributes = try url.resourceValues(forKeys: [.isRegularFileKey,
                                                              .isSymbolicLinkKey,
                                                              .fileSizeKey,])
            guard attributes.isRegularFile == true,
                  attributes.isSymbolicLink != true,
                  let size = attributes.fileSize,
                  size > 0,
                  Int64(size) <= limit else {
                throw CocoaError(.fileReadTooLarge)
            }
            try session.store.save([.object(["id": .string(folderID)])],
                                   collection: "report-draft-files",
                                   namespace: originalNamespace)
            let folder = try prepareDraftFolder(folderID)
            let destination = folder.appendingPathComponent(url.lastPathComponent)
            try FileManager.default.copyItem(at: url,
                                             to: destination)
            copied = destination
            try FileManager.default.setAttributes([
                .posixPermissions: 0o600,
                .protectionKey: FileProtectionType.completeUntilFirstUserAuthentication,
            ],
                                                  ofItemAtPath: destination.path)
            try checkDraftContext()
            return destination
        } catch {
            if let copied {
                removeOwnedDraftCopy(copied)
            }
            throw error
        }
    }

    private func removeOwnedDraftCopy(_ url: URL) {
        let folder = url.deletingLastPathComponent()
        let reportRoot = draftNamespaceRoot.deletingLastPathComponent()
        for parent in [reportRoot.deletingLastPathComponent(),
                       reportRoot,
                       draftNamespaceRoot,
                       folder] {
            guard let values = try? parent.resourceValues(forKeys: [.isDirectoryKey,
                                                                    .isSymbolicLinkKey]),
                  values.isDirectory == true,
                  values.isSymbolicLink != true
            else {
                return
            }
        }
        guard
            folder.deletingLastPathComponent().standardizedFileURL == draftNamespaceRoot.standardizedFileURL,
            UUID(uuidString: folder.lastPathComponent) != nil,
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey,
                                                           .isSymbolicLinkKey]),
            values.isRegularFile == true,
            values.isSymbolicLink != true
        else {
            return
        }
        try? FileManager.default.removeItem(at: url)
    }

    private func refreshSelection() {
        rebuildGrid()
        messagesButton.byTitle(IMStrings.text("selectReportMessages") + " (\(messageIDs.count)/50)")
        reason.byEditable(canEdit)
        messagesButton.byEnabled(canEdit)
        submit.byTitle(IMStrings.text(submitted ? "reportSubmitted" : submitting ? "reportUploading" : "submitReport"))
        refreshReason()
    }

    private var canEdit: Bool {
        return !busy && !submitted && !closing && session.namespace == originalNamespace
    }

    private func refreshReason() {
        placeholder.byHidden(!reason.text.isEmpty)
        submit.byEnabled(canEdit && !reason.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    private func rebuildGrid() {
        gridRows.forEach {
            $0.removeFromSuperview()
        }
        gridRows.removeAll()
        gridSpacers.removeAll()
        mediaTiles = evidence.enumerated().map { index, item in
            makeMediaButton(for: item,
                            index: index)
        }
        var slots = mediaTiles
        if !submitted && evidence.count < Self.evidenceLimit {
            addButton.byEnabled(canEdit)
            slots.insert(addButton,
                         at: 0)
        }
        grid.byHidden(slots.isEmpty)
        for start in stride(from: 0,
                            to: slots.count,
                            by: Self.columns) {
            let row = IMUI.stack(spacing: 6).byAxis(.horizontal)
                .byDistribution(.fillEqually)
            gridRows.append(row)
            grid.byAddArrangedSubview(row)
            let tiles = slots[start..<min(start + Self.columns,
                                          slots.count)]
            for tile in tiles {
                row.byAddArrangedSubview(tile)
                tile.snp.remakeConstraints { make in
                    make.height.equalTo(tile.snp.width)
                }
            }
            for _ in tiles.count..<Self.columns {
                let spacer = UIView.jobsMake { _ in }
                gridSpacers.append(spacer)
                row.byAddArrangedSubview(spacer)
            }
        }
    }

    private func makeMediaButton(
        for item: IMReportMediaTile,
        index: Int
    ) -> UIButton {
        let fallback = item.isVideo ? "video" : "photo"
        let tile = UIButton.sys().byBackgroundColor(IMUI.panel)
            .byConfiguration { configuration in
                configuration.byCornerStyle(.fixed)
                    .byBackground(configuration.background.byCornerRadius(0))
            }
            .byClipsToBounds(true)
            .byEnabled(canEdit)
            .byAccessibilityLabel(item.evidence.name)
            .byAccessibilityIdentifier("report.media.entry.\(index)")
            .onTap { [weak self] _ in
                self?.openPreview(id: item.id)
            }
            .onLongPress(minimumPressDuration: 0.35) { [weak self] sender, gesture in
                self?.dragMedia(id: item.id,
                                tile: sender,
                                gesture: gesture)
            }
        UIImageView.jobsMake { image in
            image.byImage(item.thumbnail ?? UIImage.make(symbol: fallback))
                .byContentMode(item.thumbnail == nil ? .center : .scaleAspectFill)
                .byTintColor(IMUI.secondary)
                .byUserInteractionEnabled(false)
        }
            .byAddTo(tile) {
                $0.edges.equalToSuperview()
            }
        if item.isVideo || item.isGIF {
            let badge = item.isVideo ? "play.circle.fill" : "play.rectangle.fill"
            UIImageView.jobsMake { image in
                image.byImage(UIImage.make(symbol: badge))
                    .byTintColor(JobsCor.white)
                    .byBackgroundColor(JobsCor.black.withAlphaComponent(0.58))
                    .byUserInteractionEnabled(false)
            }
                .byAddTo(tile) { make in
                    make.trailing.bottom.equalToSuperview().inset(6)
                    make.size.equalTo(20)
                }
        }
        return tile
    }

    private func openPreview(id: String) {
        guard canEdit,
              let index = evidence.firstIndex(where: {
                  $0.id == id
              }) else {
            return
        }
        view.byEndEditing(true)
        byIMPush(IMReportMediaPreviewVC(items: evidence,
                                        page: index))
    }

    private func assembleDropZone() {
        dropZone.byAddTo(view) { make in
            make.leading.trailing.bottom.equalToSuperview()
        }
        dropContent.byAddTo(dropZone) { [unowned self] make in
            make.leading.trailing.equalToSuperview().inset(20)
            make.top.equalToSuperview().inset(14)
            make.bottom.equalTo(view.safeAreaLayoutGuide.snp.bottom).inset(14)
        }
        dropIcon.snp.makeConstraints {
            $0.size.equalTo(25)
        }
        dragGhost.byAddTo(view)
    }

    private func dragMedia(
        id: String,
        tile: UIButton,
        gesture: UILongPressGestureRecognizer
    ) {
        guard canEdit else {
            resetDrag()
            return
        }
        let position = gesture.location(in: view)
        switch gesture.state {
        /// 长按证据缩略图时记录起点并创建拖动预览。
        case .began:
            guard let item = evidence.first(where: {
                $0.id == id
            }) else {
                return
            }
            let bounds = tile.convert(tile.bounds,
                                      to: view)
            draggedTile = tile
            dragOrigin = position
            tile.byAlpha(0.18)
            scroll.byScrollEnabled(false)
            dragGhost.byImage(item.thumbnail ?? UIImage.make(symbol: item.isVideo ? "video" : "photo"))
                .byHidden(false)
            dragGhost.snp.remakeConstraints { make in
                make.leading.equalToSuperview().offset(bounds.minX)
                make.top.equalToSuperview().offset(bounds.minY)
                make.size.equalTo(bounds.size)
            }
            view.byEndEditing(true)
            dropZone.byHidden(false)
            view.layoutIfNeeded()
        /// 移动当前预览并更新删除区域的反馈。
        case .changed:
            guard draggedTile === tile else {
                return
            }
            dragGhost.transform = CGAffineTransform(translationX: position.x - dragOrigin.x,
                                                    y: position.y - dragOrigin.y)
            dropZone.byBackgroundColor(dropZone.frame.contains(position) ? IMUI.reportActiveDropFill : IMUI.reportDropFill)
        /// 仅在目标缩略图落入删除区域时移除证据。
        case .ended:
            let shouldDelete = draggedTile === tile && dropZone.frame.contains(position)
            resetDrag()
            if shouldDelete,
               let index = evidence.firstIndex(where: {
                   $0.id == id
               }) {
                removeOwnedDraftCopy(evidence.remove(at: index).evidence.url)
                refreshSelection()
            }
        /// 拖动被取消或识别失败时恢复缩略图。
        case .cancelled, .failed:
            resetDrag()
        /// 忽略其他长按状态。
        default:
            break
        }
    }

    private func resetDrag() {
        draggedTile?.byAlpha(1)
        draggedTile = nil
        scroll.byScrollEnabled(true)
        dragGhost.transform = .identity
        dragGhost.byImage(nil)
            .byHidden(true)
        dropZone.byBackgroundColor(IMUI.reportDropFill)
            .byHidden(true)
    }

    private func chooseMessages() {
        guard canEdit,
              let conversationID else {
            return
        }
        let picker = IMReportMessageSelectionVC(conversationID: conversationID,
                                                selectedIDs: messageIDs) { [weak self] ids in
            guard let self,
                  self.session.namespace == self.originalNamespace else {
                return
            }
            self.messageIDs = ids
            self.refreshSelection()
        }
        byIMPush(picker)
    }
    private func chooseMedia() {
        guard canEdit,
              evidence.count < Self.evidenceLimit else {
            return
        }
        view.byEndEditing(true)
        let configuration = PHPickerConfiguration.make(filter: .any(of: [.images,
                                                                         .videos]))
            .bySelectionLimit(Self.evidenceLimit - evidence.count)
            .byPreferredAssetRepresentationMode(.compatible)
        let picker = PHPickerViewController.make(configuration: configuration)
            .byDelegate(self)
        present(picker,
                animated: true)
    }
    func picker(
        _ picker: PHPickerViewController,
        didFinishPicking results: [PHPickerResult]
    ) {
        picker.dismiss(animated: true)
        guard canEdit,
              !results.isEmpty else {
            return
        }
        busy = true
        refreshSelection()
        Task { @MainActor [weak self] in
            guard let self else {
                return
            }
            defer {
                self.busy = false
                self.refreshSelection()
            }
            do {
                for result in results.prefix(Self.evidenceLimit - self.evidence.count) {
                    try self.checkDraftContext()
                    let provider = result.itemProvider
                    let identifiers = provider.registeredTypeIdentifiers
                    let identifier = identifiers.first {
                        UTType($0) == .gif
                    }
                        ?? identifiers.first(where: {
                            UTType($0)?.conforms(to: .image) == true
                                || UTType($0)?.conforms(to: .movie) == true
                        })
                    guard let identifier,
                          let type = UTType(identifier),
                          let mime = type.preferredMIMEType
                    else {
                        throw CocoaError(.fileReadUnsupportedScheme)
                    }
                    let limit: Int64 = type.conforms(to: .movie) ? 64 * 1024 * 1024 : 20 * 1024 * 1024
                    let folderID = UUID().uuidString
                    let context = IMReportPickerContext(controller: self)
                    let copy: URL = try await withCheckedThrowingContinuation { continuation in
                        provider.loadFileRepresentation(forTypeIdentifier: identifier) { @Sendable [context] url, error in
                            guard let url else {
                                continuation.resume(throwing: error ?? CocoaError(.fileReadUnknown))
                                return
                            }
                            let copied: Result<URL, Error>
                            // The provider URL is valid only until this callback returns.
                            if Thread.isMainThread {
                                copied = MainActor.assumeIsolated {
                                    Result {
                                        try context.stageFile(from: url,
                                                              folderID: folderID,
                                                              limit: limit)
                                    }
                                }
                            } else {
                                copied = DispatchQueue.main.sync {
                                    MainActor.assumeIsolated {
                                        Result {
                                            try context.stageFile(from: url,
                                                                  folderID: folderID,
                                                                  limit: limit)
                                        }
                                    }
                                }
                            }
                            continuation.resume(with: copied)
                        }
                    }
                    let selection = IMReportEvidenceSelection(url: copy,
                                                              name: copy.lastPathComponent,
                                                              mimeType: mime)
                    let tile = await IMReportMediaTile.make(selection)
                    do {
                        try self.checkDraftContext()
                    } catch {
                        self.removeOwnedDraftCopy(copy)
                        throw error
                    }
                    self.evidence.append(tile)
                }
            } catch {
                guard !self.closing,
                      self.session.namespace == self.originalNamespace else {
                    return
                }
                IMUI.alert(self,
                           message: error.localizedDescription)
            }
        }
    }
    private func submitReport() {
        guard canEdit,
              !reason.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        view.byEndEditing(true)
        IMUI.confirm(self,
                     title: IMStrings.text("submitReport"),
                     message: IMStrings.text("reportMaterials") + " · \(evidence.count) / \(messageIDs.count)") { [weak self] in
            guard let self,
                  self.canEdit else {
                return
            }
            self.busy = true
            self.submitting = true
            self.refreshSelection()
            self.perform {
                defer {
                    self.busy = false
                    self.submitting = false
                    self.refreshSelection()
                }
                guard self.session.namespace == self.originalNamespace else {
                    throw IMSession.SessionError.noInstance
                }
                let composition = IMReportComposition(targetType: self.targetType,
                                                      targetID: self.targetID,
                                                      targetUserID: self.targetUserID,
                                                      reason: self.reason.text,
                                                      messageIDs: self.messageIDs,
                                                      evidence: self.evidence.map(\.evidence))
                _ = try await self.session.submitReport(composition)
                guard self.session.namespace == self.originalNamespace else {
                    return
                }
                self.submitted = true
                for item in self.evidence {
                    self.removeOwnedDraftCopy(item.evidence.url)
                }
                self.evidence.removeAll()
                IMUI.alert(self,
                           title: IMStrings.text("done"),
                           message: IMStrings.text(self.session.demo ? "done" : "reportSubmitted"))
            }
        }
    }
}
