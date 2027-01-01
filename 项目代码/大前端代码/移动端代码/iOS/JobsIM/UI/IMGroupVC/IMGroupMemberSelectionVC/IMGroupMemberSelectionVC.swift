//
//  IMGroupMemberSelectionVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月1日，星期二.
//

import UIKit
import SnapKit            // 自动布局约束
import JobsIMCore         // 即时通讯基础模型与协议
import JobsByUIKit        // UIKit 控件与配置封装
import JobsSwiftDSL       // 链式配置扩展
import JobsSwiftSearcher  // 列表查找与搜索

@MainActor
final class IMGroupMemberSelectionVC: IMBaseVC,
                                      UITableViewDataSource,
                                      UITableViewDelegate {

    private let people: [IMJSON]
    private var visiblePeople: [IMJSON]
    private let titleKey: String
    private let onSelect: (IMJSON) -> Void
    private lazy var cancel = UIBarButtonItem.make(title: IMStrings.text("cancel"))
        .onTap { [weak self] _ in
            self?.dismiss(animated: true)
        }
    private lazy var search = IMUI.searcher(placeholder: IMStrings.text("search"),
                                            identifier: "group.memberPicker.search",
                                            onChange: { [weak self] in
                                                self?.filter($0)
                                            },
                                            onSubmit: { [weak self] text in
                                                self?.filter(text)
                                                self?.view.byEndEditing(true)
                                            })
    private lazy var dismissKeyboardTap = UITapGestureRecognizer.byConfig { [weak self] (gesture: UITapGestureRecognizer) in
        guard let self,
              search.textField.isFirstResponder,
              !search.bounds.contains(gesture.location(in: search)) else {
            return
        }
        search.dismissKeyboard()
    }
        .byCancelsTouchesInView(false)
    private lazy var table = UITableView.make()
        .byRegisterCellOnID(CellCls: IMConversationCell.self,
                            ID: "group.memberPicker")
        .byBackgroundColor(IMUI.background)
        .byKeyboardDismissMode(.interactive)
        .byDataSource(self)
        .byDelegate(self)
        .byEstimatedRowHeight(80)
        .byRowHeight(UITableView.automaticDimension)
        .bySeparatorStyle(.none)
        .byAccessibilityIdentifier("group.memberPicker.list")
    private lazy var empty = IMUI.label(IMStrings.text("empty"),
                                        style: .body,
                                        color: IMUI.secondary)
        .byTextAlignment(.center)

    init(
        titleKey: String,
        people: [IMJSON],
        onSelect: @escaping (IMJSON) -> Void
    ) {
        self.titleKey = titleKey
        self.people = people.sorted {
            $0.firstText("displayName",
                         "username").localizedStandardCompare($1.firstText("displayName",
                                                                           "username")) == .orderedAscending
        }
        visiblePeople = self.people
        self.onSelect = onSelect
        super.init(nibName: nil,
                   bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text(titleKey)
        super.viewDidLoad()
        view.jobs_addGestureRetView(dismissKeyboardTap)
        search.byAddTo(content) { make in
            make.top.equalToSuperview().inset(6)
            make.left.right.equalToSuperview().inset(4)
            make.height.equalTo(IMUI.searchInputHeight)
        }
        table.byAddTo(content) { make in
            make.top.equalTo(self.search.snp.bottom).offset(6)
            make.left.right.bottom.equalToSuperview()
        }
        empty.byAddTo(content) { make in
            make.center.equalTo(self.table)
            make.left.right.equalToSuperview().inset(16)
        }
        filter("")
    }

    override func applyNavigationAppearance() {
        super.applyNavigationAppearance()
        gk_navLeftBarButtonItem = cancel
    }

    private func filter(_ text: String) {
        let query = IMUI.searchQuery(text)
        visiblePeople = people.filter {
            query.isEmpty || IMUI.match(query,
                                        in: $0["displayName"].text) != nil
                || IMUI.match(query,
                              in: "@" + $0["username"].text) != nil
        }
        empty.byHidden(!visiblePeople.isEmpty)
        table.reloadData()
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return visiblePeople.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let person = visiblePeople[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "group.memberPicker",
                                                 for: indexPath) as! IMConversationCell
        let model = titleKey == "groupManageAdmins"
            ? person.setting("lastMessage",
                             .string(IMStrings.text(person["role"].text == "admin" ? "groupAdmin" : "member")))
            : person
        cell.configure(model,
                       showsContactInitial: true)
        cell.setContactSeparatorVisible(true)
        return cell.byAccessibilityIdentifier("group.memberPicker.item." + person["id"].text)
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        let person = visiblePeople[indexPath.row]
        dismiss(animated: true) { [onSelect] in
            onSelect(person)
        }
    }
}
