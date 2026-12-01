//
//  IMContactRequestComposerVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import JobsByUIKit
import JobsIMCore
import JobsSwiftDSL
import JobsSwiftTools
import PhotosUI
import SnapKit
import UniformTypeIdentifiers
import UIKit

@MainActor
final class IMContactRequestComposerVC: IMBaseVC, PHPickerViewControllerDelegate,
                                        UIImagePickerControllerDelegate, UINavigationControllerDelegate,
                                        UITextViewDelegate, UIGestureRecognizerDelegate {
    private static let mediaLimit = 9
    private static let columns = 3
    private let target: IMJSON
    private let profileCode: String
    private let namespace = IMSession.shared.namespace
    private let contactService = IMContactService()
    private var media: [IMContactRequestMediaItem] = []
    private var pending: IMJSON?
    private var busy = false
    private var closed = false
    private var hasSent = false
    private var rows: [UIStackView] = []
    private var rowSpacers: [UIView] = []
    private var mediaTiles: [UIButton] = []
    private weak var draggedTile: UIButton?
    private weak var highlightedTile: UIButton?
    private var dragOrigin: CGPoint = .zero

    private lazy var targetLabel = IMUI.label(target.firstText("username", "displayName"), style: .headline)
    private lazy var editor = UITextView.jobsMake { text in
        text.byFont(IMUI.font(.body))
            .byTextColor(IMUI.foreground)
            .byBackgroundColor(IMUI.panel)
            .byCornerRadius(12)
            .byAccessibilityLabel(IMStrings.text("contactVerificationHint"))
            .byAccessibilityIdentifier("contact.request.message")
            .byDelegate(self)
    }
    private lazy var placeholder = IMUI.label(IMStrings.text("contactVerificationHint"), style: .body, color: IMUI.secondary)
        .byNumberOfLines(0)
        .byUserInteractionEnabled(false)
    private lazy var editorContainer = UIView.jobsMake { _ in }
    private lazy var grid = IMUI.stack(spacing: 6)
        .byAccessibilityIdentifier("contact.request.media.grid")
    private lazy var pendingSummary = IMUI.label(style: .subheadline, color: IMUI.secondary)
        .byNumberOfLines(0)
    private lazy var add = UIButton.sys()
        .byImage("plus".sysImg(pointSize: 27, weight: .regular))
        .byTintColor(IMUI.secondary)
        .byBackgroundColor(IMUI.panel)
        .byCornerRadius(7)
        .byAccessibilityLabel(IMStrings.text("contactVerificationMedia"))
        .byAccessibilityIdentifier("contact.request.media.add")
        .onTap { [weak self] _ in
            self?.chooseMedia()
        }
    private lazy var sendTitle = IMUI.label(IMStrings.text("send"), style: .headline, color: .white)
        .byUserInteractionEnabled(false)
    private lazy var uploadIndicator = IMAvatarUploadIndicator()
        .byTintColor(.white)
    private lazy var send = IMUI.button("", primary: true) { [weak self] in
        self?.sendRequest()
    }.byAccessibilityIdentifier("contact.request.send")
        .byAccessibilityLabel(IMStrings.text("send"))
    private lazy var scroll = UIScrollView.jobsMake { scroll in
        scroll.byKeyboardDismissMode(.interactive)
    }
    private lazy var dismissEditorTap = UITapGestureRecognizer.byConfig { [weak self] (_: UITapGestureRecognizer) in
        self?.view.byEndEditing(true)
    }
    .byDelegate(self)
    .byCancelsTouchesInView(false)
    private lazy var form = IMUI.stack(spacing: 14)
    private lazy var dropIcon = UIImageView.jobsMake { icon in
        icon.byImage(UIImage.make(symbol: "trash"))
            .byTintColor(.white)
            .byContentMode(.scaleAspectFit)
    }
    private lazy var dropLabel = IMUI.label(IMStrings.text("contactVerificationDragDelete"), style: .subheadline, color: .white)
        .byTextAlignment(.center)
        .byNumberOfLines(0)
    private lazy var dropContent = IMUI.stack(spacing: 5).byAlignment(.center)
        .byAddArrangedSubviews([dropIcon, dropLabel])
    private lazy var dropZone = UIView.jobsMake { zone in
        zone.byBackgroundColor(Self.dropBackground)
            .byHidden(true)
            .byUserInteractionEnabled(false)
            .byAccessibilityIdentifier("contact.request.media.drop")
    }
    private lazy var dragGhost = UIImageView.jobsMake { ghost in
        ghost.byContentMode(.scaleAspectFill)
            .byBackgroundColor(IMUI.panel)
            .byCornerRadius(7)
            .byClipsToBounds(true)
            .byHidden(true)
    }

    private static let dropBackground = UIColor.make(light: 0xAA2939, dark: 0xAD3841)
    private static let activeDropBackground = UIColor.make(light: 0x97182C, dark: 0xD02D42)

    init(target: IMJSON, profileCode: String = "") {
        self.target = target
        self.profileCode = profileCode
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("requests")
        super.viewDidLoad()
        assembleForm()
        assembleDropZone()
        view.jobs_addGestureRetView(dismissEditorTap)
        refreshPending()
        updateControls()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        resetDrag()
        if isMovingFromParent || isBeingDismissed || navigationController?.isBeingDismissed == true
            || session.namespace != namespace {
            closed = true
            if !busy {
                clearStagedMedia()
            }
        }
    }

    func textViewDidChange(_ textView: UITextView) {
        updatePlaceholder()
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard editor.isFirstResponder, let touched = touch.view else {
            return false
        }
        return touched !== editor && !touched.isDescendant(of: editor)
    }

    private func assembleForm() {
        scroll.byAddTo(content) { [unowned self] make in
            make.top.leading.trailing.equalToSuperview()
            make.bottom.equalTo(view.keyboardLayoutGuide.snp.top)
        }
        form.byAddArrangedSubviews([targetLabel, editorContainer, grid, pendingSummary, send])
            .byAddTo(scroll) { [unowned self] make in
                make.edges.equalTo(scroll.contentLayoutGuide).inset(20)
                make.width.equalTo(scroll.frameLayoutGuide).offset(-40)
            }
        editor.byAddTo(editorContainer) {
            $0.edges.equalToSuperview()
            $0.height.equalTo(118)
        }
        placeholder.isAccessibilityElement = false
        placeholder.byAddTo(editorContainer) { [unowned self] make in
            let inset = editor.textContainerInset
            let padding = editor.textContainer.lineFragmentPadding
            make.top.equalToSuperview().inset(inset.top)
            make.leading.equalToSuperview().inset(inset.left + padding)
            make.trailing.equalToSuperview().inset(inset.right + padding)
        }
        send.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
        sendTitle.isAccessibilityElement = false
        uploadIndicator.isAccessibilityElement = false
        IMUI.stack(spacing: 7).byAxis(.horizontal).byAlignment(.center)
            .byUserInteractionEnabled(false)
            .byAddArrangedSubviews([sendTitle, uploadIndicator])
            .byAddTo(send) { make in
                make.center.equalToSuperview()
                make.top.greaterThanOrEqualToSuperview().inset(8)
                make.bottom.lessThanOrEqualToSuperview().inset(8)
                make.leading.greaterThanOrEqualToSuperview().inset(12)
                make.trailing.lessThanOrEqualToSuperview().inset(12)
            }
        uploadIndicator.snp.makeConstraints { make in
            make.width.equalTo(20).priority(999)
            make.height.equalTo(20)
        }
    }

    private func assembleDropZone() {
        dropZone.byAddTo(view) { make in
            make.leading.trailing.bottom.equalToSuperview()
        }
        dropContent.byAddTo(dropZone) { [unowned self] make in
            make.leading.trailing.equalToSuperview().inset(20)
            make.top.equalToSuperview().inset(13)
            make.bottom.equalTo(view.safeAreaLayoutGuide.snp.bottom).inset(13)
        }
        dropIcon.snp.makeConstraints { $0.size.equalTo(25) }
        dragGhost.byAddTo(view)
    }

    private var canEdit: Bool {
        return !busy && !closed && !hasSent && pending == nil && session.namespace == namespace
    }

    private func refreshPending() {
        pending = try? contactService.pendingRequest(to: target["id"].text)
        if let pending {
            editor.byText(pending["verificationText"].text)
        }
    }

    private func updatePlaceholder() {
        placeholder.byHidden(!editor.text.isEmpty)
    }

    private func updateControls() {
        editor.byEditable(canEdit)
        updatePlaceholder()
        rebuildGrid()
        var names = pending?["verificationAttachments"].list.map { $0["name"].text }.filter { !$0.isEmpty } ?? []
        if names.isEmpty, let legacy = pending?["verificationAttachmentName"].text, !legacy.isEmpty {
            names = [legacy]
        }
        pendingSummary.byText(names.joined(separator: "\n")).byHidden(names.isEmpty)
        send.byEnabled(!busy && !closed && !hasSent)
    }

    private func rebuildGrid() {
        if draggedTile != nil {
            resetDrag()
        }
        rows.forEach { $0.removeFromSuperview() }
        rows.removeAll()
        rowSpacers.removeAll()
        mediaTiles = media.enumerated().map { index, item in
            makeTile(for: item, position: index)
        }
        var slots = mediaTiles
        if pending == nil && media.count < Self.mediaLimit {
            add.byEnabled(canEdit)
            slots.append(add)
        }
        grid.byHidden(slots.isEmpty)
        for start in stride(from: 0, to: slots.count, by: Self.columns) {
            let row = IMUI.stack(spacing: 6).byAxis(.horizontal).byDistribution(.fillEqually)
            rows.append(row)
            grid.byAddArrangedSubview(row)
            let tiles = slots[start..<min(start + Self.columns, slots.count)]
            for tile in tiles {
                row.byAddArrangedSubview(tile)
                tile.snp.remakeConstraints { make in
                    make.height.equalTo(tile.snp.width)
                }
            }
            for _ in tiles.count..<Self.columns {
                let blank = UIView.jobsMake { _ in }
                rowSpacers.append(blank)
                row.byAddArrangedSubview(blank)
            }
        }
    }

    private func makeTile(for item: IMContactRequestMediaItem, position: Int) -> UIButton {
        let fallback = item.isVideo ? "video" : "photo"
        let tile = UIButton.sys()
            .byBackgroundColor(IMUI.panel)
            .byCornerRadius(7)
            .byClipsToBounds(true)
            .byAccessibilityLabel(item.file.url.lastPathComponent)
            .byAccessibilityIdentifier("contact.request.media.entry.\(position)")
            .byEnabled(canEdit)
            .onTap { [weak self] _ in
                self?.showPreview(id: item.file.id)
            }
            .onLongPress(minimumPressDuration: 0.35) { [weak self] sender, gesture in
                self?.dragMedia(id: item.file.id, tile: sender, with: gesture)
            }
        UIImageView.jobsMake { view in
            view.byImage(item.thumbnail ?? UIImage.make(symbol: fallback))
                .byContentMode(item.thumbnail == nil ? .center : .scaleAspectFill)
                .byTintColor(IMUI.secondary)
                .byUserInteractionEnabled(false)
        }.byAddTo(tile) { $0.edges.equalToSuperview() }
        if item.isVideo, item.thumbnail != nil {
            UIImageView.jobsMake { view in
                view.byImage(UIImage.make(symbol: "play.circle.fill"))
                    .byTintColor(.white)
                    .byBackgroundColor(UIColor.black.withAlphaComponent(0.52))
                    .byCornerRadius(10)
                    .byClipsToBounds(true)
                    .byUserInteractionEnabled(false)
            }.byAddTo(tile) { make in
                make.trailing.bottom.equalToSuperview().inset(6)
                make.size.equalTo(20)
            }
        }
        return tile
    }

    private func showPreview(id: String) {
        guard canEdit, let index = media.firstIndex(where: { $0.file.id == id }) else {
            return
        }
        view.byEndEditing(true)
        let preview = IMContactRequestMediaPreviewVC(items: media, page: index) { [weak self] id in
            self?.removeMedia(id: id)
        }
        byIMPush(preview)
    }

    private func dragMedia(id: String, tile: UIButton, with gesture: UILongPressGestureRecognizer) {
        guard canEdit else {
            if draggedTile === tile {
                resetDrag()
            }
            return
        }
        let position = gesture.location(in: view)
        switch gesture.state {
        case .began:
            guard draggedTile == nil, let item = media.first(where: { $0.file.id == id }) else {
                return
            }
            let bounds = tile.convert(tile.bounds, to: view)
            draggedTile = tile
            dragOrigin = CGPoint(x: bounds.midX, y: bounds.midY)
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
        case .changed:
            guard draggedTile === tile else {
                return
            }
            dragGhost.byTransform(CGAffineTransform(
                translationX: position.x - dragOrigin.x,
                y: position.y - dragOrigin.y))
            let overTrash = dropZone.frame.contains(position)
            dropZone.byBackgroundColor(overTrash ? Self.activeDropBackground : Self.dropBackground)
            let destination = overTrash ? nil : swapDestination(at: position, excluding: tile)
            highlightDropTarget(destination.map { mediaTiles[$0] })
        case .ended:
            guard draggedTile === tile else {
                return
            }
            let remove = dropZone.frame.contains(position)
            let destination = remove ? nil : swapDestination(at: position, excluding: tile)
            resetDrag()
            if remove {
                removeMedia(id: id)
            } else if let destination, let source = media.firstIndex(where: { $0.file.id == id }) {
                media.swapAt(source, destination)
                rebuildGrid()
            }
        case .cancelled, .failed:
            if draggedTile === tile {
                resetDrag()
            }
        default:
            break
        }
    }

    private func swapDestination(at position: CGPoint, excluding source: UIButton) -> Int? {
        guard scroll.convert(scroll.bounds, to: view).contains(position) else {
            return nil
        }
        return mediaTiles.firstIndex { tile in
            tile !== source && tile.convert(tile.bounds, to: view).contains(position)
        }
    }

    private func highlightDropTarget(_ tile: UIButton?) {
        guard highlightedTile !== tile else {
            return
        }
        highlightedTile?.byAlpha(1)
        highlightedTile = tile
        highlightedTile?.byAlpha(0.65)
    }

    private func resetDrag() {
        draggedTile?.byAlpha(1)
        draggedTile = nil
        highlightDropTarget(nil)
        scroll.byScrollEnabled(true)
        dragGhost.byTransform(.identity)
            .byImage(nil)
            .byHidden(true)
        dropZone.byBackgroundColor(Self.dropBackground).byHidden(true)
    }

    private func chooseMedia() {
        guard canEdit, media.count < Self.mediaLimit else {
            return
        }
        view.byEndEditing(true)
        let source = IMContactRequestMediaSourceSheetVC(takePhoto: { [weak self] in
            self?.openCamera()
        }, pickFromAlbum: { [weak self] in
            self?.openPhotoLibrary()
        })
        present(source, animated: true)
    }

    private func openCamera() {
        guard canEdit, media.count < Self.mediaLimit else {
            return
        }
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            IMUI.alert(self, message: IMStrings.text("avatarCameraUnavailable"))
            return
        }
        PermissionCenter.ensure(.camera, from: self) { [weak self] in
            guard let self, self.canEdit, self.viewIfLoaded?.window != nil,
                  self.presentedViewController == nil else {
                return
            }
            let supported = UIImagePickerController.availableMediaTypes(for: .camera) ?? []
            let types = [UTType.image.identifier, UTType.movie.identifier].filter(supported.contains)
            guard !types.isEmpty else {
                IMUI.alert(self, message: IMStrings.text("avatarCameraUnavailable"))
                return
            }
            let picker = UIImagePickerController.jobsMake { picker in
                picker.bySourceType(.camera)
                    .byMediaTypes(types)
                    .byVideoQuality(.typeMedium)
                    .byDelegate(self)
            }
            self.present(picker, animated: true)
        }
    }

    private func openPhotoLibrary() {
        guard canEdit, media.count < Self.mediaLimit else {
            return
        }
        let configuration = PHPickerConfiguration.make(filter: .any(of: [.images, .videos]))
            .bySelectionLimit(Self.mediaLimit - media.count)
            .bySelection(.ordered)
            .byPreferredAssetRepresentationMode(.compatible)
        present(PHPickerViewController.make(configuration: configuration).byDelegate(self), animated: true)
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard canEdit, !results.isEmpty else {
            return
        }
        let providers = results.prefix(Self.mediaLimit - media.count).map(\.itemProvider)
        busy = true
        updateControls()
        Task { [weak self] in
            var staged: [IMContactVerificationFile] = []
            for provider in providers {
                if let file = await Self.stage(from: provider) {
                    staged.append(file)
                }
            }
            guard let self else {
                staged.forEach { $0.remove() }
                return
            }
            await self.accept(staged, failed: staged.count != providers.count)
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController,
                               didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        guard canEdit, media.count < Self.mediaLimit else {
            picker.dismiss(animated: true)
            return
        }
        let movie = info[.mediaURL] as? URL
        let original = info[.originalImage] as? UIImage
        busy = true
        updateControls()
        Task { [weak self] in
            let file = await Task.detached(priority: .userInitiated) { () -> IMContactVerificationFile? in
                if let movie {
                    let identifier = UTType(filenameExtension: movie.pathExtension)?.identifier ?? UTType.quickTimeMovie.identifier
                    return try? IMContactVerificationFile.stage(from: movie, identifier: identifier)
                }
                guard let bytes = original?.jpegData(compressionQuality: 0.86) else {
                    return nil
                }
                let capture = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
                defer {
                    try? FileManager.default.removeItem(at: capture)
                }
                return try? Self.stageCapture(bytes, at: capture)
            }.value
            // The camera's movie URL can disappear after dismissal.
            picker.dismiss(animated: true)
            guard let self else {
                file?.remove()
                return
            }
            await self.accept(file.map { [$0] } ?? [], failed: file == nil)
        }
    }

    private static func stage(from provider: NSItemProvider) async -> IMContactVerificationFile? {
        guard let identifier = provider.registeredTypeIdentifiers.first(where: {
            UTType($0)?.conforms(to: .image) == true || UTType($0)?.conforms(to: .movie) == true
        }) else {
            return nil
        }
        return await withCheckedContinuation { continuation in
            // The Photos provider owns the source URL only until this callback returns.
            provider.loadFileRepresentation(forTypeIdentifier: identifier) { url, _ in
                let staged = url.flatMap { try? IMContactVerificationFile.stage(from: $0, identifier: identifier) }
                continuation.resume(returning: staged)
            }
        }
    }

    private nonisolated static func stageCapture(_ bytes: Data, at url: URL) throws -> IMContactVerificationFile {
        try bytes.write(to: url, options: [.atomic, .completeFileProtection])
        return try IMContactVerificationFile.stage(from: url, identifier: UTType.jpeg.identifier)
    }

    private func accept(_ files: [IMContactVerificationFile], failed: Bool) async {
        for file in files {
            guard !closed, session.namespace == namespace, media.count < Self.mediaLimit else {
                file.remove()
                continue
            }
            let item = await IMContactRequestMediaItem.make(file)
            if !closed && session.namespace == namespace {
                media.append(item)
            } else {
                file.remove()
            }
        }
        busy = false
        guard !closed, session.namespace == namespace else {
            clearStagedMedia()
            return
        }
        updateControls()
        if failed {
            IMUI.alert(self, message: IMStrings.text("contactVerificationMediaLimit"))
        }
    }

    private func clearStagedMedia() {
        media.forEach { $0.file.remove() }
        media.removeAll()
    }

    private func removeMedia(id: String) {
        guard canEdit, let index = media.firstIndex(where: { $0.file.id == id }) else {
            return
        }
        media.remove(at: index).file.remove()
        updateControls()
    }

    private func sendRequest() {
        guard !busy, !closed, !hasSent, session.namespace == namespace else {
            return
        }
        let text = editor.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let files = media.map(\.file)
        guard pending != nil || text.unicodeScalars.count <= 500 else {
            IMUI.alert(self, message: IMStrings.text("contactVerificationHint"))
            return
        }
        view.byEndEditing(true)
        busy = true
        updateControls()
        let original = namespace
        let family = session.currentCredentialPair?.familyID
        Task {
            defer {
                self.busy = false
                if self.closed || self.session.namespace != original || self.session.currentCredentialPair?.familyID != family {
                    self.clearStagedMedia()
                } else {
                    self.updateControls()
                }
            }
            do {
                try await self.contactService.perform(
                    "request", userID: self.target["id"].text, verificationText: text.isEmpty ? nil : text,
                    verificationFiles: files,
                    profileCode: self.profileCode
                ) { [weak self] uploading in
                    self?.updateUploadIndicator(uploading)
                }
                guard !self.closed, self.session.namespace == original,
                      self.session.currentCredentialPair?.familyID == family else {
                    return
                }
                self.hasSent = true
                self.returnAfterSending(family: family)
            } catch {
                guard !self.closed, self.session.namespace == original,
                      self.session.currentCredentialPair?.familyID == family else {
                    return
                }
                self.refreshPending()
                IMUI.alert(self, message: IMProfileDiscoveryService.localizedFailure(error))
            }
        }
    }

    private func updateUploadIndicator(_ uploading: Bool) {
        if uploading {
            uploadIndicator.show(nil)
        } else {
            uploadIndicator.hide()
        }
        send.accessibilityValue = uploading ? IMStrings.text("contactVerificationUploading") : nil
    }

    private func returnAfterSending(family: String?) {
        guard !closed, session.namespace == namespace, session.currentCredentialPair?.familyID == family,
              let navigation = navigationController,
              let window = viewIfLoaded?.window else {
            return
        }
        if let transition = navigation.transitionCoordinator,
           transition.animate(alongsideTransition: nil, completion: { [weak self] _ in
               Task { @MainActor in
                   self?.returnAfterSending(family: family)
               }
           }) {
            return
        }
        guard navigation.topViewController === self else {
            return
        }
        let scope = namespace
        let showConfirmation = { [weak window] in
            let current = IMSession.shared
            guard let window, current.namespace == scope, current.currentCredentialPair?.familyID == family else {
                return
            }
            IMUI.showSuccessToast(IMStrings.text("contactVerificationSent"), in: window,
                                  identifier: "contact.request.sent")
        }
        byIMPop()
        guard navigation.topViewController !== self else {
            return
        }
        if let coordinator = navigation.transitionCoordinator,
           coordinator.animate(alongsideTransition: nil, completion: { context in
               if !context.isCancelled {
                   showConfirmation()
               }
           }) {
            return
        }
        showConfirmation()
    }
}
