//
//  IMAuthSettingsVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月18日，星期三.
//

import JobsByUIKit
import JobsIMCore
import JobsIMTransport
import JobsSwiftBaseDefines
import JobsSwiftDSL
import SnapKit
import UIKit

@MainActor
final class IMAuthSettingsVC: IMBaseVC, UIDocumentPickerDelegate {

    private var working = false
    private weak var deploymentAddressPicker: UIDocumentPickerViewController?
    private var historyHeight: Constraint?
    private var historyButtons: [UIButton] = []
    private var collapsedCertificateHeight: Constraint?
    private var certificateSettingsExpanded = false
    private let onContextChanged: () -> Void
    private lazy var scroll = UIScrollView.jobsMake {
        $0.byKeyboardDismissMode(.interactive)
    }
    private lazy var stack = IMUI.stack(spacing: 16)
    private lazy var addressGroup = IMUI.stack(spacing: 4)
    private lazy var addressRow = IMUI.stack(spacing: 8).byAxis(.horizontal)
    private lazy var address = IMAuthTextField("serviceURL")
        .byAuthIdentifier("auth.address")
        .byAddTarget(self, action: #selector(beginAddressEditing), for: .editingDidBegin)
        .byAddTarget(self, action: #selector(endAddressEditing), for: .editingDidEnd)
    private lazy var clearAddress = IMAuthAppearance.button(IMStrings.text("authClearServerAddress"),
                                                            compact: true,
                                                            symbol: "xmark.circle",
                                                            toned: true) { [weak self] in
        guard let self, !self.working else {
            return
        }
        self.view.byEndEditing(true)
        self.address.byText("")
    }.byAccessibilityIdentifier("auth.clearAddress")
    private lazy var historyList = UIScrollView.jobsMake {
        $0.byBackgroundColor(IMUI.panel)
            .byCornerRadius(11)
            .byHidden(true)
    }
    private lazy var historyRows = IMUI.stack(spacing: 0)
    private lazy var dismissKeyboardTap = UITapGestureRecognizer.byConfig {
        [weak self] (gesture: UITapGestureRecognizer) in
        guard let self, self.address.isFirstResponder,
              !self.address.bounds.contains(gesture.location(in: self.address)) else {
            return
        }
        // Keep the layout in place until the tapped control handles its touch-up.
        DispatchQueue.main.async { [weak self] in
            self?.view.byEndEditing(true)
        }
    }.byCancelsTouchesInView(false)
    private lazy var importAddress = IMAuthAppearance.button(IMStrings.text("authImportDeploymentAddress"), symbol: "doc.badge.plus") { [weak self] in
        guard let self, !self.working else {
            return
        }
        self.view.byEndEditing(true)
        let picker = UIDocumentPickerViewController.makeDeploymentAddress(delegate: self)
        self.deploymentAddressPicker = picker
        self.present(picker, animated: true)
    }.byAccessibilityIdentifier("auth.importAddress")
    private lazy var status = IMAuthAppearance.label(session.lastError ?? IMStrings.text("connectionNeeded"))
        .byAccessibilityIdentifier("auth.connectionStatus")
    private lazy var connect = IMAuthAppearance.button(IMStrings.text("connect"), primary: true, symbol: "link") { [weak self] in
        self?.verifyConnection()
    }.byAccessibilityIdentifier("auth.connect")
    private lazy var moreSettingsGroup = IMUI.stack(spacing: 0)
    private lazy var certificateClip = UIView.jobsMake { view in
        view.byClipsToBounds(true).byUserInteractionEnabled(false)
    }
    private lazy var certificateSettings = IMUI.stack(spacing: 8)
    private lazy var certificateImportRow = IMUI.stack(spacing: 8)
        .byAxis(.horizontal)
        .byDistribution(.fillEqually)
    private lazy var moreSettings = IMAuthAppearance.button(IMStrings.text("authMoreConnectionSettings"),
                                                           symbol: "slider.horizontal.3") { [weak self] in
        self?.toggleCertificateSettings()
    }.byAccessibilityIdentifier("auth.moreSettings")
    private lazy var importCA = IMAuthAppearance.button(IMStrings.text("localCA"),
                                                        compact: true,
                                                        symbol: "checkmark.shield",
                                                        imagePlacement: .top) { [weak self] in
        guard let self else {
            return
        }
        self.view.byEndEditing(true)
        self.present(UIDocumentPickerViewController.makeImporting(delegate: self), animated: true)
    }.byAccessibilityIdentifier("auth.ca")
    private lazy var remoteCA = IMAuthAppearance.button(IMStrings.text("authRemoteCA"),
                                                        compact: true,
                                                        symbol: "arrow.down.circle",
                                                        imagePlacement: .top) { [weak self] in
        self?.view.byEndEditing(true)
        self?.importRemoteCertificate()
    }.byAccessibilityIdentifier("auth.remoteCA")
    private lazy var removeCA = IMAuthAppearance.button(IMStrings.text("clearTrust"), symbol: "xmark.shield") { [weak self] in
        self?.view.byEndEditing(true)
        self?.clearTrust()
    }.byAccessibilityIdentifier("auth.clearTrust")

    init(onContextChanged: @escaping () -> Void) {
        self.onContextChanged = onContextChanged
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("connection")
        super.viewDidLoad()
        scroll.byAddTo(content) { [unowned self] make in
            make.top.leading.trailing.equalToSuperview()
            make.bottom.equalTo(self.view.keyboardLayoutGuide.snp.top)
        }
        stack.byAddTo(scroll) { [unowned self] make in
            make.edges.equalTo(self.scroll.contentLayoutGuide).inset(20)
            make.width.equalTo(self.scroll.frameLayoutGuide).offset(-40)
        }
        address.byText(session.baseURL?.absoluteString ?? "")
            .byKeyboardType(.URL)
            .byAdjustsFontSizeToFitWidth(true)
            .byMinimumFontSize(12)
        addressRow.byAddArrangedSubviews([address, clearAddress])
        clearAddress.snp.makeConstraints {
            $0.width.equalTo(max(44, clearAddress.intrinsicContentSize.width)).priority(999)
        }
        historyRows.byAddTo(historyList) { [unowned self] make in
            make.edges.equalTo(self.historyList.contentLayoutGuide)
            make.width.equalTo(self.historyList.frameLayoutGuide)
        }
        historyList.snp.makeConstraints { [unowned self] make in
            self.historyHeight = make.height.equalTo(0).priority(999).constraint
        }
        addressGroup.byAddArrangedSubviews([addressRow, historyList])
        assembleCertificateSettings()
        stack.byAddArrangedSubviews([importAddress, addressGroup, status, moreSettingsGroup, connect])
        let controls: [UIView] = [addressRow, importAddress, moreSettings, connect, importCA, remoteCA, removeCA]
        for field in controls {
            field.snp.makeConstraints {
                $0.height.greaterThanOrEqualTo(48)
            }
        }
        view.jobs_addGestureRetView(dismissKeyboardTap)
    }

    override func viewWillDisappear(_ animated: Bool) {
        view.byEndEditing(true)
        super.viewWillDisappear(animated)
    }

    override func accessibilityPerformEscape() -> Bool {
        if address.isFirstResponder {
            view.byEndEditing(true)
            UIAccessibility.post(notification: .layoutChanged, argument: address)
            return true
        }
        return super.accessibilityPerformEscape()
    }

    private func setWorking(_ value: Bool) {
        working = value
        address.byEnabled(!value)
        for button in [clearAddress, importAddress, moreSettings, connect, importCA, remoteCA, removeCA] {
            button.byEnabled(!value)
        }
    }

    @objc private func beginAddressEditing() {
        if address.text?.isEmpty ?? true {
            address.byText("http://")
        }
        for button in historyButtons {
            button.byRemoveFromSuperview()
        }
        historyButtons = session.serverAddressHistory.enumerated().map { index, entry in
            IMUI.button(entry) { [weak self] in
                self?.fillFromHistory(entry)
            }.byAccessibilityIdentifier("auth.addressHistory.entry.\(index)")
                .byContentHorizontalAlignment(.leading)
                .byContentEdgeInsets(UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12))
                .byLineBreakMode(.byTruncatingMiddle)
        }
        for button in historyButtons {
            historyRows.byAddArrangedSubview(button)
            button.snp.makeConstraints {
                $0.height.equalTo(44)
            }
        }
        historyHeight?.update(offset: min(historyButtons.count, 3) * 44)
        historyList.byHidden(historyButtons.isEmpty)
            .byContentOffsetBy(.zero)
    }

    @objc private func endAddressEditing() {
        historyList.byHidden(true)
    }

    private func fillFromHistory(_ entry: String) {
        guard !working else {
            return
        }
        address.byText(entry)
        status.byText(IMStrings.text("connectionNeeded"))
        view.byEndEditing(true)
        UIAccessibility.post(notification: .layoutChanged, argument: address)
    }

    private func assembleCertificateSettings() {
        certificateImportRow.byAddArrangedSubviews([importCA, remoteCA])
        certificateSettings.byAddArrangedSubviews([certificateImportRow, removeCA])
        certificateSettings.byAddTo(certificateClip) { make in
            make.top.equalToSuperview().offset(4)
            make.leading.trailing.equalToSuperview()
            make.bottom.equalToSuperview().priority(999)
        }
        moreSettingsGroup.byAddArrangedSubviews([moreSettings, certificateClip])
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
        moreSettings.bySelected(certificateSettingsExpanded)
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
    }

    private func verifyConnection() {
        guard !working else {
            return
        }
        view.byEndEditing(true)
        let target = IMSession.serverAddress(from: address.text ?? "")
        setWorking(true)
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.setWorking(false)
            }
            self.status.byText(IMStrings.text("connect"))
            let descriptor = try await self.session.connect(target)
            let confirmation = UIAlertController.make(
                title: descriptor["name"].text,
                message: descriptor["deploymentId"].text + "\n" + descriptor["verifiedURL"].text
                    + "\nSHA256 " + descriptor["trustFingerprint"].text,
                style: .alert)
            confirmation.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
            confirmation.addAction(UIAlertAction.make(IMStrings.text("connect")) { [weak self] in
                guard let self else {
                    return
                }
                self.session.useInstance(descriptor)
                self.address.byText(descriptor["verifiedURL"].text)
                self.status.byText(IMStrings.text("connected"))
                self.onContextChanged()
            })
            IMUI.presentDialog(confirmation, on: self)
        }
    }

    private func clearTrust() {
        guard !working else {
            return
        }
        let target = IMSession.serverAddress(from: address.text ?? "")
        IMUI.confirm(self, title: IMStrings.text("clearTrust"), message: target) { [weak self] in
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
                self.status.byText(IMStrings.text("connectionNeeded"))
                self.onContextChanged()
            }
        }
    }

    private func importDeploymentAddress(from file: URL) {
        do {
            let maxBytes = 65_536
            let handle = try FileHandle(forReadingFrom: file)
            defer {
                try? handle.close()
            }
            guard let data = try handle.read(upToCount: maxBytes + 1),
                data.count <= maxBytes,
                let descriptor = try? JSONDecoder.make().decode(IMJSON.self, from: data)
            else {
                throw IMSession.SessionError.invalidURL
            }
            let raw = descriptor["url"].text
            guard let origin = URLComponents(string: raw),
                origin.scheme == "https",
                let host = origin.host, !host.isEmpty,
                origin.port.map({ (1...65535).contains($0) }) ?? true,
                origin.user == nil, origin.password == nil, origin.query == nil, origin.fragment == nil,
                ["", "/"].contains(origin.percentEncodedPath),
                let url = origin.url
            else {
                throw IMSession.SessionError.invalidURL
            }
            // 导入的公开配置只更新草稿，信任及实例绑定沿用显式连接验证。
            address.byText(url.absoluteString)
            status.byText(IMStrings.text("connectionNeeded"))
        } catch {
            status.byText(IMStrings.text("authInvalidDeploymentAddressFile"))
        }
    }

    private func importRemoteCertificate() {
        guard !working else {
            return
        }
        let target = IMSession.serverAddress(from: address.text ?? "")
        IMUI.prompt(self, title: IMStrings.text("authRemoteCAURL"), value: target) { [weak self] source in
            guard let self, !self.working else {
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
                self.verifyCertificate(bytes, for: target, permitsLocalCode: false)
            }
        }
    }

    private func verifyCertificate(_ bytes: Data, for target: String, permitsLocalCode: Bool = true) {
        let proof = permitsLocalCode && IMTrustStore.allowsLocalCode(for: target)
            ? "trustFingerprintOrLocalCode" : "trustFingerprint"
        IMUI.prompt(self, title: IMStrings.text(proof)) { [weak self] expected in
            guard let self else {
                return
            }
            self.perform {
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
                        try IMTrustStore.shared.save(enrollment)
                        self.status.byText(IMStrings.text("connect"))
                    }
                }
            }
        }
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let file = urls.first, !working else {
            return
        }
        if controller === deploymentAddressPicker {
            importDeploymentAddress(from: file)
            return
        }
        let target = IMSession.serverAddress(from: address.text ?? "")
        perform { [weak self] in
            guard let self else {
                return
            }
            let fileHandle = try FileHandle(forReadingFrom: file)
            defer {
                try? fileHandle.close()
            }
            guard let bytes = try fileHandle.read(upToCount: 65_536), !bytes.isEmpty, bytes.count < 65_536
            else {
                throw IMAPIError(status: 0, code: "INVALID_CA", message: "Certificate size invalid")
            }
            self.verifyCertificate(bytes, for: target)
        }
    }
}
