//
//  IMFriendSearchVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import JobsByUIKit
import JobsIMCore
import JobsIMTransport
import JobsSwiftBaseDefines
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
class IMFriendSearchVC: IMBaseVC, UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate,
    UIGestureRecognizerDelegate
{
    enum Scope {
        case contacts, people
    }
    private let scope: Scope
    private let boundNamespace = IMSession.shared.namespace
    private var people: [IMJSON]
    private let exactUsername: String?
    private var results: [IMJSON] = []
    private var queryTask: Task<Void, Never>?
    private lazy var search = UISearchBar.jobsMake {
        bar in
        bar.bySearchBarStyle(.minimal)
            .byBackgroundColor(JobsCor.clear)
            .byPlaceholder(IMStrings.text(self.scope == .people ? "searchPeople" : "searchContacts"))
            .byDelegate(
                self)
    }
    private lazy var table = UITableView.make().byDelegate(self).byDataSource(self)
        .byRowHeight(UITableView.automaticDimension).byEstimatedRowHeight(90)
        .byKeyboardDismissMode(.interactive).byBackgroundColor(IMUI.background)
    private lazy var dismissSearchTap = UITapGestureRecognizer.byConfig { [weak self] (_: UITapGestureRecognizer) in
        self?.search.searchTextField.resignFirstResponder()
    }.byCancelsTouchesInView(false).byDelegate(self)

    init(scope: Scope, people: [IMJSON] = [], exactUsername: String? = nil) {
        self.scope = scope
        self.people = people
        self.exactUsername = exactUsername
        self.results = scope == .contacts ? people : []
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }
    override func viewDidLoad() {
        screenTitle = IMStrings.text(scope == .people ? "addFriend" : "searchContacts")
        if scope == .people {
            rightActions = [IMUI.button(IMStrings.text("myProfileQRCode")) { [weak self] in
                guard let self else { return }
                self.view.byEndEditing(true)
                self.navigationController?.pushViewController(IMProfileQRCodeVC(), animated: true)
            }]
        }
        super.viewDidLoad()
        if let exactUsername {
            search.text = "@" + exactUsername
        }
        search.byAddTo(content) {
            make in
            make.top.leading.trailing.equalToSuperview()
            make.height.equalTo(56)
        }
        table.byAddTo(content) {
            make in
            make.top.equalTo(self.search.snp.bottom)
            make.leading.trailing.bottom.equalToSuperview()
        }
        table.register(IMConversationCell.self, forCellReuseIdentifier: "person")
        view.jobs_addGestureRetView(dismissSearchTap)
        table.byEmptyButtonProvider { [weak self] in
            IMUI.emptyButton {
                self?.searchNow()
            }
        }
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if exactUsername == nil {
            search.becomeFirstResponder()
        }
        searchNow()
    }
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        queryTask?.cancel()
    }
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        let insideSearch = touch.view?.isDescendant(of: search) ?? false
        return search.searchTextField.isFirstResponder && !insideSearch
    }
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        searchNow()
    }
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        view.byEndEditing(true)
        searchNow()
    }
    private func searchNow() {
        queryTask?.cancel()
        let query = search.text ?? ""
        let original = session.namespace
        queryTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard let self, !Task.isCancelled, self.session.namespace == self.boundNamespace else {
                return
            }
            let rows: [IMJSON]
            if self.scope == .contacts {
                let snapshot = await self.session.contactsSnapshot()
                let own = self.session.user
                let users =
                    own["id"].text.isEmpty ? snapshot : [own] + snapshot.filter { $0["id"] != own["id"] }
                rows = users.filter {
                    query.isEmpty
                        || $0["displayName"].text.localizedCaseInsensitiveContains(query)
                        || $0["username"].text.localizedCaseInsensitiveContains(query)
                }
            } else if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                rows = []
            } else {
                let allowed = CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&+=?#"))
                let encoded = query.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
                if self.session.demo {
                    let expected = query.trimmingCharacters(in: .whitespacesAndNewlines)
                    let known = [self.session.user] + ((try? self.session.store.list("contacts", namespace: original)) ?? [])
                    rows = known.filter {
                        expected.hasPrefix("@") ? "@" + $0["username"].text == expected
                            : $0["username"].text.localizedCaseInsensitiveContains(expected)
                    }
                } else {
                    let response = try? await self.session.action("users?q=" + encoded, method: "GET")
                    rows = response?["items"].list ?? []
                }
            }
            guard !Task.isCancelled, self.session.namespace == original, self.search.text == query else {
                return
            }
            self.results = rows
            self.table.reloadData()
            self.table.byReloadEmptyViewAuto()
        }
    }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        results.count
    }
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell =
            tableView.dequeueReusableCell(withIdentifier: "person", for: indexPath) as! IMConversationCell
        let profile = results[indexPath.row]
        let username = profile["username"].text
        let display = username.isEmpty ? profile : profile.setting("lastMessage", .string("@" + username))
        cell.configure(display)
        // Keep the profile labels laid out by IMConversationCell when applying the theme.
        cell.byIMThemeBackground(normal: IMUI.background, selected: IMUI.selection)
        return cell
    }
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard session.namespace == boundNamespace else {
            return
        }
        view.byEndEditing(true)
        let person = results[indexPath.row]
        if scope == .people && person["id"] == session.user["id"] {
            navigationController?.pushViewController(IMUserProfileVC(user: person), animated: true)
            return
        }
        if scope == .people && person["usernameSearchAllowed"] == .bool(false) {
            IMUI.alert(self, message: IMStrings.text("usernameSearchDeclined"))
            return
        }
        if scope == .contacts {
            perform { [weak self] in
                guard let self, self.session.namespace == self.boundNamespace else {
                    return
                }
                let original = self.session.namespace
                let conversation = try await self.session.directConversation(user: person)
                guard self.session.namespace == original else {
                    return
                }
                self.navigationController?.pushViewController(
                    IMChatVC(conversation: conversation), animated: true)
            }
        } else {
            openUsernameResult(person)
        }
    }

    private func openUsernameResult(_ person: IMJSON) {
        perform { [weak self] in
            guard let self, self.session.namespace == self.boundNamespace else {
                return
            }
            do {
                let conversation = try await self.session.directConversation(user: person, viaUsername: true)
                guard self.session.namespace == self.boundNamespace else {
                    return
                }
                self.navigationController?.pushViewController(IMChatVC(conversation: conversation), animated: true)
            } catch let failure as IMAPIError where failure.code == "FRIENDSHIP_REQUIRED" {
                guard self.session.namespace == self.boundNamespace else {
                    return
                }
                self.navigationController?.pushViewController(IMContactRequestComposerVC(target: person), animated: true)
            } catch {
                guard self.session.namespace == self.boundNamespace else {
                    return
                }
                IMUI.alert(self, message: IMProfileDiscoveryService.localizedFailure(error))
            }
        }
    }
}
