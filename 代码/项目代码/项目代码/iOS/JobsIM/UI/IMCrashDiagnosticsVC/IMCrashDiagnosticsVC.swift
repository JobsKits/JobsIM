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
    private static let deleteColor = UIColor.make(light: 0xA11D2D, dark: 0xFF8C8C)
    private lazy var table = UITableView.make(style: .insetGrouped)
        .byDataSource(self).byDelegate(self).byBackgroundColor(IMUI.background)
        .byAccessibilityIdentifier("crashReports.list")
    private lazy var empty = IMUI.label(IMStrings.text("crashReportsEmpty"), style: .body, color: IMUI.secondary)
        .byTextAlignment(.center)
        .byNumberOfLines(0)
    private lazy var editItem = UIBarButtonItem.make(title: IMStrings.text("edit"))
        .onTap { [weak self] _ in
            self?.toggleEditing()
        }
    private lazy var doneItem = UIBarButtonItem.make(image: UIImage.make(symbol: "checkmark"))
        .onTap { [weak self] _ in
            self?.toggleEditing()
        }
    private lazy var closeItem = UIBarButtonItem.make(image: UIImage.make(symbol: "xmark"))
        .onTap { [weak self] _ in
            self?.dismiss(animated: true)
        }
    private lazy var removeAllItem = UIBarButtonItem.make(title: IMStrings.text("crashDeleteAllButton"))
        .onTap { [weak self] _ in
            guard let self else {
                return
            }
            self.confirmDeletion(Set(self.reports.map(\.id)), all: true)
        }
    private lazy var selectAll = IMUI.button(IMStrings.text("crashSelectAll")) { [weak self] in
        self?.toggleAll()
    }.byAccessibilityIdentifier("crashReports.selectAll")
    private lazy var removeSelection = IMUI.button(IMStrings.text("crashDeleteSelectedButton")) { [weak self] in
        guard let self else {
            return
        }
        let ids = self.selectedRows.compactMap { self.reports.indices.contains($0.row) ? self.reports[$0.row].id : nil }
        self.confirmDeletion(Set(ids), all: false)
    }.byTitleColor(Self.deleteColor)
        .byAccessibilityIdentifier("crashReports.deleteSelection")
    private lazy var editToolbar = IMUI.stack(spacing: 8)
        .byAxis(.horizontal)
        .byDistribution(.fillEqually)
        .byAddArrangedSubviews([selectAll, removeSelection])
    private lazy var body = IMUI.stack(spacing: 0)
        .byAddArrangedSubviews([table, editToolbar])

    static func makeSheet() -> UINavigationController {
        let navigation = UINavigationController.make(IMCrashDiagnosticsVC())
        navigation.byModalPresentationStyle(.pageSheet)
        navigation.sheetPresentationController?.prefersGrabberVisible = true
        return navigation
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("crashReports")
        super.viewDidLoad()
        editItem.accessibilityIdentifier = "crashReports.edit"
        doneItem.accessibilityIdentifier = "crashReports.edit"
        doneItem.accessibilityLabel = IMStrings.text("done")
        closeItem.accessibilityIdentifier = "crashReports.close"
        closeItem.accessibilityLabel = IMStrings.text("close")
        removeAllItem.accessibilityIdentifier = "crashReports.delete"
        table.allowsMultipleSelectionDuringEditing = true
        body.byAddTo(content) { $0.edges.equalToSuperview() }
        editToolbar.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(44).priority(999)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(reloadReports),
                                               name: IMCrashDiagnostics.reportsDidChange, object: nil)
        reloadReports()
    }

    override func applyNavigationAppearance() {
        super.applyNavigationAppearance()
        installNavigationActions()
    }

    override func accessibilityPerformEscape() -> Bool {
        dismiss(animated: true)
        return true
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
            table.backgroundView = empty
            table.setEditing(false, animated: true)
        } else {
            table.backgroundView = nil
        }
        updateActions()
    }

    private func updateActions() {
        editToolbar.byHidden(!table.isEditing)
        selectAll.byTitle(IMStrings.text(selectedRows.count == reports.count ? "crashDeselectAll" : "crashSelectAll"))
        removeSelection.byEnabled(!selectedRows.isEmpty)
        installNavigationActions()
    }

    private func installNavigationActions() {
        guard !reports.isEmpty else {
            gk_navLeftBarButtonItem = nil
            gk_navRightBarButtonItem = nil
            return
        }
        removeAllItem.setTitleTextAttributes([.foregroundColor: Self.deleteColor], for: .normal)
        gk_navLeftBarButtonItem = table.isEditing ? doneItem : editItem
        gk_navRightBarButtonItem = table.isEditing ? removeAllItem : closeItem
    }

    private func toggleEditing() {
        table.setEditing(!table.isEditing, animated: true)
        updateActions()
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

    private func confirmDeletion(_ ids: Set<String>, all: Bool) {
        guard !ids.isEmpty else { return }
        let alert = UIAlertController.make(title: IMStrings.text("crashDelete"),
                                           message: IMStrings.text(all ? "crashDeleteAll" : "crashDeleteSelection"), style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("crashDelete"), style: .destructive) { [weak self] in
            self?.delete(ids)
        })
        present(alert, animated: true)
    }

    private func delete(_ ids: Set<String>) {
        do {
            try IMCrashDiagnostics.shared.delete(ids)
        } catch {
            reloadReports()
            IMUI.alert(self, message: error.localizedDescription)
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
        let title = report.sampleIndex.map { String.localizedStringWithFormat(IMStrings.text("crashSampleExample"), $0) }
            ?? (report.reason.isEmpty ? IMStrings.text("crashReports") : report.reason)
        return IMUI.cellTheme(UITableViewCell.make(style: .subtitle, reuseIdentifier: nil))
            .byText(title)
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
        byIMPush(IMCrashReportDetailVC(report))
    }

    func tableView(_ tableView: UITableView, didDeselectRowAt indexPath: IndexPath) {
        updateActions()
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
        -> UISwipeActionsConfiguration? {
        guard reports.indices.contains(indexPath.row) else {
            return nil
        }
        let id = reports[indexPath.row].id
        let action = UIContextualAction(style: .destructive, title: IMStrings.text("crashDelete")) { [weak self] _, _, done in
            done(false)
            self?.confirmDeletion([id], all: false)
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
    private lazy var share = UIButton.sys()
        .byImage(UIImage.make(symbol: "square.and.arrow.up"))
        .byAccessibilityLabel(IMStrings.text("crashExport"))
        .byAccessibilityIdentifier("crashReports.export")
        .onTap { [weak self] _ in
            self?.exportReport()
        }

    init(_ report: IMCrashReport) {
        self.report = report
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("crashLogDetail")
        share.frame.size = CGSize(width: 44, height: 44)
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
