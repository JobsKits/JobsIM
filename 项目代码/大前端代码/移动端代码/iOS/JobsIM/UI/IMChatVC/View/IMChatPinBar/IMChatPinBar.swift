//
//  IMChatPinBar.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import UIKit
import SnapKit       // 自动布局约束
import JobsIMCore    // 即时通讯基础模型与协议
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMChatPinBar: UIView {

    private lazy var scroll = UIScrollView().byShowsVerticalScrollIndicator(false)
        .byPagingEnabled(true)
    private lazy var pages = UIStackView.jobsMake { stack in
        stack.byAxis(.vertical)
    }
    private var items: [IMJSON] = []
    private var unpinIDs = Set<String>()

    private var locate: ((IMJSON) -> Void)?
    private var chooseUnpin: ((IMJSON, UIView) -> Void)?

    @discardableResult
    func byLocate(_ action: @escaping (IMJSON) -> Void) -> Self {
        locate = action
        return self
    }

    @discardableResult
    func byChooseUnpin(_ action: @escaping (IMJSON, UIView) -> Void) -> Self {
        chooseUnpin = action
        return self
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        byBackgroundColor(IMUI.panel)
            .byCornerRadius(12)
            .byClipsToBounds(true)
            .byHidden(true)
        scroll.byAddTo(self) { make in
            make.edges.equalToSuperview()
        }
        pages.byAddTo(scroll) { make in
            make.edges.equalTo(self.scroll.contentLayoutGuide.snp.edges)
            make.width.equalTo(self.scroll.frameLayoutGuide.snp.width)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    func display(
        _ messages: [IMJSON],
        unpinIDs: Set<String>
    ) {
        let samePages = messages.count == items.count && zip(messages,
                                                             items).allSatisfy { pair in
                                                                 pair.0["id"] == pair.1["id"] && Self.preview(pair.0) == Self.preview(pair.1)
                                                             }
        if samePages && unpinIDs == self.unpinIDs {
            items = messages
            return
        }
        let previousPage = Self.pageIndex(offset: scroll.contentOffset.y,
                                          pageHeight: scroll.bounds.height,
                                          count: items.count)
        let previousID = items.indices.contains(previousPage) ? items[previousPage]["id"] : .null
        items = messages
        self.unpinIDs = unpinIDs
        for page in pages.arrangedSubviews {
            page.removeFromSuperview()
        }
        for (index, message) in items.enumerated() {
            addPage(message,
                    index: index)
        }
        byHidden(items.isEmpty)
        scroll.isScrollEnabled = items.count > 1
        byLayoutIfNeeded()
        let target = items.firstIndex {
            $0["id"] == previousID
        } ?? min(previousPage,
                 max(0,
                     items.count - 1))
        scroll.setContentOffset(CGPoint(x: 0,
                                        y: CGFloat(target) * scroll.bounds.height),
                                animated: false)
    }

    static func pageIndex(
        offset: CGFloat,
        pageHeight: CGFloat,
        count: Int
    ) -> Int {
        guard pageHeight > 0,
              count > 1 else {
            return 0
        }
        return min(max(0,
                       Int((offset / pageHeight).rounded())),
                   count - 1)
    }

    private func addPage(
        _ message: IMJSON,
        index: Int
    ) {
        let page = UIView.jobsMake { _ in }
        pages.byAddArrangedSubview(page)
        page.snp.makeConstraints { make in
            make.height.equalTo(scroll.frameLayoutGuide.snp.height)
        }
        let position = items.count == 1 ? "" : " \(index + 1)/\(items.count)"
        let caption = IMStrings.text("pin") + position
        let preview = Self.preview(message)
        let id = message["id"]
        let title = IMUI.label(caption,
                               style: .caption1,
                               color: IMUI.green).byNumberOfLines(1)
        let detail = IMUI.label(preview,
                                style: .subheadline).byNumberOfLines(1)
        let canUnpin = unpinIDs.contains(message["id"].text)
        let text = IMUI.stack(spacing: 3)
            .byAddArrangedSubviews([title,
                                    detail])
            .byAddTo(page) { make in
                make.leading.equalToSuperview().inset(14)
                make.trailing.equalToSuperview().inset(canUnpin ? 52 : 14)
                make.centerY.equalToSuperview()
            }
        let indicators = IMUI.stack(spacing: min(3,
                                                 18 / CGFloat(max(1,
                                                                  items.count))))
            .byDistribution(.fillEqually)
            .byAddTo(page) { make in
                make.leading.equalToSuperview().inset(6)
                make.top.bottom.equalToSuperview().inset(9)
                make.width.equalTo(3)
            }
        for segment in items.indices {
            let mark = UIView.jobsMake { view in
                view.byBackgroundColor(segment == index ? IMUI.green : IMUI.green.withAlphaComponent(0.36))
                    .byCornerRadius(1.5)
            }
            indicators.byAddArrangedSubview(mark)
        }
        UIButton.sys().byAccessibilityLabel(caption + ", " + preview)
            .byAccessibilityIdentifier("chat.pin." + message["id"].text)
            .onTap { [weak self] _ in
                guard let self,
                      let current = self.items.first(where: {
                          $0["id"] == id
                      }) else {
                    return
                }
                self.locate?(current)
            }
            .byAddTo(page) { make in
                make.top.bottom.leading.equalToSuperview()
                make.trailing.equalTo(text)
            }
        if canUnpin {
            let button = UIButton.sys().byImage("xmark".sysImg(pointSize: 15))
                .byTintColor(IMUI.secondary)
                .byAccessibilityLabel(IMStrings.text("unpinMessage"))
                .byAccessibilityIdentifier("chat.unpin")
                .onTap { [weak self] button in
                    guard let self,
                          let current = self.items.first(where: {
                              $0["id"] == id
                          }) else {
                        return
                    }
                    self.chooseUnpin?(current,
                                      button)
                }
            button.byAddTo(page) { make in
                make.trailing.equalToSuperview().inset(4)
                make.centerY.equalToSuperview()
                make.width.height.equalTo(44)
            }
        }
    }

    static func preview(_ message: IMJSON) -> String {
        if message["deleted"] == .bool(true) || message["contentUnavailable"] == .bool(true)
            || message["forwardUnavailable"] == .bool(true) {
            return IMStrings.text("contentUnavailable")
        }
        if message["type"].text == "audio" {
            return IMStrings.text("audio")
        }
        let value = message.firstText("text",
                                      "name")
        return value.isEmpty ? IMStrings.text("attachment") : value
    }
}
