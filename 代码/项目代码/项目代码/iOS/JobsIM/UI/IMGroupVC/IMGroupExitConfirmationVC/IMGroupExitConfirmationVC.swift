//
//  IMGroupExitConfirmationVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月30日，星期一.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMGroupExitConfirmationVC: UIViewController {

    private let operationTitle: String
    private let prompt: String
    private let confirmTitle: String
    private let action: () -> Void
    private lazy var panel = UIView.jobsMake { container in
        container.byBackgroundColor(IMUI.panel)
            .byCornerRadius(22)
    }
    private lazy var heading = IMUI.label(operationTitle,
                                          style: .headline)
        .byTextAlignment(.center)
        .byNumberOfLines(0)
    private lazy var details = IMUI.label(prompt,
                                          style: .subheadline,
                                          color: IMUI.secondary)
        .byTextAlignment(.center)
        .byNumberOfLines(0)
    private lazy var cancel = IMUI.button(IMStrings.text("cancel")) { [weak self] in
        self?.dismiss(animated: true)
    }.byBackgroundColor(IMUI.selection)
        .byAccessibilityIdentifier("group.exit.cancel")
    private lazy var confirm = IMUI.button(confirmTitle,
                                           primary: true) { [weak self] in
        self?.confirmExit()
    }.byBackgroundColor(IMUI.destructiveFill)
        .byTitleColor(JobsCor.white,
                      for: .normal)
        .byAccessibilityIdentifier("group.exit.confirm")
    private lazy var buttons = IMUI.stack(spacing: 8).byAxis(.horizontal)
        .byDistribution(.fillEqually)
        .byAddArrangedSubviews([confirm,
                                cancel])
    private lazy var form = IMUI.stack(spacing: 12).byAddArrangedSubviews([heading,
                                                                           details,
                                                                           buttons])

    init(
        title: String,
        prompt: String,
        confirmTitle: String,
        action: @escaping () -> Void
    ) {
        operationTitle = title
        self.prompt = prompt
        self.confirmTitle = confirmTitle
        self.action = action
        super.init(nibName: nil,
                   bundle: nil)
        byModalPresentationStyle(.overFullScreen)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.byBackgroundColor(JobsCor.black.withAlphaComponent(0.52))
            .byAccessibilityIdentifier("group.exit.confirmation")
        view.accessibilityViewIsModal = true
        panel.byAddTo(view) { [unowned self] make in
            make.center.equalTo(view.safeAreaLayoutGuide)
            make.leading.greaterThanOrEqualTo(view.safeAreaLayoutGuide).offset(20)
            make.trailing.lessThanOrEqualTo(view.safeAreaLayoutGuide).inset(20)
            make.top.greaterThanOrEqualTo(view.safeAreaLayoutGuide).offset(12)
            make.bottom.lessThanOrEqualTo(view.safeAreaLayoutGuide).inset(12)
            make.width.equalTo(340).priority(.high)
        }
        form.byAddTo(panel) { make in
            make.edges.equalToSuperview().inset(16)
        }
        for button in [confirm,
                       cancel] {
            button.byNumberOfLines(0)
            button.snp.makeConstraints { make in
                make.height.greaterThanOrEqualTo(44)
            }
        }
    }

    override func accessibilityPerformEscape() -> Bool {
        dismiss(animated: true)
        return true
    }

    private func confirmExit() {
        confirm.byEnabled(false)
        dismiss(animated: true,
                completion: action)
    }
}
