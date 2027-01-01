//
//  IMStrings.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import Foundation
import JobsByUIKit  // UIKit 控件与配置封装

enum IMStrings {

    static let languageDidChange = Notification.Name("JobsIM.languageDidChange")
    static let languages: [(code: String, name: String, flag: String)] = [("zh-Hans", "简体中文", "🇨🇳"),
                                                                          ("zh-Hant", "繁體中文", "🇨🇳"),
                                                                          ("bo", "བོད་ཡིག", "🇨🇳"),
                                                                          ("en", "English", "🇬🇧"),
                                                                          ("ja", "日本語", "🇯🇵"),
                                                                          ("fr", "Français", "🇫🇷"),
                                                                          ("es", "Español", "🇪🇸"),
                                                                          ("de", "Deutsch", "🇩🇪"),
                                                                          ("ru", "Русский", "🇷🇺"),
                                                                          ("ko", "한국어", "🇰🇷"),]

    static var languagePreference: String {
        let saved = UserDefaults.standard.string(forKey: "language") ?? "zh-Hans"
        return saved == "system" || languages.contains {
            $0.code == saved
        } ? saved : "zh-Hans"
    }

    static var effectiveLanguage: String {
        let saved = languagePreference
        guard saved == "system" else {
            return saved
        }
        return Bundle.preferredLocalizations(from: languages.map {
            $0.code
        },
                                             forPreferences: Locale.preferredLanguages)
            .first ?? "zh-Hans"
    }

    static var languageName: String {
        let saved = languagePreference
        if saved == "system" {
            return text("system")
        }
        return languages.first {
            $0.code == saved
        }?.name ?? ""
    }

    static func selectLanguage(_ code: String) {
        guard code != languagePreference,
              code == "system" || languages.contains(where: {
                  $0.code == code
              }) else {
            return
        }
        UserDefaults.standard.set(code,
                                  forKey: "language")
        NSObject.post(languageDidChange.rawValue)
    }

    static func text(_ key: String) -> String {
        let path = Bundle.main.path(forResource: effectiveLanguage,
                                    ofType: "lproj")
        let bundle = path.flatMap(Bundle.init(path:)) ?? .main
        return bundle.localizedString(forKey: key,
                                      value: key,
                                      table: nil)
    }

    static func text(
        _ key: String,
        fallback: String
    ) -> String {
        let value = text(key)
        return value == key ? fallback : value
    }
}
