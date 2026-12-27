//
//  IMFontSizeSheetVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月26日，星期四.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMFontSizeSheetVC: UIViewController,
                               UITableViewDataSource,
                               UITableViewDelegate {

    static let presets: [(key: String, scale: Int)] = [("small", -2),
                                                       ("standard", 0),
                                                       ("large", 4)]

    private let allowsRetry: Bool
    private let save: (String?) async throws -> Void
    private var saving = false

    private lazy var stack = IMUI.stack(spacing: 8)
    private lazy var header = IMUI.stack(spacing: 12)
        .byAxis(.horizontal)
        .byAlignment(.center)
    private lazy var heading = IMUI.label(IMStrings.text("font"),
                                          style: .headline)
    private lazy var done = IMUI.button(IMStrings.text("done"),
                                        primary: true) { [weak self] in
        self?.dismiss(animated: true)
    }.byContentInsets(NSDirectionalEdgeInsets(top: 0,
                                              leading: 14,
                                              bottom: 0,
                                              trailing: 14))
        .byAccessibilityIdentifier("settings.font.done")
    private lazy var table = UITableView.make(style: .insetGrouped)
        .byDataSource(self)
        .byDelegate(self)
        .byAccessibilityIdentifier("settings.font.list")
        .byBackgroundColor(IMUI.background)
        .byRowHeight(UITableView.automaticDimension)
        .byEstimatedRowHeight(54)
    private lazy var retry = IMUI.button(IMStrings.text("retryOriginalState")) { [weak self] in
        self?.selectSize(nil)
    }.byAccessibilityIdentifier("settings.font.retry")

    init(
        allowsRetry: Bool,
        save: @escaping (String?) async throws -> Void
    ) {
        self.allowsRetry = allowsRetry
        self.save = save
        super.init(nibName: nil,
                   bundle: nil)
        byModalPresentationStyle(.pageSheet)
        sheetPresentationController?.detents = [.medium(),
                                                .large()]
        sheetPresentationController?.prefersGrabberVisible = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.byBackgroundColor(IMUI.background)
        heading.setContentCompressionResistancePriority(.defaultLow,
                                                        for: .horizontal)
        done.setContentHuggingPriority(.required,
                                       for: .horizontal)
        done.setContentCompressionResistancePriority(.required,
                                                     for: .horizontal)
        header.byAddArrangedSubviews([heading,
                                      done])
        done.snp.makeConstraints {
            $0.width.greaterThanOrEqualTo(44)
            $0.height.greaterThanOrEqualTo(48)
        }
        stack.byAddArrangedSubviews([header,
                                     table])
        if allowsRetry {
            stack.byAddArrangedSubview(retry)
            retry.snp.makeConstraints {
                $0.height.greaterThanOrEqualTo(44)
            }
        }
        stack.byAddTo(view) { [unowned self] make in
            make.top.equalTo(self.view.safeAreaLayoutGuide.snp.top).offset(12)
            make.leading.trailing.equalTo(self.view.safeAreaLayoutGuide).inset(16)
            make.bottom.equalTo(self.view.safeAreaLayoutGuide.snp.bottom).inset(12)
        }
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return Self.presets.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let preset = Self.presets[indexPath.row]
        let size = JobsFont.preferredFont(forTextStyle: .body)
        let selected = preset.scale == UserDefaults.standard.integer(forKey: "fontScale")
        return IMUI.cellTheme(UITableViewCell.make())
            .byText(IMStrings.text(preset.key))
            .byTitleFont(size.withSize(size.pointSize + CGFloat(preset.scale)))
            .byIMThemeAccessoryType(selected ? .checkmark : .none)
            .byAccessibilityIdentifier("settings.font." + preset.key)
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath,
                              animated: true)
        selectSize(Self.presets[indexPath.row].key)
    }

    private func selectSize(_ key: String?) {
        guard !saving else {
            return
        }
        saving = true
        Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.saving = false
            }
            do {
                try await self.save(key)
                self.table.byReloadData()
            } catch {
                IMUI.alert(self,
                           message: error.localizedDescription)
            }
        }
    }
}
