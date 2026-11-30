//
//  IMForwardRecipientVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import GKNavigationBarSwift
import JobsByUIKit
import JobsIMCore
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
final class IMForwardRecipientVC: IMBaseVC, UITableViewDataSource, UITableViewDelegate {
    struct Recipient {
        let value: IMJSON
        let isContact: Bool

        var title: String { value.firstText("displayName", "title", "username", "id") }
        var subtitle: String { value["username"].text }
    }

    private let recipients: [Recipient]
    private let messageCount: Int
    private let onSend: (Recipient) -> Void
    private var displayed: [Recipient] = []
    private lazy var search = IMUI.field(IMStrings.text("search"))
        .byAccessibilityIdentifier("chat.forwardRecipients.search")
    private lazy var table = UITableView.make()
        .byAccessibilityIdentifier("chat.forwardRecipients")
        .byDataSource(self)
        .byDelegate(self)
        .byBackgroundColor(IMUI.background)
        .byKeyboardDismissMode(.onDrag)
    private lazy var empty = IMUI.label(IMStrings.text("empty"), style: .body, color: IMUI.secondary)
        .byTextAlignment(.center)
    private lazy var closeItem = UIBarButtonItem.make(title: IMStrings.text("close")).onTap { [weak self] _ in
        self?.dismiss(animated: true)
    }

    init(contacts: [IMJSON], groups: [IMJSON], count: Int, onSend: @escaping (Recipient) -> Void) {
        recipients = contacts.map { Recipient(value: $0, isContact: true) }
            + groups.map { Recipient(value: $0, isContact: false) }
        messageCount = count
        self.onSend = onSend
        super.init(nibName: nil, bundle: nil)
        screenTitle = IMStrings.text("forwardSelectRecipient")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        search.byAddTo(content) { make in
            make.top.equalToSuperview().inset(6)
            make.leading.trailing.equalToSuperview().inset(16)
            make.height.greaterThanOrEqualTo(44).priority(999)
        }
        search.addTarget(self, action: #selector(filterRecipients), for: .editingChanged)
        table.register(IMForwardRecipientCell.self, forCellReuseIdentifier: "recipient")
        table.byAddTo(content) { make in
            make.top.equalTo(self.search.snp.bottom).offset(8)
            make.leading.trailing.bottom.equalToSuperview()
        }
        empty.byAddTo(content) { make in
            make.top.equalTo(self.table.snp.top).offset(36)
            make.leading.trailing.equalToSuperview().inset(20)
        }
        filterRecipients()
    }

    override func applyNavigationAppearance() {
        super.applyNavigationAppearance()
        gk_navLeftBarButtonItem = closeItem
    }

    @objc private func filterRecipients() {
        let query = (search.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        displayed = query.isEmpty ? recipients : recipients.filter {
            $0.title.localizedStandardContains(query) || $0.subtitle.localizedStandardContains(query)
        }
        empty.byHidden(!displayed.isEmpty)
        table.reloadData()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return displayed.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "recipient", for: indexPath) as! IMForwardRecipientCell
        cell.show(displayed[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard displayed.indices.contains(indexPath.row), presentedViewController == nil else { return }
        let recipient = displayed[indexPath.row]
        view.byEndEditing(true)
        let count = String(format: IMStrings.text("forwardSelectedCount"), messageCount)
        let alert = UIAlertController.make(title: IMStrings.text("forwardSendTo") + " " + recipient.title,
                                           message: count, style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("send")) { [weak self] in
            guard let self, let host = self.navigationController?.presentingViewController else { return }
            let send = self.onSend
            host.dismiss(animated: true) {
                send(recipient)
            }
        })
        IMUI.presentDialog(alert, on: self)
    }
}
