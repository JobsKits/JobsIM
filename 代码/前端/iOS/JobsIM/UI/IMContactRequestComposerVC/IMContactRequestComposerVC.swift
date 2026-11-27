//
//  IMContactRequestComposerVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import UIKit

import JobsByUIKit
import JobsIMCore
import JobsSwiftDSL
import JobsToast
import PhotosUI
import SnapKit
import UniformTypeIdentifiers

@MainActor
final class IMContactRequestComposerVC: IMBaseVC, PHPickerViewControllerDelegate {
    private let target: IMJSON
    private let profileCode: String
    private let namespace = IMSession.shared.namespace
    private let contactService = IMContactService()
    private var file: IMContactVerificationFile?
    private var pending: IMJSON?
    private var busy = false
    private var closed = false

    private lazy var editor = UITextView.jobsMake { text in
        text.byFont(IMUI.font(.body))
            .byTextColor(IMUI.foreground)
            .byBackgroundColor(IMUI.panel)
            .byCornerRadius(12)
            .byAccessibilityLabel(IMStrings.text("contactVerificationHint"))
    }
    private lazy var selected = IMUI.label(style: .subheadline, color: IMUI.secondary)
    private lazy var add = IMUI.button(IMStrings.text("contactVerificationMedia")) { [weak self] in
        self?.chooseMedia()
    }
    private lazy var remove = IMUI.button(IMStrings.text("contactVerificationRemove")) { [weak self] in
        self?.removeMedia()
    }
    private lazy var send = IMUI.button(IMStrings.text("send"), primary: true) { [weak self] in
        self?.sendRequest()
    }
    private lazy var scroll = UIScrollView.jobsMake { scroll in
        scroll.byKeyboardDismissMode(.interactive)
    }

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
        let title = IMUI.label(target.firstText("username", "displayName"), style: .headline)
        let hint = IMUI.label(IMStrings.text("contactVerificationHint"), color: IMUI.secondary)
        scroll.byAddTo(content) { [unowned self] make in
            make.top.leading.trailing.equalToSuperview()
            make.bottom.equalTo(view.keyboardLayoutGuide.snp.top)
        }
        IMUI.stack(spacing: 14)
            .byAddArrangedSubviews([title, hint, editor, selected, add, remove, send])
            .byAddTo(scroll) { [unowned self] make in
                make.edges.equalTo(scroll.contentLayoutGuide).inset(20)
                make.width.equalTo(scroll.frameLayoutGuide).offset(-40)
            }
        editor.snp.makeConstraints { $0.height.equalTo(118) }
        for button in [add, remove, send] {
            button.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
        }
        refreshPending()
        updateControls()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isMovingFromParent || isBeingDismissed || navigationController?.isBeingDismissed == true {
            closed = true
            if !busy {
                clearStagedMedia()
            }
        }
    }

    private func refreshPending() {
        pending = try? contactService.pendingRequest(to: target["id"].text)
        if let pending {
            editor.byText(pending["verificationText"].text)
        }
    }

    private func updateControls() {
        let editable = !busy && pending == nil
        editor.byEditable(editable)
        let name = pending?["verificationAttachmentName"].text ?? file?.url.lastPathComponent ?? ""
        selected.byText(name).byHidden(name.isEmpty)
        add.byEnabled(editable)
        remove.byHidden(file == nil || pending != nil).byEnabled(editable)
        send.byEnabled(!busy)
    }

    private func chooseMedia() {
        guard !busy, !closed, session.namespace == namespace else {
            return
        }
        view.byEndEditing(true)
        let configuration = PHPickerConfiguration.make(filter: .any(of: [.images, .videos]))
            .bySelectionLimit(1)
            .byPreferredAssetRepresentationMode(.compatible)
        present(PHPickerViewController.make(configuration: configuration).byDelegate(self), animated: true)
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard !busy, !closed, session.namespace == namespace, let provider = results.first?.itemProvider else {
            return
        }
        guard let identifier = provider.registeredTypeIdentifiers.first(where: {
            UTType($0)?.conforms(to: .image) == true || UTType($0)?.conforms(to: .movie) == true
        }) else {
            IMUI.alert(self, message: IMStrings.text("contactVerificationMediaLimit"))
            return
        }
        busy = true
        updateControls()
        Task { [weak self] in
            let staged: Result<IMContactVerificationFile, Error> = await withCheckedContinuation { continuation in
                // Photos supplies a temporary URL that expires when its callback returns.
                provider.loadFileRepresentation(forTypeIdentifier: identifier) { url, error in
                    guard let url else {
                        continuation.resume(returning: .failure(error ?? CocoaError(.fileReadUnknown)))
                        return
                    }
                    continuation.resume(returning: Result {
                        try IMContactVerificationFile.stage(from: url, identifier: identifier)
                    })
                }
            }
            guard let self, !self.closed, self.session.namespace == self.namespace else {
                if case .success(let file) = staged {
                    file.remove()
                }
                self?.clearStagedMedia()
                return
            }
            self.busy = false
            switch staged {
            case .success(let file):
                self.clearStagedMedia()
                self.file = file
            case .failure:
                IMUI.alert(self, message: IMStrings.text("contactVerificationMediaLimit"))
            }
            self.updateControls()
        }
    }

    private func clearStagedMedia() {
        file?.remove()
        file = nil
    }

    private func removeMedia() {
        view.byEndEditing(true)
        clearStagedMedia()
        updateControls()
    }

    private func sendRequest() {
        guard !busy, !closed, session.namespace == namespace else {
            return
        }
        let text = editor.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard pending != nil || (!text.isEmpty || file != nil) && text.unicodeScalars.count <= 500 else {
            IMUI.alert(self, message: IMStrings.text("contactVerificationHint"))
            return
        }
        view.byEndEditing(true)
        busy = true
        updateControls()
        let original = namespace
        Task {
            defer {
                self.busy = false
                if self.closed || self.session.namespace != original {
                    self.clearStagedMedia()
                } else {
                    self.updateControls()
                }
            }
            do {
                try await self.contactService.perform(
                    "request", userID: self.target["id"].text, verificationText: text, verificationFile: self.file,
                    profileCode: self.profileCode)
                guard !self.closed, self.session.namespace == original else {
                    return
                }
                JobsToast.show(text: IMStrings.text("contactVerificationSent"), in: self.view.window,
                               config: JobsToast.Config().byDuration(1.6).byBackgroundColor(IMUI.greenFill))
                self.navigationController?.popViewController(animated: true)
            } catch {
                guard !self.closed, self.session.namespace == original else {
                    return
                }
                self.refreshPending()
                IMUI.alert(self, message: IMProfileDiscoveryService.localizedFailure(error))
            }
        }
    }
}
