//
//  JobsIMDesktopApp.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import SwiftUI

@main
struct JobsIMDesktopApp: App {

    @State private var session: ChatSession?
    @State private var loginNotice: String?
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("language") private var language = "system"


    var body: some Scene {
        Window("JobsIM",
               id: "main") {
            ZStack {
                Color.workspace
                if let session {
                    Workspace(session: session,
                              signedOut: endSession)
                        .id(session.id)
                } else {
                    SignIn(notice: $loginNotice) { account in
                        loginNotice = nil
                        session = account
                    }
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

    private func endSession(_ notice: String?) {
        loginNotice = notice
        session = nil
    }
}
