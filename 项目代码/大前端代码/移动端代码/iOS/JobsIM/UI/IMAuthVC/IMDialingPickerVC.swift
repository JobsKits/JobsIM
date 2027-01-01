//
//  IMDialingPickerVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月26日，星期六.
//

import UIKit
import SnapKit
import JobsByUIKit
import JobsSwiftDSL

@MainActor
final class IMDialingPickerVC: UIViewController,
                               UITableViewDataSource,
                               UITableViewDelegate {
    private let selected: IMDialingRegion
    private let onSelect: (IMDialingRegion) -> Void
    private let locale = Locale(identifier: IMStrings.effectiveLanguage)
    private var rows = IMDialingRegion.all
    private lazy var search = UISearchTextField.jobsMake { field in
        field.byBackgroundColor(IMUI.panel)
            .byClearButtonMode(.whileEditing)
            .byAutocapitalizationType(.none)
            .byAutocorrectionType(.no)
            .byAccessibilityIdentifier("jobs.country.search")
            .byAddAction(for: .editingChanged) { [weak self] _ in
                self?.filterCountries()
            }
        IMUI.styleSearch(field,
                         placeholder: IMStrings.text("dialingSearch"))
    }
    private lazy var table = UITableView.make(style: .plain)
        .byDelegate(self)
        .byDataSource(self)
        .byBackgroundColor(IMUI.background)
        .byAccessibilityIdentifier("jobs.country.list")
    private lazy var empty = IMUI.label(IMStrings.text("dialingEmpty"),
                                        style: .body,
                                        color: IMUI.secondary)
        .byTextAlignment(.center)
        .byNumberOfLines(0)

    init(
        selected: IMDialingRegion,
        onSelect: @escaping (IMDialingRegion) -> Void
    ) {
        self.selected = selected
        self.onSelect = onSelect
        super.init(nibName: nil,
                   bundle: nil)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = IMStrings.text("dialingTitle")
        view.byBackgroundColor(IMUI.background)
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .close,
                                                            primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })
        search.byAddTo(view) { [unowned self] make in
            make.top.equalTo(self.view.safeAreaLayoutGuide).offset(10)
            make.leading.trailing.equalTo(self.view.safeAreaLayoutGuide).inset(16)
            make.height.greaterThanOrEqualTo(44)
        }
        table.byAddTo(view) { [unowned self] make in
            make.top.equalTo(self.search.snp.bottom).offset(10)
            make.leading.trailing.equalTo(self.view.safeAreaLayoutGuide)
            make.bottom.equalTo(self.view.keyboardLayoutGuide.snp.top)
        }
        table.keyboardDismissMode = .onDrag
        table.tintColor = IMUI.green
        table.separatorColor = IMUI.separator
        table.estimatedRowHeight = 52
    }

    private func filterCountries() {
        rows = IMDialingRegion.matching(search.text ?? "",
                                        locale: locale)
        table.backgroundView = rows.isEmpty ? empty : nil
        table.reloadData()
        table.setContentOffset(.zero,
                               animated: false)
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return rows.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let reusable = tableView.dequeueReusableCell(withIdentifier: "region")
            ?? UITableViewCell(style: .value1,
                               reuseIdentifier: "region")
        let cell = IMUI.cellTheme(reusable)
        let item = rows[indexPath.row]
        var text = cell.defaultContentConfiguration()
        text.text = item.flag + "  " + item.name(in: locale)
        text.textProperties.color = IMUI.foreground
        text.textProperties.font = IMUI.font(.body)
        text.textProperties.numberOfLines = 0
        text.secondaryText = item.prefix
        text.secondaryTextProperties.font = IMUI.font(.subheadline)
        text.secondaryTextProperties.color = IMUI.secondary
        text.directionalLayoutMargins.top = 14
        text.directionalLayoutMargins.bottom = 14
        cell.contentConfiguration = text
        cell.accessoryType = selected == item ? .checkmark : .none
        cell.accessibilityIdentifier = "jobs.country." + item.id
        return cell
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        guard rows.indices.contains(indexPath.row) else {
            return
        }
        onSelect(rows[indexPath.row])
        dismiss(animated: true)
    }
}
