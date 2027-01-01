//
//  IMAppearanceTests.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月27日，星期日.
//

import SwiftUI

@main
@MainActor
struct IMAppearanceTests {

    static func main() {
        guard CommandLine.arguments.count == 2,
              let resources = Bundle(path: CommandLine.arguments[1]) else {
            fatalError("请传入客户端的语言资源目录")
        }
        let regions = ["zh-CN", "zh-Hant-HK", "bo-CN", "en-US", "ja-JP", "fr-CA", "es-MX", "de-AT", "ru-RU", "ko-KR"]
        precondition(DesktopText.languages.count == regions.count)
        for (language, region) in zip(DesktopText.languages, regions) {
            guard let url = resources.url(forResource: language,
                                          withExtension: "lproj"),
                  let source = Bundle(url: url) else {
                fatalError("缺少语言资源 \(language)")
            }
            for name in [language, region] {
                let locale = Locale(identifier: name)
                precondition(DesktopText.language(for: locale) == language)
                for key in ["authPasswordRequirements", "passwordChangeInvalid", "settingsRecoveryVerify"] {
                    let format = source.localizedString(forKey: key,
                                                        value: nil,
                                                        table: nil)
                    precondition(!format.isEmpty && format != key)
                    precondition(DesktopText.localized(key,
                                                       locale: locale,
                                                       bundle: resources) == format)
                    if key == "settingsRecoveryVerify" {
                        continue
                    }
                    precondition(format.contains("%d"))
                    for minimum in [4, 15] {
                        let expected = format.replacingOccurrences(of: "%d",
                                                                   with: String(minimum))
                        let actual = DesktopText.passwordHint(key,
                                                              minimum: minimum,
                                                              locale: locale,
                                                              bundle: resources)
                        precondition(expected == actual, "\(language) \(key) \(minimum)")
                    }
                }
            }
        }
        precondition(DesktopText.language(for: Locale(identifier: "it-IT")) == "en")
        precondition(Preferences.glass(for: Locale(identifier: "zh-TW")) == "液態玻璃")
        precondition(Preferences.glass(for: Locale(identifier: "zh-Hans-HK")) == "液态玻璃")
        precondition(Preferences.colorScheme(for: "system") == nil)
        precondition(Preferences.colorScheme(for: "glass") == nil)
        precondition(Preferences.colorScheme(for: "light") == .light)
        precondition(Preferences.colorScheme(for: "dark") == .dark)
        print("十种语言、区域变体、密码提示和四种外观检查通过")
    }
}
