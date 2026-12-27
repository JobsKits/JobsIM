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
        case username, password, confirm, otp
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
    @State private var captchaEnabled = false
    @State private var captchaID = ""
    @State private var captchaCode = ""
    @State private var captchaImage: NSImage?
    @State private var captchaRevision = UUID()
    @State private var captchaLoading = false
    @State private var cooldown = Date.distantPast
    @State private var emailHints: [String] = []
    @State private var phoneHints: [String] = []
    @State private var minimum = 15
    @State private var checkedPassword = false
    @State private var region = IMDialingRegion.initial()
    @State private var localPart = ""
    @State private var domain = ""
    @State private var challenge = ""
    @State private var code = ""
    @State private var phone = false
    @State private var hints: [String] = []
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
    @Environment(\.locale) private var locale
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
            minimum = 15
            if mode == .recover {
                mode = .login
            }
            clearSecrets()
            names = []
            historyScope = nil
            requestID = IMClient.nonce()
        }
        .onChange(of: mode) {
            notice = nil
            clearSecrets()
            if mode != .recover {
                phone = false
                hints = []
            }
            requestID = IMClient.nonce()
        }
        .onChange(of: focus) {
            if focus == .confirm {
                checkedPassword = true
            }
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
        .onChange(of: username) {
            clearCode()
            requestID = IMClient.nonce()
        }
        .onChange(of: password) {
            if password.isEmpty && focus == .password {
                checkedPassword = false
            }
            requestID = IMClient.nonce()
        }
        .onChange(of: otp) { requestID = IMClient.nonce() }
        .onChange(of: proof) { requestID = IMClient.nonce() }
        .task(id: mode == .register ? server : nil) {
            captchaEnabled = false
            captchaID = ""
            captchaCode = ""
            captchaImage = nil
            captchaRevision = UUID()
            captchaLoading = false
            guard mode == .register else {
                return
            }
            minimum = 15
            guard let client = try? await server.connect(),
                  let policy = try? await client.bootstrap(), !Task.isCancelled else {
                return
            }
            minimum = policy.passwordMinimum()
            captchaEnabled = policy.features["registration_captcha"] == true
            if captchaEnabled {
                await refreshCaptcha()
            }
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
                Notice(key: notice,
                       minimum: minimum)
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

    private var passwordIssue: IMClient.PasswordIssue? {
        guard mode != .login, checkedPassword || !password.isEmpty else {
            return nil
        }
        return IMClient.passwordIssue(password,
                                      minimum: minimum)
    }

    private var confirmationIssue: IMClient.PasswordIssue? {
        guard mode != .login else {
            return nil
        }
        return IMClient.passwordIssue(confirm,
                                      minimum: minimum,
                                      confirming: password)
    }

    private func passwordBox(
        _ key: LocalizedStringKey,
        text: Binding<String>,
        field: Field,
        issue: IMClient.PasswordIssue?
    ) -> some View {
        VStack(alignment: .leading,
               spacing: 4) {
            if let issue {
                switch issue {
                case .common:
                    Text("authPasswordWeak")
                        .foregroundStyle(.red)
                case .mismatch:
                    Text("authPasswordMismatch")
                        .foregroundStyle(.red)
                case .length:
                    Text(verbatim: DesktopText.passwordHint("authPasswordRequirements",
                                                            minimum: minimum,
                                                            locale: locale))
                        .foregroundStyle(.red)
                }
            }
            HStack {
                SecureField(key,
                            text: text,
                            prompt: Text(Image(systemName: field == .confirm ? "lock.shield" : "lock")) + Text(" ") + Text(key))
                    .textContentType(mode == .login ? .password : .newPassword)
                    .focused($focus,
                             equals: field)
                    .accessibilityIdentifier(field == .confirm ? "confirmPassword" : "password")
                if !text.wrappedValue.isEmpty {
                    Button {
                        text.wrappedValue = ""
                        if field == .password {
                            checkedPassword = false
                        }
                        focus = field
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("authClearInput"))
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 5)
                    .stroke(issue == nil ? .clear : Color.red,
                            lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }

    private var address: String {
        if phone {
            return region.internationalNumber(localPart) ?? ""
        }
        return localPart + "@" + domain.lowercased()
    }

    private var canSend: Bool {
        guard !submitting, !accountName.isEmpty, !localPart.isEmpty else {
            return false
        }
        if !phone && address.range(of: #"^[^@\s]+@[^@\s]+\.[^@\s]+$"#,
                                  options: .regularExpression) == nil {
            return false
        }
        if phone {
            guard address.range(of: #"^\+[1-9][0-9]{6,14}$"#,
                                  options: .regularExpression) != nil else {
                return false
            }
            let mask = String(address.prefix(2)) + String(repeating: "*",
                                                          count: address.count - 4) + String(address.suffix(2))
            return hints.contains(mask)
        }
        let masked = localPart.count == 1 ? "*" : String(localPart.prefix(1)) + String(repeating: "*",
                                                                                     count: localPart.count - 1)
        let hint = masked + "@" + domain
        return hints.contains {
            $0.caseInsensitiveCompare(hint) == .orderedSame
        }
    }

    private var captchaRow: some View {
        HStack(spacing: 8) {
            TextField("captchaText",
                      text: $captchaCode,
                      prompt: Text(Image(systemName: "shield")) + Text(" ") + Text("captchaText"))
                .accessibilityIdentifier("registration.captcha")
                .onChange(of: captchaCode) {
                    requestID = IMClient.nonce()
                }
            Button {
                Task {
                    await refreshCaptcha()
                }
            } label: {
                Group {
                    if let captchaImage {
                        Image(nsImage: captchaImage)
                            .resizable()
                            .scaledToFit()
                    } else if captchaLoading {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }.frame(width: 116,
                        height: 40)
            }
            .accessibilityLabel(Text("captchaRefresh"))
            .accessibilityIdentifier("registration.refreshCaptcha")
            .disabled(captchaLoading || submitting)
        }
    }

    private func refreshCaptcha() async {
        guard mode == .register, captchaEnabled, !captchaLoading else {
            return
        }
        let revision = UUID()
        let previous = captchaID
        captchaRevision = revision
        captchaLoading = true
        captchaID = ""
        captchaCode = ""
        captchaImage = nil
        notice = nil
        requestID = IMClient.nonce()
        defer {
            if captchaRevision == revision {
                captchaLoading = false
            }
        }
        do {
            let client = try await server.connect()
            _ = try await client.bootstrap()
            let result = try await client.registrationCaptcha(previous: previous)
            guard !Task.isCancelled, mode == .register, revision == captchaRevision else {
                return
            }
            guard let data = Data(base64Encoded: result.imageBase64),
                  let image = NSImage(data: data) else {
                notice = "captchaFailed"
                return
            }
            captchaID = result.captchaId
            captchaImage = image
        } catch {
            if revision == captchaRevision && mode == .register {
                notice = "captchaFailed"
            }
        }
    }

    private var contact: some View {
        VStack(alignment: .leading,
               spacing: 8) {
            if !emailHints.isEmpty && !phoneHints.isEmpty {
                Picker("bindAccount",
                       selection: $phone) {
                    Text("bindEmail").tag(false)
                    Text("bindPhone").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .onChange(of: phone) {
                    localPart = ""
                    domain = ""
                    hints = phone ? phoneHints : emailHints
                    clearCode()
                }
            }
            Text(verbatim: hints.joined(separator: " · "))
                .foregroundStyle(.secondary)
            HStack {
                if phone {
                    IMDialingField(region: $region,
                                   value: $localPart)
                } else {
                    TextField("profileEmailLocalPart",
                              text: $localPart)
                    Text(verbatim: "@")
                    TextField("profileEmailDomain",
                              text: $domain)
                }
            }
            .onChange(of: address) {
                clearCode()
            }
            .onChange(of: region) {
                clearCode()
            }
            if proof.isEmpty {
                HStack {
                    if !challenge.isEmpty {
                        TextField("contactOTP",
                                  text: $code)
                            .textContentType(.oneTimeCode)
                    }
                    TimelineView(.periodic(from: .now,
                                           by: 1)) { tick in
                        let seconds = Int(ceil(cooldown.timeIntervalSince(tick.date)))
                        Button {
                            verifyContact(confirming: false)
                        } label: {
                            if seconds > 0 {
                                Text(verbatim: "\(seconds)s")
                            } else {
                                Text("contactSendCode")
                            }
                        }
                        .disabled(!canSend || seconds > 0)
                    }
                    if !challenge.isEmpty {
                        Button("contactVerify") {
                            verifyContact(confirming: true)
                        }
                        .disabled(code.range(of: "^[0-9]{6}$",
                                             options: .regularExpression) == nil)
                    }
                }
            } else {
                Label("contactVerified",
                      systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            }
        }
    }

    private func clearCode() {
        challenge = ""
        proof = ""
        code = ""
    }

    private func verifyContact(confirming: Bool) {
        guard canSend else {
            return
        }
        let current = server
        let owner = accountName
        let target = address
        guard confirming || cooldown <= .now else {
            return
        }
        submitting = true
        notice = nil
        Task {
            defer {
                submitting = false
            }
            do {
                let client = try await current.connect()
                _ = try await client.bootstrap()
                guard server == current, owner == accountName, target == address else {
                    return
                }
                if confirming {
                    proof = try await client.contactVerify(challenge: challenge,
                                                           code: code)
                } else {
                    challenge = try await client.contactSend(username: owner,
                                                              registering: false,
                                                              kind: phone ? "phone" : "email",
                                                              value: target)
                    cooldown = Date().addingTimeInterval(60)
                }
                code = ""
                if server != current || owner != accountName || target != address {
                    clearCode()
                }
            } catch {
                if !confirming, let failure = error as? IMClientError, failure.status == 429 {
                    cooldown = Date().addingTimeInterval(max(1, min(failure.retryAfter ?? 60, 60)))
                }
                notice = DesktopError.key(error)
            }
        }
    }

    private func support() {
        guard var url = URLComponents(string: server.origin),
              url.scheme == "https" || url.scheme == "http" else {
            return
        }
        url.path = "/"
        url.fragment = nil
        url.queryItems = [URLQueryItem(name: "accountHelp",
                                       value: "1")]
        if let destination = url.url {
            NSWorkspace.shared.open(destination)
        }
    }

    private func recoverAccount() {
        guard !submitting else {
            return
        }
        let current = server
        let name = accountName
        submitting = true
        Task {
            defer {
                submitting = false
            }
            do {
                let client = try await current.connect()
                let policy = try await client.bootstrap()
                guard server == current, accountName == name else {
                    return
                }
                guard IMBootstrap.supportsRecovery(policy.features) else {
                    support()
                    return
                }
                guard !name.isEmpty else {
                    notice = "contactUsernameRequired"
                    focus = .username
                    return
                }
                let options = try await client.recoveryOptions(name)
                guard server == current, accountName == name else {
                    return
                }
                phoneHints = options.phone
                emailHints = options.email
                phone = options.email.isEmpty
                hints = phone ? options.phone : options.email
                guard !hints.isEmpty else {
                    support()
                    return
                }
                minimum = policy.passwordMinimum()
                mode = .recover
            } catch {
                notice = DesktopError.key(error)
            }
        }
    }

    private var credentials: some View {
        VStack(alignment: .leading,
               spacing: 12) {
            usernameField
                .zIndex(1)
                .disabled(mode == .recover)
            if mode == .recover {
                contact
            }
            passwordBox(mode == .recover ? "newPassword" : "password",
                        text: $password,
                        field: .password,
                        issue: passwordIssue)
            if mode != .login {
                passwordBox("authConfirmPassword",
                            text: $confirm,
                            field: .confirm,
                            issue: confirmationIssue)
                if mode == .register && captchaEnabled {
                    captchaRow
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
                        recoverAccount()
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
                                text: $otp,
                                prompt: Text(Image(systemName: "number")) + Text(" ") + Text("authOTPChallenge"))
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
                                }),
                  prompt: Text(Image(systemName: "person")) + Text(" ") + Text("username"))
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
        clearCode()
        checkedPassword = false
        localPart = ""
        domain = ""
        useOTP = false
        remember = false
        selectedScope = nil
    }

    private var canSubmit: Bool {
        return !submitting && !server.origin.isEmpty && !accountName.isEmpty && !password.isEmpty &&
            (mode == .login || !confirm.isEmpty && passwordIssue == nil && confirmationIssue == nil) && (mode != .recover || !proof.isEmpty) &&
            (mode != .register || !captchaEnabled || !captchaID.isEmpty &&
                captchaCode.range(of: "^[0-9]{5}$", options: .regularExpression) != nil) &&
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
                    try await client.contactReset(proof: proof,
                                                  password: password,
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
                                                         captchaID: captchaID,
                                                         captchaCode: captchaCode,
                                                         otp: useOTP ? otp : "",
                                                         expectedScope: source?.scope ?? selectedScope,
                                                         requestID: requestID)
                let session = ChatSession(client: client,
                                          user: user)
                if mode == .register, let policy = await client.instance {
                    session.registrationChannels = ["email", "phone"].filter { kind in
                        return policy.features[kind == "email" ? "email_otp" : "sms_otp"] == true
                    }
                }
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
                if !proof.isEmpty, let failure = error as? IMClientError,
                   ["CONTACT_BINDING_CODE_INVALID", "CONTACT_BINDING_UNAVAILABLE", "FEATURE_DISABLED"].contains(failure.code) {
                    clearCode()
                    if failure.code == "FEATURE_DISABLED" {
                        if mode == .recover {
                            mode = .login
                            support()
                        }
                    }
                }
                guard let issue = error as? IMClientError else {
                    return
                }
                if (400...499).contains(issue.status), ![408, 429].contains(issue.status) {
                    requestID = IMClient.nonce()
                }
                if mode == .register, issue.code == "CAPTCHA_INVALID" {
                    captchaEnabled = true
                    await refreshCaptcha()
                    notice = "captchaFailed"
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
