//
//  IMAuthUsernameSuggestions.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import UIKit
import SnapKit        // 自动布局约束
import FSPopoverView  // 锚定弹出视图
import JobsByUIKit    // UIKit 控件与配置封装
import JobsSwiftDSL   // 链式配置扩展

@MainActor
final class IMAuthUsernameSuggestions: UIView,
                                       @preconcurrency FSPopoverViewDataSource {

    var onSelect: ((String) -> Void)?
    private let rowHeight: CGFloat = 44
    private let arrowSize = CGSize(width: 16,
                                   height: 8)
    private var rowValues: [String] = []
    private var query = ""
    private var presentedAnchor = CGRect.null
    private var insets = UIEdgeInsets.zero
    private var popoverWidth: CGFloat = 0
    private var popoverHeight: CGFloat = 0
    private weak var popover: FSPopoverView?
    private lazy var surface = UIView.jobsMake { view in
        view.byBackgroundColor(IMAuthAppearance.input)
    }
    private lazy var rows = IMUI.stack(spacing: 0).byAlignment(.fill)
    private lazy var scroll = UIScrollView.jobsMake {
        $0.byAlwaysBounceVertical(false)
            .byShowsHorizontalScrollIndicator(false)
    }

    init() {
        super.init(frame: .zero)
        byAccessibilityIdentifier("auth.usernameSuggestions")
        scroll.byAddTo(self) {
            $0.edges.equalToSuperview()
        }
        rows.byAddTo(scroll) { make in
            make.edges.equalTo(self.scroll.contentLayoutGuide)
            make.width.equalTo(self.scroll.frameLayoutGuide)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    var minimumRoomBelowAnchor: CGFloat {
        return rowValues.isEmpty ? 0 : rowHeight + arrowSize.height + 8
    }

    func update(
        _ usernames: [String],
        matching rawQuery: String
    ) {
        let requested = IMUI.searchQuery(rawQuery)
        let items: [(String, NSAttributedString?)] = usernames.compactMap { name in
            if requested.isEmpty {
                return (name, nil)
            }
            guard let highlight = IMUI.highlight(name,
                                                 query: requested) else {
                return nil
            }
            return (name, highlight)
        }
        let names = items.map {
            $0.0
        }
        guard rowValues != names || query != requested else {
            return
        }
        rowValues = names
        query = requested
        rows.arrangedSubviews.forEach {
            $0.removeFromSuperview()
        }
        for (name, highlight) in items {
            rows.byAddArrangedSubview(makeRow(name,
                                              highlighted: highlight))
        }
        scroll.byContentOffsetBy(.zero)
    }

    func show(
        anchoredTo field: UIView,
        in host: UIView,
        keyboardEndFrame: CGRect
    ) {
        guard !rowValues.isEmpty,
              field.window != nil,
              let window = host.window else {
            dismiss()
            return
        }
        let anchor = field.convert(field.bounds,
                                   to: host)
        var availableInsets = host.safeAreaInsets
        if !keyboardEndFrame.isNull {
            let keyboard = window.screen.coordinateSpace.convert(keyboardEndFrame,
                                                                 to: host)
            if keyboard.intersects(host.bounds),
               keyboard.maxY >= host.bounds.midY,
               keyboard.maxX > anchor.minX,
               keyboard.minX < anchor.maxX {
                availableInsets.bottom = max(availableInsets.bottom,
                                             host.bounds.maxY - keyboard.minY)
            }
        }
        let availableHeight = host.bounds.maxY - availableInsets.bottom - anchor.maxY - arrowSize.height - 8
        let requestedHeight = min(4,
                                  CGFloat(rowValues.count)) * rowHeight
        guard anchor.width > 0,
              availableHeight >= rowHeight else {
            dismiss()
            return
        }
        let height = min(availableHeight,
                         requestedHeight)
        let layoutChanged = presentedAnchor != anchor || insets != availableInsets
        popoverWidth = anchor.width
        popoverHeight = height
        insets = availableInsets
        scroll.byScrollEnabled(CGFloat(rowValues.count) * rowHeight > height)
        if let popover,
           popover.containerView != nil,
           !layoutChanged {
            popover.reloadData()
            return
        }
        dismiss()
        presentedAnchor = anchor
        let presentation = FSPopoverView().byDataSource(self)
            .byAutosetsArrowDirection(false)
            .byArrowDirection(.up)
            .byArrowSize(arrowSize)
            .byShowsArrow(true)
            .byShowsDimBackground(false)
            .byPopoverCornerRadius(12)
        popover = presentation
        presentation.present(fromRect: anchor,
                             in: host,
                             displayIn: host,
                             animated: false)
    }

    func dismiss() {
        presentedAnchor = .null
        if let popover,
           popover.containerView != nil {
            popover.dismiss(animated: false)
        }
        popover = nil
    }

    func contains(_ gesture: UIGestureRecognizer) -> Bool {
        return popover?.containerView != nil && bounds.contains(gesture.location(in: self))
    }

    func backgroundView(for popoverView: FSPopoverView) -> UIView? {
        return surface
    }

    func contentView(for popoverView: FSPopoverView) -> UIView? {
        return self
    }

    func contentSize(for popoverView: FSPopoverView) -> CGSize {
        return CGSize(width: popoverWidth,
                      height: popoverHeight)
    }

    func containerSafeAreaInsets(for popoverView: FSPopoverView) -> UIEdgeInsets {
        return insets
    }

    func popoverViewShouldDismissOnTapOutside(_ popoverView: FSPopoverView) -> Bool {
        return false
    }

    private func makeRow(
        _ username: String,
        highlighted: NSAttributedString?
    ) -> UIButton {
        let title = NSMutableAttributedString(string: username,
                                              attributes: [
                                                  .font: IMAuthAppearance.font(14),
                                                  .foregroundColor: IMUI.foreground,
                                              ])
        if let highlighted {
            let range = NSRange(location: 0,
                                length: highlighted.length)
            highlighted.enumerateAttributes(in: range) { attributes, range, _ in
                title.addAttributes(attributes,
                                    range: range)
            }
        }
        let button = UIButton.sys().byConfiguration(UIButton.Configuration.plain().byContentInsets(
                NSDirectionalEdgeInsets(top: 0,
                                        leading: 12,
                                        bottom: 0,
                                        trailing: 12)))
            .byContentHorizontalAlignment(.leading)
            .byAccessibilityLabel(username)
            .byAccessibilityIdentifier("auth.usernameSuggestion." + username)
            .onTap { [weak self] _ in
                self?.onSelect?(username)
            }
        button.setAttributedTitle(title,
                                  for: .normal)
        button.snp.makeConstraints {
            $0.height.equalTo(self.rowHeight)
        }
        return button
    }
}
