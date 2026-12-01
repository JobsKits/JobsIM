//
//  IMIncomingContactRequestCell.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月30日，星期一.
//

import UIKit

import JobsByUIKit
import JobsSwiftBaseDefines
import JobsSwiftDSL
import SnapKit

@MainActor
final class IMIncomingContactRequestCell: UITableViewCell {
    private static let columns = 3

    private var rows: [UIStackView] = []
    private var images: [String: UIImageView] = [:]
    private var readyThumbnails = Set<String>()
    private var toggle: (() -> Void)?
    private var decide: ((Bool) -> Void)?
    private(set) var media: [IMIncomingContactRequestMedia] = []
    private lazy var header = IMCollapsibleHeader.make(title: "", identifier: "contact-request.toggle", expanded: true,
                                                       color: IMUI.foreground, leadingInset: 0) { [weak self] in
        self?.toggle?()
    }
    private lazy var summary = IMUI.label("", style: .subheadline, color: IMUI.secondary).byNumberOfLines(0)
    private lazy var message = IMUI.label("", style: .subheadline, color: IMUI.secondary).byNumberOfLines(0)
    private lazy var grid = IMUI.stack(spacing: 6)
    private lazy var reject = IMUI.button(IMStrings.text("reject"), primary: true) { [weak self] in
        self?.decide?(false)
    }.byBackgroundColor(UIColor.make(light: 0xB42332, dark: 0xAD2939))
    private lazy var accept = IMUI.button(IMStrings.text("accept"), primary: true) { [weak self] in
        self?.decide?(true)
    }
    private lazy var actions = UIView.jobsMake { _ in }
    private lazy var body = IMUI.stack(spacing: 7).byAddArrangedSubviews([header.button, summary, message, grid, actions])

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        body.byAddTo(contentView) { make in
            make.edges.equalTo(self.contentView.layoutMarginsGuide)
        }
        header.button.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(44)
        }
        actions.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(44).priority(999)
        }
        reject.byAddTo(actions) { make in
            make.left.top.bottom.equalToSuperview()
        }
        accept.byAddTo(actions) { [unowned self] make in
            make.right.top.bottom.equalToSuperview()
            make.left.equalTo(self.reject.snp.right).offset(10)
            make.width.equalTo(self.reject.snp.width)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    func configure(id: String, title: String, summary: String, message: String, expanded: Bool,
                   media: [IMIncomingContactRequestMedia], thumbnail: (String) -> UIImage?,
                   toggle: @escaping () -> Void, decide: ((Bool) -> Void)?, open: @escaping (Int) -> Void) {
        self.toggle = toggle
        self.decide = decide
        self.media = expanded ? media : []
        byIMThemeBackground(normal: IMUI.panel, selected: IMUI.selection)
            .byAccessibilityIdentifier("contact-request-" + id)
            .bySelectionStyle(.none)
        isAccessibilityElement = false
        header.button.byAccessibilityIdentifier("contact-request.toggle." + id)
        header.setTitle(title)
        header.setExpanded(expanded)
        self.summary.byText(summary).byHidden(summary.isEmpty)
        self.message.byText(message).byHidden(!expanded || message.isEmpty)
        reject.byAccessibilityIdentifier("contact-request.reject." + id)
        accept.byAccessibilityIdentifier("contact-request.accept." + id)
        actions.byHidden(!expanded || decide == nil)
        grid.byHidden(self.media.isEmpty).byAccessibilityIdentifier("contact-request.media." + id)
        rows.forEach { $0.removeFromSuperview() }
        rows.removeAll()
        images.removeAll()
        readyThumbnails.removeAll()
        for start in stride(from: 0, to: self.media.count, by: Self.columns) {
            let row = IMUI.stack(spacing: 6).byAxis(.horizontal).byDistribution(.fillEqually)
            rows.append(row)
            grid.byAddArrangedSubview(row)
            let end = min(start + Self.columns, self.media.count)
            for index in start..<end {
                let item = self.media[index]
                let button = makeTile(for: item, requestID: id, index: index, open: open)
                row.byAddArrangedSubview(button)
                button.snp.makeConstraints { make in
                    make.height.equalTo(button.snp.width)
                }
                setThumbnail(thumbnail(item.id), for: item)
            }
            for _ in (end - start)..<Self.columns {
                let spacer = UIView.jobsMake { _ in }
                row.byAddArrangedSubview(spacer)
            }
        }
    }

    func setDecisionEnabled(_ enabled: Bool) {
        reject.byEnabled(enabled)
        accept.byEnabled(enabled)
    }

    func setThumbnail(_ thumbnail: UIImage?, for media: IMIncomingContactRequestMedia) {
        guard let image = images[media.id] else {
            return
        }
        image.byImage(thumbnail ?? UIImage.make(symbol: media.isVideo ? "video" : "photo"))
            .byContentMode(thumbnail == nil ? .center : .scaleAspectFill)
        if thumbnail == nil {
            readyThumbnails.remove(media.id)
        } else {
            readyThumbnails.insert(media.id)
        }
    }

    var missingThumbnails: [IMIncomingContactRequestMedia] {
        return media.filter { !readyThumbnails.contains($0.id) }
    }

    private func makeTile(for media: IMIncomingContactRequestMedia, requestID: String, index: Int,
                          open: @escaping (Int) -> Void) -> UIButton {
        let button = UIButton.sys()
            .byBackgroundColor(IMUI.selection)
            .byConfiguration { configuration in
                configuration.byCornerStyle(.fixed)
                    .byBackground(configuration.background.byCornerRadius(0))
            }
            .byClipsToBounds(true)
            .byAccessibilityIdentifier("contact-request.media.\(requestID).\(index)")
            .byAccessibilityLabel(IMStrings.text("contactVerificationPreview") + " \(index + 1)")
            .onTap { _ in open(index) }
        let image = UIImageView.jobsMake { view in
            view.byTintColor(IMUI.secondary).byUserInteractionEnabled(false)
        }
        images[media.id] = image
        image.byAddTo(button) { make in make.edges.equalToSuperview() }
        if media.isVideo || media.isGIF {
            let symbol = media.isVideo ? "play.circle.fill" : "play.rectangle.fill"
            UIImageView.jobsMake { icon in
                icon.byImage(UIImage.make(symbol: symbol))
                    .byTintColor(JobsCor.white)
                    .byBackgroundColor(JobsCor.black.withAlphaComponent(0.58))
                    .byUserInteractionEnabled(false)
            }.byAddTo(button) { make in
                make.trailing.bottom.equalToSuperview().inset(5)
                make.size.equalTo(18)
            }
        }
        return button
    }
}
