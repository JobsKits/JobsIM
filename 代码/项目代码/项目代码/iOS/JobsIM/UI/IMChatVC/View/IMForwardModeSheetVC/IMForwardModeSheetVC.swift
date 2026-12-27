//
//  IMForwardModeSheetVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月29日，星期日.
//

import UIKit
import SnapKit       // 自动布局约束
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMForwardModeSheetVC: UIViewController {

    private let allowsMerge: Bool
    private let onChoice: (Bool) -> Void
    private var isFinishing = false

    init(
        allowsMerge: Bool,
        onChoice: @escaping (Bool) -> Void
    ) {
        self.allowsMerge = allowsMerge
        self.onChoice = onChoice
        super.init(nibName: nil,
                   bundle: nil)
        byModalPresentationStyle(.pageSheet)
        sheetPresentationController?.detents = [.custom {
            min(216,
                $0.maximumDetentValue)
        },
                                                .medium(),
                                                .large()]
        sheetPresentationController?.prefersGrabberVisible = true
        sheetPresentationController?.prefersEdgeAttachedInCompactHeight = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.byBackgroundColor(IMUI.background)
        view.byAccessibilityIdentifier("chat.forward.mode.sheet")
        let scroll = UIScrollView.jobsMake { _ in }
            .byAddTo(view) { [unowned self] make in
                make.edges.equalTo(view.safeAreaLayoutGuide)
            }
        let individual = IMUI.button(IMStrings.text("forwardIndividually")) { [weak self] in
            self?.finish(merged: false)
        }
        .byCornerRadius(0)
            .byTitleColor(IMUI.foreground)
            .byAccessibilityIdentifier("chat.forward.mode.individual")
        let merge = IMUI.button(IMStrings.text("forwardMerged")) { [weak self] in
            self?.finish(merged: true)
        }
        .byCornerRadius(0)
            .byTitleColor(IMUI.foreground)
            .byTitleColor(IMUI.secondary,
                          for: .disabled)
            .byEnabled(allowsMerge)
            .byAccessibilityIdentifier("chat.forward.mode.merge")
        let cancel = IMUI.button(IMStrings.text("cancel")) { [weak self] in
            self?.finish(merged: nil)
        }
        .byBackgroundColor(IMUI.panel)
            .byTitleColor(IMUI.foreground)
            .byAccessibilityIdentifier("chat.forward.mode.cancel")

        let divider = UIView.jobsMake { _ in }
            .byBackgroundColor(IMUI.separator)
        divider.snp.makeConstraints { make in
            make.height.equalTo(1 / max(traitCollection.displayScale,
                                        1))
        }
        let modes = IMUI.stack(spacing: 0)
            .byBackgroundColor(IMUI.panel)
            .byCornerRadius(14)
            .byClipsToBounds(true)
            .byAccessibilityIdentifier("chat.forward.mode.options")
            .byAddArrangedSubviews([individual,
                                    divider,
                                    merge])
        IMUI.stack(spacing: 10)
            .byAddArrangedSubviews([modes,
                                    cancel])
            .byAddTo(scroll) { make in
                make.top.bottom.equalTo(scroll.contentLayoutGuide).inset(14)
                make.leading.trailing.equalTo(scroll.contentLayoutGuide).inset(16)
                make.width.equalTo(scroll.frameLayoutGuide).offset(-32)
            }
        for button in [individual,
                       merge,
                       cancel] {
            button.snp.makeConstraints { make in
                make.height.greaterThanOrEqualTo(52)
            }
        }
    }

    private func finish(merged: Bool?) {
        guard !isFinishing,
              merged != true || allowsMerge else {
            return
        }
        isFinishing = true
        dismiss(animated: true) { [onChoice] in
            if let merged {
                onChoice(merged)
            }
        }
    }
}
