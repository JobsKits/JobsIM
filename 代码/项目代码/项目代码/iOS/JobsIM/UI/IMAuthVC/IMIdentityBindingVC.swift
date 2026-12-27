//
//  IMIdentityBindingVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月26日，星期六.
//

import UIKit
import SnapKit
import JobsIMCore
import JobsByUIKit
import JobsSwiftDSL
import JobsSwiftBaseDefines

@MainActor
final class IMIdentityBindingVC: UIViewController,
                                 UIPopoverPresentationControllerDelegate {
    private weak var content: UIStackView?
    private var height: CGFloat = 300
    private var kinds: [IMProfileContactKind] = []
    private var service = IMProfileContactDetailsService()
    private lazy var help = UIButton.sys()
        .byImage("questionmark".sysImg(pointSize: 17))
        .byTintColor(.systemBlue)
        .byBackgroundColor(UIColor.systemBlue.withAlphaComponent(0.15))
        .byCornerRadius(16)
        .byAccessibilityLabel(IMStrings.text("bindHelp"))
        .byAddAction(for: .touchUpInside) { [weak self] _ in
            self?.explain()
        }

    static func channels(_ features: IMJSON) -> [IMProfileContactKind] {
        return IMProfileContactKind.allCases.filter {
            features[$0 == .email ? "email_otp" : "sms_otp"] == .bool(true)
        }
    }

    static func offer(
        in window: UIWindow?,
        features: IMJSON
    ) {
        let session = IMSession.shared
        let owner = session.user["id"].text
        let profile = session.profile
        // 注册预检已经核对过实例。登录交接时不再依赖第二次网络请求。
        let kinds = channels(features)
        guard !owner.isEmpty, !kinds.isEmpty, let window else {
            return
        }
        Task { @MainActor in
            // 登录门可能仍由导航控制器承载，等新首页接管原窗口再弹。
            for _ in 0..<40 {
                guard session.profile == profile, session.user["id"].text == owner else {
                    return
                }
                var anchor = window.rootViewController
                while let next = anchor?.presentedViewController {
                    anchor = next
                }
                if let presenter = anchor, !(presenter is IMAuthVC),
                   !((presenter as? UINavigationController)?.visibleViewController is IMAuthVC),
                   presenter.viewIfLoaded?.window === window, !presenter.isBeingDismissed,
                   presenter.transitionCoordinator == nil, !(presenter is UIAlertController) {
                    let alert = UIAlertController.make(title: IMStrings.text("bindSuccess"),
                                                       message: IMStrings.text("bindOffer"),
                                                       style: .alert)
                    alert.addAction(UIAlertAction.make(IMStrings.text("bindLater"), style: .cancel) {})
                    alert.addAction(UIAlertAction.make(IMStrings.text("bindContinue"), style: .default) { [weak presenter] in
                        guard session.profile == profile, session.user["id"].text == owner else {
                            return
                        }
                        let page = IMIdentityBindingVC()
                        page.kinds = kinds
                        let nav = UINavigationController(rootViewController: page)
                        nav.modalPresentationStyle = .pageSheet
                        presenter?.present(nav, animated: true)
                    })
                    IMUI.presentDialog(alert, on: presenter)
                    return
                }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = IMStrings.text("bindAccount")
        view.byBackgroundColor(IMUI.panel)
        navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .close,
                                                           primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })
        help.snp.makeConstraints { make in
            make.size.equalTo(32)
        }
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: help)
        let scroll = UIScrollView.jobsMake { scroll in
            scroll.byKeyboardDismissMode(.onDrag)
        }.byAddTo(view) { [unowned self] make in
            make.edges.equalTo(self.view.safeAreaLayoutGuide)
        }
        let form = IMUI.stack(spacing: 26).byAddTo(scroll) { make in
            make.edges.equalTo(scroll.contentLayoutGuide).inset(20)
            make.width.equalTo(scroll.frameLayoutGuide).offset(-40)
        }
        content = form
        for kind in kinds {
            let row = IMIdentityContactRow(kind: kind, service: service)
            form.byAddArrangedSubview(row)
        }
        navigationController?.sheetPresentationController?.detents = [
            .custom { [weak self] context in
                return min(context.maximumDetentValue, self?.height ?? 300)
            },
            .large()
        ]
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let next = max(300, ceil(content?.bounds.height ?? 0) + 118)
        if height != next {
            height = next
            navigationController?.sheetPresentationController?.animateChanges {
                self.navigationController?.sheetPresentationController?.invalidateDetents()
            }
        }
    }

    private func explain() {
        let text = UITextView.jobsMake { _ in }
        text.isEditable = false
        text.font = .preferredFont(forTextStyle: .body)
        text.textContainerInset = UIEdgeInsets(top: 14, left: 12, bottom: 14, right: 12)
        text.text = IMStrings.text("bindExplanation")
        let popover = UIViewController()
        popover.view = text
        popover.modalPresentationStyle = .popover
        let height = text.sizeThatFits(CGSize(width: 265, height: CGFloat.greatestFiniteMagnitude)).height
        popover.preferredContentSize = CGSize(width: 265, height: min(height, 280))
        popover.popoverPresentationController?.sourceView = help
        popover.popoverPresentationController?.sourceRect = help.bounds
        popover.popoverPresentationController?.permittedArrowDirections = .up
        popover.popoverPresentationController?.delegate = self
        present(popover, animated: true)
    }

    func adaptivePresentationStyle(for controller: UIPresentationController) -> UIModalPresentationStyle {
        return .none
    }
}
