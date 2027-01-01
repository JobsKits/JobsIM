//
//  IMListVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import SnapKit               // 自动布局约束
import ESPullToRefresh       // 下拉刷新与加载更多
import JXSegmentedView       // 分页分段控件
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsIMTransport       // 即时通讯请求与实例信任
import JobsSwiftSearcher     // 列表查找与搜索
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
class IMListVC: IMBaseVC,
                UITableViewDataSource,
                UITableViewDelegate,
                UIGestureRecognizerDelegate,
                @preconcurrency JXSegmentedViewDelegate {

    enum Kind {

        case conversations, saved
    }
    private let kind: Kind
    enum ConversationScope {

        case inbox, archive, hidden
    }
    private let conversationScope: ConversationScope
    private let pickSaved: ((IMJSON) -> Void)?
    private let isMessageSearch: Bool
    private var didFocusSearch = false
    private var query: String {
        isMessageSearch ? messageSearcher.normalizedQuery : ""
    }
    private var inbox: Bool {
        isMessagesTab && conversationScope == .inbox && !isMessageSearch
    }
    private var isMessagesTab: Bool {
        return kind == .conversations
    }
    override var usesConversationAppearance: Bool {
        isMessagesTab
    }
    override var hidesNavigationSeparator: Bool {
        inbox
    }
    var messageListSubtitle: UIView? {
        nil
    }
    var messageListAction: UIButton? {
        nil
    }
    private var cellReuseIdentifier: String {
        return isMessagesTab ? IMConversationCell.messageListReuseIdentifier : "conversation"
    }
    private var items: [IMJSON] = []
    private var allItems: [IMJSON] = []
    private var recentConversations: [IMJSON] = []
    private var draftPreviews: [String: String] = [:]
    var conversationActivityChanged: (() -> Void)?
    private var poll: Task<Void, Never>?
    private let presenceNamespace = IMSession.shared.namespace
    private var isPresenceVisible = false
    private var presencePeers: [String: String] = [:]
    private var presenceStatuses: [String: Bool] = [:]
    private var presencePolling: Task<Void, Never>?
    private var filter = 0
    private var rowSwipeOpen = false
    private(set) var isBatchEditing = false
    private var batchNamespace: IMNamespace?
    private var selectedConversations = Set<String>()
    private weak var batchDeletionAlert: UIAlertController?
    var hasBatchSelection: Bool {
        !selectedConversations.isEmpty
    }
    var hasEditableConversations: Bool {
        inbox && items.indices.contains {
            conversationRow(at: IndexPath(row: $0,
                                          section: 0)) != nil
        }
    }
    private var pageGeneration = 0
    private var pageLoading = false
    private var pageCursor = "0"
    private var pageHasMore = false
    private var queryTask: Task<Void, Never>?
    private let messageLists = IMMessageListService()
    private var showingMessageResults: Bool {
        kind == .saved || isMessageSearch
    }
    private lazy var pageStatus = IMUI.label("",
                                             style: .caption1,
                                             color: IMUI.secondary)
    private lazy var pageFooter = IMUI.stack(spacing: 6)
    private lazy var moreButton = IMUI.button(IMStrings.text("loadMore")) { [weak self] in
        self?.requestNextPage()
    }.byTitleFont(IMUI.font(.body))
    private lazy var table = UITableView.make()
        .byRegisterCellOnID(CellCls: IMConversationCell.self,
                            ID: cellReuseIdentifier)
        .byDelegate(self)
        .byDataSource(self)
        .byRowHeight(UITableView.automaticDimension)
        .byEstimatedRowHeight(isMessagesTab ? 72 : 94)
        .bySeparatorStyle(.none)
        .byBackgroundColor(isMessagesTab ? IMUI.conversationCanvas : IMUI.background)
    private lazy var searchEntry = IMUI.searchEntry(identifier: "messages.searchEntry") { [weak self] in
        self?.byIMPush(IMListVC(kind: .conversations,
                                isMessageSearch: true))
    }
    private lazy var messageSearcher = IMUI.searcher(placeholder: IMStrings.text("search"),
                                                     identifier: "messages.search",
                                                     onChange: { [weak self] _ in
                                                         self?.changeSearchQuery()
                                                     },
                                                     onSubmit: { [weak self] _ in
                                                         self?.submitSearchQuery()
                                                     })
    private lazy var dismissSearchTap = UITapGestureRecognizer.byConfig { [weak self] (gesture: UITapGestureRecognizer) in
        guard let self,
              !self.messageSearcher.bounds.contains(gesture.location(in: self.messageSearcher)) else {
            return
        }
        self.messageSearcher.dismissKeyboard()
    }
        .byCancelsTouchesInView(false)
    private lazy var filterData: JXSegmentedTitleDataSource = {
        let source = IMConversationFilterDataSource()
        source.titles = ["all",
                         "unread",
                         "groups"].map(IMStrings.text)
        source.itemSpacing = 0
        source.isItemSpacingAverageEnabled = false
        source.titleNormalFont = IMUI.font(.subheadline)
        source.titleSelectedFont = IMUI.font(.headline)
        source.titleNormalColor = IMUI.secondary
        source.titleSelectedColor = IMUI.foreground
        return source
    }()
    private lazy var filterIndicator: JXSegmentedIndicatorLineView = {
        let indicator = JXSegmentedIndicatorLineView()
        indicator.indicatorWidth = 22
        indicator.indicatorHeight = 3
        indicator.indicatorColor = IMUI.green
        return indicator
    }()
    private lazy var filters: JXSegmentedView = {
        let control = JXSegmentedView(frame: .zero)
        control.dataSource = self.filterData
        control.delegate = self
        control.indicators = [self.filterIndicator]
        control.contentEdgeInsetLeft = 0
        control.contentEdgeInsetRight = 0
        control.isAccessibilityElement = false
        control.collectionView.isAccessibilityElement = false
        control.collectionView.isScrollEnabled = false
        return control.byAccessibilityIdentifier("messages.filters")
    }()
    private lazy var categoryPan = UIPanGestureRecognizer.byConfig { [weak self] (pan: UIPanGestureRecognizer) in
        self?.finishCategorySwipe(pan)
    }
        .byDelegate(self)
        .byCancelsTouchesInView(false)
    private lazy var filterRow = UIView.jobsMake { _ in }
    private var measuredFilterWidth: CGFloat = 0
    private var unreadBadgeLeading: Constraint?
    private lazy var unreadBadge = IMUnreadCountBadge().byAccessibilityIdentifier("messages.unreadCount")

    init(
        kind: Kind,
        conversationScope: ConversationScope = .inbox,
        isMessageSearch: Bool = false,
        pickSaved: ((IMJSON) -> Void)? = nil
    ) {
        self.kind = kind
        self.conversationScope = conversationScope
        self.isMessageSearch = isMessageSearch
        self.pickSaved = pickSaved
        super.init(nibName: nil,
                   bundle: nil)
        if isMessageSearch {
            hidesBottomBarWhenPushed = true
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        let titleKey: String
        switch conversationScope {
        /// Main feed and the original contact and saved lists.
        case .inbox:
            titleKey = isMessageSearch ? "search" : (isMessagesTab ? "messages" : "mySaved")
        /// Explicit archive folder.
        case .archive:
            titleKey = "archiveFolder"
        /// Hidden conversations awaiting optional recovery.
        case .hidden:
            titleKey = "conversationListHiddenFolder"
        }
        screenTitle = IMStrings.text(titleKey)
        super.viewDidLoad()
        assemble()
        if isMessagesTab,
           !showingMessageResults {
            onNotification(IMPresence.didPublish.rawValue,
                           object: IMPresence.shared,
                           queue: .main) { [weak self] _ in
                self?.refreshPresenceOnPublication()
            }
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let unreadBadgeLeading,
              filters.bounds.width > 0,
              measuredFilterWidth != filters.bounds.width
        else {
            return
        }
        measuredFilterWidth = filters.bounds.width
        let segmentWidth = measuredFilterWidth / CGFloat(filterData.titles.count)
        filterData.itemWidth = segmentWidth
        filters.defaultSelectedIndex = filter
        filters.reloadData()
        unreadBadgeLeading.update(offset: segmentWidth + 3)
    }

    override func applyNavigationAppearance() {
        super.applyNavigationAppearance()
        guard inbox,
              isViewLoaded,
              filters.window != nil else {
            return
        }
        filterData.titleNormalFont = IMUI.font(.subheadline)
        filterData.titleSelectedFont = IMUI.font(.headline)
        filterData.titleNormalColor = IMUI.secondary
        filterData.titleSelectedColor = IMUI.foreground
        filterIndicator.indicatorColor = IMUI.green
        filters.defaultSelectedIndex = filter
        filters.reloadData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if isMessagesTab,
           !showingMessageResults {
            renderCachedConversations()
        }
        if isMessageSearch {
            recentConversations = session.cachedConversationSnapshot()
            applyFilter()
        }
        poll?.cancel()
        poll = Task { [weak self] in
            await self?.reload()
            while !Task.isCancelled {
                if UIApplication.shared.applicationState == .active,
                   self?.showingMessageResults == false {
                    await self?.reload(synchronize: !IMSyncCoordinator.shared.hasLiveConnection)
                }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        isPresenceVisible = true
        restartPresencePolling()
        if inbox,
           !session.demo {
            IMSyncCoordinator.shared.start()
        }
        if isMessageSearch,
           !didFocusSearch {
            didFocusSearch = true
            messageSearcher.focus()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        poll?.cancel()
        queryTask?.cancel()
        isPresenceVisible = false
        presencePolling?.cancel()
        presencePolling = nil
        presenceStatuses = [:]
        if presentedViewController == nil {
            setBatchEditing(false)
        }
    }

    override var canBecomeFirstResponder: Bool {
        isBatchEditing
    }

    override func motionEnded(
        _ motion: UIEvent.EventSubtype,
        with event: UIEvent?
    ) {
        if motion == .motionShake,
           (tabBarController as? IMRootVC)?.parkedChats.clearOnShake() == true {
            return
        }
        if motion == .motionShake,
           isBatchEditing {
            setBatchEditing(false)
        } else {
            super.motionEnded(motion,
                              with: event)
        }
    }

    override func accessibilityPerformEscape() -> Bool {
        guard isBatchEditing else {
            return super.accessibilityPerformEscape()
        }
        setBatchEditing(false)
        return true
    }

    func setBatchEditing(
        _ editing: Bool,
        animated: Bool = true
    ) {
        guard inbox,
              isBatchEditing != editing,
              !editing || hasEditableConversations else {
            return
        }
        view.byEndEditing(true)
        if rowSwipeOpen {
            table.setEditing(false,
                             animated: false)
            rowSwipeOpen = false
        }
        if !editing {
            batchDeletionAlert?.dismiss(animated: animated)
            batchDeletionAlert = nil
            for selected in table.indexPathsForSelectedRows ?? [] {
                table.deselectRow(at: selected,
                                  animated: false)
            }
            resignFirstResponder()
        }
        isBatchEditing = editing
        batchNamespace = editing ? session.namespace : nil
        selectedConversations.removeAll()
        table.setEditing(editing,
                         animated: animated && !UIAccessibility.isReduceMotionEnabled)
        if editing {
            becomeFirstResponder()
        }
        batchSelectionDidChange()
    }

    func batchSelectionDidChange() {}

    func confirmBatchConversationDeletion() {
        guard isBatchEditing,
              let batchNamespace else {
            return
        }
        let ids = items.map {
            $0["id"].text
        }.filter {
            selectedConversations.contains($0)
        }
        confirmConversationDeletion(ids,
                                    in: batchNamespace,
                                    batch: true)
    }

    func refreshIdentity() {
        guard isViewLoaded,
              isMessagesTab else {
            return
        }
        applyFilter()
    }

    private func assemble() {
        let header = IMUI.stack(spacing: isMessagesTab ? 4 : 10)
        if isMessagesTab {
            table.byAlwaysBounceVertical(true)
        }
        if isMessageSearch {
            header.byAddArrangedSubview(messageSearcher)
            messageSearcher.snp.makeConstraints { make in
                make.height.equalTo(IMUI.searchInputHeight)
            }
        }
        if inbox {
            if let messageListSubtitle {
                header.byAddArrangedSubview(messageListSubtitle)
            }
            header.byAddArrangedSubview(searchEntry)
            searchEntry.snp.makeConstraints { make in
                make.height.equalTo(IMUI.searchEntryHeight)
            }
            unreadBadge.isAccessibilityElement = true
            unreadBadge.accessibilityTraits = .staticText
            filters.byAddTo(filterRow) { make in
                make.leading.trailing.equalToSuperview()
                make.top.bottom.equalToSuperview()
                make.height.equalTo(40)
            }
            header.byAddArrangedSubview(filterRow)
            unreadBadge.byAddTo(filterRow) { [unowned self] make in
                make.top.greaterThanOrEqualToSuperview()
                make.centerY.equalTo(self.filters.snp.centerY).offset(-8)
                self.unreadBadgeLeading = make.leading.equalTo(self.filters.snp.leading).constraint
            }
            if let messageListAction {
                header.byAddArrangedSubview(messageListAction)
                messageListAction.snp.makeConstraints { make in
                    make.height.greaterThanOrEqualTo(44).priority(999)
                }
            }
            table.byAccessibilityIdentifier("messages.list")
                .byTintColor(IMUI.green)
                .jobs_addGestureRetView(categoryPan)
            table.allowsMultipleSelectionDuringEditing = true
        } else if conversationScope == .hidden {
            table.byAccessibilityIdentifier("messages.hiddenList")
        }
        header.byAddTo(content) { [unowned self] make in
            make.top.equalToSuperview().inset(isMessagesTab ? 3 : 24)
            make.leading.trailing.equalToSuperview().inset(isMessagesTab ? 16 : 24)
            if conversationScope != .inbox || kind == .saved {
                make.height.equalTo(0)
            }
        }
        pageFooter.byAddArrangedSubviews([pageStatus,
                                          moreButton])
            .byAddTo(content) { make in
                make.leading.trailing.equalToSuperview().inset(24)
                make.bottom.equalToSuperview().inset(8)
            }
        moreButton.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(44).priority(999)
        }
        updatePageFooter()
        table.byAddTo(content) { [unowned self] make in
            make.top.equalTo(header.snp.bottom).offset(isMessagesTab ? 6 : 14)
            make.leading.trailing.equalToSuperview()
            make.bottom.equalTo(pageFooter.snp.top).offset(-6)
        }
        table.byKeyboardDismissMode(.onDrag)
        if isMessageSearch {
            table.byEmptyAutoDisabled(true)
            view.jobs_addGestureRetView(dismissSearchTap)
        }
        IMUI.installPullRefresh(on: table) { [weak self] in
            self?.refreshList()
        }
        table.byEmptyButtonProvider { [weak self] in
            IMUI.emptyButton {
                self?.table.pullDownStart()
            }
        }
    }

    private func refreshList() {
        Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.table.pullDownStop(ignoreFooter: !self.showingMessageResults || !self.pageHasMore)
            }
            await self.reload()
        }
    }

    private func requestNextPage(fromPullUp: Bool = false) {
        Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                if fromPullUp {
                    self.table.pullUpStop()
                }
            }
            await self.loadMessagePage(reset: false)
        }
    }

    func segmentedView(
        _ segmentedView: JXSegmentedView,
        didSelectedItemAt index: Int
    ) {
        selectFilter(index)
    }

    private func selectFilter(_ index: Int) {
        guard filter != index,
              filterData.titles.indices.contains(index) else {
            return
        }
        filter = index
        if filters.selectedIndex != index {
            filters.selectItemAt(index: index)
        }
        if rowSwipeOpen {
            if !isBatchEditing {
                table.setEditing(false,
                                 animated: false)
            }
            rowSwipeOpen = false
        }
        view.byEndEditing(true)
        applyFilter()
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === categoryPan,
              !isBatchEditing,
              !rowSwipeOpen,
              !showingMessageResults else {
            return false
        }
        let velocity = categoryPan.velocity(in: table)
        guard abs(velocity.x) > abs(velocity.y) * 1.45 else {
            return false
        }
        let step = categoryStep(horizontal: velocity.x)
        guard filterData.titles.indices.contains(filter + step) else {
            return false
        }
        let point = categoryPan.location(in: table)
        let translation = categoryPan.translation(in: table)
        let start = CGPoint(x: point.x - translation.x,
                            y: point.y - translation.y)
        if step == 1,
           let indexPath = table.indexPathForRow(at: start),
           conversationRow(at: indexPath) != nil {
            // The leading strip pages the list. A swipe over the rest of a conversation keeps its native actions.
            let leading = table.effectiveUserInterfaceLayoutDirection == .rightToLeft
                ? table.bounds.maxX - start.x : start.x - table.bounds.minX
            return leading < 96
        }
        return true
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        return gestureRecognizer === categoryPan && otherGestureRecognizer === table.panGestureRecognizer
    }

    private func finishCategorySwipe(_ gesture: UIPanGestureRecognizer) {
        guard gesture.state == .ended,
              !isBatchEditing,
              !showingMessageResults else {
            return
        }
        let translation = gesture.translation(in: table)
        guard abs(translation.x) >= 50,
              abs(translation.x) > abs(translation.y) * 1.45 else {
            return
        }
        let next = filter + categoryStep(horizontal: translation.x)
        if filterData.titles.indices.contains(next) {
            selectFilter(next)
        }
    }

    private func categoryStep(horizontal: CGFloat) -> Int {
        let rightToLeft = table.effectiveUserInterfaceLayoutDirection == .rightToLeft
        return (rightToLeft ? horizontal > 0 : horizontal < 0) ? 1 : -1
    }

    func refreshDismissedUnread() {
        guard isViewLoaded,
              isMessagesTab,
              !showingMessageResults else {
            return
        }
        applyFilter(notifyTab: false)
    }

    private func applyFilter(notifyTab: Bool = true) {
        defer {
            if inbox,
               notifyTab {
                conversationActivityChanged?()
            }
        }
        var filtered = allItems
        let namespace = session.namespace
        if isBatchEditing,
           batchNamespace != namespace {
            setBatchEditing(false,
                            animated: false)
        }
        let cutoffs = IMChatHistoryCutoff.forAccount(namespace)
        if kind == .conversations && showingMessageResults {
            let byConversation = Dictionary(grouping: filtered,
                                            by: {
                                                $0["conversationId"].text
                                            })
            let visibleIDs = Set(byConversation.flatMap { conversation, results in
                IMChatHistoryCutoff.removeDeleted(results,
                                                  conversation: conversation,
                                                  namespace: namespace)
                    .map {
                        $0["id"].text
                    }
            })
            filtered = filtered.filter { value in
                guard visibleIDs.contains(value["id"].text) else {
                    return false
                }
                return cutoffs[value["conversationId"].text].map {
                    IMChatHistoryCutoff.includes(value,
                                                 after: $0)
                } ?? true
            }
        }
        if isMessagesTab && !showingMessageResults {
            let drafts = (try? session.store.list("drafts",
                                                  namespace: namespace)) ?? []
            draftPreviews = Dictionary(drafts.map {
                ($0["id"].text, $0["text"].text.trimmingCharacters(in: .whitespacesAndNewlines))
            },
                                       uniquingKeysWith: { first, _ in
                                           first
                                       })
            let localStates = IMConversationListState.states(in: namespace)
            let dismissal = (tabBarController as? IMRootVC)?.listDismissal ?? IMConversationListState.ListDismissal()
            let conversations = allItems.compactMap { value -> IMJSON? in
                let id = value["id"].text
                let state = localStates[id] ?? .null
                let personal = session.personalStatesEnabled ? value["personalView"] : state["fallbackView"]
                let unread = IMConversationListState.countAfterExplicitRead(value,
                                                                            state: state,
                                                                            in: namespace)
                var projected = dismissal.applying(to: value,
                                                   view: personal,
                                                   unread: unread)
                if value["kind"].text == "group",
                   IMConversationCell.unreadCount(projected) > 0 {
                    let unreadRows = (try? session.store.list("unread:" + id,
                                                              namespace: namespace)) ?? []
                    let unreadIDs = Set(unreadRows.map {
                        $0["id"].text
                    })
                    let marker = state["readMarker"]
                    let mentioned = !unreadIDs.isEmpty
                        && IMConversationListState.acceptedMessages(id,
                                                                    in: namespace).contains { message in
                                                                        message["mentionedMe"] == .bool(true)
                                && message["senderId"].text != namespace.account
                                && unreadIDs.contains(message["id"].text)
                                && !dismissal.messages.contains(message["id"].text)
                                && (marker == .null || IMChatHistoryCutoff.includes(message,
                                                                                    after: marker))
                                                                    }
                    projected = projected.setting("hasUnreadMention",
                                                  .bool(mentioned))
                }
                guard let cutoff = cutoffs[id] else {
                    return projected
                }
                let last = IMChatHistoryCutoff.latestAfterDeletion(id,
                                                                   cutoff: cutoff)
                if state["deletedFromList"] == .bool(true),
                   last == nil {
                    return nil
                }
                return projected.setting("lastMessage",
                                         last?["text"] ?? .string(""))
                    .setting("lastMessageType",
                             last?["type"] ?? .null)
                    .setting("lastMessageContactCard",
                             last?["contactCard"] ?? .null)
            }
            let scopeFilter: Int
            switch conversationScope {
            /// Inbox uses the selected visible filter.
            case .inbox:
                scopeFilter = filter
            /// Archived and hidden rows live in separate folders.
            case .archive:
                scopeFilter = 3
            /// Include hidden rows even if they previously belonged to the archive.
            case .hidden:
                scopeFilter = 4
            }
            filtered = IMPersonalStateService.displayedConversations(conversations,
                                                                     filter: scopeFilter)
            if conversationScope == .inbox {
                let count = IMPersonalStateService.displayedConversations(conversations,
                                                                          filter: 1).count
                unreadBadge.show(count: count)
            }
            if conversationScope == .inbox,
               filter == 0 {
                var folders: [IMJSON] = []
                if conversations.contains(where: {
                    $0["personalView"]["archived"] == .bool(true) && $0["personalView"]["hidden"] != .bool(true)
                }) {
                    folders.append(.object([
                        "id": .string(IMConversationCell.archiveRowID),
                        "title": .string(IMStrings.text("archiveFolder")),
                    ]))
                }
                if conversations.contains(where: {
                    $0["personalView"]["hidden"] == .bool(true)
                }) {
                    folders.append(.object([
                        "id": .string(IMConversationCell.hiddenRowID),
                        "title": .string(IMStrings.text("conversationListHiddenFolder")),
                    ]))
                }
                filtered.insert(contentsOf: folders,
                                at: 0)
            }
        }
        if isMessageSearch {
            let snapshot = recentConversations
            let localStates = session.personalStatesEnabled ? [:] : IMConversationListState.states(in: namespace)
            let eligible = snapshot.filter { value in
                let state = localStates[value["id"].text] ?? .null
                let personal = session.personalStatesEnabled ? value["personalView"] : state["fallbackView"]
                return personal["hidden"] != .bool(true)
            }
            let matches = eligible.compactMap { conversation -> IMJSON? in
                let username = conversation["peer"]["username"].text
                let title = conversation.firstText("title",
                                                   "displayName",
                                                   "username")
                let handle = username.isEmpty ? "" : "@" + username
                guard IMUI.match(query,
                                 in: title) != nil || IMUI.match(query,
                                                                 in: handle) != nil else {
                    return nil
                }
                return conversation.setting("lastMessage",
                                            .string(handle))
                    .setting("lastMessageType",
                             .null)
                    .setting("lastMessageContactCard",
                             .null)
                    .setting("hasUnreadMention",
                             .null)
                    .setting("conversationSearchMatch",
                             .bool(true))
            }
            let hidden = Set(snapshot.map {
                $0["id"].text
            })
                .subtracting(eligible.map {
                    $0["id"].text
                })
            filtered = matches + filtered.filter {
                !hidden.contains($0["conversationId"].text)
            }
        }
        if isMessagesTab,
           !showingMessageResults {
            updatePresencePeers(from: filtered)
        }
        if isMessagesTab,
           !showingMessageResults,
           !filtered.isEmpty,
           filtered == items {
            // Revalidate visible avatars without restarting their playback on every sync tick.
            for indexPath in table.indexPathsForVisibleRows ?? [] where items.indices.contains(indexPath.row) {
                if let cell = table.cellForRow(at: indexPath) as? IMConversationCell {
                    configureRow(cell,
                                 with: items[indexPath.row])
                }
            }
            return
        }
        items = filtered
        table.reloadData()
        table.byReloadEmptyViewAuto()
        if isBatchEditing && !hasEditableConversations {
            setBatchEditing(false)
        } else if isBatchEditing {
            restoreBatchSelection()
        } else {
            batchSelectionDidChange()
        }
    }

    private var hasPresenceSession: Bool {
        return !session.demo
            && session.namespace == presenceNamespace && session.currentCredentialPair != nil
    }

    private func updatePresencePeers(from conversations: [IMJSON]) {
        let previousIDs = Set(presencePeers.values)
        presencePeers = hasPresenceSession ? friendPeers(in: conversations) : [:]
        let currentIDs = Set(presencePeers.values)
        presenceStatuses = presenceStatuses.filter {
            currentIDs.contains($0.key)
        }
        if currentIDs != previousIDs {
            restartPresencePolling()
        }
    }

    private func friendPeers(in conversations: [IMJSON]) -> [String: String] {
        let contacts = (try? session.store.list("contacts",
                                                namespace: presenceNamespace)) ?? []
        let relationships = (try? session.store.list("relationships",
                                                     namespace: presenceNamespace)) ?? []
        let blockedIDs = Set(relationships.filter {
            $0["blockedByMe"] == .bool(true)
        }.map {
            $0.firstText("peerId",
                         "id").lowercased()
        })
        let friendIDs = Set(contacts.map {
            $0.firstText("peerId",
                         "id").lowercased()
        })
            .subtracting(blockedIDs)
        let ownID = presenceNamespace.account.lowercased()
        var peers: [String: String] = [:]
        for row in conversations where row["kind"] == .string("direct") {
            let candidates = [row["peer"]["id"].text,
                              row["peerId"].text]
                + row["memberIds"].list.map(\.text)
            let peer = candidates.map {
                $0.lowercased()
            }.first {
                $0 != ownID && UUID(uuidString: $0) != nil
            }
            if let peer,
               friendIDs.contains(peer) {
                peers[row["id"].text] = peer
            }
        }
        return peers
    }

    private func refreshPresenceOnPublication() {
        restartPresencePolling()
    }

    private func restartPresencePolling() {
        presencePolling?.cancel()
        presencePolling = nil
        let ids = Array(Set(presencePeers.values))
        guard isPresenceVisible,
              hasPresenceSession,
              !ids.isEmpty else {
            return
        }
        presencePolling = Task { [weak self] in
            while !Task.isCancelled,
                  self != nil {
                if UIApplication.shared.applicationState == .active {
                    await self?.refreshPresence(for: ids)
                }
                do {
                    try await Task.sleep(for: .seconds(15))
                } catch {
                    return
                }
            }
        }
    }

    private func refreshPresence(for ids: [String]) async {
        guard hasPresenceSession,
              isPresenceVisible else {
            return
        }
        let statuses = try? await IMPresence.shared.statuses(for: ids)
        guard !Task.isCancelled,
              hasPresenceSession,
              isPresenceVisible,
              UIApplication.shared.applicationState == .active else {
            return
        }
        presenceStatuses = statuses ?? [:]
        for path in table.indexPathsForVisibleRows ?? [] where items.indices.contains(path.row) {
            let cell = table.cellForRow(at: path) as? IMConversationCell
            cell?.setContactPresence(presenceStatus(for: items[path.row]))
        }
    }

    private func presenceStatus(for item: IMJSON) -> Bool? {
        guard hasPresenceSession,
              let peer = presencePeers[item["id"].text] else {
            return nil
        }
        return presenceStatuses[peer]
    }

    private func restoreBatchSelection() {
        selectedConversations.formIntersection(items.map {
            $0["id"].text
        })
        for (row, item) in items.enumerated() where selectedConversations.contains(item["id"].text) {
            table.selectRow(at: IndexPath(row: row,
                                          section: 0),
                            animated: false,
                            scrollPosition: .none)
        }
        batchSelectionDidChange()
    }

    private func reload(synchronize: Bool = true) async {
        if showingMessageResults {
            await loadMessagePage(reset: true)
            return
        }
        pageHasMore = false
        updatePageFooter()
        switch kind {
        /// 同步正式会话或隔离演示列表。
        case .conversations:
            renderCachedConversations()
            if !session.demo,
               IMSyncCoordinator.shared.connectionStatus == .connected {
                let namespace = session.namespace
                let conversations = await session.conversationSnapshot(synchronize: synchronize)
                guard namespace == session.namespace else {
                    return
                }
                recentConversations = conversations
                if !showingMessageResults {
                    allItems = conversations
                }
            }
        /// 收藏通过独立分页接口，不使用空搜索词。
        case .saved:
            break
        }
        applyFilter()
    }

    override func syncProjectionChanged() {
        guard !session.demo else {
            return
        }
        if isMessagesTab,
           !showingMessageResults {
            renderCachedConversations()
            return
        }
        let state = try? session.store.syncStateIfPresent(namespace: session.namespace)
        guard state?["restriction"].text.isEmpty == true,
              session.currentCredentialPair != nil else {
            recentConversations = []
            allItems = []
            applyFilter()
            return
        }
        let conversations = (try? session.store.list("conversations",
                                                     namespace: session.namespace)) ?? []
        let allowed = Set(
            conversations.map {
                $0["id"].text
            })
        if showingMessageResults {
            if isMessagesTab {
                recentConversations = session.cachedConversationSnapshot()
            }
            let global = Set((try? session.store.syncGlobalIDs(namespace: session.namespace)) ?? [])
            allItems = allItems.compactMap { value in
                guard !global.contains(value["id"].text),
                      allowed.contains(value["conversationId"].text)
                else {
                    return nil
                }
                return session.cachedMessages(value["conversationId"].text).first {
                    $0["id"] == value["id"]
                }
            }
        }
        applyFilter()
    }

    private func renderCachedConversations() {
        recentConversations = session.cachedConversationSnapshot()
        allItems = recentConversations
        if view.window != nil {
            applyFilter()
        }
    }

    private func changeSearchQuery() {
        queryTask?.cancel()
        pageGeneration += 1
        pageLoading = false
        allItems = []
        pageHasMore = false
        table.byEmptyAutoDisabled(query.isEmpty)
        pageStatus.byText("")
        pageStatus.accessibilityHint = nil
        applyFilter()
        updatePageFooter()
        guard !query.isEmpty else {
            return
        }
        queryTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else {
                return
            }
            await self?.reload()
        }
    }

    private func submitSearchQuery() {
        queryTask?.cancel()
        queryTask = Task { [weak self] in
            await self?.reload()
        }
    }

    private func loadMessagePage(reset: Bool) async {
        guard showingMessageResults,
              kind == .saved || !query.isEmpty else {
            return
        }
        if reset {
            pageGeneration += 1
            pageCursor = "0"
            pageHasMore = false
            pageLoading = false
        }
        guard !pageLoading,
              reset || pageHasMore else {
            return
        }
        let generation = pageGeneration
        let namespace = session.namespace
        let requestedQuery = query
        pageLoading = true
        pageStatus.byText(IMStrings.text("loadingMessages"))
        pageStatus.accessibilityHint = nil
        updatePageFooter()
        defer {
            if generation == pageGeneration {
                pageLoading = false
                updatePageFooter()
            }
        }
        do {
            let page = try await messageLists.page(favorites: kind == .saved,
                                                   query: requestedQuery,
                                                   cursor: pageCursor)
            guard generation == pageGeneration,
                  namespace == session.namespace,
                  kind == .saved || query == requestedQuery
            else {
                return
            }
            if reset {
                allItems = page.items
            } else {
                let existing = Set(
                    allItems.map {
                        $0["id"].text
                    })
                allItems += page.items.filter {
                    !existing.contains($0["id"].text)
                }
            }
            pageCursor = page.cursor
            pageHasMore = page.hasMore
            pageStatus.byText("")
            applyFilter()
        } catch {
            guard generation == pageGeneration,
                  namespace == session.namespace else {
                return
            }
            if let denied = error as? IMAPIError,
               [401,
                403,
                404,
                409].contains(denied.status) {
                allItems = []
                pageHasMore = false
                applyFilter()
            } else {
                allItems = allItems.map { value in
                    guard IMForwardService.isForward(value) else {
                        return value
                    }
                    var fields = value.fields
                    for key in ["text",
                                "attachmentId",
                                "attachmentURL",
                                "forwardAdmission"] {
                        fields.removeValue(forKey: key)
                    }
                    fields["contentUnavailable"] = .bool(true)
                    return .object(fields)
                }
                applyFilter()
            }
            pageStatus.byText(IMStrings.text("messagePageLoadFailed",
                                             fallback: "Could not load messages") + " · " + IMStrings.text("reload"))
            pageStatus.accessibilityHint = IMUI.failureMessage(error)
        }
    }

    private func updatePageFooter() {
        let hasNextPage = showingMessageResults && pageHasMore
        if hasNextPage,
           table.footer == nil {
            table.pullUp({ [weak self] in
                self?.requestNextPage(fromPullUp: true)
            }) { animator in
                animator.loadingMoreDescription = IMStrings.text("loadMore")
                animator.loadingDescription = IMStrings.text("loadingMessages")
                IMUI.styleRefreshAnimator(animator)
            }
        }
        if let footer = table.footer,
           footer.isHidden == hasNextPage {
            footer.byHidden(!hasNextPage)
        }
        moreButton.byTitle(IMStrings.text(pageLoading ? "loadingMessages" : "loadMore"))
            .byEnabled(!pageLoading)
            .byHidden(!showingMessageResults || !pageHasMore && !pageLoading)
        pageStatus.byHidden(pageStatus.text?.isEmpty != false)
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        items.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell =
            tableView.dequeueReusableCell(withIdentifier: cellReuseIdentifier,
                                          for: indexPath)
            as! IMConversationCell
        var value = items[indexPath.row]
        if showingMessageResults,
           value["conversationSearchMatch"] != .bool(true) {
            let metadata = (try? session.store.list("conversations",
                                                    namespace: session.namespace))?.first {
                                                        $0["id"] == value["conversationId"]
                                                    }
            value = value.setting("title",
                                  .string(metadata?.firstText("title",
                                                              "displayName") ?? IMStrings.text("messages")))
            .setting("lastMessage",
                     .string(IMUI.searchExcerpt(value["text"].text,
                                                query: query)))
            .setting("lastMessageType",
                     value["type"])
            .setting("lastMessageContactCard",
                     value["contactCard"])
        }
        configureRow(cell,
                     with: value)
        return cell
    }

    private func configureRow(
        _ cell: IMConversationCell,
        with value: IMJSON
    ) {
        let isOwnConversation = isMessagesTab && !showingMessageResults && value["kind"].text == "self"
        let ownProfile = isOwnConversation ? session.displayedUser : nil
        let title = ownProfile?.firstText("displayName",
                                          "username") ?? ""
        let displayed = title.isEmpty ? value : value.setting("title",
                                                              .string(title))
        let draft = isMessagesTab && !showingMessageResults ? draftPreviews[value["id"].text] ?? "" : ""
        let showsContactInitial = hasPresenceSession && presencePeers[value["id"].text] != nil
        cell.configure(displayed,
                       avatarProfile: ownProfile,
                       draft: draft,
                       matching: query,
                       showsContactInitial: showsContactInitial)
        cell.setContactPresence(presenceStatus(for: value))
    }

    func tableView(
        _ tableView: UITableView,
        canEditRowAt indexPath: IndexPath
    ) -> Bool {
        return conversationRow(at: indexPath) != nil
    }

    func tableView(
        _ tableView: UITableView,
        willSelectRowAt indexPath: IndexPath
    ) -> IndexPath? {
        return !isBatchEditing || conversationRow(at: indexPath) != nil ? indexPath : nil
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        if isBatchEditing {
            if let row = conversationRow(at: indexPath) {
                selectedConversations.insert(row["id"].text)
                batchSelectionDidChange()
            }
            return
        }
        tableView.deselectRow(at: indexPath,
                              animated: true)
        view.byEndEditing(true)
        let item = items[indexPath.row]
        let id = item["id"].text
        if IMConversationCell.isFolder(id) {
            let scope: ConversationScope = id == IMConversationCell.archiveRowID ? .archive : .hidden
            let page = IMListVC(kind: .conversations,
                                conversationScope: scope)
            page.hidesBottomBarWhenPushed = true
            byIMPush(page)
        } else if item["conversationSearchMatch"] == .bool(true) {
            byIMPush(IMChatVC(conversation: item))
        } else if showingMessageResults {
            let namespace = session.namespace
            perform { [weak self] in
                guard let self else {
                    return
                }
                let source: (conversation: IMJSON, message: IMJSON)
                do {
                    source = try await self.messageLists.locate(item)
                } catch {
                    if self.session.namespace == namespace,
                       IMForwardService.isForward(item) {
                        self.allItems = self.allItems.map { value in
                            guard value["id"] == item["id"] else {
                                return value
                            }
                            var fields = value.fields
                            for key in ["text",
                                        "attachmentId",
                                        "attachmentURL",
                                        "forwardAdmission"] {
                                fields.removeValue(forKey: key)
                            }
                            fields["contentUnavailable"] = .bool(true)
                            return .object(fields)
                        }
                        self.applyFilter()
                    }
                    throw error
                }
                guard self.session.namespace == namespace else {
                    return
                }
                if self.kind == .saved,
                   let pickSaved = self.pickSaved {
                    if self.navigationController?.topViewController === self {
                        pickSaved(source.message)
                    }
                    return
                }
                self.allItems = self.allItems.map {
                    guard $0["id"] == item["id"] else {
                        return $0
                    }
                    guard !item["demoMessageID"].text.isEmpty else {
                        return source.message
                    }
                    return source.message.setting("id",
                                                  item["id"])
                        .setting("demoMessageID",
                                 item["demoMessageID"])
                }
                self.applyFilter()
                self.byIMPush(IMChatVC(conversation: source.conversation,
                                       focusMessageID: source.message["id"].text))
            }
        } else if conversationScope == .hidden {
            confirmRestoreConversation(id,
                                       in: session.namespace)
        } else {
            byIMPush(IMChatVC(conversation: item))
        }
    }

    func tableView(
        _ tableView: UITableView,
        didDeselectRowAt indexPath: IndexPath
    ) {
        guard isBatchEditing,
              let row = conversationRow(at: indexPath) else {
            return
        }
        selectedConversations.remove(row["id"].text)
        batchSelectionDidChange()
    }

    func tableView(
        _ tableView: UITableView,
        contextMenuConfigurationForRowAt indexPath: IndexPath,
        point: CGPoint
    ) -> UIContextMenuConfiguration? {
        guard !isBatchEditing,
              let conversation = conversationRow(at: indexPath) else {
            return nil
        }
        let id = conversation["id"].text
        let personal = conversation["personalView"]
        let pinned = personal["pinnedRank"] != .null
        let unread = IMConversationCell.unreadCount(conversation) > 0
        let namespace = session.namespace
        return UIContextMenuConfiguration.make { [weak self] _ in
            if self?.conversationScope == .hidden {
                let restore = UIAction.make(title: IMStrings.text("conversationListRestoreDisplayed"),
                                            image: "eye".sysImg) { [weak self] _ in
                    self?.restoreConversation(id,
                                              in: namespace)
                }
                return UIMenu.make(children: [restore])
            }
            let actions = [UIAction.make(title: IMStrings.text(unread ? "conversationListMarkRead" : "conversationListMarkUnread"),
                                         image: (unread ? "envelope.open" : "envelope.badge").sysImg) { [weak self] _ in
                self?.changeConversationRead(conversation,
                                             in: namespace,
                                             markedRead: unread)
            },
                           UIAction.make(title: IMStrings.text(pinned ? "unpinChat" : "pinChat"),
                                         image: (pinned ? "pin.slash" : "pin").sysImg) { [weak self] _ in
                               self?.changeConversationView(id,
                                                            in: namespace,
                                                            changes: ["pinnedRank": pinned ? .null : .number(0)])
                           },
                           UIAction.make(title: IMStrings.text("deleteAction"),
                                         image: "trash".sysImg,
                                         attributes: .destructive) { [weak self] _ in
                               self?.confirmConversationDeletion(id,
                                                                 in: namespace)
                           },]
            return UIMenu.make(children: actions)
        }
    }

    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    )
        -> UISwipeActionsConfiguration? {
        guard !isBatchEditing,
              let conversation = conversationRow(at: indexPath) else {
            return nil
        }
        let id = conversation["id"].text
        let namespace = session.namespace
        if conversationScope == .hidden {
            let restore = UIContextualAction.makeConversationAction(title: IMStrings.text("conversationListRestoreDisplayed"),
                                                                    image: "eye".sysImg,
                                                                    color: IMUI.greenFill) { [weak self] in
                self?.restoreConversation(id,
                                          in: namespace)
            }
            return UISwipeActionsConfiguration.makeContactActions([restore])
        }
        let unread = IMConversationCell.unreadCount(conversation) > 0
        let readAction = UIContextualAction.makeConversationAction(title: IMStrings.text(unread ? "conversationListMarkRead" : "conversationListMarkUnread"),
                                                                   image: (unread ? "envelope.open" : "envelope.badge").sysImg,
                                                                   color: IMUI.greenFill) { [weak self] in
            self?.changeConversationRead(conversation,
                                         in: namespace,
                                         markedRead: unread)
        }
        let hide = UIContextualAction.makeConversationAction(title: IMStrings.text("conversationListHide"),
                                                             image: "eye.slash".sysImg,
                                                             color: JobsCor.systemGray) { [weak self] in
            self?.confirmHideConversation(id,
                                          in: namespace)
        }
        let delete = UIContextualAction.makeConversationAction(title: IMStrings.text("deleteAction"),
                                                               image: "trash".sysImg,
                                                               color: JobsCor.systemRed,
                                                               destructive: true) { [weak self] in
            self?.confirmConversationDeletion(id,
                                              in: namespace)
        }
        return UISwipeActionsConfiguration.makeContactActions([delete,
                                                               hide,
                                                               readAction])
    }

    func tableView(
        _ tableView: UITableView,
        willBeginEditingRowAt indexPath: IndexPath
    ) {
        rowSwipeOpen = true
    }

    func tableView(
        _ tableView: UITableView,
        didEndEditingRowAt indexPath: IndexPath?
    ) {
        rowSwipeOpen = false
    }

    private func conversationRow(at indexPath: IndexPath) -> IMJSON? {
        guard isMessagesTab,
              !showingMessageResults,
              items.indices.contains(indexPath.row) else {
            return nil
        }
        let item = items[indexPath.row]
        let id = item["id"].text
        return !id.isEmpty && !IMConversationCell.isFolder(id) ? item : nil
    }

    private func confirmHideConversation(
        _ id: String,
        in namespace: IMNamespace
    ) {
        guard session.namespace == namespace else {
            return
        }
        let title = IMStrings.text("conversationListHide")
        let alert = UIAlertController.make(title: title,
                                           message: IMStrings.text("conversationListHideConfirmation"),
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        alert.addAction(UIAlertAction.make(title,
                                           style: .default) { [weak self] in
            self?.changeConversationView(id,
                                         in: namespace,
                                         changes: ["hidden": .bool(true)])
        })
        IMUI.presentDialog(alert,
                           on: self)
    }

    private func confirmRestoreConversation(
        _ id: String,
        in namespace: IMNamespace
    ) {
        let title = IMStrings.text("conversationListRestoreDisplayed")
        let alert = UIAlertController.make(title: title,
                                           message: nil,
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        alert.addAction(UIAlertAction.make(title,
                                           style: .default) { [weak self] in
            self?.restoreConversation(id,
                                      in: namespace)
        })
        IMUI.presentDialog(alert,
                           on: self)
    }

    private func restoreConversation(
        _ id: String,
        in namespace: IMNamespace
    ) {
        changeConversationView(id,
                               in: namespace,
                               changes: ["hidden": .bool(false)])
    }

    private func confirmConversationDeletion(
        _ id: String,
        in namespace: IMNamespace
    ) {
        confirmConversationDeletion([id],
                                    in: namespace,
                                    batch: false)
    }

    private func confirmConversationDeletion(
        _ ids: [String],
        in namespace: IMNamespace,
        batch: Bool
    ) {
        guard session.namespace == namespace,
              !ids.isEmpty else {
            return
        }
        let alert = UIAlertController.make(title: IMStrings.text("deleteAction"),
                                           message: IMStrings.text("conversationListDeleteHelp"),
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("deleteAction"),
                                           style: .destructive) { [weak self] in
            guard let self,
                  self.session.namespace == namespace,
                  !batch || self.isBatchEditing else {
                return
            }
            self.batchDeletionAlert = nil
            self.deleteConversations(ids,
                                     in: namespace,
                                     batch: batch)
        })
        if batch {
            batchDeletionAlert = alert
        }
        IMUI.presentDialog(alert,
                           on: self)
    }

    private func deleteConversations(
        _ ids: [String],
        in namespace: IMNamespace,
        batch: Bool
    ) {
        var failure: Error?
        for id in ids {
            do {
                try IMChatHistoryCutoff.clear(session.cachedMessages(id),
                                              conversation: id,
                                              namespace: namespace)
                try IMConversationListState.save(["deletedFromList": .bool(true)],
                                                 conversation: id,
                                                 in: namespace)
                (tabBarController as? IMRootVC)?.parkedChats.remove(id)
                try session.store.remove(id,
                                         collection: "drafts",
                                         namespace: namespace)
                selectedConversations.remove(id)
            } catch {
                failure = failure ?? error
            }
        }
        if batch,
           failure == nil {
            setBatchEditing(false)
        }
        applyFilter()
        if let failure {
            IMUI.alert(self,
                       message: failure.localizedDescription)
        }
    }

    private func changeConversationRead(
        _ conversation: IMJSON,
        in namespace: IMNamespace,
        markedRead: Bool
    ) {
        let id = conversation["id"].text
        perform { [weak self] in
            guard let self,
                  self.session.namespace == namespace else {
                return
            }
            if !markedRead || conversation["personalView"]["manualUnread"] == .bool(true) {
                try await self.writeConversationView(id,
                                                     in: namespace,
                                                     changes: ["manualUnread": .bool(!markedRead)])
            }
            if markedRead {
                let source = self.allItems.first {
                    $0["id"].text == id
                } ?? conversation
                try IMConversationListState.save(IMConversationListState.readChanges(for: source,
                                                                                     in: namespace),
                                                 conversation: id,
                                                 in: namespace)
            }
            await self.reload()
        }
    }

    private func changeConversationView(
        _ conversation: String,
        in namespace: IMNamespace,
        changes: [String: IMJSON]
    ) {
        perform { [weak self] in
            guard let self,
                  self.session.namespace == namespace else {
                return
            }
            try await self.writeConversationView(conversation,
                                                 in: namespace,
                                                 changes: changes)
            await self.reload()
            if self.conversationScope == .hidden,
               changes["hidden"] == .bool(false),
               self.items.isEmpty,
               self.navigationController?.topViewController === self {
                self.byIMPop()
            }
        }
    }

    private func writeConversationView(
        _ conversation: String,
        in namespace: IMNamespace,
        changes: [String: IMJSON]
    ) async throws {
        if session.personalStatesEnabled {
            let service = IMPersonalStateService()
            let current = try await service.read("view",
                                                 conversation: conversation)
            _ = try await service.changeView(changes,
                                             conversation: conversation,
                                             expected: current)
            await session.synchronizeAuthoritatively()
        } else {
            var fallback = IMConversationListState.states(in: namespace)[conversation]?["fallbackView"].fields ?? [:]
            fallback.merge(changes) { _, latest in
                latest
            }
            if changes["manualUnread"] != nil {
                fallback["manualUnreadGeneration"] = .string(UUID().uuidString)
            }
            try IMConversationListState.save(["fallbackView": .object(fallback)],
                                             conversation: conversation,
                                             in: namespace)
        }
    }

}
