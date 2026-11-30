//
//  IMChatRecallConfirmationVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月29日，星期日.
//

import JobsByUIKit
import JobsSwiftBaseDefines
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
final class IMChatRecallConfirmationVC: UIViewController {
    private let prompt: String
    private let remainingSeconds: () -> Int?
    private let onRecall: () -> Void
    private var countdown: Task<Void, Never>?
    private lazy var countdownText = IMUI.label("", style: .subheadline, color: IMUI.secondary)
        .byTextAlignment(.center)
        .byAccessibilityIdentifier("chat.recallCountdown")
    private lazy var recall = IMUI.button(IMStrings.text("recallMessage"), primary: true) { [weak self] in
        guard let self, self.updateCountdown() else {
            return
        }
        self.dismiss(animated: true, completion: self.onRecall)
    }
    .byBackgroundColor(UIColor.make(light: 0xB42332, dark: 0xAD2939))
    .byAccessibilityIdentifier("chat.confirmRecall")

    init(prompt: String, remainingSeconds: @escaping () -> Int?, onRecall: @escaping () -> Void) {
        self.prompt = prompt
        self.remainingSeconds = remainingSeconds
        self.onRecall = onRecall
        super.init(nibName: nil, bundle: nil)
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
            $0.byBackgroundColor(IMUI.panel).byCornerRadius(22)
        }.byAddTo(view) { make in
            make.center.equalTo(self.view.safeAreaLayoutGuide)
            make.leading.greaterThanOrEqualTo(self.view.safeAreaLayoutGuide).offset(20)
            make.trailing.lessThanOrEqualTo(self.view.safeAreaLayoutGuide).inset(20)
            make.top.greaterThanOrEqualTo(self.view.safeAreaLayoutGuide).offset(12)
            make.bottom.lessThanOrEqualTo(self.view.safeAreaLayoutGuide).inset(12)
            make.width.equalTo(340).priority(.high)
        }
        let question = IMUI.label(prompt, style: .headline)
            .byTextAlignment(.center)
        let cancel = IMUI.button(IMStrings.text("cancel")) { [weak self] in
            self?.dismiss(animated: true)
        }.byBackgroundColor(IMUI.selection)
        for button in [cancel, recall] {
            button.snp.makeConstraints { make in
                make.height.greaterThanOrEqualTo(44)
            }
        }
        let actions = IMUI.stack(spacing: 8)
            .byAxis(traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal)
            .byDistribution(.fillEqually)
            .byAddArrangedSubviews([cancel, recall])
        IMUI.stack(spacing: 12)
            .byAddArrangedSubviews([question, countdownText, actions])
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
        guard let seconds = remainingSeconds() else {
            countdownText.byText(IMStrings.text("recallWindowExpired"))
            recall.byEnabled(false).byAlpha(0.5)
            return false
        }
        let clock = String(format: "%d:%02d", seconds / 60, seconds % 60)
        let text = String(format: IMStrings.text("recallTimeRemaining"), clock)
        if countdownText.text != text {
            countdownText.byText(text)
        }
        return true
    }
}
