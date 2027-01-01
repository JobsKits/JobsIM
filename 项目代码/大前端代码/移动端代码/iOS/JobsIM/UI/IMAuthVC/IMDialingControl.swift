//
//  IMDialingControl.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月26日，星期六.
//

import UIKit
import SnapKit
import JobsByUIKit
import JobsSwiftDSL

@MainActor
final class IMDialingControl {
    private(set) var region = IMDialingRegion.initial()
    private let changed: () -> Void
    let button = UIButton.sys()
        .byTitleFont(IMUI.font(.footnote))
        .byTintColor(IMUI.green)
        .byTitleColor(IMUI.green)
        .byBackgroundColor(IMUI.selection)
        .byCornerRadius(12)
        .byContentInsets(NSDirectionalEdgeInsets(top: 0,
                                                 leading: 8,
                                                 bottom: 0,
                                                 trailing: 8))
        .byContentHorizontalAlignment(.leading)
        .byTitleAdjustsFontSizeToFitWidth(true)
        .byTitleMinimumScaleFactor(0.80)

    init(
        identifier: String,
        changed: @escaping () -> Void
    ) {
        self.changed = changed
        button.byAccessibilityIdentifier(identifier)
            .onTap { [weak self] _ in
                self?.showList()
            }
        button.setContentHuggingPriority(.required,
                                         for: .horizontal)
        button.setContentCompressionResistancePriority(.defaultHigh,
                                                       for: .horizontal)
        refreshTitle()
    }

    func refreshTitle() {
        let locale = Locale(identifier: IMStrings.effectiveLanguage)
        button.byTitle(region.caption,
                       for: .normal)
            .byAccessibilityLabel(IMStrings.text("profileCountryCode"))
        button.accessibilityValue = region.name(in: locale) + " " + region.prefix
    }

    // 粘贴完整号码时只保留本地部分，避免重复添加国际区号。
    func acceptInternationalNumber(in field: UITextField) {
        guard let value = field.text,
              let result = region.split(value) else {
            return
        }
        region = result.region
        field.byText(result.national)
        refreshTitle()
    }

    func select(_ next: IMDialingRegion) {
        guard next != region else {
            return
        }
        region = next
        refreshTitle()
        changed()
    }

    private func showList() {
        var target: UIResponder? = button
        while let current = target, !(current is UIViewController) {
            target = current.next
        }
        guard let host = target as? UIViewController,
              host.presentedViewController == nil else {
            return
        }
        host.view.byEndEditing(true)
        let picker = IMDialingPickerVC(selected: region) { [weak self] next in
            self?.select(next)
        }
        let controller = UINavigationController(rootViewController: picker)
            .byOverrideUserInterfaceStyle(host.traitCollection.userInterfaceStyle)
        controller.sheetPresentationController?.detents = [.medium(), .large()]
        controller.sheetPresentationController?.prefersGrabberVisible = true
        host.present(controller,
                     animated: true)
    }
}
