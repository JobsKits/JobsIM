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
    private let languages = ["zh-Hans", "zh-Hant", "bo", "en", "ja", "fr", "es", "de", "ru", "ko"]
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
            Label(glass,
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

    private var glass: String {
        let translations = ["zh": "液态玻璃", "bo": "ཆུ་ཤེལ།", "fr": "Verre liquide",
                            "ja": "リキッドガラス", "es": "Cristal líquido", "de": "Flüssigglas",
                            "ru": "Жидкое стекло", "ko": "리퀴드 글래스"]
        return translations[locale.language.languageCode?.identifier ?? ""] ?? "Liquid Glass"
    }
}
