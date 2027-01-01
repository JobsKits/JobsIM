//
//  DesktopSettings.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

struct DesktopSettings: View {

    private enum Page: String,
                       CaseIterable {

        case basic = "settingsBasic"
        case profile
        case privacy = "settingsPrivacyGroup"
        case devices
        case security = "settingsAccountSecurity"
        case reports = "myReports"
        case tools = "settingsDataTools"
        #if DEBUG
        case debug = "settingsDebug"
        #endif

        var icon: String {
            switch self {
            case .basic:
                return "gearshape"
            case .profile:
                return "person.crop.circle"
            case .privacy:
                return "hand.raised"
            case .devices:
                return "desktopcomputer"
            case .security:
                return "lock.shield"
            case .reports:
                return "flag"
            case .tools:
                return "externaldrive"
            #if DEBUG
            case .debug:
                return "stethoscope"
            #endif
            }
        }
    }

    let session: ChatSession
    let reminders: DesktopReminders
    let signedOut: (String?) -> Void
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("language") private var language = "system"
    @AppStorage("fontScale") private var fontScale = 0
    @State private var selection: Page = .basic
    @State private var busy = false
    @State private var problem: String?
    @State private var passwordMinimum = 15
    @State private var confirmLogout = false

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                Button {
                    selection = .profile
                } label: {
                    HStack {
                        PersonIcon(name: session.user.name,
                                   size: 38)
                        VStack(alignment: .leading) {
                            Text(verbatim: session.user.name).font(.headline)
                            Text(verbatim: "@" + session.user.username)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .lineLimit(1)
                        Spacer()
                    }
                }
                .buttonStyle(.plain)
                .help("profile")
                .padding(16)
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(Page.allCases,
                                id: \.self) { page in
                            navigationButton(page)
                        }
                    }
                    .padding(.horizontal, 10)
                }
                Button {
                    confirmLogout = true
                } label: {
                    Label("logout",
                          systemImage: "rectangle.portrait.and.arrow.right")
                        .frame(maxWidth: .infinity)
                }
                .padding(16)
            }
            .frame(width: 196)
            .background(.regularMaterial)
            .disabled(busy)
            Divider()
            VStack(spacing: 0) {
                HStack {
                    Text(LocalizedStringKey(selection.rawValue))
                        .font(.title3.bold())
                    Spacer()
                    if busy {
                        ProgressView().controlSize(.small)
                    }
                    Button("done") {
                        dismiss()
                    }
                    .keyboardShortcut(.cancelAction)
                    .disabled(busy)
                }
                .padding(16)
                Divider()
                if let problem {
                    Notice(key: problem,
                           minimum: passwordMinimum).padding(.horizontal)
                }
                Form {
                    switch selection {
                    case .basic:
                        basics
                    case .profile:
                        ProfileSettings(session: session,
                                        task: task)
                    case .privacy:
                        PrivacySettings(session: session,
                                        task: task)
                    case .devices:
                        DeviceSettings(session: session,
                                       task: task)
                    case .security:
                        SecuritySettings(session: session,
                                         minimum: passwordMinimum,
                                         task: task,
                                         signedOut: signedOut)
                    case .reports:
                        ReportSettings(session: session,
                                       task: task)
                    case .tools:
                        DataSettings(session: session,
                                     task: task)
                    #if DEBUG
                    case .debug:
                        ConnectionSettings(session: session,
                                           task: task)
                    #endif
                    }
                }
                .formStyle(.grouped)
                .disabled(busy)
                .id(selection)
            }
        }
        .frame(width: 736,
               height: 512)
        .interactiveDismissDisabled(busy)
        .preferredColorScheme(Preferences.colorScheme(for: appearance))
        .environment(\.locale,
                     language == "system" ? .autoupdatingCurrent : Locale(identifier: language))
        .task(id: session.user.id) {
            passwordMinimum = await session.client.instance?.passwordMinimum(admin: session.user.admin == true) ?? 15
        }
        .onChange(of: selection) {
            problem = nil
        }
        .confirmationDialog("logout",
                            isPresented: $confirmLogout,
                            titleVisibility: .visible) {
            Button("logout",
                   role: .destructive) {
                signedOut(nil)
            }
        } message: {
            if !session.outbox.isEmpty || session.drafts.values.contains(where: { !$0.isEmpty }) {
                Text("logoutDiscard",
                     tableName: "Desktop")
            } else {
                Text("logoutConfirmCurrent")
            }
        }
    }

    private func navigationButton(_ page: Page) -> some View {
        let selected = selection == page
        return Button {
            selection = page
        } label: {
            HStack(spacing: 10) {
                Image(systemName: page.icon)
                    .foregroundStyle(selected ? Color.jobsBlue : Color.secondary)
                    .frame(width: 18)
                Text(LocalizedStringKey(page.rawValue))
                    .fontWeight(selected ? .semibold : .regular)
                    .multilineTextAlignment(.leading)
            }
            .padding(10)
            .frame(maxWidth: .infinity,
                   alignment: .leading)
            .contentShape(Rectangle())
            .background(selected ? Color.jobsBlue.opacity(0.17) : .clear,
                        in: .rect(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var basics: some View {
        Group {
            Section {
                Preferences(appearance: $appearance,
                            language: $language,
                            inline: true)
                Picker("font",
                       selection: $fontScale) {
                    Text("small").tag(-2)
                    Text("standard").tag(0)
                    Text("large").tag(4)
                }
                .pickerStyle(.segmented)
                Text("about")
                    .font(.system(size: 15 + CGFloat(fontScale)))
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle("notificationEnabled",
                       isOn: Binding(get: {
                           return reminders.enabled
                       }, set: { enabled in
                           task {
                               try await reminders.enable(enabled)
                           }
                       }))
                Toggle("notificationPreview",
                       isOn: Binding(get: {
                           return reminders.preview
                       }, set: reminders.setPreview))
                    .disabled(!reminders.enabled)
                if reminders.denied {
                    Button("notifications") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                }
            } header: {
                Text("notifications")
            } footer: {
                Text("notificationPrivacy")
            }
        }
    }

    typealias Operation = @MainActor () async throws -> Void
    typealias Run = (@escaping Operation) -> Void

    private func task(_ action: @escaping Operation) {
        guard !busy else {
            return
        }
        problem = nil
        busy = true
        Task {
            defer {
                busy = false
            }
            do {
                try await action()
            } catch let error as IMClientError {
                switch error.code {
                case "PROFILE_CONFLICT":
                    problem = "profileSaveConflict"
                case "DATA_RIGHTS_REJECTED", "INVALID_ACCOUNT_RECEIPT", "INVALID_ACCOUNT_DELETION":
                    problem = "deletionReceiptInvalid"
                case "DELETION_CHECK_REQUIRED", "DELETION_UNAVAILABLE":
                    problem = "deletionPending"
                case "EXPORT_OPERATION_NOT_FOUND", "EXPORT_NOT_READY":
                    problem = "exportNotConfirmed"
                case "EXPORT_DISABLED":
                    problem = "exportRestricted"
                case "PASSWORD_CHANGE_REJECTED", "REAUTH_REQUIRED":
                    problem = "authIncorrectPassword"
                case "PASSWORD_REUSED", "INVALID_PASSWORD_CHANGE":
                    problem = "passwordChangeInvalid"
                case "PASSWORD_NOT_SAVED":
                    problem = "settingsRecoveryAvailability"
                case "OWNER_UNAVAILABLE":
                    problem = "settingsRecoveryOwnerUnavailable"
                case "LOCATION_PERMISSION":
                    problem = "locationPermissionRequired"
                case "LOCATION_UNAVAILABLE":
                    problem = "locationUnavailable"
                default:
                    problem = session.failure(error)
                }
            } catch is CancellationError {
                return
            } catch {
                problem = session.failure(error)
            }
        }
    }
}
