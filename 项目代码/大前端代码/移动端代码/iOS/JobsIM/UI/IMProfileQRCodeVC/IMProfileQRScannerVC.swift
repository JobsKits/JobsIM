//
//  IMProfileQRScannerVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import UIKit
import Vision
import PhotosUI
import CoreImage
import VisionKit
import AVFoundation
import UniformTypeIdentifiers
import SnapKit               // 自动布局约束
import JobsToast             // 短时提示
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMProfileQRScannerVC: UIViewController,
                                  DataScannerViewControllerDelegate,
                                  PHPickerViewControllerDelegate {

    private let onClose: (String?) -> Void
    private var camera: DataScannerViewController?
    private var checkingCamera = false
    private var readingPhoto = false
    private var closing = false

    private lazy var cameraHost = UIView.jobsMake { _ in }
    private lazy var unavailable = IMUI.label(IMStrings.text("avatarCameraUnavailable"),
                                              style: .body,
                                              color: IMUI.secondary)
        .byTextAlignment(.center)
        .byNumberOfLines(0)
        .byAccessibilityIdentifier("profile.qrScanner.cameraNote")
        .byHidden(true)
    private lazy var titleLabel = IMUI.label(IMStrings.text("profileQRScan"),
                                             style: .headline)
        .byTextAlignment(.center)
        .byBackgroundColor(IMUI.panel)
        .byCornerRadius(12)
        .byClipsToBounds(true)
        .byAccessibilityIdentifier("profile.qrScanner.title")
    private lazy var close = UIButton.sys().byImage("xmark".sysImg(pointSize: 16,
                                                                   weight: .semibold))
        .byBackgroundColor(IMUI.panel)
        .byTintColor(IMUI.foreground)
        .byCornerRadius(22)
        .byAccessibilityIdentifier("profile.qrScanner.close")
        .byAccessibilityLabel(IMStrings.text("close"))
        .onTap { [weak self] _ in
            self?.finish()
        }
    private lazy var album = IMUI.button(IMStrings.text("avatarAlbum"),
                                         primary: true) { [weak self] in
        self?.openAlbum()
    }
    .byContentInsets(NSDirectionalEdgeInsets(top: 0,
                                             leading: 22,
                                             bottom: 0,
                                             trailing: 22))
        .byImage("photo.on.rectangle".sysImg(pointSize: 17))
        .byImagePlacement(.leading,
                          padding: 8)
        .byAccessibilityIdentifier("profile.qrScanner.album")

    init(onClose: @escaping (String?) -> Void) {
        self.onClose = onClose
        super.init(nibName: nil,
                   bundle: nil)
        byModalPresentationStyle(.fullScreen)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.byBackgroundColor(IMUI.background)
        cameraHost.byAddTo(view) { make in
            make.edges.equalToSuperview()
        }
        unavailable.byAddTo(view) { [unowned self] make in
            make.centerY.equalToSuperview()
            make.leading.trailing.equalTo(view.safeAreaLayoutGuide).inset(24)
        }
        close.byAddTo(view) { [unowned self] make in
            make.leading.top.equalTo(view.safeAreaLayoutGuide).offset(12)
            make.size.equalTo(44)
        }
        titleLabel.byAddTo(view) { [unowned self] make in
            make.top.equalTo(close)
            make.centerX.equalToSuperview()
            make.leading.greaterThanOrEqualTo(close.snp.trailing).offset(8)
            make.trailing.lessThanOrEqualTo(view.safeAreaLayoutGuide).inset(16)
            make.height.greaterThanOrEqualTo(44)
            make.width.greaterThanOrEqualTo(titleLabel.intrinsicContentSize.width + 24).priority(750)
        }
        album.byAddTo(view) { [unowned self] make in
            make.centerX.equalTo(view.safeAreaLayoutGuide)
            make.bottom.equalTo(view.safeAreaLayoutGuide).inset(16)
            make.height.greaterThanOrEqualTo(48)
            make.leading.greaterThanOrEqualTo(view.safeAreaLayoutGuide).inset(16)
            make.trailing.lessThanOrEqualTo(view.safeAreaLayoutGuide).inset(16)
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        startCamera()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        camera?.stopScanning()
    }

    private func startCamera() {
        guard !closing,
              !checkingCamera,
              !readingPhoto,
              presentedViewController == nil else {
            return
        }
        guard DataScannerViewController.isSupported else {
            unavailable.byHidden(false)
            return
        }
        if let camera {
            scan(using: camera)
            return
        }
        checkingCamera = true
        Task { [weak self] in
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            guard let self else {
                return
            }
            self.checkingCamera = false
            guard !self.closing,
                  self.viewIfLoaded?.window != nil else {
                return
            }
            guard allowed,
                  DataScannerViewController.isAvailable else {
                self.unavailable.byHidden(false)
                return
            }
            self.installCamera()
        }
    }

    private func installCamera() {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
                                                qualityLevel: .balanced,
                                                recognizesMultipleItems: false,
                                                isHighFrameRateTrackingEnabled: true,
                                                isPinchToZoomEnabled: true,
                                                isGuidanceEnabled: true,
                                                isHighlightingEnabled: true)
        scanner.delegate = self
        camera = scanner
        addChild(scanner)
        scanner.view.byAddTo(cameraHost) { make in
            make.edges.equalToSuperview()
        }
        scanner.didMove(toParent: self)
        if !readingPhoto,
           presentedViewController == nil {
            scan(using: scanner)
        }
    }

    private func scan(using scanner: DataScannerViewController) {
        do {
            if !scanner.isScanning {
                try scanner.startScanning()
            }
            cameraHost.byHidden(false)
            unavailable.byHidden(true)
        } catch {
            cameraHost.byHidden(true)
            unavailable.byHidden(false)
        }
    }

    private func openAlbum() {
        guard !closing,
              !readingPhoto,
              presentedViewController == nil else {
            return
        }
        camera?.stopScanning()
        let configuration = PHPickerConfiguration.make(filter: .images)
            .bySelectionLimit(1)
            .byPreferredAssetRepresentationMode(.compatible)
        present(PHPickerViewController.make(configuration: configuration)
            .byDelegate(self),
                animated: true)
    }

    func picker(
        _ picker: PHPickerViewController,
        didFinishPicking results: [PHPickerResult]
    ) {
        guard let photo = results.first else {
            picker.dismiss(animated: true) { [weak self] in
                self?.startCamera()
            }
            return
        }
        readingPhoto = true
        album.byEnabled(false)
        picker.dismiss(animated: true) { [weak self] in
            self?.readPhoto(photo.itemProvider)
        }
    }

    private func readPhoto(_ provider: NSItemProvider) {
        guard let identifier = provider.registeredTypeIdentifiers.first(where: {
            UTType($0)?.conforms(to: .image) == true
        }) else {
            finishReading(nil)
            return
        }
        Task { [weak self] in
            let payload: String? = await withCheckedContinuation { continuation in
                provider.loadFileRepresentation(forTypeIdentifier: identifier) { @Sendable file, _ in
                    // The system owns this URL and keeps it valid only until this callback returns.
                    continuation.resume(returning: file.flatMap(Self.decode))
                }
            }
            self?.finishReading(payload)
        }
    }

    nonisolated static func decode(_ file: URL) -> String? {
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]
        if (try? VNImageRequestHandler(url: file,
                                       options: [:]).perform([request])) != nil,
           let payload = request.results?.compactMap(\.payloadStringValue).first(where: {
               IMProfileQRPayload($0) != nil
           }) {
            return payload
        }
        // Some devices cannot create a Vision inference context. Core Image can decode the same photo on the CPU.
        guard let image = CIImage(contentsOf: file,
                                  options: [.applyOrientationProperty: true]),
              let detector = CIDetector(ofType: CIDetectorTypeQRCode,
                                        context: CIContext(options: [.useSoftwareRenderer: true]),
                                        options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]) else {
            return nil
        }
        return detector.features(in: image).compactMap {
            ($0 as? CIQRCodeFeature)?.messageString
        }.first {
            IMProfileQRPayload($0) != nil
        }
    }

    private func finishReading(_ payload: String?) {
        guard !closing,
              viewIfLoaded?.window != nil else {
            return
        }
        readingPhoto = false
        album.byEnabled(true)
        if let payload {
            finish(payload)
        } else {
            startCamera()
            IMUI.alert(self,
                       title: IMStrings.text("profileQRScan"),
                       message: IMStrings.text("profileQRInvalid"))
        }
    }

    func dataScanner(
        _ dataScanner: DataScannerViewController,
        didTapOn item: RecognizedItem
    ) {
        guard !readingPhoto,
              presentedViewController == nil,
              case .barcode(let barcode) = item,
              let payload = barcode.payloadStringValue else {
            return
        }
        finish(payload)
    }

    func dataScanner(
        _ dataScanner: DataScannerViewController,
        didAdd addedItems: [RecognizedItem],
        allItems: [RecognizedItem]
    ) {
        guard !readingPhoto,
              presentedViewController == nil else {
            return
        }
        for item in addedItems {
            if case .barcode(let barcode) = item,
               let payload = barcode.payloadStringValue,
               IMProfileQRPayload(payload) != nil {
                finish(payload)
                return
            }
        }
    }

    func dataScanner(
        _ dataScanner: DataScannerViewController,
        becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable
    ) {
        cameraHost.byHidden(true)
        unavailable.byHidden(false)
    }

    private func finish(_ payload: String? = nil) {
        guard !closing else {
            return
        }
        closing = true
        camera?.stopScanning()
        dismiss(animated: true) { [onClose] in
            onClose(payload)
        }
    }
}

@MainActor
final class IMProfileQRScanFlow: NSObject,
                                 UIDocumentPickerDelegate {

    private weak var owner: IMBaseVC?
    private let discovery = IMProfileDiscoveryService()
    private var resolving = false
    private(set) var isScanning = false
    private var sendingCode: String?
    private var selectedOffer: (code: String, object: String)?

    init(owner: IMBaseVC) {
        self.owner = owner
    }

    func makeButton(identifier: String) -> UIButton {
        return UIButton.sys().byFrame(CGRect(x: 0,
                                             y: 0,
                                             width: 44,
                                             height: 44))
            .byImage(Self.scanIcon())
            .byTintColor(IMUI.green)
            .byAccessibilityIdentifier(identifier)
            .byAccessibilityLabel(IMStrings.text("profileQRScan"))
            .onTap { [weak self] _ in
                self?.open()
            }
    }

    private static func scanIcon() -> UIImage {
        let size = CGSize(width: 24,
                          height: 24)
        let icon = UIGraphicsImageRenderer.make(size: size)
            .image { image in
                let context = image.cgContext
                context.setStrokeColor(JobsCor.black.cgColor)
                context.setLineWidth(1.8)
                context.setLineCap(.round)
                context.addPath(UIBezierPath.make(roundedRect: CGRect(x: 3,
                                                                      y: 3,
                                                                      width: 18,
                                                                      height: 18),
                                                  cornerRadius: 4).cgPath)
                context.move(to: CGPoint(x: 7,
                                         y: 12))
                context.addLine(to: CGPoint(x: 17,
                                            y: 12))
                context.strokePath()
            }
        return icon.withRenderingMode(.alwaysTemplate)
    }

    private func open() {
        guard let owner,
              !resolving,
              !isScanning,
              owner.presentedViewController == nil else {
            return
        }
        isScanning = true
        owner.view.byEndEditing(true)
        let scanner = IMProfileQRScannerVC { [weak self] value in
            guard let self else {
                return
            }
            self.isScanning = false
            if let value {
                self.resolve(value)
            }
        }
        owner.present(scanner,
                      animated: true)
    }

    private func resolve(_ value: String) {
        guard let owner else {
            return
        }
        let session = owner.session
        guard let payload = IMProfileQRPayload(value),
              let deployment = UUID(uuidString: session.deployment),
              UUID(uuidString: payload.deployment) == deployment,
              !session.demo else {
            IMUI.alert(owner,
                       title: IMStrings.text("profileQRScan"),
                       message: IMStrings.text("profileQRInvalid"))
            return
        }
        resolving = true
        Task { [weak self, weak owner] in
            guard let self,
                  let owner else {
                return
            }
            defer {
                self.resolving = false
            }
            do {
                try self.discovery.requireCurrent()
                let person = try await session.action("me/profile-code/resolve",
                                                      body: [
                                                          "purpose": .string(payload.kind.rawValue), "code": .string(payload.code),
                                                      ])
                try self.discovery.requireCurrent()
                guard UUID(uuidString: person["id"].text) != nil else {
                    throw IMSession.SessionError.invalidInstance
                }
                guard owner.navigationController?.topViewController === owner,
                      owner.presentedViewController == nil else {
                    return
                }
                if payload.kind == .contact {
                    owner.byIMPush(IMContactRequestComposerVC(target: person,
                                                              profileCode: payload.code))
                } else {
                    self.chooseFile(for: person,
                                    code: payload.code,
                                    from: owner)
                }
            } catch {
                guard owner.navigationController?.topViewController === owner,
                      owner.presentedViewController == nil,
                      (try? self.discovery.requireCurrent()) != nil else {
                    return
                }
                IMUI.alert(owner,
                           title: IMStrings.text("profileQRScan"),
                           message: IMProfileDiscoveryService.localizedFailure(error))
            }
        }
    }

    private func chooseFile(
        for person: IMJSON,
        code: String,
        from owner: IMBaseVC
    ) {
        let title = IMStrings.text("profileQRChooseFile")
        let dialog = UIAlertController.make(title: title,
                                            message: "@" + person["username"].text,
                                            style: .alert)
        dialog.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                            style: .cancel) {})
        dialog.addAction(UIAlertAction.make(title) { [weak self, weak owner] in
            guard let self,
                  let owner else {
                return
            }
            self.sendingCode = code
            self.selectedOffer = nil
            owner.present(UIDocumentPickerViewController.makeImporting(delegate: self),
                          animated: true)
        })
        owner.present(dialog,
                      animated: true)
    }

    func documentPicker(
        _ controller: UIDocumentPickerViewController,
        didPickDocumentsAt urls: [URL]
    ) {
        defer {
            sendingCode = nil
        }
        guard let owner,
              let file = urls.first,
              let code = sendingCode else {
            return
        }
        let dialog = UIAlertController.make(title: IMStrings.text("profileQRConfirmSend"),
                                            message: file.lastPathComponent,
                                            style: .alert)
        dialog.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                            style: .cancel) {})
        dialog.addAction(UIAlertAction.make(IMStrings.text("send")) { [weak self] in
            self?.offerFile(file,
                            code: code)
        })
        owner.present(dialog,
                      animated: true)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        sendingCode = nil
    }

    private func offerFile(
        _ file: URL,
        code: String
    ) {
        owner?.perform { [weak self] in
            guard let self,
                  let owner = self.owner else {
                return
            }
            try self.discovery.requireCurrent()
            let accessed = file.startAccessingSecurityScopedResource()
            defer {
                if accessed {
                    file.stopAccessingSecurityScopedResource()
                }
            }
            let mime = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
            let result = try await owner.session.authorized { api, token in
                try await api.upload(file,
                                     mimeType: mime,
                                     token: token)
            }
            try self.discovery.requireCurrent()
            let object = result["id"].text
            guard UUID(uuidString: object) != nil else {
                throw IMSession.SessionError.invalidInstance
            }
            self.selectedOffer = (code, object)
            await self.submitOffer()
        }
    }

    private func submitOffer() async {
        guard let owner,
              let pending = selectedOffer else {
            return
        }
        do {
            try discovery.requireCurrent()
            _ = try await owner.session.action("media/profile-files",
                                               body: [
                                                   "code": .string(pending.code), "objectId": .string(pending.object),
                                               ])
            try discovery.requireCurrent()
            selectedOffer = nil
            JobsToast.show(text: IMStrings.text("profileQRFileOffered"),
                           in: owner.view.window,
                           config: JobsToast.Config().byDuration(1.6)
                               .byBackgroundColor(IMUI.greenFill))
        } catch {
            guard (try? discovery.requireCurrent()) != nil,
                  owner.navigationController?.topViewController === owner,
                  owner.presentedViewController == nil else {
                return
            }
            let alert = UIAlertController.make(title: IMStrings.text("profileQRFile"),
                                               message: IMProfileDiscoveryService.localizedFailure(error),
                                               style: .alert)
            alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                               style: .cancel) { [weak self] in
                self?.selectedOffer = nil
            })
            alert.addAction(UIAlertAction.make(IMStrings.text("reload")) { [weak self] in
                Task { [weak self] in
                    await self?.submitOffer()
                }
            })
            owner.present(alert,
                          animated: true)
        }
    }
}
