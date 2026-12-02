//
//  IMContactsVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import GKNavigationBarSwift
import JobsByUIKit
import JobsIMCore
import JobsSwiftBaseDefines
import JobsSwiftDSL
import JobsToast
import SnapKit
import UIKit

@MainActor
final class IMContactsVC: IMBaseVC, UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate,
    UIGestureRecognizerDelegate
{
    enum Mode {
        case contacts, groups, starred
    }
    private struct DestinationRow {
        let button: UIButton
        let title: UILabel
        let tile: UIView
        let icon: UIImageView
    }
    private let mode: Mode
    private let boundNamespace = IMSession.shared.namespace
    private var people: [IMJSON] = []
    private var presence: [String: Bool] = [:]
    private var presencePolling: Task<Void, Never>?
    private var groups: [String: [IMJSON]] = [:]
    private var destinationCounts = [0, 0, 0]
    private var hasRecentlyAddedRequests = false
    private var contactLeading: CGFloat = 12
    private weak var navigationActions: UIStackView?
    override var hidesNavigationSeparator: Bool { mode == .contacts }
    private lazy var contactsNavigationTitle = IMRootVC.makeNavigationTitle(
        screenTitle, symbol: IMRootVC.contactsSymbol)
    private let destinations = [
        ("newFriends", "person.badge.plus"), ("groupChats", "person.2"), ("starredFriends", "star"),
    ]
    private let indexTitles =
        ["🌟"]
        + "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map {
            String($0)
        } + ["#"]
    private lazy var refresh = IMContactsRefresh(
        isCurrent: { [weak self] in
            guard let self else {
                return false
            }
            return self.session.namespace == self.boundNamespace
        },
        load: { [weak self] synchronize in
            guard let self else {
                return []
            }
            if self.mode == .groups {
                return await self.session.conversationSnapshot(synchronize: synchronize).filter(Self.isActiveGroup)
            }
            return await self.session.contactsSnapshot(synchronize: synchronize)
        },
        apply: { [weak self] rows in
            guard let self else {
                return
            }
            let previous = people.map { $0["id"].text }
            people = rows
            applyFilter()
            if previous != rows.map({ $0["id"].text }), view.window != nil {
                startPresencePolling()
            }
        },
        didFinish: { [weak self] in
            self?.table.pullDownStop()
        })
    private lazy var table = UITableView.make().byDelegate(self).byDataSource(self)
        .byRowHeight(UITableView.automaticDimension).byEstimatedRowHeight(90)
        .bySeparatorStyle(mode == .groups ? .singleLine : .none)
        .byBackgroundColor(IMUI.background).byKeyboardDismissMode(.interactive)
        .byAccessibilityIdentifier("contacts.list")
    private lazy var sectionIndex = IMContactSectionIndex.make(keys: indexTitles) { [weak self] index in
        guard let self else {
            return
        }
        let section = index + self.contactSectionOffset
        guard !self.rows(in: section).isEmpty else {
            return
        }
        self.view.byEndEditing(true)
        self.table.scrollToRow(at: IndexPath(row: 0, section: section), at: .top, animated: false)
    }
    private lazy var search = UISearchBar.jobsMake {
        let placeholder = IMStrings.text("searchContacts")
        $0.bySearchBarStyle(.minimal)
            .byBackgroundColor(JobsCor.clear)
            .byPlaceholder(placeholder)
            .byDelegate(self)
        IMUI.styleSearch($0.searchTextField, placeholder: placeholder)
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
    private lazy var dismissSearchTap = UITapGestureRecognizer.byConfig {
        [weak self] (_: UITapGestureRecognizer) in
        self?.view.byEndEditing(true)
    }
    .byDelegate(self)
    .byCancelsTouchesInView(false)

    init(mode: Mode = .contacts) {
        self.mode = mode
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = mode != .contacts
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text(
            mode == .groups ? "groupChats" : mode == .starred ? "starredFriends" : "contacts")
        if mode == .contacts {
            rightActions = [navigationSearch, add]
        }
        super.viewDidLoad()
        if mode != .groups {
            onSelector(IMPresence.didPublish.rawValue, object: IMPresence.shared,
                       selector: #selector(refreshPublishedPresence))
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
        table.byAddTo(content) {
            make in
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
            make.width.equalTo(26)
        }
        table.register(IMConversationCell.self, forCellReuseIdentifier: "contact")
        if mode == .contacts {
            searchEntry.byAddTo(header) { make in
                make.top.equalToSuperview()
                make.leading.equalToSuperview().offset(self.contactLeading)
                make.trailing.equalToSuperview().inset(12)
                make.height.equalTo(44)
            }
            for (index, destination) in destinations.enumerated() {
                let row = makeDestinationRow(index, key: destination.0, symbol: destination.1)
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
            table.jobs_emptyAutoDisabled = true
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

    private func makeDestinationRow(_ index: Int, key: String, symbol: String) -> DestinationRow {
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
        let title = IMUI.label(IMStrings.text(key), style: .headline)
            .byUserInteractionEnabled(false)
            .byAddTo(button) { make in
                make.leading.equalTo(tile.snp.trailing).offset(12)
                make.trailing.equalToSuperview()
                make.centerY.equalToSuperview()
                make.top.greaterThanOrEqualToSuperview().offset(4)
            }
        return DestinationRow(button: button, title: title, tile: tile, icon: icon)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if mode != .contacts, search.searchTextField.bounds.width > 0 {
            let leading = search.searchTextField.convert(search.searchTextField.bounds, to: content).minX
            if leading >= 0, abs(leading - contactLeading) > 0.5 {
                contactLeading = leading
                for case let cell as IMConversationCell in table.visibleCells {
                    cell.setContactInsets(leading: leading, trailing: 34)
                }
            }
        }
        guard mode == .contacts, table.bounds.width > 0 else {
            return
        }
        installCenteredNavigationTitle()
        let width = table.bounds.width
        let height = ceil(header.systemLayoutSizeFitting(
            CGSize(width: width, height: 0), withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel).height)
        if header.frame.width != width || header.frame.height != height {
            header.byFrame(CGRect(x: 0, y: 0, width: width, height: height))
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
        presencePolling?.cancel()
        presencePolling = nil
        presence = [:]
    }
    override func syncProjectionChanged() {
        refresh.projectionChanged()
    }

    func refreshIdentity() {
        guard isViewLoaded, session.namespace == boundNamespace else {
            return
        }
        applyFilter()
    }

    @objc private func reloadContacts() {
        refresh.reload()
    }

    private func startPresencePolling() {
        presencePolling?.cancel()
        guard mode != .groups, !session.demo else {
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

    @objc private func refreshPublishedPresence() {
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
        let ids = people.map { $0["id"].text } + [ownContact["id"].text]
        let statuses = try? await IMPresence.shared.statuses(for: ids)
        guard !Task.isCancelled, view.window != nil, session.namespace == boundNamespace else {
            return
        }
        presence = statuses ?? presence.mapValues { _ in false }
        for path in table.indexPathsForVisibleRows ?? [] where rows(in: path.section).indices.contains(path.row) {
            if let cell = table.cellForRow(at: path) as? IMConversationCell {
                updatePresence(for: item(at: path), in: cell)
            }
        }
    }

    private func updatePresence(for person: IMJSON, in cell: IMConversationCell) {
        let id = person["id"].text
        let isCurrentUser = mode == .contacts && id == ownContact["id"].text
        cell.setContactPresence(mode == .groups ? nil : presence[id.lowercased()], isCurrentUser: isCurrentUser)
    }

    private func applyFilter() {
        let stars = IMContactLocalStars.ids(session: session)
        let query = mode == .contacts ? "" : IMUI.searchQuery(search.text)
        let visible = people.filter {
            item in
            (mode != .starred || stars.contains(item["id"].text))
                && (mode == .groups || item["id"] != session.user["id"])
                && (query.isEmpty
                    || IMUI.match(query, in: item.firstText("displayName", "title", "username")) != nil
                    || IMUI.match(query, in: "@" + item["username"].text) != nil)
        }
        groups = Dictionary(grouping: visible) {
            item in
            mode != .groups && stars.contains(item["id"].text)
                ? "🌟" : Self.sectionKey(item.firstText("displayName", "title", "username"))
        }.mapValues {
            $0.sorted {
                $0.firstText("displayName", "title", "username").localizedStandardCompare(
                    $1.firstText("displayName", "title", "username")) == .orderedAscending
            }
        }
        if mode == .contacts {
            updateDestinationCounts(stars: stars)
        }
        sectionIndex.updateAvailable(IndexSet(indexTitles.indices.filter { groups[indexTitles[$0]]?.isEmpty == false }))
        guard table.window != nil else {
            return
        }
        table.reloadData()
        if mode != .contacts {
            table.byReloadEmptyViewAuto()
        }
    }
    private func updateDestinationCounts(stars: Set<String>) {
        let conversations = (try? session.store.list("conversations", namespace: boundNamespace)) ?? []
        let requests = (try? session.store.list("contact-requests", namespace: boundNamespace)) ?? []
        hasRecentlyAddedRequests = !IMContactRequestsVC.incoming(requests, user: session.user, namespace: boundNamespace,
                                                                scope: .recentlyAdded).isEmpty
        destinationCounts = [
            IMContactRequestsVC.incoming(requests, user: session.user, namespace: boundNamespace, scope: .pending).count,
            conversations.filter(Self.isActiveGroup).count,
            people.filter { $0["id"] != session.user["id"] && stars.contains($0["id"].text) }.count,
        ]
        let language = IMStrings.effectiveLanguage
        let locale = Locale(identifier: language)
        for (index, row) in destinationRows.enumerated() {
            let count = destinationCounts[index]
            let enabled = canOpenDestination(index)
            let formatted = count.formatted(.number.locale(locale))
            let suffix = language.hasPrefix("zh") ? "（" + formatted + "）" : " (" + formatted + ")"
            let text = IMStrings.text(destinations[index].0) + suffix
            row.button.byAccessibilityLabel(text)
                .byEnabled(enabled)
            row.title.byText(text)
                .byTextColor(enabled ? IMUI.foreground : IMUI.secondary)
            row.tile.byBackgroundColor(enabled ? IMUI.selection : IMUI.panel)
            row.icon.byTintColor(enabled ? IMUI.green : IMUI.secondary)
        }
    }

    private func canOpenDestination(_ index: Int) -> Bool {
        return destinationCounts[index] > 0 || index == 0 && hasRecentlyAddedRequests
    }

    private nonisolated static func isActiveGroup(_ conversation: IMJSON) -> Bool {
        return conversation["kind"].text == "group" && conversation["state"].text != "dissolved"
    }

    static func sectionKey(_ name: String) -> String {
        guard let first = name.unicodeScalars.first, !CharacterSet.whitespacesAndNewlines.contains(first),
            !(first.properties.isEmojiPresentation || first.properties.isEmoji && first.value > 127)
        else {
            return "#"
        }
        let latin = (name.applyingTransform(.toLatin, reverse: false) ?? name)
            .folding(
                options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX")
            ).uppercased()
        guard let scalar = latin.unicodeScalars.first, (65...90).contains(scalar.value) else {
            return "#"
        }
        return String(scalar)
    }
    private func openDestination(_ index: Int) {
        view.byEndEditing(true)
        guard session.namespace == boundNamespace, canOpenDestination(index) else {
            return
        }
        let controller: UIViewController =
            index == 0 ? IMContactRequestsVC() : IMContactsVC(mode: index == 1 ? .groups : .starred)
        controller.hidesBottomBarWhenPushed = true
        byIMPush(controller)
    }
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        let insideSearch = touch.view?.isDescendant(of: search) ?? false
        return search.searchTextField.isFirstResponder && !insideSearch
    }
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        applyFilter()
    }
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        view.byEndEditing(true)
    }
    func numberOfSections(in tableView: UITableView) -> Int {
        indexTitles.count + contactSectionOffset
    }
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        let index = section - contactSectionOffset
        guard indexTitles.indices.contains(index), !rows(in: section).isEmpty else {
            return nil
        }
        return indexTitles[index]
    }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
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
        sectionIndex.showSelection(first.section - contactSectionOffset)
    }

    private func openContactSearch() {
        guard session.namespace == boundNamespace, navigationController?.topViewController === self else {
            return
        }
        byIMPush(IMContactSearchVC(people: people))
    }

    private func installCenteredNavigationTitle() {
        guard contactsNavigationTitle.superview == nil, let navigationActions,
              add.isDescendant(of: view) else {
            return
        }
        // Keep the centered title above the navigation bar when GK reorders its siblings on return.
        contactsNavigationTitle.byZPosition(1)
            .byAddTo(view) { make in
                make.centerX.equalTo(self.view.safeAreaLayoutGuide)
                make.centerY.equalTo(self.add)
                make.leading.greaterThanOrEqualTo(self.view.safeAreaLayoutGuide).offset(12)
                make.trailing.lessThanOrEqualTo(navigationActions.snp.leading).offset(-8)
            }
    }

    private func updateNavigationSearch(animated: Bool) {
        guard mode == .contacts, searchEntry.bounds.height > 0, let navigationActions else {
            return
        }
        let headerBottom = searchEntry.convert(searchEntry.bounds, to: table).maxY
        let viewportTop = table.bounds.minY + table.adjustedContentInset.top
        let shown = headerBottom <= viewportTop
        guard navigationSearch.isUserInteractionEnabled != shown else {
            return
        }
        if shown, navigationSearch.superview == nil {
            navigationSearch.byTintColor(add.tintColor)
            navigationActions.byInsertArrangedSubview(navigationSearch, at: 0)
            gk_navigationBar.bySetNeedsLayout()
        }
        navigationSearch.byUserInteractionEnabled(shown)
        let targetAlpha: CGFloat = shown ? 1 : 0
        if animated && !UIAccessibility.isReduceMotionEnabled {
            UIView.jobsAnimateWithOptions(0.2, options: [.beginFromCurrentState, .allowUserInteraction]) { [weak self] in
                self?.navigationSearch.byAlpha(targetAlpha)
            } completion: { [weak self] finished in
                if finished, !shown {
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
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell =
            tableView.dequeueReusableCell(withIdentifier: "contact", for: indexPath) as! IMConversationCell
        let item = item(at: indexPath)
        let query = mode == .contacts ? "" : IMUI.searchQuery(search.text)
        let username = item["username"].text
        let title = item.firstText("title", "displayName", "username")
        let needsUsername = !username.isEmpty && IMUI.match(query, in: title) == nil
            && IMUI.match(query, in: "@" + username) != nil
        let display = needsUsername ? item.setting("lastMessage", .string("@" + username)) : item
        cell.configure(display, contactSignature: mode != .groups && !needsUsername,
                       matching: query, showsContactInitial: mode != .groups)
        updatePresence(for: item, in: cell)
        if mode != .groups {
            cell.setContactAvatarAction { [weak self] in
                guard let self, self.session.namespace == self.boundNamespace,
                      let window = self.view.window else {
                    return
                }
                self.view.byEndEditing(true)
                JobsToast.show(text: title.isEmpty ? IMStrings.text("avatar") : title, in: window,
                               config: JobsToast.Config().byDuration(2.6).byBackgroundColor(IMUI.greenFill))
            }
        }
        let id = item["id"].text
        if friend(withID: id) != nil {
            let remove = UIAccessibilityCustomAction(name: IMStrings.text("deleteAction")) { [weak self] _ in
                guard let self, self.friend(withID: id) != nil else {
                    return false
                }
                self.confirmContactRemoval(id)
                return true
            }
            cell.accessibilityCustomActions = (cell.accessibilityCustomActions ?? []) + [remove]
        }
        cell.setContactInsets(leading: contactLeading, trailing: 34)
        cell.setContactSeparatorVisible(mode != .groups)
        if mode == .contacts && indexPath.section == 0 {
            cell.byAccessibilityIdentifier("contacts.self")
        }
        // This cell owns its labels; default content configuration would replace them.
        cell.byBackgroundColor(IMUI.background)
            .bySelectedBackgroundView(UIView.jobsMake {
                $0.byBackgroundColor(IMUI.selection)
            })
        return cell
    }
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        view.byEndEditing(true)
        tableView.deselectRow(at: indexPath, animated: true)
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
            guard let self, self.session.namespace == self.boundNamespace,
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

    func tableView(_ tableView: UITableView,
                   contextMenuConfigurationForRowAt indexPath: IndexPath,
                   point: CGPoint) -> UIContextMenuConfiguration? {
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
                guard let self, let friend = self.friend(withID: id) else {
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
            return UIMenu.make(children: [star, chat, delete, group])
        }
    }

    private func friend(withID id: String) -> IMJSON? {
        guard mode != .groups, session.namespace == boundNamespace,
              !id.isEmpty, id != ownContact["id"].text else {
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
            try IMContactLocalStars.set(!isStarred, userID: id, session: session)
            applyFilter()
        } catch {
            IMUI.alert(self, message: error.localizedDescription)
        }
    }

    private func openCreateGroup(from id: String) {
        guard let friend = friend(withID: id), navigationController?.topViewController === self,
              presentedViewController == nil else {
            return
        }
        let family = session.currentCredentialPair?.familyID
        let picker = IMCreateGroupContactsVC(contacts: people, initialContact: friend) { [weak self] conversation in
            guard let self, self.session.namespace == self.boundNamespace,
                  self.session.currentCredentialPair?.familyID == family,
                  self.navigationController?.topViewController === self, self.presentedViewController == nil else {
                return
            }
            self.byIMPush(IMChatVC(conversation: conversation))
        }
        let navigation = UINavigationController.make(picker)
            .byModalPresentationStyle(.pageSheet)
        present(navigation, animated: true)
    }

    private func confirmContactRemoval(_ id: String) {
        guard friend(withID: id) != nil else {
            return
        }
        IMContactUX.confirmRemoval(on: self) { [weak self] in
            self?.perform {
                guard let self, self.friend(withID: id) != nil else {
                    return
                }
                try await IMContactService().perform("remove", userID: id)
                guard self.session.namespace == self.boundNamespace else {
                    return
                }
                try IMContactLocalStars.set(false, userID: id, session: self.session)
                self.reloadContacts()
            }
        }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
        -> UISwipeActionsConfiguration?
    {
        guard mode != .groups, session.namespace == boundNamespace else {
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
