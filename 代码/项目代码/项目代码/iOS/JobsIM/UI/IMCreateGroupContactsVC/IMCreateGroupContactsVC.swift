//
//  IMCreateGroupContactsVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月30日，星期一.
//

import JobsByUIKit
import JobsIMCore
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
final class IMCreateGroupContactsVC: IMBaseVC, UITableViewDataSource, UITableViewDelegate {

    private let namespace = IMSession.shared.namespace
    private let family = IMSession.shared.currentCredentialPair?.familyID
    private let contacts: [IMJSON]
    private let onCreated: (IMJSON) -> Void
    private var selected: Set<String>
    private var sections: [[IMJSON]] = []
    private var isSubmitting = false
    private let indexTitles = ["🌟"] + "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map(String.init) + ["#"]
    private lazy var table = UITableView.make()
        .byDataSource(self)
        .byDelegate(self)
        .byEstimatedRowHeight(84)
        .byRowHeight(UITableView.automaticDimension)
        .byBackgroundColor(IMUI.background)
        .bySeparatorStyle(.none)
        .byTintColor(IMUI.green)
        .byAllowsMultipleSelectionDuringEditing(true)
        .byAccessibilityIdentifier("groupCreate.list")
    private lazy var sectionIndex = IMContactSectionIndex.make(keys: indexTitles) { [weak self] section in
        guard let self, sections.indices.contains(section), !sections[section].isEmpty else {
            return
        }
        table.scrollToRow(at: IndexPath(row: 0, section: section), at: .top, animated: false)
    }.byAccessibilityIdentifier("groupCreate.index")
    private lazy var empty = IMUI.label(IMStrings.text("empty"), style: .body, color: IMUI.secondary)
        .byTextAlignment(.center)
    private lazy var cancel = UIBarButtonItem.make(title: IMStrings.text("cancel")).onTap { [weak self] _ in
        guard let self, !isSubmitting else {
            return
        }
        dismiss(animated: true)
    }
    private lazy var done = IMUI.button(IMStrings.text("done"), primary: true) { [weak self] in
        self?.submit()
    }
        .byContentInsets(NSDirectionalEdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10))
        .byAccessibilityIdentifier("groupCreate.done")
    private lazy var doneItem: UIBarButtonItem = {
        let container = UIView.jobsMake { _ in }
        done.byAddTo(container) { make in
            make.edges.equalToSuperview()
        }
        container.snp.makeConstraints { make in
            make.height.equalTo(44)
            make.width.equalTo(max(44, self.done.intrinsicContentSize.width))
        }
        let item = UIBarButtonItem.make(customView: container)
        if #available(iOS 26, *) {
            item.hidesSharedBackground = true
        }
        return item
    }()

    init(contacts: [IMJSON], initialContact: IMJSON, onCreated: @escaping (IMJSON) -> Void) {
        self.contacts = contacts
        self.onCreated = onCreated
        selected = [initialContact["id"].text.lowercased()]
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("contactsCreateGroup")
        super.viewDidLoad()
        assemble()
        updateContacts()
    }

    override func applyNavigationAppearance() {
        super.applyNavigationAppearance()
        gk_navLeftBarButtonItem = cancel
        gk_navRightBarButtonItem = doneItem
        updateActions()
    }

    override func syncProjectionChanged() {
        if !isSubmitting {
            updateContacts()
        }
    }

    override func accessibilityPerformEscape() -> Bool {
        guard !isSubmitting else {
            return false
        }
        dismiss(animated: true)
        return true
    }

    private var isCurrent: Bool {
        return session.namespace == namespace && session.currentCredentialPair?.familyID == family
    }

    private func assemble() {
        table.register(IMConversationCell.self, forCellReuseIdentifier: "groupCreate.contact")
        table.byEditing(true, animated: false)
            .byAddTo(content) { make in
                make.edges.equalToSuperview()
            }
        sectionIndex.byAddTo(content) { make in
            make.trailing.equalToSuperview().inset(3)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().offset(3)
            make.bottom.lessThanOrEqualToSuperview().inset(3)
            make.height.equalTo(self.sectionIndex.preferredHeight).priority(999)
            make.width.equalTo(26)
        }
        empty.byAddTo(content) { make in
            make.center.equalToSuperview()
            make.leading.greaterThanOrEqualToSuperview().offset(16)
            make.trailing.lessThanOrEqualToSuperview().inset(32)
        }
    }

    private func updateContacts() {
        let eligible = isCurrent ? (try? IMCreateGroupService.eligibleContactIDs(in: session, namespace: namespace)) ?? [] : []
        let stars = IMContactLocalStars.ids(session: session)
        var seen = Set<String>()
        let friends = contacts.filter {
            let id = $0["id"].text.lowercased()
            return eligible.contains(id) && seen.insert(id).inserted
        }
        selected.formIntersection(seen)
        let groups = Dictionary(grouping: friends) { person in
            return stars.contains(person["id"].text) ? "🌟" : IMContactsVC.sectionKey(Self.displayName(person))
        }
        let updatedSections = indexTitles.map { title in
            return (groups[title] ?? []).sorted {
                Self.displayName($0).localizedStandardCompare(Self.displayName($1)) == .orderedAscending
            }
        }
        if sections != updatedSections {
            sections = updatedSections
            sectionIndex.updateAvailable(IndexSet(sections.indices.filter { !sections[$0].isEmpty }))
            empty.byHidden(!friends.isEmpty)
            table.byReloadData()
            for (section, rows) in sections.enumerated() {
                for (row, person) in rows.enumerated() where selected.contains(person["id"].text.lowercased()) {
                    table.bySelectRow(IndexPath(row: row, section: section), animated: false)
                }
            }
        }
        updateActions()
    }

    private static func displayName(_ item: IMJSON) -> String {
        return item.firstText("displayName", "title", "username")
    }

    private func updateActions() {
        let enabled = !isSubmitting && isCurrent && selected.count >= IMCreateGroupService.minimumInvites
        done.byEnabled(enabled)
            .byBackgroundColor(enabled ? IMUI.greenFill : IMUI.selection)
            .byTitleColor(enabled ? .white : IMUI.secondary)
        cancel.isEnabled = !isSubmitting
    }

    private func submit() {
        guard !isSubmitting, isCurrent, selected.count >= IMCreateGroupService.minimumInvites else {
            return
        }
        isSubmitting = true
        navigationController?.isModalInPresentation = true
        updateActions()
        let ids = selected
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                isSubmitting = false
                navigationController?.isModalInPresentation = false
                updateActions()
            }
            do {
                let conversation = try await IMCreateGroupService(session: session)
                    .create(inviting: ids, namespace: namespace, family: family)
                if isCurrent, let navigation = navigationController, navigation.presentingViewController != nil {
                    navigation.dismiss(animated: true) { [onCreated] in
                        onCreated(conversation)
                    }
                }
            } catch {
                if isCurrent, viewIfLoaded?.window != nil {
                    throw error
                }
            }
        }
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return sections[section].count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return sections[section].isEmpty ? nil : indexTitles[section]
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "groupCreate.contact", for: indexPath) as! IMConversationCell
        let person = sections[indexPath.section][indexPath.row]
        cell.configure(person, contactSignature: true, showsContactInitial: true)
        cell.setContactInsets(leading: 4, trailing: 34)
        cell.setContactSeparatorVisible(true)
        let id = person["id"].text.lowercased()
        updateSelectionTrait(on: cell, selected: selected.contains(id))
        return cell.byAccessibilityIdentifier("groupCreate.contact." + id)
    }

    func tableView(_ tableView: UITableView, willSelectRowAt indexPath: IndexPath) -> IndexPath? {
        return !isSubmitting && selected.count < IMCreateGroupService.maximumInvites ? indexPath : nil
    }

    func tableView(_ tableView: UITableView, willDeselectRowAt indexPath: IndexPath) -> IndexPath? {
        return isSubmitting ? nil : indexPath
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        selected.insert(sections[indexPath.section][indexPath.row]["id"].text.lowercased())
        if let cell = tableView.cellForRow(at: indexPath) {
            updateSelectionTrait(on: cell, selected: true)
        }
        updateActions()
    }

    func tableView(_ tableView: UITableView, didDeselectRowAt indexPath: IndexPath) {
        selected.remove(sections[indexPath.section][indexPath.row]["id"].text.lowercased())
        if let cell = tableView.cellForRow(at: indexPath) {
            updateSelectionTrait(on: cell, selected: false)
        }
        updateActions()
    }

    private func updateSelectionTrait(on cell: UITableViewCell, selected: Bool) {
        if selected {
            cell.accessibilityTraits.insert(.selected)
        } else {
            cell.accessibilityTraits.remove(.selected)
        }
    }
}
