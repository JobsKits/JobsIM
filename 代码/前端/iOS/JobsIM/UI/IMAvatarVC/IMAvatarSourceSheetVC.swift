//
//  IMAvatarSourceSheetVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import JobsByUIKit
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
final class IMAvatarSourceSheetVC: UIViewController {
    private let pickFromAlbum: () -> Void
    private let takePhoto: () -> Void
    private lazy var stack = IMUI.stack(spacing: 8)
    private lazy var album = IMUI.button(IMStrings.text("avatarAlbum")) { [weak self] in
        guard let self else {
            return
        }
        self.dismiss(animated: true, completion: self.pickFromAlbum)
    }.byAccessibilityIdentifier("avatar.source.album")
    private lazy var camera = IMUI.button(IMStrings.text("avatarCamera")) { [weak self] in
        guard let self else {
            return
        }
        self.dismiss(animated: true, completion: self.takePhoto)
    }.byAccessibilityIdentifier("avatar.source.camera")
    private lazy var cancel = IMUI.button(IMStrings.text("cancel")) { [weak self] in
        self?.dismiss(animated: true)
    }.byAccessibilityIdentifier("avatar.source.cancel")

    init(pickFromAlbum: @escaping () -> Void, takePhoto: @escaping () -> Void) {
        self.pickFromAlbum = pickFromAlbum
        self.takePhoto = takePhoto
        super.init(nibName: nil, bundle: nil)
        byModalPresentationStyle(.pageSheet)
        sheetPresentationController?.detents = [.custom { _ in 216 }, .medium(), .large()]
        sheetPresentationController?.prefersGrabberVisible = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.byBackgroundColor(IMUI.background)
        stack.byAddArrangedSubviews([album, camera, cancel]).byAddTo(view) { [unowned self] make in
            make.top.equalTo(self.view.safeAreaLayoutGuide.snp.top).offset(16)
            make.leading.trailing.equalTo(self.view.safeAreaLayoutGuide).inset(20)
            make.bottom.lessThanOrEqualToSuperview()
        }
        for button in [album, camera, cancel] {
            button.snp.makeConstraints {
                $0.height.greaterThanOrEqualTo(48)
            }
        }
    }
}
