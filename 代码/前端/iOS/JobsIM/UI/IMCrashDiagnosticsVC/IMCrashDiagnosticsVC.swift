//
//  IMCrashDiagnosticsVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

#if DEBUG
import GKNavigationBarSwift
import JobsByUIKit
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
final class IMCrashDiagnosticsVC: IMBaseVC, UITableViewDataSource, UITableViewDelegate {
    private var reports: [IMCrashReport] = []
    private lazy var table = UITableView.make(style: .insetGrouped)
        .byDataSource(self).byDelegate(self).byBackgroundColor(IMUI.background)
        .byAccessibilityIdentifier("crashReports.list")
    private lazy var editButton = IMUI.button(IMStrings.text("edit")) { [weak self] in
        guard let self else { return }
        self.table.setEditing(!self.table.isEditing, animated: true)
        self.updateActions()
    }.byAccessibilityIdentifier("crashReports.edit")
    private lazy var selectAll = IMUI.button(IMStrings.text("crashSelectAll")) { [weak self] in
        self?.toggleAll()
    }.byAccessibilityIdentifier("crashReports.selectAll")
    private lazy var removeButton = UIButton.sys()
        .byImage(UIImage.make(symbol: "trash"))
        .byAccessibilityLabel(IMStrings.text("crashDelete"))
        .byAccessibilityIdentifier("crashReports.delete")
        .onTap { [weak self] _ in
            self?.confirmDeletion()
        }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("crashReports")
        rightActions = [selectAll, removeButton]
        super.viewDidLoad()
        let edit = UIBarButtonItem(customView: editButton)
        if let back = gk_navLeftBarButtonItem {
            gk_navLeftBarButtonItems = [back, edit]
        } else {
            gk_navLeftBarButtonItems = [edit]
        }
        table.allowsMultipleSelectionDuringEditing = true
        table.byAddTo(content) { $0.edges.equalToSuperview() }
        NotificationCenter.default.addObserver(self, selector: #selector(reloadReports),
                                               name: IMCrashDiagnostics.reportsDidChange, object: nil)
        reloadReports()
    }

    private var selectedRows: [IndexPath] {
        return table.indexPathsForSelectedRows ?? []
    }

    @objc private func reloadReports() {
        let previous = Set(selectedRows.compactMap { reports.indices.contains($0.row) ? reports[$0.row].id : nil })
        reports = IMCrashDiagnostics.shared.reports()
        table.byReloadData()
        if table.isEditing {
            for (index, item) in reports.enumerated() where previous.contains(item.id) {
                table.selectRow(at: IndexPath(row: index, section: 0), animated: false, scrollPosition: .none)
            }
        }
        if reports.isEmpty {
            let empty = IMUI.label(IMStrings.text("crashReportsEmpty"), style: .body, color: IMUI.secondary)
                .byTextAlignment(.center).byNumberOfLines(0)
            table.backgroundView = empty
            table.setEditing(false, animated: true)
        } else {
            table.backgroundView = nil
        }
        updateActions()
    }

    private func updateActions() {
        editButton.byTitle(IMStrings.text(table.isEditing ? "done" : "edit"))
            .byEnabled(!reports.isEmpty)
        selectAll.byHidden(!table.isEditing)
            .byTitle(IMStrings.text(selectedRows.count == reports.count ? "crashDeselectAll" : "crashSelectAll"))
        removeButton.byEnabled(table.isEditing ? !selectedRows.isEmpty : !reports.isEmpty)
    }

    private func toggleAll() {
        if selectedRows.count == reports.count {
            for index in selectedRows {
                table.deselectRow(at: index, animated: true)
            }
        } else {
            for index in reports.indices {
                table.selectRow(at: IndexPath(row: index, section: 0), animated: true, scrollPosition: .none)
            }
        }
        updateActions()
    }

    private func confirmDeletion() {
        let ids = table.isEditing ? Set(selectedRows.map { reports[$0.row].id }) : Set(reports.map(\.id))
        guard !ids.isEmpty else { return }
        let alert = UIAlertController.make(title: IMStrings.text("crashDelete"),
                                           message: IMStrings.text(table.isEditing ? "crashDeleteSelection" : "crashDeleteAll"), style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("crashDelete"), style: .destructive) { [weak self] in
            _ = self?.delete(ids)
        })
        present(alert, animated: true)
    }

    @discardableResult
    private func delete(_ ids: Set<String>) -> Bool {
        do {
            try IMCrashDiagnostics.shared.delete(ids)
            return true
        } catch {
            reloadReports()
            IMUI.alert(self, message: error.localizedDescription)
            return false
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return reports.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let report = reports[indexPath.row]
        let date = DateFormatter()
        let language = IMStrings.effectiveLanguage
        date.locale = Locale(identifier: language)
        date.dateFormat = language.hasPrefix("zh") ? "yyyy年MM月dd日 HH时mm分ss秒" : "yyyy-MM-dd HH:mm:ss"
        let prefix = report.exactTime ? "" : IMStrings.text("crashDiagnosticWindow") + " · "
        return IMUI.cellTheme(UITableViewCell.make(style: .subtitle, reuseIdentifier: nil))
            .byText(report.reason.isEmpty ? IMStrings.text("crashReports") : report.reason)
            .bySecondaryText(prefix + date.string(from: report.date))
            .byIMThemeAccessoryType(.disclosureIndicator)
            .byAccessibilityIdentifier("crashReports.row." + report.id)
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        if tableView.isEditing {
            updateActions()
            return
        }
        tableView.deselectRow(at: indexPath, animated: true)
        let report = reports[indexPath.row]
        navigationController?.pushViewController(IMCrashReportDetailVC(report), animated: true)
    }

    func tableView(_ tableView: UITableView, didDeselectRowAt indexPath: IndexPath) {
        updateActions()
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
        -> UISwipeActionsConfiguration? {
        let id = reports[indexPath.row].id
        let action = UIContextualAction(style: .destructive, title: IMStrings.text("crashDelete")) { [weak self] _, _, done in
            done(self?.delete([id]) == true)
        }
        let actions = UISwipeActionsConfiguration(actions: [action])
        actions.performsFirstActionWithFullSwipe = false
        return actions
    }
}

@MainActor
private final class IMCrashReportDetailVC: IMBaseVC {
    private let report: IMCrashReport
    private lazy var details = UITextView.jobsMake {
        $0.byEditable(false).byFont(.monospacedSystemFont(ofSize: 13, weight: .regular))
            .byBackgroundColor(IMUI.background).byTextColor(IMUI.foreground)
    }

    init(_ report: IMCrashReport) {
        self.report = report
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("crashReports")
        let share = IMUI.button(IMStrings.text("crashExport")) { [weak self] in
            self?.exportReport()
        }.byAccessibilityIdentifier("crashReports.export")
        rightActions = [share]
        super.viewDidLoad()
        details.text = formatted()
        details.byAddTo(content) { $0.edges.equalToSuperview().inset(12) }
    }

    private func formatted() -> String {
        let object = try? JSONSerialization.jsonObject(with: report.diagnosis)
        let bytes = object.flatMap { try? JSONSerialization.data(withJSONObject: $0, options: [.prettyPrinted, .sortedKeys]) }
        return String(decoding: bytes ?? report.diagnosis, as: UTF8.self)
    }

    private func exportReport() {
        let activity = UIActivityViewController(activityItems: [formatted()], applicationActivities: nil)
        activity.popoverPresentationController?.sourceView = rightActions.first ?? view
        present(activity, animated: true)
    }
}
#endif
