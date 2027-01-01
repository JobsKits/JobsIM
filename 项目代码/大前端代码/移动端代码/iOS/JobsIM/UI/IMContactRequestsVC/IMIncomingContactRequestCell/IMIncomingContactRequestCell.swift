//
//  IMIncomingContactRequestCell.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月30日，星期一.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsMediaGrid         // 媒体网格与预览
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMIncomingContactRequestCell: UITableViewCell {

    private var readyThumbnails = Set<String>()
    private var toggle: (() -> Void)?
    private var decide: ((Bool) -> Void)?
    private(set) var media: [IMIncomingContactRequestMedia] = []
    private lazy var header = IMCollapsibleHeader.make(title: "",
                                                       identifier: "contact-request.toggle",
                                                       expanded: true,
                                                       color: IMUI.foreground,
                                                       leadingInset: 0) { [weak self] in
        self?.toggle?()
    }
    private lazy var summary = IMUI.label("",
                                          style: .subheadline,
                                          color: IMUI.secondary).byNumberOfLines(0)
    private lazy var message = IMUI.label("",
                                          style: .subheadline,
                                          color: IMUI.secondary).byNumberOfLines(0)
    private lazy var grid = JobsMediaGridView()
    private lazy var reject = IMUI.button(IMStrings.text("reject"),
                                          primary: true) { [weak self] in
        self?.decide?(false)
    }.byBackgroundColor(IMUI.destructiveFill)
    private lazy var accept = IMUI.button(IMStrings.text("accept"),
                                          primary: true) { [weak self] in
        self?.decide?(true)
    }
    private lazy var actions = UIView.jobsMake { _ in }
    private lazy var body = IMUI.stack(spacing: 7).byAddArrangedSubviews([header.button,
                                                                          summary,
                                                                          message,
                                                                          grid,
                                                                          actions])

    override init(
        style: UITableViewCell.CellStyle,
        reuseIdentifier: String?
    ) {
        super.init(style: style,
                   reuseIdentifier: reuseIdentifier)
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

    func configure(
        id: String,
        title: String,
        summary: String,
        message: String,
        expanded: Bool,
        media: [IMIncomingContactRequestMedia],
        thumbnail: (String) -> UIImage?,
        presenter: UIViewController,
        canPreview: @escaping () -> Bool,
        load: @escaping JobsMediaPreviewViewController.Loader,
        onPreviewVisibilityChange: ((Bool) -> Void)? = nil,
        toggle: @escaping () -> Void,
        decide: ((Bool) -> Void)?
    ) {
        self.toggle = toggle
        self.decide = decide
        self.media = expanded ? media : []
        byIMThemeBackground(normal: IMUI.panel,
                            selected: IMUI.selection)
            .byAccessibilityIdentifier("contact-request-" + id)
            .bySelectionStyle(.none)
        isAccessibilityElement = false
        header.button.byAccessibilityIdentifier("contact-request.toggle." + id)
        header.setTitle(title)
        header.setExpanded(expanded)
        self.summary.byText(summary)
            .byHidden(summary.isEmpty)
        self.message.byText(message)
            .byHidden(!expanded || message.isEmpty)
        reject.byAccessibilityIdentifier("contact-request.reject." + id)
        accept.byAccessibilityIdentifier("contact-request.accept." + id)
        actions.byHidden(!expanded || decide == nil)
        let prefix = "contact-request.media." + id
        let items = self.media.compactMap {
            IMContactRequestGridMedia.placeholder(id: $0.id,
                                                  isVideo: $0.isVideo,
                                                  isAnimated: $0.isGIF)
        }
        grid.byHidden(items.isEmpty)
            .byAccessibilityIdentifier(prefix)
            .byAccessibilityPrefix(prefix)
            .byPresenter(presenter)
            .byPreviewLoader(load)
            .byCanPreview(canPreview)
            .byOnPreviewVisibilityChange(onPreviewVisibilityChange)
            .byItems(items)
        readyThumbnails.removeAll()
        for attachment in self.media {
            setThumbnail(thumbnail(attachment.id),
                         for: attachment)
        }
    }

    func setDecisionEnabled(_ enabled: Bool) {
        reject.byEnabled(enabled)
        accept.byEnabled(enabled)
    }

    func setThumbnail(
        _ thumbnail: UIImage?,
        for media: IMIncomingContactRequestMedia
    ) {
        guard self.media.contains(where: {
            $0.id == media.id
        }),
              let id = UUID(uuidString: media.id) else {
            return
        }
        grid.setThumbnail(thumbnail,
                          for: id)
        if thumbnail == nil {
            readyThumbnails.remove(media.id)
        } else {
            readyThumbnails.insert(media.id)
        }
    }

    var missingThumbnails: [IMIncomingContactRequestMedia] {
        return media.filter {
            !readyThumbnails.contains($0.id)
        }
    }

}
