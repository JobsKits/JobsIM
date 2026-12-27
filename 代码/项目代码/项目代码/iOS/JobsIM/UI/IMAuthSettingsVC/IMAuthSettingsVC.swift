//
//  IMAuthSettingsVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsIMTransport       // 即时通讯请求与实例信任
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMAuthSettingsVC: IMBaseVC {

    private static let remoteCAAnimationKey = "remoteCA.arrow"
    private var working = false
    private var failedVerificationAddress: String?
    private var importedReceipt: IMDeploymentImportReceipt?
    private var pendingImportedEnrollment: IMTrustStore.Enrollment?
    private var historyHeight: Constraint?
    private var historyButtons: [UIButton] = []
    private var collapsedCertificateHeight: Constraint?
    private var certificateSettingsExpanded = false
    private var isShowingCertificateControls = false
    private let onContextChanged: () -> Void
    private lazy var scroll = UIScrollView.jobsMake {
        $0.byKeyboardDismissMode(.interactive)
    }
    private lazy var stack = IMUI.stack(spacing: 16)
    private lazy var addressGroup = IMUI.stack(spacing: 4)
    private lazy var addressRow = IMUI.stack(spacing: 8).byAxis(.horizontal)
    private lazy var address = IMAuthTextField("serviceURL")
        .byAuthIdentifier("auth.address")
        .byAddAction(for: .editingDidBegin) { [weak self] _ in
            self?.beginAddressEditing()
        }
        .byAddAction(for: .editingDidEnd) { [weak self] _ in
            self?.endAddressEditing()
        }
        .byAddAction(for: .editingChanged) { [weak self] _ in
            self?.addressDraftChanged()
        }
    private lazy var connectionWarning = IMAuthAppearance.label(IMStrings.text("authServerConnectionRequired"))
        .byTextColor(IMUI.destructiveText)
        .byAccessibilityIdentifier("auth.connectionWarning")
    private lazy var clearAddress = IMAuthAppearance.button(IMStrings.text("authClearServerAddress")) { [weak self] in
        guard let self,
              !self.working else {
            return
        }
        self.view.byEndEditing(true)
        self.address.byText("")
        self.addressDraftChanged()
    }.byTitleFont(IMUI.font(.headline))
        .byAccessibilityIdentifier("auth.clearAddress")
    private lazy var historyList = UIScrollView.jobsMake {
        $0.byBackgroundColor(IMUI.panel)
            .byCornerRadius(11)
            .byHidden(true)
    }
    private lazy var historyRows = IMUI.stack(spacing: 0)
    private lazy var dismissKeyboardTap = UITapGestureRecognizer.byConfig { [weak self] (gesture: UITapGestureRecognizer) in
        guard let self,
              self.address.isFirstResponder,
              !self.address.bounds.contains(gesture.location(in: self.address)) else {
            return
        }
        // Keep the layout in place until the tapped control handles its touch-up.
        DispatchQueue.main.async { [weak self] in
            self?.view.byEndEditing(true)
        }
    }
        .byCancelsTouchesInView(false)
    private lazy var importAddress = IMAuthAppearance.button("",
                                                             symbol: "doc.badge.plus") { [weak self] in
        guard let self,
              !self.working else {
            return
        }
        self.view.byEndEditing(true)
        let files = IMDeploymentImportFilesVC { [weak self] selection in
            self?.applyImportedFiles(selection)
        }
        self.byIMPush(files)
    }.byAccessibilityLabel(IMStrings.text("authImport"))
        .byAccessibilityIdentifier("auth.importAddress")
    private lazy var status = IMAuthAppearance.label("")
        .byAccessibilityIdentifier("auth.connectionStatus")
    private lazy var connect = IMAuthAppearance.button(IMStrings.text("connect"),
                                                       primary: true,
                                                       symbol: "link") { [weak self] in
        self?.verifyConnection()
    }.byAccessibilityIdentifier("auth.connect")
    private lazy var moreSettingsGroup = IMUI.stack(spacing: 0)
    private lazy var certificateClip = UIView.jobsMake { view in
        view.byClipsToBounds(true)
            .byUserInteractionEnabled(false)
    }
    private lazy var certificateSettings = IMUI.stack(spacing: 8)
    private lazy var certificateImportRow = IMUI.stack(spacing: 8)
        .byAxis(.horizontal)
        .byDistribution(.fillEqually)
    private lazy var moreSettingsHeader = IMCollapsibleHeader.make(title: IMStrings.text("authMoreConnectionSettings"),
                                                                   identifier: "auth.moreSettings",
                                                                   expanded: certificateSettingsExpanded,
                                                                   symbol: "slider.horizontal.3",
                                                                   leadingInset: 0) { [weak self] in
        self?.toggleCertificateSettings()
    }
    private var moreSettings: UIButton {
        moreSettingsHeader.button
    }
    private lazy var importCA = IMAuthAppearance.button(IMStrings.text("localCA"),
                                                        compact: true,
                                                        symbol: "checkmark.shield",
                                                        toned: true,
                                                        imagePlacement: .top) { [weak self] in
        guard let self,
              !self.working else {
            return
        }
        self.openCertificateFiles()
    }.byAccessibilityIdentifier("auth.ca")
    private lazy var remoteCA = IMAuthAppearance.button(IMStrings.text("authRemoteCA"),
                                                        compact: true,
                                                        symbol: "circle",
                                                        toned: true,
                                                        imagePlacement: .top) { [weak self] in
        self?.view.byEndEditing(true)
        self?.importRemoteCertificate()
    }.byAccessibilityIdentifier("auth.remoteCA")
    private lazy var remoteCAArrow = UIImageView.jobsMake {
        $0.byImage("arrow.down".sysImg(pointSize: 11,
                                       weight: .semibold))
            .byContentMode(.scaleAspectFit)
            .byUserInteractionEnabled(false)
    }
    private lazy var removeCA: UIButton = {
        let button = IMAuthAppearance.button(IMStrings.text("clearTrust"),
                                             primary: true,
                                             symbol: "xmark.shield") { [weak self] in
            self?.view.byEndEditing(true)
            self?.clearTrust()
        }.byAccessibilityIdentifier("auth.clearTrust")
        var configuration = button.configuration
        configuration?.background.backgroundColor = IMUI.connectionDestructiveFill
        button.configuration = configuration
        return button
    }()

    init(onContextChanged: @escaping () -> Void) {
        self.onContextChanged = onContextChanged
        super.init(nibName: nil,
                   bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static func initialServerAddress(for session: IMSession) -> String {
        return session.baseURL?.absoluteString ?? IMDeploymentConfiguration.bundled()?.url ?? ""
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("connection")
        rightActions = [importAddress]
        super.viewDidLoad()
        scroll.byAddTo(content) { [unowned self] make in
            make.top.leading.trailing.equalToSuperview()
            make.bottom.equalTo(self.view.keyboardLayoutGuide.snp.top)
        }
        stack.byAddTo(scroll) { [unowned self] make in
            make.edges.equalTo(self.scroll.contentLayoutGuide).inset(20)
            make.width.equalTo(self.scroll.frameLayoutGuide).offset(-40)
        }
        address.byText(Self.initialServerAddress(for: session))
            .byKeyboardType(.URL)
            .byAdjustsFontSizeToFitWidth(true)
            .byMinimumFontSize(12)
        addressRow.byAddArrangedSubviews([address,
                                          clearAddress])
        clearAddress.snp.makeConstraints {
            $0.width.equalTo(max(44,
                                 clearAddress.intrinsicContentSize.width)).priority(999)
        }
        historyRows.byAddTo(historyList) { [unowned self] make in
            make.edges.equalTo(self.historyList.contentLayoutGuide)
            make.width.equalTo(self.historyList.frameLayoutGuide)
        }
        historyList.snp.makeConstraints { [unowned self] make in
            self.historyHeight = make.height.equalTo(0).priority(999).constraint
        }
        addressGroup.byAddArrangedSubviews([connectionWarning,
                                            addressRow,
                                            historyList])
        assembleCertificateSettings()
        stack.byAddArrangedSubviews([addressGroup,
                                     status,
                                     moreSettingsGroup,
                                     connect])
        let controls: [UIView] = [addressRow,
                                  moreSettings,
                                  connect,
                                  importCA,
                                  remoteCA,
                                  removeCA]
        for field in controls {
            field.snp.makeConstraints {
                $0.height.greaterThanOrEqualTo(48)
            }
        }
        view.jobs_addGestureRetView(dismissKeyboardTap)
        refreshConnectionWarning()
        showStatus(session.lastError)
        onNotification(IMSession.serverConfigurationDidChange.rawValue,
                       queue: .main) { [weak self] _ in
            self?.refreshConnectionWarning()
        }
        #if DEBUG
            onNotification(IMSession.debugDeploymentAddressDidChange.rawValue,
                           object: session,
                           queue: .main) { [weak self] notification in
                self?.debugDeploymentAddressDidChange(notification)
            }
        #endif
        onNotification(UIAccessibility.reduceMotionStatusDidChangeNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.updateRemoteCAAnimation()
        }
        onNotification(UIApplication.didBecomeActiveNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.updateRemoteCAAnimation()
        }
        onNotification(UIApplication.willResignActiveNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.stopRemoteCAAnimation()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshConnectionWarning()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        isShowingCertificateControls = true
        updateRemoteCAAnimation()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateRemoteCAAnimation()
    }

    override func viewWillDisappear(_ animated: Bool) {
        isShowingCertificateControls = false
        stopRemoteCAAnimation()
        view.byEndEditing(true)
        super.viewWillDisappear(animated)
    }

    override func accessibilityPerformEscape() -> Bool {
        if address.isFirstResponder {
            view.byEndEditing(true)
            UIAccessibility.post(notification: .layoutChanged,
                                 argument: address)
            return true
        }
        return super.accessibilityPerformEscape()
    }

    private func setWorking(_ value: Bool) {
        working = value
        address.byEnabled(!value)
        for button in [clearAddress,
                       importAddress,
                       moreSettings,
                       connect,
                       importCA,
                       remoteCA,
                       removeCA] {
            button.byEnabled(!value)
        }
    }

    private func beginAddressEditing() {
        if address.text?.isEmpty ?? true {
            address.byText("http://")
            addressDraftChanged()
        }
        for button in historyButtons {
            button.byRemoveFromSuperview()
        }
        historyButtons = session.serverAddressHistory.enumerated().map { index, entry in
            IMUI.button(entry) { [weak self] in
                self?.fillFromHistory(entry)
            }.byAccessibilityIdentifier("auth.addressHistory.entry.\(index)")
                .byContentHorizontalAlignment(.leading)
                .byContentEdgeInsets(UIEdgeInsets(top: 0,
                                                  left: 12,
                                                  bottom: 0,
                                                  right: 12))
                .byLineBreakMode(.byTruncatingMiddle)
        }
        for button in historyButtons {
            historyRows.byAddArrangedSubview(button)
            button.snp.makeConstraints {
                $0.height.equalTo(44)
            }
        }
        historyHeight?.update(offset: min(historyButtons.count,
                                          3) * 44)
        historyList.byHidden(historyButtons.isEmpty)
            .byContentOffsetBy(.zero)
    }

    private func endAddressEditing() {
        historyList.byHidden(true)
    }

    private func addressDraftChanged() {
        let current = IMSession.serverAddress(from: address.text ?? "")
        if let importedReceipt,
           IMSession.serverAddress(from: importedReceipt.origin.absoluteString) != current {
            self.importedReceipt = nil
        }
        if pendingImportedEnrollment?.certificate.address != current {
            pendingImportedEnrollment = nil
        }
        showStatus(nil)
        refreshConnectionWarning()
    }

    private func refreshConnectionWarning() {
        let draft = IMSession.serverAddress(from: address.text ?? "")
        let current = session.baseURL.map {
            IMSession.serverAddress(from: $0.absoluteString)
        }
        let connected = !draft.isEmpty && draft == current && draft != failedVerificationAddress
            && !session.serverConfigurationNeedsAttention
        connectionWarning.byHidden(connected)
    }

    #if DEBUG
        private func debugDeploymentAddressDidChange(_ event: Notification) {
            if !working,
               !address.isFirstResponder,
               let previous = event.userInfo?["previousAddress"] as? String,
               IMSession.serverAddress(from: address.text ?? "") == IMSession.serverAddress(from: previous),
               let current = session.baseURL?.absoluteString {
                failedVerificationAddress = nil
                address.byText(current)
                addressDraftChanged()
            } else {
                refreshConnectionWarning()
            }
        }
    #endif

    private func showStatus(_ message: String?) {
        status.byText(message ?? "")
            .byHidden(message?.isEmpty ?? true)
    }

    private func fillFromHistory(_ entry: String) {
        guard !working else {
            return
        }
        address.byText(entry)
        addressDraftChanged()
        view.byEndEditing(true)
        UIAccessibility.post(notification: .layoutChanged,
                             argument: address)
    }

    private func assembleCertificateSettings() {
        certificateImportRow.byAddArrangedSubviews([importCA,
                                                    remoteCA])
        certificateSettings.byAddArrangedSubviews([certificateImportRow,
                                                   removeCA])
        certificateSettings.byAddTo(certificateClip) { make in
            make.top.equalToSuperview().offset(4)
            make.leading.trailing.equalToSuperview()
            make.bottom.equalToSuperview().priority(999)
        }
        moreSettingsGroup.byAddArrangedSubviews([moreSettings,
                                                 certificateClip])
        certificateClip.snp.makeConstraints { [unowned self] make in
            self.collapsedCertificateHeight = make.height.equalTo(0).constraint
        }
        certificateClip.accessibilityElementsHidden = true
    }

    private func toggleCertificateSettings() {
        view.byEndEditing(true)
        let shouldAnimate = view.window != nil && !UIAccessibility.isReduceMotionEnabled
        if shouldAnimate {
            view.byLayoutIfNeeded()
        }
        certificateSettingsExpanded.toggle()
        moreSettingsHeader.setExpanded(certificateSettingsExpanded)
        certificateClip.byUserInteractionEnabled(certificateSettingsExpanded)
        certificateClip.accessibilityElementsHidden = !certificateSettingsExpanded
        if certificateSettingsExpanded {
            collapsedCertificateHeight?.deactivate()
        } else {
            collapsedCertificateHeight?.activate()
        }
        if shouldAnimate {
            UIView.animate(withDuration: 0.23,
                           delay: 0,
                           options: [.curveEaseInOut, .allowUserInteraction, .beginFromCurrentState]) {
                self.view.byLayoutIfNeeded()
            }
        }
        updateRemoteCAAnimation()
    }

    private func updateRemoteCAAnimation() {
        guard let circle = remoteCA.imageView else {
            return
        }
        if remoteCAArrow.superview !== circle {
            remoteCAArrow.byRemoveFromSuperview()
            remoteCAArrow.byAddTo(circle) { make in
                make.center.equalToSuperview()
                make.size.equalTo(11)
            }
        }
        remoteCAArrow.byTintColor(circle.tintColor)
        guard isShowingCertificateControls,
              certificateSettingsExpanded,
              UIApplication.shared.applicationState == .active,
              !UIAccessibility.isReduceMotionEnabled else {
            stopRemoteCAAnimation()
            return
        }
        let icon = remoteCAArrow.layer
        guard icon.animation(forKey: Self.remoteCAAnimationKey) == nil else {
            return
        }
        let duration: CFTimeInterval = 1.65
        let positions = CAKeyframeAnimation(keyPath: "transform.translation.y")
        positions.duration = duration
        positions.keyTimes = [0,
                              0.45,
                              0.72,
                              0.73,
                              1]
        positions.values = [-2,
                            -2,
                            2,
                            -2,
                            -2]
        let opacity = CAKeyframeAnimation(keyPath: "opacity")
        opacity.duration = duration
        opacity.keyTimes = positions.keyTimes
        opacity.values = [1,
                          1,
                          0,
                          0,
                          1]
        let cycle = CAAnimationGroup()
        cycle.animations = [positions,
                            opacity]
        cycle.duration = duration
        cycle.repeatCount = .infinity
        icon.add(cycle,
                 forKey: Self.remoteCAAnimationKey)
    }

    private func stopRemoteCAAnimation() {
        remoteCAArrow.layer.removeAnimation(forKey: Self.remoteCAAnimationKey)
    }

    private func verifyConnection() {
        guard !working else {
            return
        }
        view.byEndEditing(true)
        let target = IMSession.serverAddress(from: address.text ?? "")
        let pendingEnrollment = pendingImportedEnrollment
        setWorking(true)
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.setWorking(false)
                self.refreshConnectionWarning()
            }
            self.showStatus(IMStrings.text("connect"))
            let descriptor: IMJSON
            do {
                descriptor = try await self.session.connect(target,
                                                            verifiedCertificate: pendingEnrollment?.certificate)
                if let receipt = self.importedReceipt {
                    try self.checkImportedBinding(receipt,
                                                  descriptor: descriptor)
                }
            } catch {
                self.failedVerificationAddress = target
                self.showStatus(nil)
                throw error
            }
            self.failedVerificationAddress = nil
            self.showStatus(nil)
            let confirmation = UIAlertController.make(title: descriptor["name"].text,
                                                      message: descriptor["deploymentId"].text + "\n" + descriptor["verifiedURL"].text
                                                          + "\nSHA256 " + descriptor["trustFingerprint"].text,
                                                      style: .alert)
            confirmation.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                                      style: .cancel) {})
            confirmation.addAction(UIAlertAction.make(IMStrings.text("connect")) { [weak self] in
                guard let self else {
                    return
                }
                self.perform {
                    if let pendingEnrollment {
                        try IMTrustStore.shared.save(pendingEnrollment)
                        self.pendingImportedEnrollment = nil
                    }
                    self.session.useInstance(descriptor)
                    self.address.byText(descriptor["verifiedURL"].text)
                    self.showStatus(IMStrings.text("connected"))
                    self.refreshConnectionWarning()
                    self.onContextChanged()
                }
            })
            IMUI.presentDialog(confirmation,
                               on: self)
        }
    }

    private func clearTrust() {
        guard !working else {
            return
        }
        let target = IMSession.serverAddress(from: address.text ?? "")
        IMUI.confirm(self,
                     title: IMStrings.text("clearTrust"),
                     message: target) { [weak self] in
            guard let self else {
                return
            }
            self.setWorking(true)
            self.perform { [weak self] in
                guard let self else {
                    return
                }
                defer {
                    self.setWorking(false)
                }
                IMTrustStore.shared.remove(target)
                self.pendingImportedEnrollment = nil
                let currentAddress = self.session.baseURL.map {
                    IMSession.serverAddress(from: $0.absoluteString)
                }
                if currentAddress == target {
                    await self.session.logout()
                    self.session.api = self.session.baseURL.map {
                        IMAPIClient(baseURL: IMSession.apiURL($0))
                    }
                    await self.session.checkServerConfiguration()
                }
                self.addressDraftChanged()
                self.onContextChanged()
            }
        }
    }

    private func applyImportedFiles(_ files: IMDeploymentImportFiles) {
        guard !working,
              files.address != nil || files.certificate != nil else {
            return
        }
        let addressData: Data?
        let receipt: IMDeploymentImportReceipt?
        do {
            addressData = try files.address.map(IMDeploymentImportFiles.read)
            receipt = try addressData.map(IMDeploymentImportReceipt.read)
        } catch {
            showStatus(IMStrings.text("authInvalidDeploymentAddressFile"))
            return
        }
        do {
            let target = IMSession.serverAddress(from: receipt?.origin.absoluteString ?? address.text ?? "")
            guard !target.isEmpty else {
                throw URLError(.badURL)
            }
            let certificate = try files.certificate.map(IMDeploymentImportFiles.read)
            let fingerprint = try certificate.map(IMInstanceCertificate.sha256Fingerprint)
            if let fingerprint,
               receipt?.usesSystemTrust == true
                || (receipt?.caFingerprint.map {
                    $0 != fingerprint
                } ?? false) {
                showStatus(IMStrings.text("authDeploymentImportMismatch"))
                return
            }
            if let addressData {
                try files.remember(addressData: addressData,
                                   certificateData: certificate)
            }
            if let receipt {
                importedReceipt = receipt
                address.byText(receipt.origin.absoluteString)
            }
            pendingImportedEnrollment = nil
            addressDraftChanged()
            if let certificate,
               let fingerprint,
               IMTrustStore.shared.certificate(for: target)?.fingerprint != fingerprint {
                DispatchQueue.main.async { [weak self] in
                    self?.verifyCertificate(certificate,
                                            for: target,
                                            stageForImport: true)
                }
            }
        } catch {
            showStatus(IMStrings.text("authInvalidDeploymentCertificateFile"))
        }
    }

    private func checkImportedBinding(
        _ receipt: IMDeploymentImportReceipt,
        descriptor: IMJSON
    ) throws {
        let actualID = UUID(uuidString: descriptor.firstText("deploymentId",
                                                             "deployment_id",
                                                             "id"))
        let trust = descriptor["trustFingerprint"].text
        guard receipt.deploymentID.map({
            $0 == actualID
        }) ?? true,
              receipt.caFingerprint.map({
                  $0 == IMDeploymentImportReceipt.normalizedFingerprint(trust)
              }) ?? true,
              !receipt.usesSystemTrust || trust == "system" else {
            throw IMAPIError(status: 0,
                             code: "DEPLOYMENT_IMPORT_MISMATCH",
                             message: IMStrings.text("authDeploymentImportMismatch"))
        }
    }

    private func importRemoteCertificate() {
        guard !working else {
            return
        }
        let target = IMSession.serverAddress(from: address.text ?? "")
        IMUI.prompt(self,
                    title: IMStrings.text("authRemoteCAURL"),
                    value: target) { [weak self] source in
            guard let self,
                  !self.working else {
                return
            }
            self.setWorking(true)
            self.perform { [weak self] in
                guard let self else {
                    return
                }
                defer {
                    self.setWorking(false)
                }
                let bytes = try await IMRemoteCertificate.download(from: source)
                self.verifyCertificate(bytes,
                                       for: target,
                                       permitsLocalCode: false)
            }
        }
    }

    private func verifyCertificate(
        _ bytes: Data,
        for target: String,
        permitsLocalCode: Bool = true,
        stageForImport: Bool = false
    ) {
        let proof = permitsLocalCode && IMTrustStore.allowsLocalCode(for: target)
            ? "trustFingerprintOrLocalCode" : "trustFingerprint"
        IMUI.prompt(self,
                    title: IMStrings.text(proof)) { [weak self] expected in
            guard let self else {
                return
            }
            self.perform { [self] in
                let enrollment = try IMTrustStore.prepareEnrollment(address: target,
                                                                    certificate: bytes,
                                                                    verification: expected,
                                                                    permitsLocalCode: permitsLocalCode)
                IMUI.confirm(self,
                             title: IMStrings.text("localCA"),
                             message: target + "\nSHA256 " + enrollment.certificate.fingerprint) { [weak self] in
                    guard let self else {
                        return
                    }
                    self.perform {
                        if stageForImport {
                            guard IMSession.serverAddress(from: self.address.text ?? "") == target else {
                                return
                            }
                            self.pendingImportedEnrollment = enrollment
                        } else {
                            try IMTrustStore.shared.save(enrollment)
                            self.pendingImportedEnrollment = nil
                        }
                        self.showStatus(IMStrings.text("connect"))
                    }
                }
            }
        }
    }

    private func openCertificateFiles() {
        view.byEndEditing(true)
        let files = IMAuthLocalFilesVC(kind: .certificate) { [weak self] file in
            guard let self,
                  let file else {
                return
            }
            self.dismiss(animated: true) { [weak self] in
                self?.importCertificate(file)
            }
        }
        let navigation = UINavigationController.make(files)
        navigation.modalPresentationStyle = .pageSheet
        present(navigation,
                animated: true)
    }

    private func importCertificate(_ file: URL) {
        guard !working else {
            return
        }
        let target = IMSession.serverAddress(from: address.text ?? "")
        perform { [weak self] in
            guard let self else {
                return
            }
            self.verifyCertificate(try IMDeploymentImportFiles.read(file),
                                   for: target)
        }
    }
}
