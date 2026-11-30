//
//  IMContactRequestMediaSourceSheetVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import JobsByUIKit
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
final class IMContactRequestMediaSourceSheetVC: UIViewController {
    private let takePhoto: () -> Void
    private let pickFromAlbum: () -> Void
    private lazy var scroll = UIScrollView.jobsMake { _ in }
    private lazy var stack = IMUI.stack(spacing: 8)
    private lazy var camera = IMUI.button(IMStrings.text("composerCamera")) { [weak self] in
        guard let self else {
            return
        }
        self.dismiss(animated: true, completion: self.takePhoto)
    }.byBackgroundColor(IMUI.panel)
    private lazy var library = IMUI.button(IMStrings.text("contactVerificationPhotoLibrary")) { [weak self] in
        guard let self else {
            return
        }
        self.dismiss(animated: true, completion: self.pickFromAlbum)
    }.byBackgroundColor(IMUI.panel)
    private lazy var cancel = IMUI.button(IMStrings.text("cancel")) { [weak self] in
        self?.dismiss(animated: true)
    }.byAccessibilityIdentifier("contact.request.media.cancel")

    init(takePhoto: @escaping () -> Void, pickFromAlbum: @escaping () -> Void) {
        self.takePhoto = takePhoto
        self.pickFromAlbum = pickFromAlbum
        super.init(nibName: nil, bundle: nil)
        byModalPresentationStyle(.pageSheet)
        sheetPresentationController?.detents = [.custom { min(210, $0.maximumDetentValue) }, .medium(), .large()]
        sheetPresentationController?.prefersGrabberVisible = true
        sheetPresentationController?.prefersEdgeAttachedInCompactHeight = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.byBackgroundColor(IMUI.background)
        scroll.byAddTo(view) { [unowned self] make in
            make.edges.equalTo(self.view.safeAreaLayoutGuide)
        }
        stack.byAddArrangedSubviews([camera, library, cancel]).byAddTo(scroll) { [unowned self] make in
            make.edges.equalTo(scroll.contentLayoutGuide).inset(20)
            make.width.equalTo(scroll.frameLayoutGuide).offset(-40)
        }
        for button in [camera, library, cancel] {
            button.snp.makeConstraints { $0.height.greaterThanOrEqualTo(48) }
        }
    }
}
