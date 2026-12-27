//
//  IMContactRequestComposerVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import UIKit
import PhotosUI
import UniformTypeIdentifiers
import SnapKit               // 自动布局约束
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsMediaGrid         // 媒体网格与预览
import JobsSwiftTools        // 通用应用工具
import JobsPhotoSourceSheet  // 媒体来源选择面板

@MainActor
final class IMContactRequestComposerVC: IMBaseVC,
                                        PHPickerViewControllerDelegate,
                                        UIImagePickerControllerDelegate,
                                        UINavigationControllerDelegate,
                                        UITextViewDelegate,
                                        UIGestureRecognizerDelegate {

    private static let mediaLimit = JobsMediaGridView.maximumItems
    private let target: IMJSON
    private let profileCode: String
    private let namespace = IMSession.shared.namespace
    private let contactService = IMContactService()
    private var media: [IMContactRequestMediaItem] = []
    private var importing: [IMContactRequestMediaItem] = []
    private var pending: IMJSON?
    private var busy = false
    private var closed = false
    private var hasSent = false

    private lazy var targetLabel = IMUI.label(target.firstText("username",
                                                               "displayName"),
                                              style: .headline)
    private lazy var editor = UITextView.jobsMake { text in
        text.byFont(IMUI.font(.body))
            .byTextColor(IMUI.foreground)
            .byBackgroundColor(IMUI.panel)
            .byCornerRadius(12)
            .byAccessibilityLabel(IMStrings.text("contactVerificationHint"))
            .byAccessibilityIdentifier("contact.request.message")
            .byDelegate(self)
    }
    private lazy var placeholder = IMUI.label(IMStrings.text("contactVerificationHint"),
                                              style: .body,
                                              color: IMUI.secondary)
        .byNumberOfLines(0)
        .byUserInteractionEnabled(false)
    private lazy var editorContainer = UIView.jobsMake { _ in }
    private lazy var grid = makeMediaGrid()
    private lazy var pendingSummary = IMUI.label(style: .subheadline,
                                                 color: IMUI.secondary)
        .byNumberOfLines(0)
    private lazy var sendTitle = IMUI.label(IMStrings.text("send"),
                                            style: .headline,
                                            color: .white)
        .byUserInteractionEnabled(false)
    private lazy var uploadIndicator = IMAvatarUploadIndicator().byTintColor(.white)
    private lazy var send = IMUI.button("",
                                        primary: true) { [weak self] in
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
    init(
        target: IMJSON,
        profileCode: String = ""
    ) {
        self.target = target
        self.profileCode = profileCode
        super.init(nibName: nil,
                   bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("requests")
        super.viewDidLoad()
        assembleForm()
        view.jobs_addGestureRetView(dismissEditorTap)
        refreshPending()
        updateControls()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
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

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        guard editor.isFirstResponder,
              let touched = touch.view else {
            return false
        }
        return touched !== editor && !touched.isDescendant(of: editor)
    }

    private func assembleForm() {
        scroll.byAddTo(content) { [unowned self] make in
            make.top.leading.trailing.equalToSuperview()
            make.bottom.equalTo(view.keyboardLayoutGuide.snp.top)
        }
        form.byAddArrangedSubviews([targetLabel,
                                    editorContainer,
                                    grid,
                                    pendingSummary,
                                    send])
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
        send.snp.makeConstraints {
            $0.height.greaterThanOrEqualTo(44)
        }
        sendTitle.isAccessibilityElement = false
        uploadIndicator.isAccessibilityElement = false
        IMUI.stack(spacing: 7).byAxis(.horizontal)
            .byAlignment(.center)
            .byUserInteractionEnabled(false)
            .byAddArrangedSubviews([sendTitle,
                                    uploadIndicator])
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
        var names = pending?["verificationAttachments"].list.map {
            $0["name"].text
        }.filter {
            !$0.isEmpty
        } ?? []
        if names.isEmpty,
           let legacy = pending?["verificationAttachmentName"].text,
           !legacy.isEmpty {
            names = [legacy]
        }
        if pending != nil {
            names.insert(IMStrings.text("contactRequestOutcomePending"),
                         at: 0)
        }
        pendingSummary.byText(names.joined(separator: "\n"))
            .byHidden(names.isEmpty)
        let title = IMStrings.text(pending == nil ? "send" : "contactRequestRetryOriginal")
        sendTitle.byText(title)
        send.byEnabled(!busy && !closed && !hasSent)
            .byAccessibilityLabel(title)
    }

    private func makeMediaGrid() -> JobsMediaGridView {
        let loader: JobsMediaPreviewViewController.Loader = { [weak self] item in
            guard let self,
                  canEdit,
                  let draft = media.first(where: {
                      UUID(uuidString: $0.file.id) == item.id
                  }) else {
                throw IMSession.SessionError.noInstance
            }
            return try await IMContactRequestGridMedia.resolve(item,
                                                               at: draft.file.url)
        }
        return JobsMediaGridView().byPresenter(self)
            .byAccessibilityPrefix("contact.request.media.entry")
            .byAccessibilityIdentifier("contact.request.media.grid")
            .byAddTileAccessibilityIdentifier("contact.request.media.add")
            .byDeleteAreaTitle(IMStrings.text("contactVerificationDragDelete"),
                               accessibilityIdentifier: "contact.request.media.drop")
            .byPreviewWhileEditing(true)
            .byCanPreview { [weak self] in
                guard let self,
                      canEdit else {
                    return false
                }
                view.byEndEditing(true)
                return true
            }
            .byPreviewLoader(loader)
            .byOnAddRequested { [weak self] in
                self?.chooseMedia()
            }
            .byOnItemsChange { [weak self] items in
                self?.applyGridEdits(items)
            }
    }

    private func rebuildGrid() {
        let items = media.compactMap(\.gridPlaceholder)
        grid.byEditing(canEdit)
            .byItems(items)
            .byHidden(items.isEmpty && !canEdit)
        for item in media {
            if let id = UUID(uuidString: item.file.id) {
                grid.setThumbnail(item.thumbnail,
                                  for: id)
                grid.setAccessibilityLabel(item.file.url.lastPathComponent,
                                           for: id)
            }
        }
    }

    private func applyGridEdits(_ items: [JobsMediaGridItem]) {
        guard canEdit else {
            return
        }
        let drafts = Dictionary(uniqueKeysWithValues: (media + importing).compactMap { item in
            UUID(uuidString: item.file.id).map {
                ($0, item)
            }
        })
        let ordered = items.compactMap {
            drafts[$0.id]
        }
        guard ordered.count == items.count else {
            return
        }
        let retained = Set(items.map(\.id))
        for (id, draft) in drafts where !retained.contains(id) {
            draft.file.remove()
        }
        media = ordered
        rebuildGrid()
    }

    private func chooseMedia() {
        guard canEdit,
              media.count < Self.mediaLimit else {
            return
        }
        view.byEndEditing(true)
        JobsPhotoSourceSheet.present(from: self,
                                     albumTitle: IMStrings.text("contactVerificationPhotoLibrary"),
                                     cameraTitle: IMStrings.text("composerCamera"),
                                     cancelTitle: IMStrings.text("cancel"),
                                     cameraSubtitle: IMStrings.text("contactVerificationCaptureKinds"),
                                     accessibilityIdentifierPrefix: "contact.request.media",
                                     onAlbum: { [weak self] in
                                         self?.openPhotoLibrary()
                                     },
                                     onCamera: { [weak self] in
                                         self?.openCamera()
                                     })
    }

    private func openCamera() {
        guard canEdit,
              media.count < Self.mediaLimit else {
            return
        }
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            IMUI.alert(self,
                       message: IMStrings.text("avatarCameraUnavailable"))
            return
        }
        PermissionCenter.ensure(.camera,
                                from: self) { [weak self] in
            guard let self,
                  self.canEdit,
                  self.viewIfLoaded?.window != nil,
                  self.presentedViewController == nil else {
                return
            }
            let supported = UIImagePickerController.availableMediaTypes(for: .camera) ?? []
            let types = [UTType.image.identifier,
                         UTType.movie.identifier].filter(supported.contains)
            guard !types.isEmpty else {
                IMUI.alert(self,
                           message: IMStrings.text("avatarCameraUnavailable"))
                return
            }
            let picker = UIImagePickerController.jobsMake { picker in
                picker.bySourceType(.camera)
                    .byMediaTypes(types)
                    .byVideoQuality(.typeMedium)
                    .byDelegate(self)
            }
            self.present(picker,
                         animated: true)
        }
    }

    private func openPhotoLibrary() {
        guard canEdit,
              media.count < Self.mediaLimit else {
            return
        }
        let configuration = PHPickerConfiguration.make(filter: .any(of: [.images,
                                                                         .videos]))
            .bySelectionLimit(Self.mediaLimit - media.count)
            .bySelection(.ordered)
            .byPreferredAssetRepresentationMode(.compatible)
        present(PHPickerViewController.make(configuration: configuration)
            .byDelegate(self),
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
                staged.forEach {
                    $0.remove()
                }
                return
            }
            await self.accept(staged,
                              failed: staged.count != providers.count)
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }

    func imagePickerController(
        _ picker: UIImagePickerController,
        didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
        guard canEdit,
              media.count < Self.mediaLimit else {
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
                    return try? IMContactVerificationFile.stage(from: movie,
                                                                identifier: identifier)
                }
                guard let bytes = original?.jpegData(compressionQuality: 0.86) else {
                    return nil
                }
                let capture = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
                defer {
                    try? FileManager.default.removeItem(at: capture)
                }
                return try? Self.stageCapture(bytes,
                                              at: capture)
            }.value
            // The camera's movie URL can disappear after dismissal.
            picker.dismiss(animated: true)
            guard let self else {
                file?.remove()
                return
            }
            await self.accept(file.map {
                [$0]
            } ?? [],
                              failed: file == nil)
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
                let staged = url.flatMap {
                    try? IMContactVerificationFile.stage(from: $0,
                                                         identifier: identifier)
                }
                continuation.resume(returning: staged)
            }
        }
    }

    private nonisolated static func stageCapture(
        _ bytes: Data,
        at url: URL
    ) throws -> IMContactVerificationFile {
        try bytes.write(to: url,
                        options: [.atomic, .completeFileProtection])
        return try IMContactVerificationFile.stage(from: url,
                                                   identifier: UTType.jpeg.identifier)
    }

    private func accept(
        _ files: [IMContactVerificationFile],
        failed: Bool
    ) async {
        var selected: [IMContactRequestMediaItem] = []
        for file in files {
            guard !closed,
                  session.namespace == namespace,
                  media.count + selected.count < Self.mediaLimit else {
                file.remove()
                continue
            }
            let item = await IMContactRequestMediaItem.make(file)
            if !closed && session.namespace == namespace {
                selected.append(item)
            } else {
                file.remove()
            }
        }
        busy = false
        guard canEdit else {
            selected.forEach {
                $0.file.remove()
            }
            if closed || session.namespace != namespace {
                clearStagedMedia()
            } else {
                updateControls()
            }
            return
        }
        importing = selected
        grid.byEditing(true)
            .byAddingItems(selected.compactMap(\.gridPlaceholder))
        importing.removeAll()
        updateControls()
        if failed {
            IMUI.alert(self,
                       message: IMStrings.text("contactVerificationMediaLimit"))
        }
    }

    private func clearStagedMedia() {
        media.forEach {
            $0.file.remove()
        }
        media.removeAll()
    }

    private func sendRequest() {
        guard !busy,
              !closed,
              !hasSent,
              session.namespace == namespace else {
            return
        }
        let text = editor.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let files = media.map(\.file)
        guard pending != nil || text.unicodeScalars.count <= 500 else {
            IMUI.alert(self,
                       message: IMStrings.text("contactVerificationHint"))
            return
        }
        view.byEndEditing(true)
        busy = true
        updateControls()
        let original = namespace
        let family = session.currentCredentialPair?.familyID
        Task { [self] in
            defer {
                self.busy = false
                if self.closed || self.session.namespace != original || self.session.currentCredentialPair?.familyID != family {
                    self.clearStagedMedia()
                } else {
                    self.updateControls()
                }
            }
            do {
                try await self.contactService.perform("request",
                                                      userID: self.target["id"].text,
                                                      verificationText: text.isEmpty ? nil : text,
                                                      verificationFiles: files,
                                                      profileCode: self.profileCode) { [weak self] uploading in
                    self?.updateUploadIndicator(uploading)
                }
                guard !self.closed,
                      self.session.namespace == original,
                      self.session.currentCredentialPair?.familyID == family else {
                    return
                }
                self.hasSent = true
                self.returnAfterSending(family: family)
            } catch {
                guard !self.closed,
                      self.session.namespace == original,
                      self.session.currentCredentialPair?.familyID == family else {
                    return
                }
                self.refreshPending()
                IMUI.alert(self,
                           message: IMContactService.localizedSubmissionFailure(error))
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
        guard !closed,
              session.namespace == namespace,
              session.currentCredentialPair?.familyID == family,
              let navigation = navigationController,
              let window = viewIfLoaded?.window else {
            return
        }
        if let transition = navigation.transitionCoordinator,
           transition.animate(alongsideTransition: nil,
                              completion: { [weak self] _ in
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
            guard let window,
                  current.namespace == scope,
                  current.currentCredentialPair?.familyID == family else {
                return
            }
            IMUI.showSuccessToast(IMStrings.text("contactVerificationSent"),
                                  in: window,
                                  identifier: "contact.request.sent")
        }
        byIMPop()
        guard navigation.topViewController !== self else {
            return
        }
        if let coordinator = navigation.transitionCoordinator,
           coordinator.animate(alongsideTransition: nil,
                               completion: { context in
                                   if !context.isCancelled {
                                       showConfirmation()
                                   }
                               }) {
            return
        }
        showConfirmation()
    }
}
