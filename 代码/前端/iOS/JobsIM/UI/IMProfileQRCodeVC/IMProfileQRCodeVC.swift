//
//  IMProfileQRCodeVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import AVFoundation
import CoreImage.CIFilterBuiltins
import JobsByUIKit
import JobsIMCore
import JobsSwiftBaseDefines
import JobsSwiftDSL
import JobsToast
import SnapKit
import UniformTypeIdentifiers
import UIKit
import VisionKit

@MainActor
final class IMProfileQRCodeVC: IMBaseVC, DataScannerViewControllerDelegate, UIDocumentPickerDelegate {
    private let discovery = IMProfileDiscoveryService()
    private var refreshTask: Task<Void, Never>?
    private var expanded = Set<IMProfileQRKind>()
    private var panels: [IMProfileQRKind: UIStackView] = [:]
    private var qrImages: [IMProfileQRKind: UIImageView] = [:]
    private var titles: [IMProfileQRKind: UIButton] = [:]
    private var codes: [IMProfileQRKind: (text: String, expires: Date)] = [:]
    private var loading = Set<IMProfileQRKind>()
    private var sendingCode: String?
    private var selectedOffer: (code: String, object: String)?
    private var exportDirectory: URL?
    private lazy var offers = IMUI.stack(spacing: 6)
    private lazy var scan = UIButton.sys()
        .byImage(Self.scanIcon())
        .byTintColor(IMUI.green)
        .byAccessibilityIdentifier("profile.qrScan")
        .byAccessibilityLabel(IMStrings.text("profileQRScan"))
        .onTap { [weak self] _ in self?.showScanActions() }
    private lazy var status = IMUI.label("", style: .footnote, color: IMUI.secondary).byNumberOfLines(0)

    override func viewDidLoad() {
        screenTitle = IMStrings.text("myProfileQRCode")
        scan.frame.size = CGSize(width: 44, height: 44)
        rightActions = [scan]
        super.viewDidLoad()
        let scroll = UIScrollView.jobsMake { _ in }
        scroll.byAddTo(content) { $0.edges.equalToSuperview() }
        let list = IMUI.stack(spacing: 12)
        list.byAddTo(scroll) { make in
            make.edges.equalTo(scroll.contentLayoutGuide).inset(20)
            make.width.equalTo(scroll.frameLayoutGuide).offset(-40)
        }
        for kind in IMProfileQRKind.allCases {
            let header = IMUI.button("") { [weak self] in
                self?.toggle(kind)
            }.byAccessibilityIdentifier("profile.qr." + kind.rawValue)
            let image = UIImageView.jobsMake { view in
                view.byContentMode(.scaleAspectFit)
            }.byAccessibilityIdentifier("profile.qr.image." + kind.rawValue)
            let surface = UIView.jobsMake { view in
                view.byBackgroundColor(.white).byCornerRadius(10)
            }
            image.byAddTo(surface) { $0.edges.equalToSuperview().inset(14) }
            surface.snp.makeConstraints {
                $0.height.equalTo(224)
            }
            let copy = IMUI.button(IMStrings.text("profileQRCopy")) { [weak self] in
                guard let self, let value = self.codes[kind], value.expires > Date() else {
                    return
                }
                UIPasteboard.general.string = value.text
                self.notice("profileQRCopied")
            }
            let hint = IMUI.label(IMStrings.text("profileQRShortLived"), style: .footnote, color: IMUI.secondary)
            let panel = IMUI.stack(spacing: 8).byAddArrangedSubviews([surface, copy, hint]).byHidden(true)
            if kind == .file {
                panel.byAddArrangedSubview(offers)
            }
            list.byAddArrangedSubviews([header, panel])
            qrImages[kind] = image
            titles[kind] = header
            panels[kind] = panel
            setTitle(kind)
        }
        list.byAddArrangedSubview(status)
        if session.demo {
            status.byText(IMStrings.text("connectionNeeded"))
        }
    }

    private static func scanIcon() -> UIImage {
        let size = CGSize(width: 24, height: 24)
        let icon = UIGraphicsImageRenderer.make(size: size).image { image in
            let context = image.cgContext
            context.setStrokeColor(JobsCor.black.cgColor)
            context.setLineWidth(1.8)
            context.setLineCap(.round)
            context.addPath(UIBezierPath.make(roundedRect: CGRect(x: 3, y: 3, width: 18, height: 18),
                                              cornerRadius: 4).cgPath)
            context.move(to: CGPoint(x: 7, y: 12))
            context.addLine(to: CGPoint(x: 17, y: 12))
            context.strokePath()
        }
        return icon.withRenderingMode(.alwaysTemplate)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshVisible()
                do {
                    try await Task.sleep(for: .seconds(3))
                } catch {
                    return
                }
            }
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        refreshTask?.cancel()
        if isMovingFromParent {
            sendingCode = nil
            selectedOffer = nil
            clearExport()
        }
    }

    private func setTitle(_ kind: IMProfileQRKind) {
        let open = expanded.contains(kind)
        titles[kind]?.byTitle(IMStrings.text(kind.key) + (open ? "  ▴" : "  ▾"))
    }

    private func toggle(_ kind: IMProfileQRKind) {
        if expanded.contains(kind) {
            expanded.remove(kind)
        } else {
            expanded.insert(kind)
        }
        panels[kind]?.byHidden(!expanded.contains(kind))
        setTitle(kind)
        Task { [weak self] in
            await self?.refreshVisible()
        }
    }

    private func refreshVisible() async {
        guard !session.demo, (try? discovery.requireCurrent()) != nil else {
            return
        }
        for kind in IMProfileQRKind.allCases where expanded.contains(kind) {
            if (codes[kind]?.expires ?? .distantPast) <= Date(), loading.insert(kind).inserted {
                qrImages[kind]?.byImage(nil)
                defer { loading.remove(kind) }
                do {
                    let value = try await session.action("me/profile-code", body: ["purpose": .string(kind.rawValue)])
                    try discovery.requireCurrent()
                    guard !Task.isCancelled, let expires = IMSyncProtocol.date(value["expiresAt"].text),
                          let text = IMProfileQRPayload.url(kind: kind, deployment: session.deployment, code: value["code"].text)
                    else {
                        return
                    }
                    let filter = CIFilter.qrCodeGenerator()
                    filter.message = Data(text.utf8)
                    filter.correctionLevel = "M"
                    let qr = filter.outputImage.map { UIImage(ciImage: $0.transformed(by: CGAffineTransform(scaleX: 8, y: 8))) }
                    codes[kind] = (text, expires)
                    qrImages[kind]?.byImage(qr)
                    status.byText("")
                } catch {
                    status.byText(error.localizedDescription)
                }
            }
        }
        if expanded.contains(.file) {
            await loadOffers()
        }
    }

    private func showScanActions() {
        let options = UIAlertController.make(title: IMStrings.text("profileQRScan"), message: nil, style: .actionSheet)
        if DataScannerViewController.isSupported {
            options.addAction(UIAlertAction.make(IMStrings.text("profileQRScan")) { [weak self] in
                self?.requestScanner()
            })
        }
        options.addAction(UIAlertAction.make(IMStrings.text("profileQRPaste")) { [weak self] in
            self?.resolve(UIPasteboard.general.string ?? "")
        })
        options.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        IMUI.presentDialog(options, on: self)
    }

    private func requestScanner() {
        Task { [weak self] in
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            guard let self else { return }
            if allowed && DataScannerViewController.isAvailable {
                self.openScanner()
            } else {
                IMUI.alert(self, message: IMStrings.text("avatarCameraUnavailable"))
            }
        }
    }

    private func openScanner() {
        let scanner = DataScannerViewController.profileQRScanner(delegate: self)
        present(scanner, animated: true) { [weak self, weak scanner] in
            do {
                try scanner?.startScanning()
            } catch {
                scanner?.dismiss(animated: true) {
                    if let self {
                        IMUI.alert(self, message: error.localizedDescription)
                    }
                }
            }
        }
    }

    func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
        guard case .barcode(let barcode) = item, let value = barcode.payloadStringValue else {
            return
        }
        dataScanner.stopScanning()
        dataScanner.dismiss(animated: true) { [weak self] in
            self?.resolve(value)
        }
    }

    private func resolve(_ value: String) {
        guard let payload = IMProfileQRPayload(value), payload.deployment == session.deployment, !session.demo else {
            IMUI.alert(self, message: IMStrings.text("profileQRInvalid"))
            return
        }
        perform { [weak self] in
            guard let self else { return }
            try self.discovery.requireCurrent()
            let person = try await self.session.action("me/profile-code/resolve", body: [
                "purpose": .string(payload.kind.rawValue), "code": .string(payload.code),
            ])
            try self.discovery.requireCurrent()
            guard UUID(uuidString: person["id"].text) != nil else {
                throw IMSession.SessionError.invalidInstance
            }
            if payload.kind == .contact {
                self.navigationController?.pushViewController(
                    IMContactRequestComposerVC(target: person, profileCode: payload.code), animated: true)
            } else {
                let dialog = UIAlertController.make(title: IMStrings.text("profileQRChooseFile"),
                    message: "@" + person["username"].text, style: .alert)
                dialog.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
                dialog.addAction(UIAlertAction.make(IMStrings.text("profileQRChooseFile")) { [weak self] in
                    guard let self else { return }
                    self.sendingCode = payload.code
                    self.selectedOffer = nil
                    self.present(UIDocumentPickerViewController.makeImporting(delegate: self), animated: true)
                })
                self.present(dialog, animated: true)
            }
        }
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        if exportDirectory != nil {
            clearExport()
            return
        }
        guard let file = urls.first, let code = sendingCode else { return }
        sendingCode = nil
        let name = file.lastPathComponent
        let dialog = UIAlertController.make(title: IMStrings.text("profileQRConfirmSend"), message: name, style: .alert)
        dialog.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        dialog.addAction(UIAlertAction.make(IMStrings.text("send")) { [weak self] in
            self?.offerFile(file, code: code)
        })
        present(dialog, animated: true)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        sendingCode = nil
        clearExport()
    }

    private func offerFile(_ file: URL, code: String) {
        perform { [weak self] in
            guard let self else { return }
            try self.discovery.requireCurrent()
            let accessed = file.startAccessingSecurityScopedResource()
            defer {
                if accessed {
                    file.stopAccessingSecurityScopedResource()
                }
            }
            let mime = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
            let result = try await self.session.authorized { api, token in
                try await api.upload(file, mimeType: mime, token: token)
            }
            try self.discovery.requireCurrent()
            let object = result["id"].text
            guard UUID(uuidString: object) != nil else { throw IMSession.SessionError.invalidInstance }
            self.selectedOffer = (code, object)
            await self.submitOffer()
        }
    }

    private func submitOffer() async {
        guard let pending = selectedOffer else { return }
        do {
            try discovery.requireCurrent()
            _ = try await session.action("media/profile-files", body: [
                "code": .string(pending.code), "objectId": .string(pending.object),
            ])
            try discovery.requireCurrent()
            selectedOffer = nil
            notice("profileQRFileOffered")
        } catch {
            guard (try? discovery.requireCurrent()) != nil else { return }
            let alert = UIAlertController.make(title: IMStrings.text("profileQRFile"), message: error.localizedDescription, style: .alert)
            alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) { [weak self] in
                self?.selectedOffer = nil
            })
            alert.addAction(UIAlertAction.make(IMStrings.text("reload")) { [weak self] in
                Task { [weak self] in
                    await self?.submitOffer()
                }
            })
            present(alert, animated: true)
        }
    }

    private func loadOffers() async {
        do {
            let result = try await session.action("media/profile-files", method: "GET")
            try discovery.requireCurrent()
            guard !Task.isCancelled, expanded.contains(.file) else { return }
            for view in offers.arrangedSubviews {
                offers.removeArrangedSubview(view)
                view.removeFromSuperview()
            }
            for value in result["items"].list {
                let title = "@" + value["senderId"].text + " · " + value["name"].text
                let control = IMUI.button(title) { [weak self] in
                    self?.showOffer(value)
                }
                offers.byAddArrangedSubview(control)
            }
        } catch {
            return
        }
    }

    private func showOffer(_ offer: IMJSON) {
        let id = offer["id"].text
        guard UUID(uuidString: id) != nil else { return }
        if offer["accepted"] == .bool(true) {
            exportOffer(offer)
            return
        }
        let dialog = UIAlertController.make(title: IMStrings.text("profileQRConfirmReceive"),
            message: "@" + offer["senderId"].text + " · " + offer["name"].text, style: .alert)
        dialog.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        dialog.addAction(UIAlertAction.make(IMStrings.text("profileQRReject"), style: .destructive) { [weak self] in
            self?.decideOffer(offer, accepted: false)
        })
        dialog.addAction(UIAlertAction.make(IMStrings.text("profileQRAccept")) { [weak self] in
            self?.decideOffer(offer, accepted: true)
        })
        present(dialog, animated: true)
    }

    private func decideOffer(_ offer: IMJSON, accepted: Bool) {
        perform { [weak self] in
            guard let self else { return }
            try self.discovery.requireCurrent()
            _ = try await self.session.action("media/profile-files/" + offer["id"].text, method: "PUT",
                                              body: ["accepted": .bool(accepted)])
            try self.discovery.requireCurrent()
            if accepted {
                self.exportOffer(offer)
            } else {
                await self.loadOffers()
            }
        }
    }

    private func exportOffer(_ offer: IMJSON) {
        perform { [weak self] in
            guard let self else { return }
            try self.discovery.requireCurrent()
            self.clearExport()
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false,
                                                    attributes: [.protectionKey: FileProtectionType.complete])
            self.exportDirectory = folder
            do {
                let name = URL(fileURLWithPath: offer["name"].text).lastPathComponent
                let safe = name == "." || name == ".." || name == "/" || name.isEmpty ? "JobsIM File" : name
                let file = folder.appendingPathComponent(safe)
                _ = try await self.session.authorized { api, token in
                    try await api.download(offer["id"].text, to: file, token: token, collection: "media/profile-files")
                }
                try self.discovery.requireCurrent()
                self.present(UIDocumentPickerViewController.makeExporting(file, delegate: self), animated: true)
            } catch {
                self.clearExport()
                throw error
            }
        }
    }

    private func clearExport() {
        if let exportDirectory {
            try? FileManager.default.removeItem(at: exportDirectory)
        }
        exportDirectory = nil
    }

    private func notice(_ key: String) {
        JobsToast.show(text: IMStrings.text(key), in: view.window,
                       config: JobsToast.Config().byDuration(1.6).byBackgroundColor(IMUI.greenFill))
    }
}

enum IMProfileQRKind: String, CaseIterable {
    case contact
    case file

    var key: String {
        return self == .contact ? "profileQRContact" : "profileQRFile"
    }
}

struct IMProfileQRPayload {
    let kind: IMProfileQRKind
    let deployment: String
    let code: String

    init?(_ value: String) {
        guard value.utf8.count <= 1000, let uri = URLComponents(string: value),
              uri.scheme == "jobsim", uri.host == "profile-code", uri.query == nil, uri.fragment == nil,
              uri.user == nil, uri.password == nil, uri.port == nil
        else { return nil }
        let parts = uri.path.split(separator: "/")
        guard parts.count == 3, let kind = IMProfileQRKind(rawValue: String(parts[0])),
              UUID(uuidString: String(parts[1])) != nil, Self.isOpaqueCode(String(parts[2]))
        else { return nil }
        self.kind = kind
        deployment = String(parts[1])
        code = String(parts[2])
    }

    static func url(kind: IMProfileQRKind, deployment: String, code: String) -> String? {
        guard UUID(uuidString: deployment) != nil, isOpaqueCode(code) else { return nil }
        return "jobsim://profile-code/" + kind.rawValue + "/" + deployment + "/" + code
    }

    private static func isOpaqueCode(_ code: String) -> Bool {
        return (30...900).contains(code.utf8.count) && code.utf8.allSatisfy {
            (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 95
        }
    }
}

private extension DataScannerViewController {
    static func profileQRScanner(delegate: DataScannerViewControllerDelegate) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
                                                qualityLevel: .balanced, recognizesMultipleItems: false,
                                                isHighFrameRateTrackingEnabled: true, isPinchToZoomEnabled: true,
                                                isGuidanceEnabled: true, isHighlightingEnabled: true)
        scanner.delegate = delegate
        return scanner
    }
}
