//
//  LoginConnection.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI
import UniformTypeIdentifiers

struct LoginConnection: View {

    @Binding var server: ServerProfile
    @Binding var manual: Bool
    @Binding var importing: Bool
    @Binding var notice: String?
    let injected: Bool

    var body: some View {
        VStack(alignment: .leading,
               spacing: 8) {
            HStack {
                Text("connection")
                    .fontWeight(.medium)
                Spacer()
                Button {
                    importing = true
                } label: {
                    Label("authImport",
                          systemImage: "square.and.arrow.down")
                }
                .controlSize(.regular)
                .help("authImportDeploymentFile")
            }
            TextField("serviceURL",
                      text: Binding(get: { server.origin },
                                    set: { value in
                                        guard value != server.origin else {
                                            return
                                        }
                                        manual = true
                                        server = ServerProfile(origin: value)
                                        notice = nil
                                    }))
                .accessibilityIdentifier("server")
            #if DEBUG
            if injected && !manual {
                Text("settingsServerDeploymentSource")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            #endif
            if server.certificate != nil {
                HStack {
                    Label(server.certificateName,
                          systemImage: "checkmark.shield")
                        .lineLimit(1)
                    Spacer()
                    Button {
                        if injected && !manual {
                            server = ServerProfile(origin: server.origin)
                        } else {
                            server.clearCertificate()
                        }
                        manual = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .help("clearTrust")
                }
                .font(.callout)
            } else {
                Button {
                    importing = true
                } label: {
                    Label("trustCertificate",
                          systemImage: "lock.shield")
                }
                .disabled(server.origin.isEmpty || server.receipt?.tlsTrust == "system")
                .buttonStyle(.link)
                .font(.callout)
            }
        }
        .fileImporter(isPresented: $importing,
                      allowedContentTypes: [.json, .x509Certificate, .data]) { result in
            guard case let .success(url) = result else {
                return
            }
            do {
                try server.importFile(url)
                manual = true
                notice = nil
            } catch {
                notice = url.pathExtension.lowercased() == "json" ? "authInvalidDeploymentAddressFile" : "authInvalidDeploymentCertificateFile"
            }
        }
    }
}

#if !DEBUG
struct LoginSettings: View {

    @Environment(\.dismiss) private var dismiss
    @State private var profile: ServerProfile
    @State private var notice: String?
    @State private var importing = false
    @State private var manual = true
    @State private var checking = false
    let save: (ServerProfile) -> Void

    init(
        profile: ServerProfile,
        save: @escaping (ServerProfile) -> Void
    ) {
        self._profile = State(initialValue: profile)
        self.save = save
    }

    var body: some View {
        VStack(alignment: .leading,
               spacing: 18) {
            Text("authSettings")
                .font(.title2.bold())
            LoginConnection(server: $profile,
                            manual: $manual,
                            importing: $importing,
                            notice: $notice,
                            injected: false)
            if let notice {
                Notice(key: notice)
            }
            HStack {
                if checking {
                    ProgressView()
                        .controlSize(.small)
                }
                Spacer()
                Button("cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("save",
                       action: validate)
                    .disabled(profile.origin.isEmpty)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .controlSize(.large)
        .padding(24)
        .frame(width: 470)
        .disabled(checking)
        .interactiveDismissDisabled(checking)
    }

    private func validate() {
        checking = true
        notice = nil
        Task {
            defer {
                checking = false
            }
            do {
                let client = try await profile.connect()
                if await client.instance == nil {
                    _ = try await client.bootstrap()
                }
                save(profile)
            } catch {
                notice = DesktopError.key(error)
            }
        }
    }
}
#endif
