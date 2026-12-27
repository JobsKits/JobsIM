//
//  IMContactsVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit
import SnapKit               // 自动布局约束
import GKNavigationBarSwift  // 自定义导航栏与页面转场
import JobsToast             // 短时提示
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMContactsVC: IMBaseVC,
                          UITableViewDataSource,
                          UITableViewDelegate,
                          UISearchBarDelegate,
                          UIGestureRecognizerDelegate {

    enum Mode {

        case contacts, groups
    }
    private struct DestinationRow {

        let button: UIButton
        let title: UILabel
        let tile: UIView
        let icon: UIImageView
        let chevron: UIImageView?
    }
    private let mode: Mode
    private let indexWidth: CGFloat = 26

    var floatingButtonInset: CGFloat {
        return mode == .contacts ? indexWidth : 0
    }

    private let boundNamespace = IMSession.shared.namespace
    private let boundFamily = IMSession.shared.currentCredentialPair?.familyID
    private var people: [IMJSON] = []
    private var presence: [String: Bool] = [:]
    private var presencePolling: Task<Void, Never>?
    private var groups: [String: [IMJSON]] = [:]
    private var destinationCounts = [0,
                                     0,
                                     0]
    private var hasRecentlyAddedRequests = false
    private var showsStarredContacts = true
    private static let starredSectionKey = "🌟"
    private var contactLeading: CGFloat = 12
    private weak var navigationActions: UIStackView?
    private var navigationTitleCenter: Constraint?
    override var hidesNavigationSeparator: Bool {
        mode == .contacts
    }
    private lazy var contactsNavigationTitle = IMRootVC.makeNavigationTitle(screenTitle,
                                                                            symbol: IMRootVC.contactsSymbol)
    private let destinations: [(key: String, outline: String, filled: String, tint: UIColor)] = [("newFriends", "person.badge.plus", "person.fill.badge.plus", IMUI.newFriendsIcon),
                                                                                                 ("groupChats", "person.2", "person.2.fill", IMUI.groupChatsIcon),
                                                                                                 ("starredFriends", "star", "star.fill", IMUI.starredFriendsIcon),]
    private let indexTitles =
        [IMContactsVC.starredSectionKey]
        + "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map {
            String($0)
        } + ["#"]
    private lazy var inboxRefresh = IMContactsRefresh(isCurrent: { [weak self] in
        self?.ownsContacts == true
    },
                                                      load: { [weak self] _ in
                                                          await self?.session.contactRequestsSnapshot() ?? []
                                                      },
                                                      apply: { [weak self] _ in
                                                          guard let self else {
                                                              return
                                                          }
                                                          updateDestinationCounts(stars: IMContactLocalStars.ids(session: session))
                                                      })
    private lazy var refresh = IMContactsRefresh(isCurrent: { [weak self] in
        guard let self else {
            return false
        }
        return self.ownsContacts
    },
                                                 load: { [weak self] synchronize in
                                                     guard let self else {
                                                         return []
                                                     }
                                                     if self.mode == .groups {
                                                         return await self.session.refreshGroups()
                                                     }
                                                     let contacts = await self.session.contactsSnapshot(synchronize: synchronize)
                                                     _ = await self.session.refreshGroups()
                                                     return contacts
                                                 },
                                                 apply: { [weak self] rows in
                                                     guard let self else {
                                                         return
                                                     }
                                                     let previous = people.map {
                                                         $0["id"].text
                                                     }
                                                     people = rows
                                                     applyFilter()
                                                     if previous != rows.map({
                                                         $0["id"].text
                                                     }),
                                                        view.window != nil {
                                                         startPresencePolling()
                                                     }
                                                 },
                                                 didFinish: { [weak self] in
                                                     self?.table.pullDownStop()
                                                 })
    private lazy var table = UITableView.make()
        .byRegisterCellOnID(CellCls: IMConversationCell.self,
                            ID: "contact")
        .byDelegate(self)
        .byDataSource(self)
        .byRowHeight(UITableView.automaticDimension)
        .byEstimatedRowHeight(90)
        .bySeparatorStyle(mode == .groups ? .singleLine : .none)
        .byBackgroundColor(IMUI.background)
        .byKeyboardDismissMode(.interactive)
        .byAccessibilityIdentifier("contacts.list")
    private lazy var sectionIndex = IMContactSectionIndex.make(keys: indexTitles) { [weak self] index in
        guard let self else {
            return
        }
        let isStarredIndex = self.mode == .contacts && index == 0
        if isStarredIndex,
           !self.showsStarredContacts,
           self.destinationCounts[2] > 0 {
            self.toggleStarredSection()
        }
        let section = isStarredIndex ? 0 : index + self.contactSectionOffset
        guard !self.rows(in: section).isEmpty else {
            return
        }
        self.view.byEndEditing(true)
        self.table.scrollToRow(at: IndexPath(row: 0,
                                             section: section),
                               at: .top,
                               animated: false)
    }
    private lazy var search = UISearchBar.jobsMake {
        let placeholder = IMStrings.text("searchContacts")
        $0.bySearchBarStyle(.minimal)
            .byBackgroundColor(JobsCor.clear)
            .byPlaceholder(placeholder)
            .byDelegate(self)
        IMUI.styleSearch($0.searchTextField,
                         placeholder: placeholder)
    }
    private lazy var searchEntry = IMUI.searchEntry(identifier: "contacts.searchEntry") { [weak self] in
        self?.openContactSearch()
    }
    private lazy var navigationSearch = IMUI.button("") { [weak self] in
        self?.openContactSearch()
    }
    .byImage("magnifyingglass".sysImg)
        .byAccessibilityLabel(IMStrings.text("search"))
        .byAccessibilityIdentifier("contacts.navigationSearch")
        .byAlpha(0)
        .byUserInteractionEnabled(false)
    private lazy var header = UIView.jobsMake {
        $0.byBackgroundColor(IMUI.background)
    }
    private lazy var add = IMUI.button("") { [weak self] in
        guard let self else {
            return
        }
        self.view.byEndEditing(true)
        self.byIMPush(IMAddFriendVC())
    }
    .byImage("person.badge.plus".sysImg)
        .byAccessibilityLabel(IMStrings.text("addFriend"))
        .byAccessibilityIdentifier("contacts.addFriend")
    private lazy var headerStack = IMUI.stack(spacing: 8)
    private var destinationRows: [DestinationRow] = []
    private lazy var dismissSearchTap = UITapGestureRecognizer.byConfig { [weak self] (_: UITapGestureRecognizer) in
        self?.view.byEndEditing(true)
    }
        .byDelegate(self)
        .byCancelsTouchesInView(false)

    init(mode: Mode = .contacts) {
        self.mode = mode
        super.init(nibName: nil,
                   bundle: nil)
        hidesBottomBarWhenPushed = mode != .contacts
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text(mode == .groups ? "groupChats" : "contacts")
        if mode == .contacts {
            rightActions = [navigationSearch,
                            add]
        }
        super.viewDidLoad()
        if mode != .groups {
            onNotification(IMPresence.didPublish.rawValue,
                           object: IMPresence.shared,
                           queue: .main) { [weak self] _ in
                self?.refreshPublishedPresence()
            }
        }
        if mode == .contacts {
            navigationActions = gk_navRightBarButtonItems?.first?.customView as? UIStackView
            removeNavigationSearch()
            gk_navTitle = nil
            gk_navigationBar.byAccessibilityIdentifier(screenTitle)
        }
        if mode != .contacts {
            search.byAddTo(content) { make in
                make.top.equalToSuperview()
                make.leading.equalToSuperview().inset(4)
                make.trailing.equalToSuperview().inset(12)
                make.height.greaterThanOrEqualTo(48)
            }
        }
        table.byAddTo(content) { make in
            make.leading.trailing.bottom.equalToSuperview()
            if self.mode == .contacts {
                make.top.equalToSuperview()
            } else {
                make.top.equalTo(self.search.snp.bottom)
            }
        }
        sectionIndex.byAddTo(content) { make in
            make.trailing.equalToSuperview().inset(3)
            make.centerY.equalTo(self.table)
            make.top.greaterThanOrEqualTo(self.table).offset(3)
            make.bottom.lessThanOrEqualTo(self.table).inset(3)
            make.height.equalTo(self.sectionIndex.preferredHeight).priority(999)
            make.width.equalTo(self.indexWidth)
        }
        if mode == .contacts {
            searchEntry.byAddTo(header) { make in
                make.top.equalToSuperview()
                make.leading.equalToSuperview().offset(self.contactLeading)
                make.trailing.equalToSuperview().inset(12)
                make.height.equalTo(44)
            }
            for (index, destination) in destinations.enumerated() {
                let row = makeDestinationRow(index,
                                             key: destination.key,
                                             symbol: destination.outline)
                destinationRows.append(row)
                headerStack.byAddArrangedSubview(row.button)
            }
            headerStack.byAddTo(header) { [unowned self] make in
                make.top.equalTo(self.searchEntry.snp.bottom).offset(4)
                make.bottom.equalToSuperview().inset(10)
                make.trailing.equalToSuperview().inset(32)
                make.leading.equalToSuperview().offset(self.contactLeading)
            }
            table.byTableHeaderView(header)
            table.byEmptyAutoDisabled(true)
            applyFilter()
        } else {
            table.byEmptyButtonProvider { [weak self] in
                IMUI.emptyButton {
                    self?.table.pullDownStart()
                }
            }
        }
        IMUI.installPullRefresh(on: table) { [weak self] in
            self?.reloadContacts()
        }
        if mode != .contacts {
            view.jobs_addGestureRetView(dismissSearchTap)
        }
    }

    private func makeDestinationRow(
        _ index: Int,
        key: String,
        symbol: String
    ) -> DestinationRow {
        let button = IMUI.button("") { [weak self] in
            self?.openDestination(index)
        }
        .byAccessibilityIdentifier("contacts." + key)
        let tile = UIView.jobsMake {
            $0.byBackgroundColor(IMUI.selection)
                .byCornerRadius(10)
                .byUserInteractionEnabled(false)
                .byAddTo(button) { make in
                    make.leading.equalToSuperview()
                    make.centerY.equalToSuperview()
                    make.size.equalTo(36)
                    make.top.greaterThanOrEqualToSuperview().offset(5)
                }
        }
        let icon = UIImageView.jobsMake {
            $0.byImage(symbol.sysImg)
                .byContentMode(.scaleAspectFit)
                .byAddTo(tile) { make in
                    make.center.equalToSuperview()
                    make.size.equalTo(25)
                }
        }
        let chevron: UIImageView? = key == "starredFriends" ? UIImageView.jobsMake { image in
            image.byContentMode(.center)
                .byUserInteractionEnabled(false)
                .byAddTo(button) { make in
                    make.centerY.equalToSuperview()
                    make.trailing.equalToSuperview().inset(4)
                    make.size.equalTo(22)
                }
        } : nil
        let title = IMUI.label(IMStrings.text(key),
                               style: .headline)
            .byUserInteractionEnabled(false)
            .byAddTo(button) { make in
                make.leading.equalTo(tile.snp.trailing).offset(12)
                if let chevron {
                    make.trailing.equalTo(chevron.snp.leading).offset(-8)
                } else {
                    make.trailing.equalToSuperview()
                }
                make.centerY.equalToSuperview()
                make.top.greaterThanOrEqualToSuperview().offset(4)
            }
        return DestinationRow(button: button,
                              title: title,
                              tile: tile,
                              icon: icon,
                              chevron: chevron)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if mode != .contacts,
           search.searchTextField.bounds.width > 0 {
            let leading = search.searchTextField.convert(search.searchTextField.bounds,
                                                         to: content).minX
            if leading >= 0,
               abs(leading - contactLeading) > 0.5 {
                contactLeading = leading
                for case let cell as IMConversationCell in table.visibleCells {
                    cell.setContactInsets(leading: leading,
                                          trailing: 34)
                }
            }
        }
        guard mode == .contacts,
              table.bounds.width > 0 else {
            return
        }
        installCenteredNavigationTitle()
        let width = table.bounds.width
        let height = ceil(header.systemLayoutSizeFitting(CGSize(width: width,
                                                                height: 0),
                                                         withHorizontalFittingPriority: .required,
                                                         verticalFittingPriority: .fittingSizeLevel).height)
        if header.frame.width != width || header.frame.height != height {
            header.byFrame(CGRect(x: 0,
                                  y: 0,
                                  width: width,
                                  height: height))
            table.byTableHeaderView(header)
        }
        updateNavigationSearch(animated: false)
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if mode == .contacts {
            installCenteredNavigationTitle()
        }
        applyFilter()
        (tabBarController as? IMRootVC)?.parkedChats.layout()
        startPresencePolling()
    }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadContacts()
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        view.byEndEditing(true)
    }
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        refresh.cancel()
        if mode == .contacts {
            inboxRefresh.cancel()
        }
        presencePolling?.cancel()
        presencePolling = nil
        presence = [:]
    }
    override func syncProjectionChanged() {
        if mode == .groups,
           ownsContacts,
           isViewLoaded {
            applyFilter()
        }
        refresh.projectionChanged()
        if mode == .contacts {
            inboxRefresh.projectionChanged()
        }
    }

    func refreshIdentity() {
        guard isViewLoaded,
              session.namespace == boundNamespace else {
            return
        }
        applyFilter()
    }

    private func reloadContacts() {
        refresh.reload()
        if mode == .contacts {
            inboxRefresh.reload()
        }
    }

    private var ownsContacts: Bool {
        return session.namespace == boundNamespace && session.currentCredentialPair?.familyID == boundFamily
    }

    private func startPresencePolling() {
        presencePolling?.cancel()
        guard mode != .groups,
              !session.demo else {
            return
        }
        presencePolling = Task { [weak self] in
            while !Task.isCancelled {
                if UIApplication.shared.applicationState == .active {
                    await self?.refreshPresence()
                }
                do {
                    try await Task.sleep(for: .seconds(20))
                } catch {
                    return
                }
            }
        }
    }

    private func refreshPublishedPresence() {
        guard viewIfLoaded?.window != nil else {
            return
        }
        Task { [weak self] in
            await self?.refreshPresence()
        }
    }

    private func refreshPresence() async {
        guard session.namespace == boundNamespace else {
            return
        }
        let ids = people.map {
            $0["id"].text
        } + [ownContact["id"].text]
        let statuses = try? await IMPresence.shared.statuses(for: ids)
        guard !Task.isCancelled,
              view.window != nil,
              session.namespace == boundNamespace else {
            return
        }
        presence = statuses ?? [:]
        for path in table.indexPathsForVisibleRows ?? [] where rows(in: path.section).indices.contains(path.row) {
            if let cell = table.cellForRow(at: path) as? IMConversationCell {
                updatePresence(for: item(at: path),
                               in: cell)
            }
        }
    }

    private func updatePresence(
        for person: IMJSON,
        in cell: IMConversationCell
    ) {
        let id = person["id"].text
        let isCurrentUser = mode == .contacts && id == ownContact["id"].text
        cell.setContactPresence(mode == .groups ? nil : presence[id.lowercased()],
                                isCurrentUser: isCurrentUser)
    }

    private func applyFilter() {
        let stars = IMContactLocalStars.ids(session: session)
        let query = mode == .contacts ? "" : IMUI.searchQuery(search.text)
        let candidates = mode == .groups ? IMChatHistoryCutoff.listedGroups(people) : people
        let visible = candidates.filter { item in
            (mode == .groups || item["id"] != session.user["id"])
                && (query.isEmpty
                    || IMUI.match(query,
                                  in: item.firstText("displayName",
                                                     "title",
                                                     "username")) != nil
                    || IMUI.match(query,
                                  in: "@" + item["username"].text) != nil)
        }
        groups = Dictionary(grouping: visible) { item in
            mode != .groups && stars.contains(item["id"].text)
                ? Self.starredSectionKey : Self.sectionKey(item.firstText("displayName",
                                                                          "title",
                                                                          "username"))
        }.mapValues {
            $0.sorted {
                $0.firstText("displayName",
                             "title",
                             "username").localizedStandardCompare(
                    $1.firstText("displayName",
                                 "title",
                                 "username")) == .orderedAscending
            }
        }
        if mode == .contacts {
            updateDestinationCounts(stars: stars)
        }
        sectionIndex.updateAvailable(IndexSet(indexTitles.indices.filter {
            groups[indexTitles[$0]]?.isEmpty == false
        }))
        guard table.window != nil else {
            return
        }
        table.reloadData()
        if mode != .contacts {
            table.byReloadEmptyViewAuto(animated: false)
        }
    }
    private func updateDestinationCounts(stars: Set<String>) {
        let conversations = ownsContacts ? session.cachedGroups() : []
        let requests = session.cachedContactRequests(namespace: boundNamespace)
        hasRecentlyAddedRequests = !IMContactRequestsVC.incoming(requests,
                                                                 user: session.user,
                                                                 namespace: boundNamespace,
                                                                 scope: .recentlyAdded).isEmpty
        destinationCounts = [IMContactRequestsVC.pendingRequesterCount(requests,
                                                                       user: session.user,
                                                                       namespace: boundNamespace),
                             IMChatHistoryCutoff.listedGroups(conversations).count,
                             people.filter {
                                 $0["id"] != session.user["id"] && stars.contains($0["id"].text)
                             }.count,]
        let language = IMStrings.effectiveLanguage
        let locale = Locale(identifier: language)
        for (index, row) in destinationRows.enumerated() {
            let destination = destinations[index]
            let count = destinationCounts[index]
            let enabled = canOpenDestination(index)
            let hasItems = count > 0
            let formatted = count.formatted(.number.locale(locale))
            let suffix = language.hasPrefix("zh") ? "（" + formatted + "）" : " (" + formatted + ")"
            let text = IMStrings.text(destination.key) + suffix
            row.button.byAccessibilityLabel(text)
                .byEnabled(enabled)
            row.title.byText(text)
                .byTextColor(enabled ? IMUI.foreground : IMUI.secondary)
            row.tile.byBackgroundColor(hasItems ? IMUI.selection : IMUI.panel)
            row.icon.byImage((hasItems ? destination.filled : destination.outline).sysImg)
                .byTintColor(hasItems ? destination.tint : IMUI.secondary)
            if let chevron = row.chevron {
                let expanded = showsStarredContacts
                chevron.byImage((expanded ? "chevron.up" : "chevron.down").sysImg(pointSize: 13,
                                                                                  weight: .semibold))
                    .byTintColor(IMUI.secondary)
                    .byHidden(!hasItems)
                row.button.accessibilityValue = hasItems ? IMStrings.text(expanded ? "settingsExpanded" : "settingsCollapsed") : nil
            }
        }
    }

    private func canOpenDestination(_ index: Int) -> Bool {
        return destinationCounts[index] > 0 || index == 0 && hasRecentlyAddedRequests
    }

    static func sectionKey(_ name: String) -> String {
        guard let first = name.unicodeScalars.first,
              !CharacterSet.whitespacesAndNewlines.contains(first),
              !(first.properties.isEmojiPresentation || first.properties.isEmoji && first.value > 127)
        else {
            return "#"
        }
        let latin = (name.applyingTransform(.toLatin,
                                            reverse: false) ?? name)
            .folding(options: [.diacriticInsensitive, .caseInsensitive],
                     locale: Locale(identifier: "en_US_POSIX")).uppercased()
        guard let scalar = latin.unicodeScalars.first,
              (65...90).contains(scalar.value) else {
            return "#"
        }
        return String(scalar)
    }
    private func openDestination(_ index: Int) {
        view.byEndEditing(true)
        guard ownsContacts,
              canOpenDestination(index) else {
            return
        }
        if index == 2 {
            toggleStarredSection()
            return
        }
        let controller: UIViewController = index == 0 ? IMContactRequestsVC() : IMContactsVC(mode: .groups)
        controller.hidesBottomBarWhenPushed = true
        byIMPush(controller)
    }

    private func toggleStarredSection() {
        showsStarredContacts.toggle()
        updateDestinationCounts(stars: IMContactLocalStars.ids(session: session))
        table.reloadSections(IndexSet(integer: 0),
                             with: UIAccessibility.isReduceMotionEnabled ? .none : .automatic)
    }
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        let insideSearch = touch.view?.isDescendant(of: search) ?? false
        return search.searchTextField.isFirstResponder && !insideSearch
    }
    func searchBar(
        _ searchBar: UISearchBar,
        textDidChange searchText: String
    ) {
        applyFilter()
    }
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        view.byEndEditing(true)
    }
    func numberOfSections(in tableView: UITableView) -> Int {
        indexTitles.count + contactSectionOffset
    }
    func tableView(
        _ tableView: UITableView,
        titleForHeaderInSection section: Int
    ) -> String? {
        guard mode != .contacts || section > 1 else {
            return nil
        }
        let index = section - contactSectionOffset
        guard indexTitles.indices.contains(index),
              !rows(in: section).isEmpty else {
            return nil
        }
        return indexTitles[index]
    }
    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        rows(in: section).count
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView === table else {
            return
        }
        updateNavigationSearch(animated: true)
        guard scrollView.isDragging || scrollView.isDecelerating,
              let first = table.indexPathsForVisibleRows?.min() else {
            return
        }
        let index = mode == .contacts && first.section <= 1
            ? (first.section == 0 ? 0 : -1) : first.section - contactSectionOffset
        sectionIndex.showSelection(index)
    }

    private func openContactSearch() {
        guard session.namespace == boundNamespace,
              navigationController?.topViewController === self else {
            return
        }
        byIMPush(IMContactSearchVC(people: people))
    }

    private func installCenteredNavigationTitle() {
        guard contactsNavigationTitle.superview == nil,
              let navigationActions,
              add.isDescendant(of: view) else {
            return
        }
        // Keep the centered title above the navigation bar when GK reorders its siblings on return.
        contactsNavigationTitle.byZPosition(1)
            .byAddTo(view) { make in
                self.navigationTitleCenter = make.centerX.equalTo(self.view.safeAreaLayoutGuide)
                    .offset(self.navigationSearch.isUserInteractionEnabled ? -16 : 0)
                    .priority(.medium).constraint
                make.centerY.equalTo(self.add)
                make.leading.greaterThanOrEqualTo(self.view.safeAreaLayoutGuide).offset(12)
                make.trailing.lessThanOrEqualTo(navigationActions.snp.leading).offset(-8)
            }
    }

    private func updateNavigationSearch(animated: Bool) {
        guard mode == .contacts,
              searchEntry.bounds.height > 0,
              let navigationActions else {
            return
        }
        let headerBottom = searchEntry.convert(searchEntry.bounds,
                                               to: table).maxY
        let viewportTop = table.bounds.minY + table.adjustedContentInset.top
        let shown = headerBottom <= viewportTop
        guard navigationSearch.isUserInteractionEnabled != shown else {
            return
        }
        if shown,
           navigationSearch.superview == nil {
            navigationSearch.byTintColor(add.tintColor)
            navigationActions.byInsertArrangedSubview(navigationSearch,
                                                      at: 0)
            gk_navigationBar.bySetNeedsLayout()
        }
        navigationSearch.byUserInteractionEnabled(shown)
        navigationTitleCenter?.update(offset: shown ? -16 : 0)
        let targetAlpha: CGFloat = shown ? 1 : 0
        if animated && UIView.areAnimationsEnabled && !UIAccessibility.isReduceMotionEnabled {
            UIView.jobsAnimateWithOptions(0.2,
                                          options: [.beginFromCurrentState, .allowUserInteraction]) { [weak self] in
                self?.navigationSearch.byAlpha(targetAlpha)
                self?.view.byLayoutIfNeeded()
            } completion: { [weak self] finished in
                if finished,
                   !shown {
                    self?.removeNavigationSearch()
                }
            }
        } else {
            navigationSearch.byAlpha(targetAlpha)
            if !shown {
                removeNavigationSearch()
            }
        }
    }

    private func removeNavigationSearch() {
        guard !navigationSearch.isUserInteractionEnabled else {
            return
        }
        navigationActions?.byRemoveArrangedSubview(navigationSearch)
        navigationSearch.byRemoveFromSuperview()
        gk_navigationBar.bySetNeedsLayout()
    }

    private var contactSectionOffset: Int {
        mode == .contacts ? 1 : 0
    }
    private var ownContact: IMJSON {
        session.namespace == boundNamespace ? session.displayedUser : .null
    }
    private func rows(in section: Int) -> [IMJSON] {
        if mode == .contacts && section == 0 {
            return showsStarredContacts ? groups[Self.starredSectionKey] ?? [] : []
        }
        if mode == .contacts && section == 1 {
            let own = ownContact
            return own["id"].text.isEmpty ? [] : [own]
        }
        let index = section - contactSectionOffset
        guard indexTitles.indices.contains(index) else {
            return []
        }
        return groups[indexTitles[index]] ?? []
    }
    private func item(at index: IndexPath) -> IMJSON {
        rows(in: index.section)[index.row]
    }
    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell =
            tableView.dequeueReusableCell(withIdentifier: "contact",
                                          for: indexPath) as! IMConversationCell
        let item = item(at: indexPath)
        let query = mode == .contacts ? "" : IMUI.searchQuery(search.text)
        let username = item["username"].text
        let title = item.firstText("title",
                                   "displayName",
                                   "username")
        let needsUsername = !username.isEmpty && IMUI.match(query,
                                                            in: title) == nil
            && IMUI.match(query,
                          in: "@" + username) != nil
        let display: IMJSON
        if mode == .groups {
            display = IMConversationListState.groupDirectoryRow(item)
        } else {
            display = needsUsername ? item.setting("lastMessage",
                                                   .string("@" + username)) : item
        }
        cell.configure(display,
                       contactSignature: mode != .groups && !needsUsername,
                       matching: query,
                       showsContactInitial: mode != .groups)
        updatePresence(for: item,
                       in: cell)
        if mode != .groups {
            cell.setContactAvatarAction { [weak self] in
                guard let self,
                      self.session.namespace == self.boundNamespace,
                      let window = self.view.window else {
                    return
                }
                self.view.byEndEditing(true)
                JobsToast.show(text: title.isEmpty ? IMStrings.text("avatar") : title,
                               in: window,
                               config: JobsToast.Config().byDuration(2.6)
                                   .byBackgroundColor(IMUI.greenFill))
            }
        }
        let id = item["id"].text
        if friend(withID: id) != nil {
            let remove = UIAccessibilityCustomAction(name: IMStrings.text("deleteAction")) { [weak self] _ in
                guard let self,
                      self.friend(withID: id) != nil else {
                    return false
                }
                self.confirmContactRemoval(id)
                return true
            }
            cell.byAccessibilityCustomActions((cell.accessibilityCustomActions ?? []) + [remove])
        }
        cell.setContactInsets(leading: contactLeading,
                              trailing: 34)
        cell.setContactSeparatorVisible(mode != .groups)
        if mode == .contacts && indexPath.section == 1 {
            cell.byAccessibilityIdentifier("contacts.self")
        }
        // This cell owns its labels; default content configuration would replace them.
        cell.byBackgroundColor(IMUI.background)
            .bySelectedBackgroundView(UIView.jobsMake {
                $0.byBackgroundColor(IMUI.selection)
            })
        return cell
    }
    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        view.byEndEditing(true)
        tableView.deselectRow(at: indexPath,
                              animated: true)
        guard session.namespace == boundNamespace else {
            return
        }
        let person = item(at: indexPath)
        if mode == .groups {
            byIMPush(IMChatVC(conversation: person))
        } else {
            openChat(with: person)
        }
    }

    private func openChat(with person: IMJSON) {
        perform { [weak self] in
            guard let self,
                  self.session.namespace == self.boundNamespace,
                  self.navigationController?.topViewController === self else {
                return
            }
            let conversation = try await self.session.directConversation(user: person)
            guard self.session.namespace == self.boundNamespace,
                  self.navigationController?.topViewController === self else {
                return
            }
            self.byIMPush(IMChatVC(conversation: conversation))
        }
    }

    func tableView(
        _ tableView: UITableView,
        contextMenuConfigurationForRowAt indexPath: IndexPath,
        point: CGPoint
    ) -> UIContextMenuConfiguration? {
        let visibleRows = rows(in: indexPath.section)
        guard visibleRows.indices.contains(indexPath.row),
              let person = friend(withID: visibleRows[indexPath.row]["id"].text) else {
            return nil
        }
        let id = person["id"].text
        let isStarred = IMContactLocalStars.ids(session: session).contains(id)
        return UIContextMenuConfiguration.make(identifier: id as NSString) { [weak self] _ in
            let star = UIAction.make(title: IMStrings.text(isStarred ? "unstarContact" : "starContact"),
                                     image: (isStarred ? "star" : "star.fill").sysImg) { [weak self] _ in
                self?.toggleStar(for: id)
            }
            let chat = UIAction.make(title: IMStrings.text("contactsOpenChat"),
                                     image: "bubble.left".sysImg) { [weak self] _ in
                guard let self,
                      let friend = self.friend(withID: id) else {
                    return
                }
                self.openChat(with: friend)
            }
            let delete = UIAction.make(title: IMStrings.text("deleteAction"),
                                       image: "trash".sysImg,
                                       attributes: .destructive) { [weak self] _ in
                self?.confirmContactRemoval(id)
            }
            let group = UIAction.make(title: IMStrings.text("contactsCreateGroup"),
                                      image: "person.2.badge.plus".sysImg) { [weak self] _ in
                self?.openCreateGroup(from: id)
            }
            return UIMenu.make(children: [star,
                                          chat,
                                          delete,
                                          group])
        }
    }

    private func friend(withID id: String) -> IMJSON? {
        guard mode != .groups,
              session.namespace == boundNamespace,
              !id.isEmpty,
              id != ownContact["id"].text else {
            return nil
        }
        return people.first {
            $0["id"].text == id
        }
    }

    private func toggleStar(for id: String) {
        guard friend(withID: id) != nil else {
            return
        }
        do {
            let isStarred = IMContactLocalStars.ids(session: session).contains(id)
            try IMContactLocalStars.set(!isStarred,
                                        userID: id,
                                        session: session)
            if !isStarred {
                showsStarredContacts = true
            }
            applyFilter()
        } catch {
            IMUI.alert(self,
                       message: error.localizedDescription)
        }
    }

    private func openCreateGroup(from id: String) {
        guard let friend = friend(withID: id),
              navigationController?.topViewController === self,
              presentedViewController == nil else {
            return
        }
        let family = session.currentCredentialPair?.familyID
        let picker = IMCreateGroupContactsVC(contacts: people,
                                             initialContact: friend) { [weak self] conversation in
            guard let self,
                  self.session.namespace == self.boundNamespace,
                  self.session.currentCredentialPair?.familyID == family,
                  self.navigationController?.topViewController === self,
                  self.presentedViewController == nil else {
                return
            }
            self.byIMPush(IMChatVC(conversation: conversation))
        }
        let navigation = UINavigationController.make(picker)
            .byModalPresentationStyle(.pageSheet)
        present(navigation,
                animated: true)
    }

    private func confirmContactRemoval(_ id: String) {
        guard friend(withID: id) != nil else {
            return
        }
        IMContactUX.confirmRemoval(on: self) { [weak self] in
            self?.perform {
                guard let self,
                      self.friend(withID: id) != nil else {
                    return
                }
                try await IMContactService().perform("remove",
                                                     userID: id)
                guard self.session.namespace == self.boundNamespace else {
                    return
                }
                try IMContactLocalStars.set(false,
                                            userID: id,
                                            session: self.session)
                self.reloadContacts()
            }
        }
    }

    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    )
        -> UISwipeActionsConfiguration? {
        guard mode != .groups,
              session.namespace == boundNamespace else {
            return nil
        }
        let visibleRows = rows(in: indexPath.section)
        guard visibleRows.indices.contains(indexPath.row),
              let person = friend(withID: visibleRows[indexPath.row]["id"].text) else {
            return nil
        }
        let action = UIContextualAction.makeContactTrash { [weak self] completion in
            self?.confirmContactRemoval(person["id"].text)
            completion(false)
        }
        return UISwipeActionsConfiguration.makeContactActions([action])
    }
}
