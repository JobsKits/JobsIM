//
//  IMRecoveryMaterialsIntroVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import UIKit
import SnapKit       // 自动布局约束
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMRecoveryMaterialsIntroVC: UIViewController {

    private let didConfirm: () -> Void
    private lazy var panel = UIView.jobsMake {
        $0.byBackgroundColor(IMUI.panel)
            .byCornerRadius(20)
    }
    private lazy var titleLabel = IMUI.label(IMStrings.text("recoveryCodes"),
                                             style: .headline)
    private lazy var explanation = UITextView.jobsMake {
        $0.byEditable(false)
            .byFont(IMUI.font(.body))
            .byTextColor(IMUI.foreground)
            .byBackgroundColor(.clear)
            .byText(IMStrings.text("recoveryWarning"))
            .byAccessibilityIdentifier("settings.recovery.instructions")
    }

    init(didConfirm: @escaping () -> Void) {
        self.didConfirm = didConfirm
        super.init(nibName: nil,
                   bundle: nil)
        byModalPresentationStyle(.overFullScreen)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.byBackgroundColor(UIColor.black.withAlphaComponent(0.5))
        panel.byAddTo(view) { make in
            make.center.equalTo(self.view.safeAreaLayoutGuide)
            make.leading.greaterThanOrEqualTo(self.view.safeAreaLayoutGuide).offset(20)
            make.trailing.lessThanOrEqualTo(self.view.safeAreaLayoutGuide).inset(20)
            make.top.greaterThanOrEqualTo(self.view.safeAreaLayoutGuide).offset(12)
            make.bottom.lessThanOrEqualTo(self.view.safeAreaLayoutGuide).inset(12)
            make.width.equalTo(380).priority(.high)
        }
        let cancel = IMUI.button(IMStrings.text("cancel")) { [weak self] in
            self?.dismiss(animated: true)
        }
        let confirm = IMUI.button(IMStrings.text("continue"),
                                  primary: true) { [weak self] in
            guard let self else {
                return
            }
            self.dismiss(animated: true,
                         completion: self.didConfirm)
        }.byAccessibilityIdentifier("settings.recovery.continue")
        let actions = IMUI.stack(spacing: 8).byAxis(.horizontal)
            .byDistribution(.fillEqually)
            .byAddArrangedSubviews([cancel,
                                    confirm])
        actions.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(44)
        }
        let stack = IMUI.stack(spacing: 10).byAddArrangedSubviews([titleLabel,
                                                                   explanation,
                                                                   actions])
        explanation.snp.makeConstraints { make in
            make.height.equalTo(154).priority(.high)
        }
        stack.byAddTo(panel) { make in
            make.edges.equalToSuperview().inset(16)
        }
    }
}
