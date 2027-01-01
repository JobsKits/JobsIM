//
//  IMFriendSearchVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsIMTransport       // 即时通讯请求与实例信任
import JobsSwiftSearcher     // 列表查找与搜索
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
class IMFriendSearchVC: IMBaseVC,
                        UITableViewDataSource,
                        UITableViewDelegate,
                        UITextFieldDelegate,
                        UIGestureRecognizerDelegate {

    enum Scope {

        case contacts, people
    }
    private let scope: Scope
    private let boundNamespace = IMSession.shared.namespace
    private let boundFamily = IMSession.shared.currentCredentialPair?.familyID
    private var people: [IMJSON]
    private let exactUsername: String?
    private var results: [IMJSON] = []
    private var queryTask: Task<Void, Never>?
    private var contactRefresh: Task<Void, Never>?
    private var contactQuery = ""
    private var didFocusContactSearch = false
    private lazy var scanFlow = IMProfileQRScanFlow(owner: self)
    private var hasCurrentContactSession: Bool {
        session.namespace == boundNamespace && session.currentCredentialPair?.familyID == boundFamily
            && (session.demo || boundFamily != nil)
    }
    private lazy var qr = scanFlow.makeButton(identifier: "addFriend.qr")
    private lazy var addFriendTitle = IMRootVC.makeNavigationTitle(IMStrings.text("addFriend"),
                                                                   symbol: "person.badge.plus")
    private lazy var search = UISearchTextField.jobsMake { field in
        let placeholder = IMStrings.text("searchPeople")
        field.byBackgroundColor(IMUI.panel)
            .byDelegate(self)
            .byCornerRadius(IMAvatarView.cornerRadius(for: IMPersonalCenterVC.avatarPointSize))
            .byClipsToBounds(true)
            .byClearButtonMode(.whileEditing)
            .byReturnKeyType(.search)
            .byAutocapitalizationType(.none)
            .byAutocorrectionType(.no)
            .byAccessibilityIdentifier("addFriend.search")
            .byAddAction(for: .editingChanged) { [weak self] _ in
                self?.searchNow()
            }
        IMUI.styleSearch(field,
                         placeholder: placeholder)
    }
    override var preferredBackTitle: String? {
        scope == .people ? IMStrings.text("back") : nil
    }
    override var hidesNavigationSeparator: Bool {
        scope == .people
    }
    private lazy var contactSearch = IMUI.searcher(placeholder: IMStrings.text("searchContacts"),
                                                   identifier: "contacts.search",
                                                   onChange: { [weak self] text in
                                                       self?.updateContactQuery(text)
                                                   },
                                                   onSubmit: { [weak self] text in
                                                       self?.updateContactQuery(text)
                                                   })
    private var searchControl: UIView {
        scope == .contacts ? contactSearch : search
    }
    private lazy var table = UITableView.make()
        .byRegisterCellOnID(CellCls: IMConversationCell.self,
                            ID: "person")
        .byDelegate(self)
        .byDataSource(self)
        .byRowHeight(UITableView.automaticDimension)
        .byEstimatedRowHeight(90)
        .byKeyboardDismissMode(.interactive)
        .byBackgroundColor(IMUI.background)
    private lazy var dismissSearchTap = UITapGestureRecognizer.byConfig { [weak self] (_: UITapGestureRecognizer) in
        self?.view.byEndEditing(true)
    }
        .byCancelsTouchesInView(false)
        .byDelegate(self)

    init(
        scope: Scope,
        people: [IMJSON] = [],
        exactUsername: String? = nil
    ) {
        self.scope = scope
        self.people = people
        self.exactUsername = exactUsername
        self.results = scope == .contacts ? people : []
        super.init(nibName: nil,
                   bundle: nil)
        hidesBottomBarWhenPushed = true
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }
    override func viewDidLoad() {
        screenTitle = IMStrings.text(scope == .people ? "addFriend" : "searchContacts")
        if scope == .people {
            rightActions = [qr]
        }
        super.viewDidLoad()
        if scope == .people {
            IMRootVC.installNavigationTitle(addFriendTitle,
                                            on: self)
            if let exactUsername {
                search.text = "@" + exactUsername
            }
        }
        searchControl.byAddTo(content) { make in
            make.top.equalToSuperview().inset(self.scope == .contacts ? 0 : 6)
            make.leading.trailing.equalToSuperview().inset(self.scope == .contacts ? 0 : 16)
            make.height.equalTo(self.scope == .contacts ? IMUI.searchInputHeight : 38)
        }
        table.byAddTo(content) { make in
            make.top.equalTo(self.searchControl.snp.bottom).offset(self.scope == .contacts ? 0 : 6)
            make.leading.trailing.bottom.equalToSuperview()
        }
        view.jobs_addGestureRetView(dismissSearchTap)
        if scope == .contacts {
            table.byEmptyButtonProvider { [weak self] in
                IMUI.emptyButton {
                    self?.refreshContactProfiles()
                    self?.searchNow()
                }
            }
        } else {
            table.byEmptyButtonProvider { [weak self] in
                IMUI.defaultListEmptyButton {
                    self?.searchNow()
                }
            }
                .byReloadEmptyViewAuto(animated: false)
        }
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if scope == .contacts {
            if !didFocusContactSearch {
                didFocusContactSearch = true
                contactSearch.focus()
            }
            refreshContactProfiles()
        } else if exactUsername == nil,
                  !scanFlow.isScanning {
            search.becomeFirstResponder()
        }
        searchNow()
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if scope == .contacts {
            contactSearch.dismissKeyboard()
        }
    }
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        queryTask?.cancel()
        contactRefresh?.cancel()
    }
    override func syncProjectionChanged() {
        guard scope == .contacts else {
            return
        }
        if hasCurrentContactSession {
            let current = (try? session.store.list("contacts",
                                                   namespace: boundNamespace)) ?? []
            let previous = Dictionary(people.map {
                ($0["id"].text, $0)
            },
                                      uniquingKeysWith: { first, _ in
                                          first
                                      })
            people = current.map { contact in
                guard let cached = previous[contact["id"].text] else {
                    return contact
                }
                // The authority projection owns row membership. Keep hydrated names when its rows only contain IDs.
                return contact
                    .setting("displayName",
                             contact["displayName"] == .null ? cached["displayName"] : contact["displayName"])
                    .setting("username",
                             contact["username"] == .null ? cached["username"] : contact["username"])
            }
        } else {
            people = []
        }
        searchNow()
    }
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        let insideSearch = touch.view?.isDescendant(of: searchControl) ?? false
        return !insideSearch && (scope == .contacts || search.isFirstResponder)
    }
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        view.byEndEditing(true)
        searchNow()
        return true
    }
    private func updateContactQuery(_ text: String) {
        contactQuery = IMUI.searchQuery(text)
        searchNow()
    }
    private func refreshContactProfiles() {
        contactRefresh?.cancel()
        contactRefresh = Task { [weak self] in
            guard let self,
                  !Task.isCancelled,
                  self.hasCurrentContactSession else {
                return
            }
            let snapshot = await self.session.contactsSnapshot(synchronize: false)
            guard !Task.isCancelled,
                  self.hasCurrentContactSession else {
                return
            }
            self.people = snapshot
            self.searchNow()
        }
    }
    private func searchNow() {
        if scope == .contacts {
            guard hasCurrentContactSession else {
                displayResults([])
                return
            }
            let own = session.displayedUser
            let users = own["id"].text.isEmpty ? people : [own] + people.filter {
                $0["id"] != own["id"]
            }
            let matches = users.filter {
                let name = $0.firstText("displayName",
                                        "title",
                                        "username")
                let username = $0["username"].text
                return contactQuery.isEmpty || IMUI.match(contactQuery,
                                                          in: name) != nil
                    || (!username.isEmpty && IMUI.match(contactQuery,
                                                        in: "@" + username) != nil)
            }
            displayResults(matches)
            return
        }
        queryTask?.cancel()
        let query = IMUI.searchQuery(search.text)
        let lookup = String(query.drop(while: {
            $0 == "@"
        }))
        let original = session.namespace
        queryTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard let self,
                  !Task.isCancelled,
                  self.session.namespace == self.boundNamespace else {
                return
            }
            let rows: [IMJSON]
            if lookup.isEmpty {
                rows = []
            } else {
                let allowed = CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&+=?#"))
                let exact = self.exactUsername != nil && query == "@" + (self.exactUsername ?? "")
                let encoded = lookup.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
                if self.session.demo {
                    let known = (try? self.session.store.list("contacts",
                                                              namespace: original)) ?? []
                    rows = known.filter {
                        exact ? $0["username"].text == lookup
                            : IMUI.match(lookup,
                                         in: $0["username"].text) != nil
                    }
                } else {
                    let mode = exact ? "&exact=true" : "&match=contains"
                    let response = try? await self.session.action("users?q=" + encoded + mode,
                                                                  method: "GET")
                    rows = response?["items"].list ?? []
                }
            }
            guard !Task.isCancelled,
                  self.session.namespace == original,
                  IMUI.searchQuery(self.search.text) == query else {
                return
            }
            let currentUserID = self.session.user["id"].text
            self.displayResults(rows.filter {
                $0["id"].text.caseInsensitiveCompare(currentUserID) != .orderedSame
            })
        }
    }
    private func displayResults(_ rows: [IMJSON]) {
        results = rows
        table.reloadData()
        if scope == .contacts {
            table.byReloadEmptyViewAuto()
        }
    }
    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        results.count
    }
    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell =
            tableView.dequeueReusableCell(withIdentifier: "person",
                                          for: indexPath) as! IMConversationCell
        let profile = results[indexPath.row]
        let username = profile["username"].text
        let display = username.isEmpty ? profile : profile.setting("lastMessage",
                                                                   .string("@" + username))
        cell.configure(display,
                       matching: scope == .contacts ? contactQuery : IMUI.searchQuery(search.text))
        // Keep the profile labels laid out by IMConversationCell when applying the theme.
        cell.byIMThemeBackground(normal: IMUI.background,
                                 selected: IMUI.selection)
        return cell
    }
    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath,
                              animated: true)
        guard session.namespace == boundNamespace,
              results.indices.contains(indexPath.row) else {
            return
        }
        view.byEndEditing(true)
        let person = results[indexPath.row]
        if scope == .people && person["id"].text.caseInsensitiveCompare(session.user["id"].text) == .orderedSame {
            return
        }
        if scope == .people && person["usernameSearchAllowed"] == .bool(false) {
            IMUI.alert(self,
                       message: IMStrings.text("usernameSearchDeclined"))
            return
        }
        if scope == .contacts {
            perform { [weak self] in
                guard let self,
                      self.hasCurrentContactSession else {
                    return
                }
                let conversation = try await self.session.directConversation(user: person)
                guard self.hasCurrentContactSession,
                      self.navigationController?.topViewController === self else {
                    return
                }
                self.byIMPush(IMChatVC(conversation: conversation))
            }
        } else {
            openUsernameResult(person)
        }
    }

    private func openUsernameResult(_ person: IMJSON) {
        #if DEBUG
            let process = ProcessInfo.processInfo
            if session.demo,
               process.environment["JOBS_IM_SYNC_INJECTED_TESTS"] == "1",
               process.arguments.contains("--ui-test-contact-request") {
                byIMPush(IMContactRequestComposerVC(target: person))
                return
            }
        #endif
        perform { [weak self] in
            guard let self,
                  self.session.namespace == self.boundNamespace else {
                return
            }
            do {
                let conversation = try await self.session.directConversation(user: person,
                                                                             viaUsername: true)
                guard self.session.namespace == self.boundNamespace else {
                    return
                }
                self.byIMPush(IMChatVC(conversation: conversation))
            } catch let failure as IMAPIError where failure.code == "FRIENDSHIP_REQUIRED" {
                guard self.session.namespace == self.boundNamespace else {
                    return
                }
                self.byIMPush(IMContactRequestComposerVC(target: person))
            } catch {
                guard self.session.namespace == self.boundNamespace else {
                    return
                }
                IMUI.alert(self,
                           message: IMProfileDiscoveryService.localizedFailure(error))
            }
        }
    }
}
