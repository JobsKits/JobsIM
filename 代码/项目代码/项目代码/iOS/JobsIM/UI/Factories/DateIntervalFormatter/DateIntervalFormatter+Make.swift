//
//  DateIntervalFormatter+Make.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月12日，星期六.
//

import Foundation

extension DateIntervalFormatter {

    static func make(
        locale: Locale,
        dateStyle: DateIntervalFormatter.Style,
        timeStyle: DateIntervalFormatter.Style
    ) -> DateIntervalFormatter {
        let formatter = DateIntervalFormatter()
        formatter.locale = locale
        formatter.dateStyle = dateStyle
        formatter.timeStyle = timeStyle
        return formatter
    }
}
