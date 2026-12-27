//
//  IMRemoveSavedAccountConfirmationVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月29日，星期日.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMRemoveSavedAccountConfirmationVC: UIViewController {

    private let accountName: String
    private let remove: () -> Void
    private let avatar: UIImage?
    private lazy var avatarView = UIImageView.jobsMake {
        $0.byImage(avatar ?? UIImage.makeTabAvatar(UIImage.make(named: "Logo"),
                                                   pointSize: 64))
            .byContentMode(.scaleAspectFit)
            .byAccessibilityIdentifier("accountSwitch.removalAvatar")
    }

    init(
        accountName: String,
        avatar: UIImage?,
        remove: @escaping () -> Void
    ) {
        self.accountName = accountName
        self.avatar = avatar
        self.remove = remove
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
            .byAccessibilityIdentifier("accountSwitch.removalConfirmation")
        view.accessibilityViewIsModal = true

        let panel = UIView.jobsMake {
            $0.byBackgroundColor(IMUI.panel)
                .byCornerRadius(22)
        }
            .byAddTo(view) { make in
                make.center.equalTo(self.view.safeAreaLayoutGuide)
                make.leading.greaterThanOrEqualTo(self.view.safeAreaLayoutGuide).offset(20)
                make.trailing.lessThanOrEqualTo(self.view.safeAreaLayoutGuide).inset(20)
                make.top.greaterThanOrEqualTo(self.view.safeAreaLayoutGuide).offset(12)
                make.bottom.lessThanOrEqualTo(self.view.safeAreaLayoutGuide).inset(12)
                make.width.equalTo(340).priority(.high)
            }
        let question = IMUI.label(String(format: IMStrings.text("removeSavedAccountConfirm"),
                                         accountName),
                                  style: .headline).byTextAlignment(.center)
            .byNumberOfLines(0)
            .byAccessibilityIdentifier("accountSwitch.removalQuestion")
        let cancel = IMUI.button(IMStrings.text("cancel")) { [weak self] in
            self?.dismiss(animated: true)
        }.byBackgroundColor(IMUI.selection)
            .byAccessibilityIdentifier("accountSwitch.cancelRemoval")
        let confirm = IMUI.button(IMStrings.text("deleteAction"),
                                  primary: true) { [weak self] in
            guard let self else {
                return
            }
            self.dismiss(animated: true,
                         completion: self.remove)
        }.byBackgroundColor(IMUI.destructiveFill)
            .byTitleColor(JobsCor.white,
                          for: .normal)
            .byAccessibilityIdentifier("accountSwitch.confirmRemoval")
        for button in [cancel,
                       confirm] {
            button.snp.makeConstraints { make in
                make.height.greaterThanOrEqualTo(44)
            }
        }
        let actions = IMUI.stack(spacing: 8)
            .byAxis(traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal)
            .byDistribution(.fillEqually)
            .byAddArrangedSubviews([cancel,
                                    confirm])
        let content = IMUI.stack(spacing: 12)
            .byAlignment(.center)
            .byAddArrangedSubviews([avatarView,
                                    question,
                                    actions])
            .byAddTo(panel) { make in
                make.edges.equalToSuperview().inset(16)
            }
        avatarView.snp.makeConstraints { make in
            make.size.equalTo(64)
        }
        question.snp.makeConstraints { make in
            make.width.equalTo(content)
        }
        actions.snp.makeConstraints { make in
            make.width.equalTo(content)
        }
    }

    override func accessibilityPerformEscape() -> Bool {
        dismiss(animated: true)
        return true
    }
}
