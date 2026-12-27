//
//  IMAvatarDownloadIndicator.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import UIKit
import SnapKit       // 自动布局约束
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMAvatarDownloadIndicator: UIView {

    private let title = IMStrings.text("avatarHistoryDownloading")
    private lazy var label = IMUI.label(title,
                                        style: .subheadline,
                                        color: .white)
        .byTextAlignment(.center)
        .byNumberOfLines(0)
    private lazy var progressBar = UIProgressView.jobsMake {
        $0.byProgressTintColor(.white)
            .byTrackTintColor(UIColor.white.withAlphaComponent(0.3))
    }
    private lazy var spinner = UIActivityIndicatorView.jobsMake {
        $0.byColor(.white)
    }
    private lazy var stack = IMUI.stack(spacing: 8)
        .byAddArrangedSubviews([label,
                                progressBar,
                                spinner])

    override init(frame: CGRect) {
        super.init(frame: frame)
        byBackgroundColor(UIColor.black.withAlphaComponent(0.85))
            .byCornerRadius(12)
            .byUserInteractionEnabled(false)
            .byAccessibilityIdentifier("avatar.history.download")
        isAccessibilityElement = true
        accessibilityTraits = [.updatesFrequently]
        accessibilityLabel = title
        stack.accessibilityElementsHidden = true
        stack.byAddTo(self) { make in
            make.top.bottom.equalToSuperview().inset(12)
            make.leading.trailing.equalToSuperview().inset(16)
            make.width.greaterThanOrEqualTo(108).priority(999)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    func show(_ progress: Double?) {
        byHidden(false)
        if let progress,
           progress.isFinite {
            let fraction = max(0,
                               min(1,
                                   progress))
            let percentage = fraction.formatted(.percent.precision(.fractionLength(0))
                .locale(Locale(identifier: IMStrings.effectiveLanguage)))
            label.byText(title + " " + percentage)
            accessibilityValue = percentage
            progressBar.byHidden(false)
                .byProgress(Float(fraction))
            spinner.stopAnimating()
            spinner.byHidden(true)
        } else {
            label.byText(title)
            accessibilityValue = nil
            progressBar.byHidden(true)
            spinner.byHidden(false)
            spinner.startAnimating()
        }
    }

    func hide() {
        spinner.stopAnimating()
        byHidden(true)
    }
}
