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
    private var contactLeading: CGFloat = 12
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
                return await self.session.conversationSnapshot(synchronize: synchronize).filter {
                    $0["kind"].text == "group"
                }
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
        guard let self, self.session.namespace == self.boundNamespace,
            self.navigationController?.topViewController === self
        else {
            return
        }
        self.byIMPush(IMContactSearchVC(people: self.people))
    }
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
            rightActions = [add]
        }
        super.viewDidLoad()
        if mode == .contacts {
            IMRootVC.installNavigationTitle(contactsNavigationTitle, on: self)
        }
        let searchControl: UIView = mode == .contacts ? searchEntry : search
        searchControl.byAddTo(content) { make in
            make.top.equalToSuperview()
            make.leading.equalToSuperview().inset(self.mode == .contacts ? self.contactLeading : 4)
            make.trailing.equalToSuperview().inset(12)
            if self.mode == .contacts {
                make.height.equalTo(44)
            } else {
                make.height.greaterThanOrEqualTo(48)
            }
        }
        table.byAddTo(content) {
            make in
            make.leading.trailing.bottom.equalToSuperview()
            make.top.equalTo(searchControl.snp.bottom)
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
            for (index, destination) in destinations.enumerated() {
                let row = makeDestinationRow(index, key: destination.0, symbol: destination.1)
                destinationRows.append(row)
                headerStack.byAddArrangedSubview(row.button)
            }
            headerStack.byAddTo(header) { [unowned self] make in
                make.top.equalToSuperview().offset(4)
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
        let width = table.bounds.width
        let height = ceil(header.systemLayoutSizeFitting(
            CGSize(width: width, height: 0), withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel).height)
        if header.frame.width != width || header.frame.height != height {
            header.byFrame(CGRect(x: 0, y: 0, width: width, height: height))
            table.byTableHeaderView(header)
        }
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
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
            let cell = table.cellForRow(at: path) as? IMConversationCell
            cell?.setContactPresence(presence[item(at: path)["id"].text.lowercased()])
        }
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
        destinationCounts = [
            IMContactRequestsVC.incoming(requests, user: session.user, namespace: boundNamespace).count,
            conversations.filter { $0["kind"].text == "group" }.count,
            people.filter { $0["id"] != session.user["id"] && stars.contains($0["id"].text) }.count,
        ]
        let language = IMStrings.effectiveLanguage
        let locale = Locale(identifier: language)
        for (index, row) in destinationRows.enumerated() {
            let count = destinationCounts[index]
            let formatted = count.formatted(.number.locale(locale))
            let suffix = language.hasPrefix("zh") ? "（" + formatted + "）" : " (" + formatted + ")"
            let text = IMStrings.text(destinations[index].0) + suffix
            row.button.byAccessibilityLabel(text)
                .byEnabled(count > 0)
            row.title.byText(text)
                .byTextColor(count > 0 ? IMUI.foreground : IMUI.secondary)
            row.tile.byBackgroundColor(count > 0 ? IMUI.selection : IMUI.panel)
            row.icon.byTintColor(count > 0 ? IMUI.green : IMUI.secondary)
        }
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
        guard session.namespace == boundNamespace, destinationCounts[index] > 0 else {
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
        guard scrollView === table, scrollView.isDragging || scrollView.isDecelerating,
              let first = table.indexPathsForVisibleRows?.min() else {
            return
        }
        sectionIndex.showSelection(first.section - contactSectionOffset)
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
        cell.setContactPresence(mode == .groups ? nil : presence[item["id"].text.lowercased()])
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
        cell.setContactInsets(leading: contactLeading, trailing: 34)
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
            perform { [weak self] in
                guard let self, self.session.namespace == self.boundNamespace else {
                    return
                }
                let original = self.session.namespace
                let conversation = try await self.session.directConversation(user: person)
                guard self.session.namespace == original else {
                    return
                }
                self.byIMPush(IMChatVC(conversation: conversation))
            }
        }
    }
    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
        -> UISwipeActionsConfiguration?
    {
        guard mode != .groups, session.namespace == boundNamespace else {
            return nil
        }
        let person = item(at: indexPath)
        guard person["id"] != session.user["id"] else {
            return nil
        }
        let action = UIContextualAction.makeContactRemoval {
            [weak self] completion in
            guard let self, self.session.namespace == self.boundNamespace else {
                completion(false)
                return
            }
            IMContactUX.confirmRemoval(on: self) { [weak self] in
                self?.perform {
                    guard let self, self.session.namespace == self.boundNamespace else {
                        return
                    }
                    try await IMContactService().perform("remove", userID: person["id"].text)
                    try IMContactLocalStars.set(false, userID: person["id"].text, session: self.session)
                    self.reloadContacts()
                }
            }
            completion(false)
        }
        return UISwipeActionsConfiguration.makeContactActions([action])
    }
}
