//
//  IMLanguageSettingsVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import GKNavigationBarSwift
import JobsByUIKit
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
final class IMLanguageSettingsVC: IMBaseVC,
                                  UITableViewDataSource,
                                  UITableViewDelegate {

    private lazy var table = UITableView.make(style: .insetGrouped)
        .byDataSource(self)
        .byDelegate(self)
        .byBackgroundColor(IMUI.background)
        .byAccessibilityIdentifier("settings.language.list")

    override func viewDidLoad() {
        screenTitle = IMStrings.text("settingsLanguage")
        super.viewDidLoad()
        table.byAddTo(content) { make in
            make.edges.equalToSuperview()
        }
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(reloadLocalization),
                                               name: IMStrings.languageDidChange,
                                               object: nil)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return IMStrings.languages.count + 1
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let option = language(at: indexPath.row)
        let selected = option.code == IMStrings.languagePreference
        let cell = UITableViewCell.make(style: .default, reuseIdentifier: nil)
        let visibleTitle = option.flag.isEmpty ? option.name : option.flag + "  " + option.name
        IMUI.cellTheme(cell)
            .byText(visibleTitle)
            .byIMThemeAccessoryType(selected ? .checkmark : .none)
            .byTintColor(IMUI.green)
            .byAccessibilityIdentifier("settings.language." + option.code)
        if option.code == "system" {
            cell.byImage(UIImage.make(symbol: "globe"))
                .byImageView {
                    $0.byTintColor(IMUI.green)
                }
        }
        cell.accessibilityLabel = option.name
        cell.accessibilityTraits.insert(.button)
        if selected {
            cell.accessibilityTraits.insert(.selected)
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let code = language(at: indexPath.row).code
        navigationController?.popViewController(animated: false)
        guard code != IMStrings.languagePreference else {
            return
        }
        IMStrings.selectLanguage(code)
        session.changed?()
    }

    private func language(at row: Int) -> (code: String, name: String, flag: String) {
        if row == 0 {
            return ("system", IMStrings.text("system"), "")
        }
        return IMStrings.languages[row - 1]
    }

    @objc private func reloadLocalization() {
        screenTitle = IMStrings.text("settingsLanguage")
        gk_navTitle = screenTitle
        table.byReloadData()
    }
}
