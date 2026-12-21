//
//  JobsIMDesktopApp.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import SwiftUI

@main
struct JobsIMDesktopApp: App {

    @State private var accounts = DesktopAccounts()
    @State private var loginNotice: String?
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("language") private var language = "system"


    var body: some Scene {
        Window("JobsIM",
               id: "main") {
            ZStack {
                Color.workspace
                if let account = accounts.current {
                    Workspace(session: account.session,
                              account: account,
                              accounts: accounts) { notice in
                        guard accounts.current?.id == account.id else {
                            return
                        }
                        loginNotice = notice
                        accounts.finishLogout(account)
                    }
                    .id(account.id)
                } else {
                    SignIn(notice: $loginNotice,
                           accounts: accounts)
                }
            }
            .frame(minWidth: 830,
                   minHeight: 590)
            .preferredColorScheme(appearance == "light" ? .light : appearance == "dark" ? .dark : nil)
            .environment(\.locale,
                         language == "system" ? .autoupdatingCurrent : Locale(identifier: language))
            .tint(.jobsBlue)
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Preferences(appearance: $appearance,
                                language: $language)
                }
            }
        }
        .defaultSize(width: 1040,
                     height: 710)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }

}
