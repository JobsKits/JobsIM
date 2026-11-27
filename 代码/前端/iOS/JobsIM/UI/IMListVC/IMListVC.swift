//
//  IMListVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import ESPullToRefresh
import JobsByUIKit
import JobsIMCore
import JobsIMTransport
import JobsSwiftBaseDefines
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
class IMListVC: IMBaseVC, UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate, UIGestureRecognizerDelegate {

    enum Kind {
        case conversations, contacts, saved
    }
    private let kind: Kind
    enum ConversationScope {
        case inbox, archive, hidden
    }
    private let conversationScope: ConversationScope
    private let pickSaved: ((IMJSON) -> Void)?
    private var isMessagesTab: Bool {
        return kind == .conversations
    }
    override var usesConversationAppearance: Bool { isMessagesTab }
    var messageListAction: UIButton? { nil }
    private var cellReuseIdentifier: String {
        return isMessagesTab ? IMConversationCell.messageListReuseIdentifier : "conversation"
    }
    private var items: [IMJSON] = []
    private var allItems: [IMJSON] = []
    private var draftPreviews: [String: String] = [:]
    var conversationActivityChanged: (() -> Void)?
    private var poll: Task<Void, Never>?
    private var filter = 0
    private var rowSwipeOpen = false
    private var pageGeneration = 0
    private var pageLoading = false
    private var pageCursor = "0"
    private var pageHasMore = false
    private var queryTask: Task<Void, Never>?
    private let messageLists = IMMessageListService()
    private var showingMessageResults: Bool {
        return kind == .saved || isMessagesTab && conversationScope == .inbox && !(search.text ?? "").isEmpty
    }
    private lazy var pageStatus = IMUI.label("", style: .caption1, color: IMUI.secondary)
    private lazy var connectionNote = IMUI.label("", style: .caption1, color: IMUI.secondary)
        .byAccessibilityIdentifier("messages.connectionStatus")
    private lazy var retryConnection = IMUI.button(IMStrings.text("retryConnection")) {
        IMSyncCoordinator.shared.retryConnection()
    }.byAccessibilityIdentifier("messages.retryConnection")
    private lazy var connectionStatus = UIStackView.jobsMake { [unowned self] stack in
        stack.byAxis(.horizontal).byAlignment(.center).bySpacing(8)
            .byAddArrangedSubviews([self.connectionNote, self.retryConnection]).byHidden(true)
    }
    private lazy var pageFooter = IMUI.stack(spacing: 6)
    private lazy var moreButton = IMUI.button(IMStrings.text("loadMore")) { [weak self] in
        self?.requestNextPage()
    }.byTitleFont(IMUI.font(.body))
    private lazy var table = UITableView.make()
        .byDelegate(self)
        .byDataSource(self)
        .byRowHeight(UITableView.automaticDimension)
        .byEstimatedRowHeight(isMessagesTab ? 72 : 94)
        .bySeparatorStyle(.none)
        .byBackgroundColor(isMessagesTab ? IMUI.conversationCanvas : IMUI.background)
    private lazy var search = UISearchBar.jobsMake {
        bar in
        let title = IMStrings.text("search")
        bar
            .bySearchBarStyle(isMessagesTab ? .minimal : bar.searchBarStyle)
            .byPlaceholder(title)
            .byDelegate(self)
        if isMessagesTab {
            bar.searchTextField.byAttributedPlaceholder(.make(
                string: title, attributes: [.foregroundColor: IMUI.secondary]))
                .byAccessibilityIdentifier("messages.search")
        }
    }
    private lazy var dismissSearchTap = UITapGestureRecognizer.byConfig { [weak self] (gesture: UITapGestureRecognizer) in
        guard let self, self.search.searchTextField.isFirstResponder,
            !self.search.bounds.contains(gesture.location(in: self.search))
        else {
            return
        }
        self.view.byEndEditing(true)
    }.byCancelsTouchesInView(false)
    private lazy var filters = UISegmentedControl.make([
        IMStrings.text("all"), IMStrings.text("unread"), IMStrings.text("groups"),
    ]).byAccessibilityIdentifier("messages.filters")
    private lazy var categoryPan = UIPanGestureRecognizer.byConfig { [weak self] (pan: UIPanGestureRecognizer) in
        self?.finishCategorySwipe(pan)
    }.byDelegate(self).byCancelsTouchesInView(false)
    private lazy var filterRow = UIView.jobsMake { _ in }
    private var filterLeft: Constraint?
    private var filterRight: Constraint?
    private var measuredSearchEdges: CGRect = .null
    private var unreadBadgeLeading: Constraint?
    private lazy var unreadBadge = IMUnreadCountBadge()
        .byAccessibilityIdentifier("messages.unreadCount")

    init(kind: Kind, conversationScope: ConversationScope = .inbox, pickSaved: ((IMJSON) -> Void)? = nil) {
        self.kind = kind
        self.conversationScope = conversationScope
        self.pickSaved = pickSaved
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        let titleKey: String
        switch conversationScope {
        /// Main feed and the original contact and saved lists.
        case .inbox:
            titleKey = kind == .conversations ? "messages" : kind == .contacts ? "contacts" : "mySaved"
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
        if isMessagesTab && conversationScope == .inbox {
            NotificationCenter.default.addObserver(self, selector: #selector(updateConnectionStatus),
                                                   name: IMSyncCoordinator.connectionStatusDidChange, object: nil)
            updateConnectionStatus()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let filterLeft, let filterRight, let unreadBadgeLeading, search.searchTextField.bounds.width > 0 else {
            return
        }
        let edges = search.searchTextField.convert(search.searchTextField.bounds, to: filterRow)
        guard measuredSearchEdges != edges else {
            return
        }
        measuredSearchEdges = edges
        filterLeft.update(offset: edges.minX)
        filterRight.update(offset: edges.maxX - filterRow.bounds.width)
        unreadBadgeLeading.update(offset: edges.width / CGFloat(filters.numberOfSegments) + 3)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if isMessagesTab, !showingMessageResults {
            renderCachedConversations()
        }
        updateConnectionStatus()
        poll?.cancel()
        poll = Task { [weak self] in
            await self?.reload()
            while !Task.isCancelled {
                if UIApplication.shared.applicationState == .active, self?.showingMessageResults == false {
                    await self?.reload(synchronize: !IMSyncCoordinator.shared.hasLiveConnection)
                }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if isMessagesTab, !session.demo {
            IMSyncCoordinator.shared.start()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        poll?.cancel()
        queryTask?.cancel()
    }

    func refreshIdentity() {
        guard isViewLoaded, isMessagesTab else {
            return
        }
        applyFilter()
    }

    private func assemble() {
        let header = IMUI.stack(spacing: isMessagesTab ? 4 : 10)
        if isMessagesTab {
            table.byAlwaysBounceVertical(true)
        }
        let caption = IMUI.label(
            IMStrings.text("live"), style: .subheadline, color: IMUI.green)
            .byHidden(isMessagesTab || session.isDemonstrationEnvironment)
        if conversationScope == .inbox, kind != .saved {
            header.byAddArrangedSubviews([caption, search])
        }
        if kind == .contacts {
            header.byAddArrangedSubview(
                IMUI.button(IMStrings.text("requests")) { [weak self] in
                    self?.navigationController?.pushViewController(IMContactRequestsVC(), animated: true)
                })
        }
        if isMessagesTab && conversationScope == .inbox {
            search.snp.makeConstraints { make in
                make.height.equalTo(48).priority(999)
            }
            filters.selectedSegmentIndex = 0
            filters.addTarget(self, action: #selector(changeFilter(_:)), for: .valueChanged)
            unreadBadge.isAccessibilityElement = true
            unreadBadge.accessibilityTraits = .staticText
            filterRow.accessibilityElements = [filters]
            filters.byAddTo(filterRow) { [unowned self] make in
                self.filterLeft = make.left.equalToSuperview().constraint
                self.filterRight = make.right.equalToSuperview().constraint
                make.bottom.equalToSuperview()
                make.top.equalToSuperview().offset(7).priority(999)
            }
            header.byAddArrangedSubviews([connectionStatus, filterRow])
            unreadBadge.byAddTo(filterRow) { [unowned self] make in
                make.top.greaterThanOrEqualToSuperview()
                make.centerY.equalTo(self.filters.snp.top).offset(2)
                self.unreadBadgeLeading = make.leading.equalTo(self.filters.snp.leading).constraint
            }
            if let messageListAction {
                header.byAddArrangedSubview(messageListAction)
                messageListAction.snp.makeConstraints { make in
                    make.height.greaterThanOrEqualTo(44).priority(999)
                }
            }
            table.byAccessibilityIdentifier("messages.list")
                .jobs_addGestureRetView(categoryPan)
        } else if conversationScope == .hidden {
            table.byAccessibilityIdentifier("messages.hiddenList")
        }
        header.byAddTo(content) {
            [unowned self] make in
            make.top.equalToSuperview().inset(isMessagesTab ? 0 : 24)
            make.leading.trailing.equalToSuperview().inset(isMessagesTab ? 8 : 24)
            if conversationScope != .inbox || kind == .saved {
                make.height.equalTo(0)
            }
        }
        pageFooter
            .byAddArrangedSubviews([pageStatus, moreButton])
            .byAddTo(content) {
                [unowned self] make in
                make.leading.trailing.equalToSuperview().inset(24)
                make.bottom.equalToSuperview().inset(8)
            }
        moreButton.snp.makeConstraints {
            make in
            make.height.greaterThanOrEqualTo(44).priority(999)
        }
        updatePageFooter()
        table.byAddTo(content) {
            [unowned self] make in
            make.top.equalTo(header.snp.bottom).offset(isMessagesTab ? 6 : 14)
            make.leading.trailing.equalToSuperview()
            make.bottom.equalTo(pageFooter.snp.top).offset(-6)
        }
        table.byKeyboardDismissMode(.onDrag)
        table.register(IMConversationCell.self, forCellReuseIdentifier: cellReuseIdentifier)
        view.jobs_addGestureRetView(dismissSearchTap)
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

    @objc private func changeFilter(_ sender: UISegmentedControl) {
        selectFilter(sender.selectedSegmentIndex)
    }

    private func selectFilter(_ index: Int) {
        filter = index
        filters.selectedSegmentIndex = index
        if rowSwipeOpen {
            table.setEditing(false, animated: false)
            rowSwipeOpen = false
        }
        view.byEndEditing(true)
        applyFilter()
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === categoryPan, !rowSwipeOpen, !showingMessageResults,
            !search.searchTextField.isFirstResponder else {
            return false
        }
        let velocity = categoryPan.velocity(in: table)
        guard abs(velocity.x) > abs(velocity.y) * 1.45 else {
            return false
        }
        let step = categoryStep(horizontal: velocity.x)
        guard (0..<filters.numberOfSegments).contains(filter + step) else {
            return false
        }
        let point = categoryPan.location(in: table)
        let translation = categoryPan.translation(in: table)
        let start = CGPoint(x: point.x - translation.x, y: point.y - translation.y)
        if step == 1, let indexPath = table.indexPathForRow(at: start), conversationRow(at: indexPath) != nil {
            // The leading strip pages the list. A swipe over the rest of a conversation keeps its native actions.
            let leading = table.effectiveUserInterfaceLayoutDirection == .rightToLeft
                ? table.bounds.maxX - start.x : start.x - table.bounds.minX
            return leading < 96
        }
        return true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return gestureRecognizer === categoryPan && otherGestureRecognizer === table.panGestureRecognizer
    }

    private func finishCategorySwipe(_ gesture: UIPanGestureRecognizer) {
        guard gesture.state == .ended, !showingMessageResults else {
            return
        }
        let translation = gesture.translation(in: table)
        guard abs(translation.x) >= 50, abs(translation.x) > abs(translation.y) * 1.45 else {
            return
        }
        let next = filter + categoryStep(horizontal: translation.x)
        if (0..<filters.numberOfSegments).contains(next) {
            selectFilter(next)
        }
    }

    private func categoryStep(horizontal: CGFloat) -> Int {
        let rightToLeft = table.effectiveUserInterfaceLayoutDirection == .rightToLeft
        return (rightToLeft ? horizontal > 0 : horizontal < 0) ? 1 : -1
    }

    private func applyFilter() {
        var filtered = allItems
        let namespace = session.namespace
        let cutoffs = IMChatHistoryCutoff.forAccount(namespace)
        if kind == .conversations && showingMessageResults {
            let byConversation = Dictionary(grouping: filtered, by: { $0["conversationId"].text })
            let visibleIDs = Set(byConversation.flatMap { conversation, results in
                IMChatHistoryCutoff.removeDeleted(results, conversation: conversation, namespace: namespace)
                    .map { $0["id"].text }
            })
            filtered = filtered.filter { value in
                guard visibleIDs.contains(value["id"].text) else {
                    return false
                }
                return cutoffs[value["conversationId"].text].map {
                    IMChatHistoryCutoff.includes(value, after: $0)
                } ?? true
            }
        }
        if isMessagesTab && !showingMessageResults {
            let drafts = (try? session.store.list("drafts", namespace: namespace)) ?? []
            draftPreviews = Dictionary(drafts.map {
                ($0["id"].text, $0["text"].text.trimmingCharacters(in: .whitespacesAndNewlines))
            }, uniquingKeysWith: { first, _ in first })
            let localStates = IMConversationListState.states(in: namespace)
            let conversations = allItems.compactMap { value -> IMJSON? in
                let id = value["id"].text
                let state = localStates[id] ?? .null
                let personal = session.personalStatesEnabled ? value["personalView"] : state["fallbackView"]
                let unread = IMConversationListState.countAfterExplicitRead(value, state: state, in: namespace)
                let projected = value.setting("personalView", personal).setting("unreadCount", unread)
                guard let cutoff = cutoffs[id] else {
                    return projected
                }
                let last = session.cachedMessages(id).last {
                    IMChatHistoryCutoff.includes($0, after: cutoff) && $0["deleted"] != .bool(true)
                }
                if state["deletedFromList"] == .bool(true), last == nil {
                    return nil
                }
                return projected.setting("lastMessage", last?["text"] ?? .string(""))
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
            filtered = IMPersonalStateService.displayedConversations(conversations, filter: scopeFilter)
            if conversationScope == .inbox {
                let count = IMPersonalStateService.displayedConversations(conversations, filter: 1).count
                unreadBadge.show(count: count)
                filterRow.accessibilityElements = count > 0 ? [filters, unreadBadge] : [filters]
            }
            if conversationScope == .inbox, filter == 0 {
                var folders: [IMJSON] = []
                if conversations.contains(where: {
                    $0["personalView"]["archived"] == .bool(true) && $0["personalView"]["hidden"] != .bool(true)
                }) {
                    folders.append(.object([
                        "id": .string(IMConversationCell.archiveRowID),
                        "title": .string(IMStrings.text("archiveFolder")),
                    ]))
                }
                if conversations.contains(where: { $0["personalView"]["hidden"] == .bool(true) }) {
                    folders.append(.object([
                        "id": .string(IMConversationCell.hiddenRowID),
                        "title": .string(IMStrings.text("conversationListHiddenFolder")),
                    ]))
                }
                filtered.insert(contentsOf: folders, at: 0)
            }
            if conversationScope == .inbox {
                conversationActivityChanged?()
            }
        }
        if isMessagesTab, !showingMessageResults, !filtered.isEmpty, filtered == items {
            // Revalidate visible avatars without restarting their playback on every sync tick.
            for indexPath in table.indexPathsForVisibleRows ?? [] where items.indices.contains(indexPath.row) {
                if let cell = table.cellForRow(at: indexPath) as? IMConversationCell {
                    configureRow(cell, with: items[indexPath.row])
                }
            }
            return
        }
        items = filtered
        table.reloadData()
        table.byReloadEmptyViewAuto()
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
            if !session.demo, IMSyncCoordinator.shared.connectionStatus == .connected {
                allItems = await session.conversationSnapshot(synchronize: synchronize)
            }
        /// 联系人只使用当前账户上下文。
        case .contacts:
            let query = search.text ?? ""
            allItems =
                query.isEmpty
                ? await session.contactsSnapshot(synchronize: synchronize)
                : await session.list(
                    "users?q=" + (query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""),
                    collection: "people-search")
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
        if isMessagesTab, !showingMessageResults {
            renderCachedConversations()
            return
        }
        let state = try? session.store.syncStateIfPresent(namespace: session.namespace)
        guard state?["restriction"].text.isEmpty == true, session.currentCredentialPair != nil else {
            allItems = []
            applyFilter()
            return
        }
        let conversations = (try? session.store.list("conversations", namespace: session.namespace)) ?? []
        let allowed = Set(
            conversations.map {
                $0["id"].text
            })
        if showingMessageResults {
            let global = Set((try? session.store.syncGlobalIDs(namespace: session.namespace)) ?? [])
            allItems = allItems.compactMap {
                value in
                guard !global.contains(value["id"].text), allowed.contains(value["conversationId"].text)
                else {
                    return nil
                }
                return session.cachedMessages(value["conversationId"].text).first {
                    $0["id"] == value["id"]
                }
            }
        } else if kind == .contacts {
            let peers = Set(
                ((try? session.store.list("contacts", namespace: session.namespace)) ?? []).map {
                    $0["id"].text
                })
            allItems.removeAll {
                !peers.contains($0["id"].text)
            }
        }
        applyFilter()
    }

    private func renderCachedConversations() {
        allItems = session.cachedConversationSnapshot()
        if view.window != nil {
            applyFilter()
        }
    }

    @objc private func updateConnectionStatus() {
        guard isMessagesTab && conversationScope == .inbox else {
            return
        }
        let status = IMSyncCoordinator.shared.connectionStatus
        let key = session.demo ? nil : status.titleKey
        connectionNote.byText(key.map(IMStrings.text) ?? "")
        retryConnection.byHidden(status != .failed)
        connectionStatus.byHidden(key == nil)
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        queryTask?.cancel()
        pageGeneration += 1
        pageLoading = false
        if kind == .conversations {
            allItems = []
            pageHasMore = false
            applyFilter()
            updatePageFooter()
            queryTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else {
                    return
                }
                await self?.reload()
            }
            return
        }
        if kind == .contacts && !searchText.isEmpty {
            Task { [weak self] in
                guard let self else {
                    return
                }
                let encoded =
                    searchText.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
                let results = await self.session.list("users?q=" + encoded, collection: "people-search")
                guard self.search.text == searchText else {
                    return
                }
                self.allItems = results
                self.applyFilter()
            }
        } else {
            Task {
                await reload()
            }
        }
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        queryTask?.cancel()
        view.byEndEditing(true)
        Task { [weak self] in
            await self?.reload()
        }
    }

    private func loadMessagePage(reset: Bool) async {
        guard showingMessageResults else {
            return
        }
        if reset {
            pageGeneration += 1
            pageCursor = "0"
            pageHasMore = false
            pageLoading = false
        }
        guard !pageLoading, reset || pageHasMore else {
            return
        }
        let generation = pageGeneration
        let namespace = session.namespace
        let query = search.text ?? ""
        pageLoading = true
        pageStatus.byText(IMStrings.text("loadingMessages"))
        updatePageFooter()
        defer {
            if generation == pageGeneration {
                pageLoading = false
                updatePageFooter()
            }
        }
        do {
            let page = try await messageLists.page(
                favorites: kind == .saved, query: query, cursor: pageCursor)
            guard generation == pageGeneration, namespace == session.namespace,
                kind == .saved || search.text == query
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
            guard generation == pageGeneration, namespace == session.namespace else {
                return
            }
            if let denied = error as? IMAPIError, [401, 403, 404, 409].contains(denied.status) {
                allItems = []
                pageHasMore = false
                applyFilter()
            } else {
                allItems = allItems.map {
                    value in
                    guard IMForwardService.isForward(value) else {
                        return value
                    }
                    var fields = value.fields
                    for key in ["text", "attachmentId", "attachmentURL", "forwardAdmission"] {
                        fields.removeValue(forKey: key)
                    }
                    fields["contentUnavailable"] = .bool(true)
                    return .object(fields)
                }
                applyFilter()
            }
            pageStatus.byText(IMStrings.text("error") + " · " + IMStrings.text("reload"))
        }
    }

    private func updatePageFooter() {
        let hasNextPage = showingMessageResults && pageHasMore
        if hasNextPage, table.footer == nil {
            table.pullUp({ [weak self] in
                self?.requestNextPage(fromPullUp: true)
            }) { animator in
                animator.loadingMoreDescription = IMStrings.text("loadMore")
                animator.loadingDescription = IMStrings.text("loadingMessages")
            }
        }
        if let footer = table.footer, footer.isHidden == hasNextPage {
            footer.byHidden(!hasNextPage)
        }
        moreButton
            .byTitle(IMStrings.text(pageLoading ? "loadingMessages" : "loadMore"))
            .byEnabled(!pageLoading)
            .byHidden(!showingMessageResults || !pageHasMore && !pageLoading)
        pageStatus.byHidden(pageStatus.text?.isEmpty != false)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell =
            tableView.dequeueReusableCell(withIdentifier: cellReuseIdentifier, for: indexPath)
            as! IMConversationCell
        var value = items[indexPath.row]
        if showingMessageResults {
            let metadata = (try? session.store.list("conversations", namespace: session.namespace))?.first {
                $0["id"] == value["conversationId"]
            }
            value = value.setting(
                "title", .string(metadata?.firstText("title", "displayName") ?? IMStrings.text("messages"))
            )
            .setting("lastMessage", value["text"])
        }
        configureRow(cell, with: value)
        return cell
    }

    private func configureRow(_ cell: IMConversationCell, with value: IMJSON) {
        let isOwnConversation = isMessagesTab && !showingMessageResults && value["kind"].text == "self"
        let ownProfile = isOwnConversation ? session.displayedUser : nil
        let title = ownProfile?.firstText("displayName", "username") ?? ""
        let displayed = title.isEmpty ? value : value.setting("title", .string(title))
        let draft = isMessagesTab && !showingMessageResults ? draftPreviews[value["id"].text] ?? "" : ""
        cell.configure(displayed, avatarProfile: ownProfile, draft: draft)
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        view.byEndEditing(true)
        let item = items[indexPath.row]
        let id = item["id"].text
        if IMConversationCell.isFolder(id) {
            let scope: ConversationScope = id == IMConversationCell.archiveRowID ? .archive : .hidden
            let page = IMListVC(kind: .conversations, conversationScope: scope)
            page.hidesBottomBarWhenPushed = true
            navigationController?.pushViewController(page, animated: true)
        } else if kind == .contacts {
            createDirect(item)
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
                    if self.session.namespace == namespace, IMForwardService.isForward(item) {
                        self.allItems = self.allItems.map {
                            value in
                            guard value["id"] == item["id"] else {
                                return value
                            }
                            var fields = value.fields
                            for key in ["text", "attachmentId", "attachmentURL", "forwardAdmission"] {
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
                if self.kind == .saved, let pickSaved = self.pickSaved {
                    if self.navigationController?.topViewController === self {
                        pickSaved(source.message)
                    }
                    return
                }
                self.allItems = self.allItems.map {
                    $0["id"] == item["id"] ? source.message : $0
                }
                self.applyFilter()
                self.navigationController?.pushViewController(
                    IMChatVC(conversation: source.conversation, focusMessageID: source.message["id"].text),
                    animated: true)
            }
        } else if conversationScope == .hidden {
            confirmRestoreConversation(id, in: session.namespace)
        } else {
            navigationController?.pushViewController(IMChatVC(conversation: item), animated: true)
        }
    }

    func tableView(_ tableView: UITableView,
                   contextMenuConfigurationForRowAt indexPath: IndexPath,
                   point: CGPoint) -> UIContextMenuConfiguration? {
        guard let conversation = conversationRow(at: indexPath) else {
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
                    self?.restoreConversation(id, in: namespace)
                }
                return UIMenu.make(children: [restore])
            }
            let actions = [
                UIAction.make(title: IMStrings.text(unread ? "conversationListMarkRead" : "conversationListMarkUnread"),
                              image: (unread ? "envelope.open" : "envelope.badge").sysImg) { [weak self] _ in
                    self?.changeConversationRead(conversation, in: namespace, markedRead: unread)
                },
                UIAction.make(title: IMStrings.text(pinned ? "unpinChat" : "pinChat"),
                              image: (pinned ? "pin.slash" : "pin").sysImg) { [weak self] _ in
                    self?.changeConversationView(id, in: namespace, changes: ["pinnedRank": pinned ? .null : .number(0)])
                },
                UIAction.make(title: IMStrings.text("deleteAction"), image: "trash".sysImg,
                              attributes: .destructive) { [weak self] _ in
                    self?.confirmConversationDeletion(id, in: namespace)
                },
            ]
            return UIMenu.make(children: actions)
        }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
        -> UISwipeActionsConfiguration? {
        guard let conversation = conversationRow(at: indexPath) else {
            return nil
        }
        let id = conversation["id"].text
        let namespace = session.namespace
        if conversationScope == .hidden {
            let restore = UIContextualAction.makeConversationAction(
                title: IMStrings.text("conversationListRestoreDisplayed"), image: "eye".sysImg, color: IMUI.greenFill
            ) { [weak self] in
                self?.restoreConversation(id, in: namespace)
            }
            return UISwipeActionsConfiguration.makeContactActions([restore])
        }
        let unread = IMConversationCell.unreadCount(conversation) > 0
        let readAction = UIContextualAction.makeConversationAction(
            title: IMStrings.text(unread ? "conversationListMarkRead" : "conversationListMarkUnread"),
            image: (unread ? "envelope.open" : "envelope.badge").sysImg, color: IMUI.greenFill
        ) { [weak self] in
            self?.changeConversationRead(conversation, in: namespace, markedRead: unread)
        }
        let hide = UIContextualAction.makeConversationAction(
            title: IMStrings.text("conversationListHide"), image: "eye.slash".sysImg, color: JobsCor.systemGray
        ) { [weak self] in
            self?.confirmHideConversation(id, in: namespace)
        }
        let delete = UIContextualAction.makeConversationAction(
            title: IMStrings.text("deleteAction"), image: "trash".sysImg,
            color: JobsCor.systemRed, destructive: true
        ) { [weak self] in
            self?.confirmConversationDeletion(id, in: namespace)
        }
        return UISwipeActionsConfiguration.makeContactActions([delete, hide, readAction])
    }

    func tableView(_ tableView: UITableView, willBeginEditingRowAt indexPath: IndexPath) {
        rowSwipeOpen = true
    }

    func tableView(_ tableView: UITableView, didEndEditingRowAt indexPath: IndexPath?) {
        rowSwipeOpen = false
    }

    private func conversationRow(at indexPath: IndexPath) -> IMJSON? {
        guard isMessagesTab, !showingMessageResults, items.indices.contains(indexPath.row) else {
            return nil
        }
        let item = items[indexPath.row]
        let id = item["id"].text
        return !id.isEmpty && !IMConversationCell.isFolder(id) ? item : nil
    }

    private func confirmHideConversation(_ id: String, in namespace: IMNamespace) {
        guard session.namespace == namespace else {
            return
        }
        let title = IMStrings.text("conversationListHide")
        let alert = UIAlertController.make(title: title, message: IMStrings.text("conversationListHideConfirmation"),
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(UIAlertAction.make(title, style: .default) { [weak self] in
            self?.changeConversationView(id, in: namespace, changes: ["hidden": .bool(true)])
        })
        IMUI.presentDialog(alert, on: self)
    }

    private func confirmRestoreConversation(_ id: String, in namespace: IMNamespace) {
        let title = IMStrings.text("conversationListRestoreDisplayed")
        let alert = UIAlertController.make(title: title, message: nil, style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(UIAlertAction.make(title, style: .default) { [weak self] in
            self?.restoreConversation(id, in: namespace)
        })
        IMUI.presentDialog(alert, on: self)
    }

    private func restoreConversation(_ id: String, in namespace: IMNamespace) {
        changeConversationView(id, in: namespace, changes: ["hidden": .bool(false)])
    }

    private func confirmConversationDeletion(_ id: String, in namespace: IMNamespace) {
        guard session.namespace == namespace else {
            return
        }
        let alert = UIAlertController.make(
            title: IMStrings.text("deleteAction"), message: IMStrings.text("conversationListDeleteHelp"), style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("deleteAction"), style: .destructive) { [weak self] in
            guard let self, self.session.namespace == namespace else {
                return
            }
            do {
                try IMChatHistoryCutoff.clear(self.session.cachedMessages(id), conversation: id, namespace: namespace)
                try IMConversationListState.save(["deletedFromList": .bool(true)], conversation: id, in: namespace)
                try self.session.store.remove(id, collection: "drafts", namespace: namespace)
                self.applyFilter()
            } catch {
                IMUI.alert(self, message: error.localizedDescription)
            }
        })
        IMUI.presentDialog(alert, on: self)
    }

    private func changeConversationRead(_ conversation: IMJSON, in namespace: IMNamespace, markedRead: Bool) {
        let id = conversation["id"].text
        perform { [weak self] in
            guard let self, self.session.namespace == namespace else {
                return
            }
            if !markedRead || conversation["personalView"]["manualUnread"] == .bool(true) {
                try await self.writeConversationView(id, in: namespace, changes: ["manualUnread": .bool(!markedRead)])
            }
            if markedRead {
                let source = self.allItems.first { $0["id"].text == id } ?? conversation
                try IMConversationListState.save(IMConversationListState.readChanges(for: source, in: namespace),
                                                 conversation: id, in: namespace)
            }
            await self.reload()
        }
    }

    private func changeConversationView(_ conversation: String,
                                        in namespace: IMNamespace,
                                        changes: [String: IMJSON]) {
        perform { [weak self] in
            guard let self, self.session.namespace == namespace else {
                return
            }
            try await self.writeConversationView(conversation, in: namespace, changes: changes)
            await self.reload()
            if self.conversationScope == .hidden, changes["hidden"] == .bool(false), self.items.isEmpty,
               self.navigationController?.topViewController === self {
                self.navigationController?.popViewController(animated: true)
            }
        }
    }

    private func writeConversationView(_ conversation: String, in namespace: IMNamespace,
                                       changes: [String: IMJSON]) async throws {
        if session.personalStatesEnabled {
            let service = IMPersonalStateService()
            let current = try await service.read("view", conversation: conversation)
            _ = try await service.changeView(changes, conversation: conversation, expected: current)
            await session.synchronizeAuthoritatively()
        } else {
            var fallback = IMConversationListState.states(in: namespace)[conversation]?["fallbackView"].fields ?? [:]
            fallback.merge(changes) { _, latest in latest }
            try IMConversationListState.save(["fallbackView": .object(fallback)], conversation: conversation, in: namespace)
        }
    }

    private func createDirect(_ person: IMJSON) {
        perform { [weak self] in
            guard let self else {
                return
            }
            let original = self.session.namespace
            let result = try await self.session.directConversation(user: person)
            guard self.session.namespace == original else {
                return
            }
            self.navigationController?.pushViewController(IMChatVC(conversation: result), animated: true)
        }
    }
}
