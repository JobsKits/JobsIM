//
//  IMChatRecallConfirmationVC.swift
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
final class IMChatRecallConfirmationVC: UIViewController {

    private let prompt: String
    private let remainingSeconds: () -> Int?
    private let onRecall: () -> Void
    private var countdown: Task<Void, Never>?
    private lazy var recall = IMUI.button("") { [weak self] in
        guard let self,
              self.updateCountdown() else {
            return
        }
        self.dismiss(animated: true,
                     completion: self.onRecall)
    }.byTitleColor(JobsCor.white)
        .byTitleColor(IMUI.secondary,
                      for: .disabled)
        .byBackgroundColor(IMUI.destructiveFill)
        .byBackgroundColor(IMUI.selection,
                           for: .disabled)
        .byNumberOfLines(0)
        .byAccessibilityIdentifier("chat.confirmRecall")

    init(
        prompt: String,
        remainingSeconds: @escaping () -> Int?,
        onRecall: @escaping () -> Void
    ) {
        self.prompt = prompt
        self.remainingSeconds = remainingSeconds
        self.onRecall = onRecall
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
            .byAccessibilityIdentifier("chat.recallConfirmation")
        view.accessibilityViewIsModal = true
        let panel = UIView.jobsMake {
            $0.byBackgroundColor(IMUI.panel)
                .byCornerRadius(22)
                .byClipsToBounds(true)
        }
            .byAddTo(view) { make in
                make.centerX.equalTo(self.view.safeAreaLayoutGuide)
                make.leading.greaterThanOrEqualTo(self.view.safeAreaLayoutGuide).offset(8)
                make.trailing.lessThanOrEqualTo(self.view.safeAreaLayoutGuide).inset(8)
                make.top.greaterThanOrEqualTo(self.view.safeAreaLayoutGuide).offset(12)
                make.bottom.equalTo(self.view.safeAreaLayoutGuide).inset(8)
                make.width.equalTo(self.view.safeAreaLayoutGuide).offset(-16).priority(.high)
                make.width.lessThanOrEqualTo(560)
            }
        let question = IMUI.label(prompt,
                                  style: .headline)
            .byTextAlignment(.center)
        let cancel = IMUI.button(IMStrings.text("cancel")) { [weak self] in
            self?.dismiss(animated: true)
        }.byTitleColor(IMUI.foreground)
            .byBackgroundColor(JobsCor.clear)
            .byAccessibilityIdentifier("chat.cancelRecall")
        for button in [cancel,
                       recall] {
            button.snp.makeConstraints { make in
                make.height.greaterThanOrEqualTo(48)
            }
        }
        let actions = IMUI.stack(spacing: 6).byAddArrangedSubviews([recall,
                                                                    cancel])
        IMUI.stack(spacing: 12)
            .byAddArrangedSubviews([question,
                                    actions])
            .byAddTo(panel) { make in
                make.edges.equalToSuperview().inset(16)
            }
        _ = updateCountdown()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        countdown?.cancel()
        countdown = Task { [weak self] in
            while self?.updateCountdown() == true {
                do {
                    try await Task.sleep(for: .milliseconds(250))
                } catch {
                    return
                }
            }
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        countdown?.cancel()
        countdown = nil
    }

    override func accessibilityPerformEscape() -> Bool {
        dismiss(animated: true)
        return true
    }

    private func updateCountdown() -> Bool {
        let seconds = max(0,
                          remainingSeconds() ?? 0)
        let clock = String(format: "%d:%02d",
                           seconds / 60,
                           seconds % 60)
        let title = IMStrings.text("recallMessage") + " · " + clock
        if recall.currentTitle != title {
            recall.byTitle(title)
        }
        let enabled = seconds > 0
        if recall.isEnabled != enabled {
            recall.byEnabled(enabled)
            if let configuration = recall.configuration {
                let updated = configuration.byBackgroundPatch { background in
                    background.backgroundColor = enabled ? IMUI.destructiveFill : IMUI.selection
                }
                    .byBaseForegroundColor(enabled ? JobsCor.white : IMUI.secondary)
                recall.byConfiguration(updated)
            }
        }
        return enabled
    }
}
