//
//  SignIn.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import SwiftUI

struct SignIn: View {

    private enum Mode {
        case login, register, recover

        var action: LocalizedStringKey {
            switch self {
            case .login:
                return "login"
            case .register:
                return "register"
            case .recover:
                return "recover"
            }
        }
    }

    private enum Field {
        case username, password, otp
    }

    @Binding var notice: String?
    let accounts: DesktopAccounts
    var source: DesktopAccounts.Entry? = nil
    var returnToApp: (() -> Void)? = nil
    @State private var server = ServerProfile()
    @State private var username = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var otp = ""
    @State private var mode = Mode.login
    @State private var useOTP = false
    @State private var proof = ""
    @State private var isGrant = false
    @State private var remember = false
    @State private var submitting = false
    @State private var requestID = IMClient.nonce()
    @State private var historyScope: LoginScope?
    @State private var selectedScope: LoginScope?
    @State private var names: [String] = []
    @State private var showHistory = false
    @State private var recovered = false
    @State private var checkingDeletion = false
    @FocusState private var focus: Field?
    @AppStorage("lastServer") private var lastServer = ""
    #if DEBUG
    @Environment(\.scenePhase) private var phase
    @State private var injected = false
    @State private var manual = false
    @State private var importing = false
    @State private var expanded = false
    #else
    @State private var configuring = false
    #endif

    var body: some View {
        HStack(spacing: 0) {
            if source == nil {
                branding
            }
            GeometryReader { bounds in
                ScrollView {
                    form
                        .frame(maxWidth: .infinity,
                               minHeight: bounds.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .modifier(Surface())
        }
        .onAppear {
            prepareConnection()
        }
        .sheet(isPresented: $checkingDeletion) {
            LoginDeletion(server: server,
                          username: accountName)
        }
        #if DEBUG
        .onChange(of: phase) {
            if phase == .active && !checkingDeletion && !importing && !submitting &&
                password.isEmpty && otp.isEmpty && proof.isEmpty {
                prepareConnection()
            }
        }
        #else
        .sheet(isPresented: $configuring) {
            LoginSettings(profile: server) { profile in
                server = profile
                configuring = false
                focus = .username
            }
        }
        #endif
        .onChange(of: server) {
            clearSecrets()
            names = []
            historyScope = nil
            requestID = IMClient.nonce()
        }
        .onChange(of: mode) {
            notice = nil
            clearSecrets()
            isGrant = false
            requestID = IMClient.nonce()
        }
        .onChange(of: focus) {
            showHistory = focus == .username
            if showHistory {
                names = []
            }
        }
        .task(id: lookupProfile) {
            if let profile = lookupProfile {
                await readHistory(profile)
            }
        }
        // 网络中断时沿用原单，改动认证内容才开启新请求。
        .onChange(of: username) { requestID = IMClient.nonce() }
        .onChange(of: password) { requestID = IMClient.nonce() }
        .onChange(of: otp) { requestID = IMClient.nonce() }
        .onChange(of: proof) { requestID = IMClient.nonce() }
        .onChange(of: isGrant) {
            proof = ""
            requestID = IMClient.nonce()
        }
    }

    private var form: some View {
        VStack(alignment: .leading,
               spacing: 17) {
            if source != nil {
                Label {
                    Text("addOtherAccount",
                         tableName: "Desktop")
                } icon: {
                    Image(systemName: "person.badge.plus")
                }
                .font(.title2.bold())
            }
            HStack {
                if mode == .recover {
                    Button {
                        mode = .login
                    } label: {
                        Label("login",
                              systemImage: "chevron.left")
                    }
                    .buttonStyle(.link)
                    Text("recover")
                        .font(.headline)
                } else {
                    Picker("authIdentityVerification",
                           selection: $mode) {
                        Text("login").tag(Mode.login)
                        Text("register").tag(Mode.register)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                }
                #if !DEBUG
                if source == nil {
                    Spacer()
                    Button {
                        configuring = true
                    } label: {
                        Label("authSettings",
                              systemImage: "gearshape")
                    }
                    .controlSize(.regular)
                    .accessibilityIdentifier("login.settings")
                }
                #endif
            }
            #if DEBUG
            if source == nil {
                DisclosureGroup(isExpanded: $expanded) {
                    LoginConnection(server: $server,
                                    manual: $manual,
                                    importing: $importing,
                                    notice: $notice,
                                    injected: injected)
                        .padding(.top, 8)
                } label: {
                    Label {
                        Text("debugConnection",
                             tableName: "Desktop")
                    } icon: {
                        Image(systemName: "hammer")
                    }
                    .foregroundStyle(.secondary)
                }
                .accessibilityIdentifier("debug.connection")
            }
            #endif
            credentials
                .zIndex(1)
            if let notice {
                Notice(key: notice)
            } else if recovered && mode == .login {
                Label("passwordChangeSignedOut",
                      systemImage: "checkmark.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Button(action: submit) {
                HStack {
                    if submitting {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Text(mode.action)
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity,
                       minHeight: 26)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canSubmit)
            .keyboardShortcut(.defaultAction)
            if mode == .login, let source, source.session.available, let returnToApp {
                Button {
                    clearSecrets()
                    returnToApp()
                } label: {
                    Label("authReturnToApp",
                          systemImage: "arrow.uturn.backward")
                }
                .keyboardShortcut(.cancelAction)
                .buttonStyle(.link)
                .controlSize(.regular)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("accountSwitch.return")
            } else if mode == .login, source == nil {
                Button("accountDeletion") {
                    focus = nil
                    clearSecrets()
                    checkingDeletion = true
                }
                .buttonStyle(.link)
                .controlSize(.regular)
                .frame(maxWidth: .infinity)
                .disabled(server.origin.isEmpty)
                .accessibilityIdentifier("login.deletion")
            }
        }
        .textFieldStyle(.roundedBorder)
        .controlSize(.large)
        .disabled(submitting)
        .frame(maxWidth: 365)
        .padding(28)
    }

    private func prepareConnection() {
        if let source {
            server = source.server
            return
        }
        #if DEBUG
        guard !manual else {
            return
        }
        do {
            if let current = try DebugDeployment.load() {
                server = current
                injected = true
                if notice == "authDeploymentImportMismatch" {
                    notice = nil
                }
                return
            }
        } catch {
            injected = false
            server = ServerProfile()
            notice = "authDeploymentImportMismatch"
            return
        }
        #endif
        if server.origin.isEmpty {
            server.origin = lastServer
        }
        #if !DEBUG
        configuring = server.origin.isEmpty
        #endif
    }

    private var branding: some View {
        VStack(spacing: 14) {
            FlightMark()
            Text(verbatim: "JobsIM")
                .font(.system(size: 38,
                              weight: .bold,
                              design: .rounded))
            Text("about")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity,
               maxHeight: .infinity)
        .background {
            LinearGradient(colors: [.brandSky.opacity(0.12), .sent.opacity(0.06)],
                           startPoint: .topLeading,
                           endPoint: .bottomTrailing)
        }
    }

    private var credentials: some View {
        VStack(alignment: .leading,
               spacing: 12) {
            usernameField
                .zIndex(1)
            if mode == .recover {
                Picker("recover",
                       selection: $isGrant) {
                    Text("recoveryCode").tag(false)
                    Text("resetGrant",
                         tableName: "Desktop").tag(true)
                }
                .labelsHidden()
                .controlSize(.regular)
                SecureField(text: $proof) {
                    if isGrant {
                        Text("resetGrant",
                             tableName: "Desktop")
                    } else {
                        Text("recoveryCode")
                    }
                }
                .accessibilityIdentifier("recovery.proof")
            }
            SecureField(mode == .recover ? "newPassword" : "password",
                        text: $password)
                .textContentType(mode == .login ? .password : .newPassword)
                .focused($focus,
                         equals: .password)
                .accessibilityIdentifier("password")
            if mode != .login {
                SecureField("authConfirmPassword",
                            text: $confirm)
                    .textContentType(.newPassword)
                if mode == .recover {
                    Text("recoveryPasswordHelp",
                         tableName: "Desktop")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            } else {
                HStack {
                    Toggle("authRememberPassword",
                           isOn: Binding(get: { remember },
                                         set: changeRemember))
                        .toggleStyle(.checkbox)
                        .accessibilityIdentifier("rememberPassword")
                    Spacer()
                    Button {
                        mode = .recover
                    } label: {
                        Text("forgotPassword",
                             tableName: "Desktop")
                    }
                    .buttonStyle(.link)
                    .accessibilityIdentifier("forgotPassword")
                }
                .controlSize(.regular)
                if useOTP {
                    SecureField("authOTPChallenge",
                                text: $otp)
                        .textContentType(.oneTimeCode)
                        .focused($focus,
                                 equals: .otp)
                }
            }
        }
    }

    private var usernameField: some View {
        TextField("username",
                  text: Binding(get: { username },
                                set: { name in
                                    if mode == .login && name != username {
                                        if selectedScope != nil || remember && !password.isEmpty {
                                            clearSecrets()
                                        }
                                        showHistory = true
                                        otp = ""
                                        useOTP = false
                                    }
                                    username = name
                                }))
            .textContentType(.username)
            .accessibilityIdentifier("username")
            .focused($focus,
                     equals: .username)
            .simultaneousGesture(TapGesture().onEnded {
                showHistory = true
            })
            .overlay(alignment: .trailing) {
                if mode == .login && !names.isEmpty {
                    Button {
                        showHistory = !showHistory || focus != .username
                        focus = .username
                    } label: {
                        Image(systemName: "chevron.down")
                            .padding(7)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("loginHistory",
                                             tableName: "Desktop"))
                }
            }
            .overlay(alignment: .bottom) {
                if showHistory, focus == .username, mode == .login, !submitting {
                    LoginSuggestions(names: names,
                                     query: selectedScope == nil ? accountName : "",
                                     select: select)
                        .alignmentGuide(.bottom) { dimensions in
                            return dimensions[.top] - 4
                        }
                }
            }
    }

    private var accountName: String {
        return username.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var lookupProfile: ServerProfile? {
        guard focus == .username, mode == .login, !submitting, !server.origin.isEmpty else {
            return nil
        }
        return server
    }

    private func readHistory(_ profile: ServerProfile) async {
        do {
            let client = try await profile.connect()
            if await client.instance == nil {
                _ = try await client.bootstrap()
            }
            let scope = try await client.loginScope()
            guard source == nil || source?.scope == scope else {
                throw IMClientError("DEPLOYMENT_CHANGED")
            }
            let current = try await LoginHistory.shared.usernames(in: scope)
            guard !Task.isCancelled, lookupProfile == profile else {
                return
            }
            if let selectedScope, selectedScope != scope {
                clearSecrets()
            }
            historyScope = scope
            names = current.filter {
                $0 != source?.session.user.username
            }
        } catch {
            guard !Task.isCancelled, lookupProfile == profile else {
                return
            }
            names = []
            historyScope = nil
            if selectedScope != nil {
                clearSecrets()
            }
            notice = DesktopError.key(error)
        }
    }

    private func select(_ name: String) {
        guard let scope = historyScope, names.contains(name) else {
            return
        }
        clearSecrets()
        username = name
        showHistory = false
        focus = .password
        Task {
            do {
                let saved = try await LoginHistory.shared.password(in: scope,
                                                                   username: name)
                guard historyScope == scope, username == name, mode == .login,
                      !submitting, !checkingDeletion, password.isEmpty, let saved else {
                    return
                }
                selectedScope = scope
                remember = true
                password = saved
            } catch {
                notice = DesktopError.key(error)
            }
        }
    }

    private func changeRemember(_ enabled: Bool) {
        remember = enabled
        guard !enabled, !accountName.isEmpty, !server.origin.isEmpty else {
            return
        }
        let name = accountName
        let knownScope = source?.scope ?? historyScope
        let profile = server
        if selectedScope != nil {
            password = ""
            selectedScope = nil
        }
        Task {
            do {
                let scope: LoginScope
                if let knownScope {
                    scope = knownScope
                } else {
                    let client = try await profile.connect()
                    if await client.instance == nil {
                        _ = try await client.bootstrap()
                    }
                    scope = try await client.loginScope()
                }
                try await LoginHistory.shared.forget(in: scope,
                                                     username: name)
            } catch {
                guard server == profile, accountName == name, mode == .login else {
                    return
                }
                notice = DesktopError.key(error)
            }
        }
    }

    private func clearSecrets() {
        password = ""
        confirm = ""
        otp = ""
        proof = ""
        useOTP = false
        remember = false
        selectedScope = nil
    }

    private var canSubmit: Bool {
        return !submitting && !server.origin.isEmpty && !accountName.isEmpty && !password.isEmpty &&
            (mode == .login || !confirm.isEmpty) && (mode != .recover || !proof.isEmpty) &&
            (!useOTP || !otp.isEmpty)
    }

    private func submit() {
        guard canSubmit else {
            return
        }
        if source?.session.user.username == accountName {
            notice = "currentAccountAlreadyActive"
            return
        }
        if mode != .login && confirm != password {
            notice = "authPasswordMismatch"
            return
        }
        submitting = true
        notice = nil
        recovered = false
        Task {
            defer {
                submitting = false
            }
            do {
                let client = try await server.connect()
                try accounts.requireSource(source)
                if mode == .recover {
                    try await client.recoverPassword(username: accountName,
                                                     proof: proof.trimmingCharacters(in: .whitespacesAndNewlines),
                                                     isGrant: isGrant,
                                                     password: password,
                                                     requestID: requestID,
                                                     expectedScope: source?.scope)
                    let scope = try await client.loginScope()
                    mode = .login
                    clearSecrets()
                    recovered = true
                    focus = .password
                    try await LoginHistory.shared.forget(in: scope,
                                                         username: accountName,
                                                         passwordReset: true)
                    return
                }
                let user = try await client.authenticate(username: accountName,
                                                         password: password,
                                                         register: mode == .register,
                                                         otp: useOTP ? otp : "",
                                                         expectedScope: source?.scope ?? selectedScope,
                                                         requestID: requestID)
                let session = ChatSession(client: client,
                                          user: user)
                do {
                    try await accounts.install(session,
                                               server: server,
                                               from: source)
                } catch {
                    _ = await session.signOut()
                    throw error
                }
                do {
                    if mode == .login {
                        try await LoginHistory.shared.record(in: client.loginScope(),
                                                             user: user,
                                                             password: remember ? password : nil)
                    }
                } catch {
                    session.alert = DesktopError.key(error)
                }
                lastServer = server.origin
                clearSecrets()
            } catch {
                notice = DesktopError.key(error)
                guard let issue = error as? IMClientError else {
                    return
                }
                if (400...499).contains(issue.status), ![408, 429].contains(issue.status) {
                    requestID = IMClient.nonce()
                }
                if ["MFA_REQUIRED", "MFA_INVALID", "MFA_REPLAY"].contains(issue.code) {
                    useOTP = true
                    otp = ""
                    focus = .otp
                }
                if ["DEPLOYMENT_CHANGED", "RESTORE_EPOCH_CHANGED"].contains(issue.code) {
                    clearSecrets()
                    names = []
                    historyScope = nil
                }
            }
        }
    }
}
