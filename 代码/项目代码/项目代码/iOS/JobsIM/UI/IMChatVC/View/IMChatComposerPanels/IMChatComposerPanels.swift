//
//  IMChatComposerPanels.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMChatComposerPanels: UIView {

    enum Kind { case emoji, tools }

    struct Tool: Equatable {

        let id: String
        let title: String
        let icon: String
    }

    private var onEmoji: ((String) -> Void)?
    private var onTool: ((String) -> Void)?

    private static let toolColumns = 4
    private static let toolsPerPage = 8
    private static let recentLimit = 40
    private static let allEmoji = loadEmoji()
    private let namespace: IMNamespace
    private let emojiCollection = "composer-emoji"
    private var recentEmoji: [String] = []
    private var preparedTools: [Tool] = []
    private var toolPageWidth: CGFloat = 0
    private lazy var emojiControls = IMUI.stack(spacing: 6)
        .byAccessibilityIdentifier("chat.composer.emojiPanel")
    private lazy var emojiCategories = UISegmentedControl.make([IMStrings.text("composerEmojiRecent"),
                                                                IMStrings.text("composerEmojiAll"),])
        .byAccessibilityIdentifier("chat.composer.emojiCategories")
        .byAddAction(for: .valueChanged) { [weak self] _ in
            self?.selectEmojiCategory()
        }
    private lazy var recentEmojiGrid = makeEmojiGrid()
    private lazy var allEmojiGrid = makeEmojiGrid()
    private let emojiCell = UICollectionView.CellRegistration<UICollectionViewListCell, String> { cell, _, emoji in
        var content = UIListContentConfiguration.cell()
        content.text = emoji
        content.textProperties.alignment = .center
        content.textProperties.font = .systemFont(ofSize: 27)
        content.directionalLayoutMargins = .zero
        cell.contentConfiguration = content
        cell.backgroundConfiguration = .clear()
        cell.byAccessibilityIdentifier("chat.composer.emoji." + emoji)
        cell.isAccessibilityElement = true
        cell.accessibilityLabel = emoji
        cell.accessibilityTraits = .button
    }
    private lazy var toolsShelf = IMUI.stack(spacing: 0)
        .byAccessibilityIdentifier("chat.composer.toolPanel")
    private lazy var toolScroll = UIScrollView().byPagingEnabled(true)
        .byDelegate(self)
        .byShowsHorizontalScrollIndicator(false)
        .byAccessibilityIdentifier("chat.composer.toolPages")
        .byContentInsetAdjustmentBehavior(.never)
    private lazy var toolPages = UIStackView.jobsMake { stack in
        stack.byAxis(.horizontal)
            .byDistribution(.fillEqually)
    }
    private lazy var pageIndicator = UIPageControl().byPageIndicatorTintColor(IMUI.secondary.withAlphaComponent(0.55))
        .byCurrentPageIndicatorTintColor(IMUI.green)
        .byAccessibilityIdentifier("chat.composer.toolPage")
        .byHidesForSinglePage(true)
        .byAllowsContinuousInteraction(false)
        .byAddAction(for: .valueChanged) { [weak self] _ in
            self?.selectToolPage()
        }

    private init(namespace: IMNamespace) {
        self.namespace = namespace
        super.init(frame: .zero)
        byBackgroundColor(IMUI.background)
        assembleEmoji()
        assembleTools()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    static func make(namespace: IMNamespace) -> IMChatComposerPanels {
        return IMChatComposerPanels(namespace: namespace)
    }

    @discardableResult
    func byOnEmoji(_ action: @escaping (String) -> Void) -> Self {
        onEmoji = action
        return self
    }

    @discardableResult
    func byOnTool(_ action: @escaping (String) -> Void) -> Self {
        onTool = action
        return self
    }

    func show(_ kind: Kind) {
        if kind == .emoji {
            emojiControls.byHidden(false)
            toolsShelf.byHidden(true)
            updateRecentEmoji(savedRecentEmoji())
            emojiCategories.selectedSegmentIndex = recentEmoji.isEmpty ? 1 : 0
            selectEmojiCategory()
        } else if toolsShelf.isHidden {
            emojiControls.byHidden(true)
            toolsShelf.byHidden(false)
            resetToolPage()
        }
    }

    func resetToolPage() {
        toolScroll.setContentOffset(.zero,
                                    animated: false)
        pageIndicator.byCurrentPage(0)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        for grid in [recentEmojiGrid,
                     allEmojiGrid] {
            let width = grid.bounds.width
            if width >= 44,
               let layout = grid.collectionViewLayout as? UICollectionViewFlowLayout {
                let columns = min(12,
                                  Int(width / 44))
                let cellSize = CGSize(width: floor(width / CGFloat(columns)),
                                      height: 44)
                if layout.itemSize != cellSize {
                    layout.itemSize = cellSize
                }
            }
        }
        if toolScroll.bounds.width != toolPageWidth {
            toolPageWidth = toolScroll.bounds.width
            scrollToToolPage(animated: false)
        }
    }

    private func assembleEmoji() {
        let grids = UIView.jobsMake { _ in }
        for grid in [recentEmojiGrid,
                     allEmojiGrid] {
            grid.byAddTo(grids) { make in
                make.edges.equalToSuperview()
            }
        }
        emojiControls.byAddArrangedSubviews([emojiCategories,
                                             grids])
            .byAddTo(self) { make in
                make.leading.trailing.equalToSuperview().inset(10)
                make.top.bottom.equalToSuperview().inset(8)
            }
            .byHidden(true)
    }

    private func makeEmojiGrid() -> UICollectionView {
        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 0
        layout.minimumLineSpacing = 0
        let grid = UICollectionView(frame: .zero,
                                    collectionViewLayout: layout)
        grid.contentInsetAdjustmentBehavior = .never
        return grid.byDataSource(self)
            .byDelegate(self)
            .byHidden(true)
            .byBackgroundColor(JobsCor.clear)
            .byAccessibilityIdentifier("chat.composer.emojiGrid")
    }

    private func assembleTools() {
        toolsShelf.byAddArrangedSubviews([toolScroll,
                                          pageIndicator])
            .byAddTo(self) { make in
                make.edges.equalToSuperview()
            }
        pageIndicator.snp.makeConstraints { make in
            make.height.equalTo(25).priority(999)
        }
        toolPages.byAddTo(toolScroll) { [unowned self] make in
            make.edges.equalTo(self.toolScroll.contentLayoutGuide)
            make.height.equalTo(self.toolScroll.frameLayoutGuide)
        }
    }

    private func selectEmojiCategory() {
        guard !emojiControls.isHidden,
              emojiCategories.selectedSegmentIndex != UISegmentedControl.noSegment else {
            return
        }
        let showsRecent = emojiCategories.selectedSegmentIndex == 0
        recentEmojiGrid.byHidden(!showsRecent)
        allEmojiGrid.byHidden(showsRecent)
        let visibleGrid = showsRecent ? recentEmojiGrid : allEmojiGrid
        visibleGrid.setContentOffset(.zero,
                                     animated: false)
    }

    private func rememberEmoji(_ emoji: String) {
        let updated = Array(([emoji] + savedRecentEmoji().filter {
            $0 != emoji
        }).prefix(Self.recentLimit))
        let record: IMJSON = .object([
            "id": .string("recent"),
            "items": .array(updated.map(IMJSON.string)),
        ])
        try? IMSession.shared.store.save([record],
                                         collection: emojiCollection,
                                         namespace: namespace)
        updateRecentEmoji(updated)
    }

    private func updateRecentEmoji(_ updated: [String]) {
        guard updated != recentEmoji else {
            return
        }
        recentEmoji = updated
        recentEmojiGrid.reloadData()
    }

    private func savedRecentEmoji() -> [String] {
        let records = try? IMSession.shared.store.list(emojiCollection,
                                                       namespace: namespace)
        return records?.first?["items"].list.map(\.text) ?? []
    }

    private static func loadEmoji() -> [String] {
        guard let source = Bundle.main.url(forResource: "ComposerEmoji",
                                           withExtension: "txt"),
              let entries = try? String(contentsOf: source,
                                        encoding: .utf8)
        else {
            return ["😀",
                    "😄",
                    "😂",
                    "🙂",
                    "😊",
                    "🥰",
                    "😉",
                    "👍",
                    "❤️",
                    "🎉"]
        }
        return entries.split(whereSeparator: \.isNewline)
            .filter {
                $0 != "#" && !$0.hasPrefix("# ")
            }
            .map(String.init)
    }

    func prepareTools(_ tools: [Tool]) {
        guard preparedTools != tools else {
            return
        }
        preparedTools = tools
        for page in toolPages.arrangedSubviews {
            page.removeFromSuperview()
        }
        for start in stride(from: 0,
                            to: tools.count,
                            by: Self.toolsPerPage) {
            let end = min(start + Self.toolsPerPage,
                          tools.count)
            let page = makeToolPage(Array(tools[start..<end]))
            toolPages.byAddArrangedSubview(page)
            page.snp.makeConstraints { make in
                make.width.equalTo(toolScroll.frameLayoutGuide)
            }
        }
        pageIndicator.byNumberOfPages(toolPages.arrangedSubviews.count)
        resetToolPage()
    }

    private func makeToolPage(_ entries: [Tool]) -> UIView {
        let views = entries.map(makeToolButton) + (entries.count..<Self.toolsPerPage).map { _ in
            UIView.jobsMake { _ in }
        }
        let rows = stride(from: 0,
                          to: views.count,
                          by: Self.toolColumns).map { start in
                              UIStackView.jobsMake { row in
                                  row.byAxis(.horizontal)
                                      .byDistribution(.fillEqually)
                                      .byAddArrangedSubviews(Array(views[start..<(start + Self.toolColumns)]))
                              }
                          }
        return IMUI.stack(spacing: 0)
            .byDistribution(.fillEqually)
            .byAddArrangedSubviews(rows)
    }

    private func makeToolButton(_ tool: Tool) -> UIView {
        let button = IMUI.button("") { [weak self] in
            self?.onTool?(tool.id)
        }
        button.byAccessibilityLabel(tool.title)
            .byAccessibilityIdentifier("chat.composer.tool." + tool.id)
        let icon = UIImageView.jobsMake { view in
            view.byImage(tool.icon.sysImg(pointSize: 24))
                .byTintColor(IMUI.green)
                .byContentMode(.scaleAspectFit)
        }
        icon.snp.makeConstraints { make in
            make.height.equalTo(24)
        }
        let title = IMUI.label(tool.title,
                               style: .caption1,
                               color: IMUI.green)
            .byTextAlignment(.center)
            .byNumberOfLines(1)
            .byAdjustsFontSizeToFitWidth(true)
            .byMinimumScaleFactor(0.65)
            .byLineBreakMode(.byTruncatingTail)
        title.setContentCompressionResistancePriority(.defaultLow,
                                                      for: .horizontal)
        IMUI.stack(spacing: 6).byAddArrangedSubviews([icon,
                                                      title])
            .byUserInteractionEnabled(false)
            .byAddTo(button) { make in
                make.centerY.equalToSuperview()
                make.leading.trailing.equalToSuperview().inset(5)
            }
        return button
    }

    private func selectToolPage() {
        scrollToToolPage(animated: !UIAccessibility.isReduceMotionEnabled)
    }

    private func scrollToToolPage(animated: Bool) {
        guard toolPageWidth > 0 else {
            return
        }
        toolScroll.setContentOffset(CGPoint(x: CGFloat(pageIndicator.currentPage) * toolPageWidth,
                                            y: 0),
                                    animated: animated)
    }
}

extension IMChatComposerPanels: UICollectionViewDataSource,
                                UICollectionViewDelegate {

    func collectionView(
        _ collectionView: UICollectionView,
        numberOfItemsInSection section: Int
    ) -> Int {
        return emojiItems(for: collectionView).count
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        return collectionView.dequeueConfiguredReusableCell(using: emojiCell,
                                                            for: indexPath,
                                                            item: emojiItems(for: collectionView)[indexPath.item])
    }

    func collectionView(
        _ collectionView: UICollectionView,
        didSelectItemAt indexPath: IndexPath
    ) {
        collectionView.deselectItem(at: indexPath,
                                    animated: false)
        let items = emojiItems(for: collectionView)
        guard !emojiControls.isHidden,
              !collectionView.isHidden,
              IMSession.shared.namespace == namespace,
              items.indices.contains(indexPath.item) else {
            return
        }
        let emoji = items[indexPath.item]
        rememberEmoji(emoji)
        onEmoji?(emoji)
    }

    private func emojiItems(for grid: UICollectionView) -> [String] {
        return grid === recentEmojiGrid ? recentEmoji : Self.allEmoji
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView === toolScroll,
              toolPageWidth > 0,
              pageIndicator.numberOfPages > 0 else {
            return
        }
        let page = Int((scrollView.contentOffset.x / toolPageWidth).rounded())
        pageIndicator.byCurrentPage(min(max(0,
                                            page),
                                        pageIndicator.numberOfPages - 1))
    }
}
