//
//  Preferences.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import SwiftUI

struct Preferences: View {

    @Binding var appearance: String
    @Binding var language: String
    var inline = false
    @Environment(\.locale) private var locale
    private let languages = DesktopText.languages
    private let flags = ["🇨🇳", "🇨🇳", "🇨🇳", "🇺🇸", "🇯🇵", "🇫🇷", "🇪🇸", "🇩🇪", "🇷🇺", "🇰🇷"]

    var body: some View {
        if inline {
            themePicker
            languagePicker
        } else {
            Menu {
                themePicker
            } label: {
                Label("theme",
                      systemImage: "circle.lefthalf.filled")
            }
            .help("theme")
            Menu {
                languagePicker
            } label: {
                Label("language",
                      systemImage: "globe")
            }
            .help("language")
        }
    }

    private var themePicker: some View {
        Picker("theme",
               selection: $appearance) {
            Label("system",
                  systemImage: "display").tag("system")
            Label("light",
                  systemImage: "sun.max").tag("light")
            Label("dark",
                  systemImage: "moon").tag("dark")
            Label(Self.glass(for: locale),
                  systemImage: "drop").tag("glass")
        }
    }

    private var languagePicker: some View {
        Picker("language",
               selection: $language) {
            Text("system").tag("system")
            ForEach(languages.indices,
                    id: \.self) { index in
                let id = languages[index]
                let name = Locale(identifier: id).localizedString(forIdentifier: id) ?? id
                Text(verbatim: "\(flags[index])  \(name)").tag(id)
            }
        }
    }

    static func colorScheme(for appearance: String) -> ColorScheme? {
        switch appearance {
        case "light":
            return .light
        case "dark":
            return .dark
        // 跟随系统和液态玻璃都尊重窗口当前的明暗外观。
        default:
            return nil
        }
    }

    static func glass(for locale: Locale) -> String {
        let translations = ["zh-Hans": "液态玻璃", "zh-Hant": "液態玻璃", "bo": "ཆུ་ཤེལ།", "fr": "Verre liquide",
                            "ja": "リキッドガラス", "es": "Cristal líquido", "de": "Flüssigglas",
                            "ru": "Жидкое стекло", "ko": "리퀴드 글래스"]
        return translations[DesktopText.language(for: locale)] ?? "Liquid Glass"
    }
}
