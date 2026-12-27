//
//  IMProfileQRCodeVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import UIKit
import Photos
import UniformTypeIdentifiers
import SnapKit               // 自动布局约束
import JobsToast             // 短时提示
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsSwiftTimer        // 计时器封装
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMProfileQRCodeVC: IMBaseVC,
                               UIDocumentPickerDelegate {

    private struct Section {

        let header: IMCollapsibleHeader
        let panel: UIStackView
        let surface: UIButton
        let image: UIImageView
        let remaining: UILabel
    }

    private struct Brand: Equatable {

        let username: String
        let avatarPaths: [String]
    }

    private let discovery = IMProfileDiscoveryService()
    private let codeCache = IMProfileQRCodeCache.shared
    private var countdown: JobsTimer?
    private var offersTask: Task<Void, Never>?
    private var avatarTask: Task<Void, Never>?
    private var isShowingPage = false
    private var expanded: Set<IMProfileQRKind> = [.contact]
    private var sections: [IMProfileQRKind: Section] = [:]
    private var brand: Brand?
    private var profileAvatar: UIImage?
    private var renderedCodes: [IMProfileQRKind: (source: UIImage, image: UIImage)] = [:]
    private var savingCode = false
    private var exportDirectory: URL?
    private lazy var scroll = UIScrollView.jobsMake { _ in }
    private lazy var list = IMUI.stack(spacing: 12)
    private lazy var offers = IMUI.stack(spacing: 6)
    private lazy var scanFlow = IMProfileQRScanFlow(owner: self)

    override func viewDidLoad() {
        screenTitle = IMStrings.text("myProfileQRCode")
        rightActions = [scanFlow.makeButton(identifier: "profile.qrScan")]
        super.viewDidLoad()
        scroll.byAddTo(content) {
            $0.edges.equalToSuperview()
        }
        list.byAddTo(scroll) { make in
            make.edges.equalTo(self.scroll.contentLayoutGuide).inset(20)
            make.width.equalTo(self.scroll.frameLayoutGuide).offset(-40)
        }
        for kind in IMProfileQRKind.allCases {
            let section = makeSection(kind)
            sections[kind] = section
            list.byAddArrangedSubviews([section.header.button,
                                        section.panel])
        }
        onNotification(IMProfileQRCodeCache.didChange.rawValue,
                       queue: .main) { [weak self] _ in
            self?.cacheDidChange()
        }
        onNotification(UIApplication.didBecomeActiveNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.cacheDidChange()
        }
        onNotification(IMOwnProfilePresentation.didChange,
                       queue: .main) { [weak self] _ in
            self?.profileDidChange()
        }
    }

    private func makeSection(_ kind: IMProfileQRKind) -> Section {
        let title = IMStrings.text(kind.key)
        let header = IMCollapsibleHeader.make(title: title,
                                              identifier: "profile.qr." + kind.rawValue,
                                              expanded: expanded.contains(kind),
                                              symbol: kind.symbol) { [weak self] in
            self?.toggle(kind)
        }
        header.button.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(48).priority(999)
        }
        let saveAction = UIAccessibilityCustomAction(name: IMStrings.text("profileQRSavePhoto")) { [weak self] _ in
            return self?.saveCode(kind) ?? false
        }
        let surface = UIButton.sys().byBackgroundColor(.white)
            .byCornerRadius(10)
            .byAccessibilityLabel(title)
            .byAccessibilityCustomActions([saveAction])
            .byAccessibilityIdentifier("profile.qr.image." + kind.rawValue)
            .byHidden(true)
            .onTap { [weak self] _ in
                self?.copyCode(kind)
            }
            .onLongPress { [weak self] _, gesture in
                guard gesture.state == .began else {
                    return
                }
                self?.saveCode(kind)
            }
        surface.accessibilityHint = IMStrings.text("profileQRCopy")
        surface.snp.makeConstraints { make in
            make.height.equalTo(224).priority(999)
        }
        let image = UIImageView.jobsMake { view in
            view.byContentMode(.scaleAspectFit)
        }
        image.layer.magnificationFilter = .nearest
        image.layer.minificationFilter = .nearest
        image.byAddTo(surface) { make in
            make.center.equalToSuperview()
            make.width.equalTo(image.snp.height)
            make.height.equalToSuperview().offset(-28).priority(999)
            make.width.lessThanOrEqualToSuperview().offset(-28)
        }
        let remaining = IMUI.label("",
                                   style: .footnote,
                                   color: IMUI.secondary)
            .byNumberOfLines(0)
            .byAccessibilityIdentifier("profile.qr.remaining." + kind.rawValue)
        let panel = IMUI.stack(spacing: 8)
            .byAddArrangedSubviews([surface,
                                    remaining])
            .byHidden(!expanded.contains(kind))
        if kind == .file {
            panel.byAddArrangedSubview(offers)
        }
        return Section(header: header,
                       panel: panel,
                       surface: surface,
                       image: image,
                       remaining: remaining)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        isShowingPage = true
        profileDidChange()
        updateCountdown()
        updateOfferPolling()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        isShowingPage = false
        updateCountdown()
        updateOfferPolling()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isMovingFromParent {
            avatarTask?.cancel()
            clearExport()
        }
    }

    private func toggle(_ kind: IMProfileQRKind) {
        guard let section = sections[kind] else {
            return
        }
        let opening = !expanded.contains(kind)
        if opening {
            expanded.insert(kind)
        } else {
            expanded.remove(kind)
        }
        section.panel.byHidden(!opening)
        section.header.setExpanded(opening)
        refreshVisibleCodes()
        updateCountdown()
        updateOfferPolling()
    }

    private func cacheDidChange() {
        guard isShowingPage else {
            return
        }
        refreshVisibleCodes()
    }

    private func profileDidChange() {
        guard isShowingPage,
              (try? discovery.requireCurrent()) != nil else {
            refreshVisibleCodes()
            return
        }
        let profile = session.displayedUser
        let full = profile["avatarURL"].text
        let thumb = profile["avatarThumbnailURL"].text
        let paths = (profile["contentType"].text == "video/mp4" ? [thumb] : [thumb,
                                                                             full])
            .filter {
                !$0.isEmpty
            }
        let next = Brand(username: profile["username"].text,
                         avatarPaths: paths)
        guard brand != next else {
            refreshVisibleCodes()
            return
        }
        brand = next
        avatarTask?.cancel()
        let namespace = session.namespace
        profileAvatar = paths.lazy.compactMap {
            IMAvatarLoader.cachedOwnImage($0,
                                          namespace: namespace,
                                          maxPixelSize: 288)
        }.first
        renderedCodes.removeAll()
        refreshVisibleCodes()
        guard profileAvatar == nil,
              !paths.isEmpty else {
            return
        }
        avatarTask = Task { [weak self] in
            for path in paths {
                let avatar = await IMAvatarLoader.image(path,
                                                        namespace: namespace,
                                                        maxPixelSize: 288,
                                                        own: true)
                guard let self,
                      !Task.isCancelled,
                      self.brand == next,
                      (try? self.discovery.requireCurrent()) != nil else {
                    return
                }
                if let avatar {
                    self.profileAvatar = avatar
                    self.renderedCodes.removeAll()
                    self.cacheDidChange()
                    return
                }
            }
        }
    }

    private func refreshVisibleCodes() {
        let now = Date()
        let current = (try? discovery.requireCurrent()) != nil
        for kind in expanded {
            guard let section = sections[kind] else {
                continue
            }
            let value = current ? codeCache.code(for: kind) : nil
            if let value,
               let brand {
                if renderedCodes[kind]?.source !== value.image {
                    let avatar = profileAvatar ?? IMAvatarView.fallbackImage
                    renderedCodes[kind] = (value.image, Self.makeCodeArtwork(value.image,
                                                                             avatar: avatar,
                                                                             username: brand.username))
                }
            } else {
                renderedCodes[kind] = nil
            }
            let artwork = renderedCodes[kind]?.image
            if section.image.image !== artwork {
                section.image.byImage(artwork)
            }
            section.surface.byHidden(artwork == nil)
            section.remaining.byHidden(kind == .contact && value != nil)
            section.remaining.byText(remainingText(expiration: value?.expires,
                                                   now: now))
        }
    }

    static func makeCodeArtwork(
        _ code: UIImage,
        avatar: UIImage?,
        username: String
    ) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let bounds = CGRect(origin: .zero,
                            size: code.size)
        return UIGraphicsImageRenderer(size: bounds.size,
                                       format: format).image { context in
                                           let canvas = context.cgContext
                                           canvas.interpolationQuality = .none
                                           code.draw(in: bounds)
                                           // Keep the issuer's QR quiet zone, and use the H correction level for the centered artwork.
                                           let side = bounds.width * 0.28
                                           let card = CGRect(x: bounds.midX - side / 2,
                                                             y: bounds.midY - side / 2,
                                                             width: side,
                                                             height: side)
                                           UIColor.white.setFill()
                                           UIBezierPath(roundedRect: card,
                                                        cornerRadius: side * 0.10).fill()
                                           let photoSize = side * 0.56
                                           let photoRect = CGRect(x: card.midX - photoSize / 2,
                                                                  y: card.minY + side * 0.07,
                                                                  width: photoSize,
                                                                  height: photoSize)
                                           if let image = avatar?.images?.first ?? avatar,
                                              image.size.width > 0,
                                              image.size.height > 0 {
                                               canvas.saveGState()
                                               UIBezierPath(roundedRect: photoRect,
                                                            cornerRadius: photoSize * 0.16).addClip()
                                               let scale = max(photoSize / image.size.width,
                                                               photoSize / image.size.height)
                                               let width = image.size.width * scale
                                               let height = image.size.height * scale
                                               canvas.interpolationQuality = .high
                                               image.draw(in: CGRect(x: photoRect.midX - width / 2,
                                                                     y: photoRect.midY - height / 2,
                                                                     width: width,
                                                                     height: height))
                                               canvas.restoreGState()
                                           }
                                           let textRect = CGRect(x: card.minX + side * 0.06,
                                                                 y: card.minY + side * 0.68,
                                                                 width: side * 0.88,
                                                                 height: side * 0.29)
                                           drawUsername(username,
                                                        in: textRect,
                                                        fontSize: side * 0.14)
                                       }
    }

    private static func drawUsername(
        _ username: String,
        in rect: CGRect,
        fontSize: CGFloat
    ) {
        guard !username.isEmpty else {
            return
        }
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byCharWrapping
        let name = username as NSString
        let options: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
        var font = UIFont.systemFont(ofSize: fontSize,
                                     weight: .semibold)
        var attributes: [NSAttributedString.Key: Any] = [
            .paragraphStyle: paragraph, .foregroundColor: UIColor.black, .font: font,
        ]
        let measurement = CGSize(width: rect.width,
                                 height: .greatestFiniteMagnitude)
        var height = name.boundingRect(with: measurement,
                                       options: options,
                                       attributes: attributes,
                                       context: nil).height
        while height > rect.height && font.pointSize > fontSize * 0.55 {
            font = font.withSize(font.pointSize - 1)
            attributes[.font] = font
            height = name.boundingRect(with: measurement,
                                       options: options,
                                       attributes: attributes,
                                       context: nil).height
        }
        name.draw(with: rect.offsetBy(dx: 0,
                                      dy: max(0,
                                              rect.height - height) / 2),
                  options: options,
                  attributes: attributes,
                  context: nil)
    }

    private func remainingText(
        expiration: Date?,
        now: Date
    ) -> String {
        if let expiration {
            let seconds = max(0,
                              Int(ceil(expiration.timeIntervalSince(now))))
            let clock = String(format: "%d:%02d",
                               seconds / 60,
                               seconds % 60)
            return String(format: IMStrings.text("profileQRTimeRemaining"),
                          clock)
        }
        if session.demo {
            return IMStrings.text("connectionNeeded")
        }
        return IMStrings.text(codeCache.unavailable ? "profileQRUnavailable" : "profileQRPreparing")
    }

    private func updateCountdown() {
        guard isShowingPage,
              !expanded.isEmpty else {
            countdown?.stop()
            countdown = nil
            return
        }
        guard countdown == nil else {
            return
        }
        // Read the issuer's deadline on each tick so suspending the app cannot extend validity.
        let config = JobsSwiftTimerConfig(interval: 1,
                                          callbackDeliveryPolicy: .coalesceLatest)
        let tick: @MainActor () -> Void = { [weak self] in
            self?.cacheDidChange()
        }
        countdown = JobsTimer(kind: .foundation,
                              config: config) {
            Task {
                await tick()
            }
        }.start()
    }

    private func copyCode(_ kind: IMProfileQRKind) {
        guard (try? discovery.requireCurrent()) != nil,
              let value = codeCache.code(for: kind),
              renderedCodes[kind]?.source === value.image else {
            refreshVisibleCodes()
            return
        }
        UIPasteboard.general.setItems([[UTType.utf8PlainText.identifier: value.link]],
                                      options: [.expirationDate: value.expires])
        notice("profileQRCopied")
    }

    @discardableResult
    private func saveCode(_ kind: IMProfileQRKind) -> Bool {
        guard !savingCode,
              viewIfLoaded?.window != nil,
              (try? discovery.requireCurrent()) != nil,
              let value = codeCache.code(for: kind),
              let artwork = renderedCodes[kind],
              artwork.source === value.image,
              let png = artwork.image.pngData() else {
            refreshVisibleCodes()
            return false
        }
        savingCode = true
        Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.savingCode = false
            }
            let authorization = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard self.viewIfLoaded?.window != nil,
                  self.navigationController?.topViewController === self,
                  (try? self.discovery.requireCurrent()) != nil else {
                return
            }
            // The permission sheet can refresh the visible cache while the pressed code is still valid.
            guard value.expires > Date() else {
                self.refreshVisibleCodes()
                self.notice("profileQRUnavailable")
                return
            }
            guard authorization == .authorized || authorization == .limited else {
                IMUI.alert(self,
                           message: IMStrings.text("profileQRPhotoPermission"))
                return
            }
            do {
                let createPhoto: @Sendable () -> Void = {
                    PHAssetCreationRequest.forAsset().addResource(with: .photo,
                                                                  data: png,
                                                                  options: nil)
                }
                try await PHPhotoLibrary.shared().performChanges(createPhoto)
                self.notice("profileQRPhotoSaved")
            } catch {
                IMUI.alert(self,
                           message: IMStrings.text("profileQRPhotoSaveFailed"))
            }
        }
        return true
    }

    private func updateOfferPolling() {
        guard isShowingPage,
              expanded.contains(.file),
              !session.demo,
              (try? discovery.requireCurrent()) != nil else {
            offersTask?.cancel()
            offersTask = nil
            return
        }
        guard offersTask == nil else {
            return
        }
        offersTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.loadOffers()
                do {
                    try await Task.sleep(for: .seconds(3))
                } catch {
                    return
                }
            }
        }
    }

    func documentPicker(
        _ controller: UIDocumentPickerViewController,
        didPickDocumentsAt urls: [URL]
    ) {
        clearExport()
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        clearExport()
    }

    private func loadOffers() async {
        do {
            let result = try await session.action("media/profile-files",
                                                  method: "GET")
            try discovery.requireCurrent()
            guard !Task.isCancelled,
                  expanded.contains(.file) else {
                return
            }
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
        guard UUID(uuidString: id) != nil else {
            return
        }
        if offer["accepted"] == .bool(true) {
            exportOffer(offer)
            return
        }
        let dialog = UIAlertController.make(title: IMStrings.text("profileQRConfirmReceive"),
                                            message: "@" + offer["senderId"].text + " · " + offer["name"].text,
                                            style: .alert)
        dialog.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                            style: .cancel) {})
        dialog.addAction(UIAlertAction.make(IMStrings.text("profileQRReject"),
                                            style: .destructive) { [weak self] in
            self?.decideOffer(offer,
                              accepted: false)
        })
        dialog.addAction(UIAlertAction.make(IMStrings.text("profileQRAccept")) { [weak self] in
            self?.decideOffer(offer,
                              accepted: true)
        })
        present(dialog,
                animated: true)
    }

    private func decideOffer(
        _ offer: IMJSON,
        accepted: Bool
    ) {
        perform { [weak self] in
            guard let self else {
                return
            }
            try self.discovery.requireCurrent()
            _ = try await self.session.action("media/profile-files/" + offer["id"].text,
                                              method: "PUT",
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
            guard let self else {
                return
            }
            try self.discovery.requireCurrent()
            self.clearExport()
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,
                                                                                       isDirectory: true)
            try FileManager.default.createDirectory(at: folder,
                                                    withIntermediateDirectories: false,
                                                    attributes: [.protectionKey: FileProtectionType.complete])
            self.exportDirectory = folder
            do {
                let name = URL(fileURLWithPath: offer["name"].text).lastPathComponent
                let safe = name == "." || name == ".." || name == "/" || name.isEmpty ? "JobsIM File" : name
                let file = folder.appendingPathComponent(safe)
                _ = try await self.session.authorized { api, token in
                    try await api.download(offer["id"].text,
                                           to: file,
                                           token: token,
                                           collection: "media/profile-files")
                }
                try self.discovery.requireCurrent()
                self.present(UIDocumentPickerViewController.makeExporting(file,
                                                                          delegate: self),
                             animated: true)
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
        JobsToast.show(text: IMStrings.text(key),
                       in: view.window,
                       config: JobsToast.Config().byDuration(1.6)
                           .byBackgroundColor(IMUI.greenFill))
    }
}

enum IMProfileQRKind: String,
                      CaseIterable {

    case contact
    case file

    var key: String {
        return self == .contact ? "profileQRContact" : "profileQRFile"
    }

    var symbol: String {
        return self == .contact ? "person.badge.plus" : "tray.and.arrow.down"
    }
}

struct IMProfileQRPayload {

    let kind: IMProfileQRKind
    let deployment: String
    let code: String

    init?(_ value: String) {
        guard value.utf8.count <= 1000,
              let uri = URLComponents(string: value),
              uri.scheme == "jobsim",
              uri.host == "profile-code",
              uri.query == nil,
              uri.fragment == nil,
              uri.user == nil,
              uri.password == nil,
              uri.port == nil
        else {
            return nil
        }
        let parts = uri.path.split(separator: "/")
        guard parts.count == 3,
              let kind = IMProfileQRKind(rawValue: String(parts[0])),
              UUID(uuidString: String(parts[1])) != nil,
              Self.isOpaqueCode(String(parts[2]))
        else {
            return nil
        }
        self.kind = kind
        deployment = String(parts[1])
        code = String(parts[2])
    }

    static func url(
        kind: IMProfileQRKind,
        deployment: String,
        code: String
    ) -> String? {
        guard UUID(uuidString: deployment) != nil,
              isOpaqueCode(code) else {
            return nil
        }
        return "jobsim://profile-code/" + kind.rawValue + "/" + deployment + "/" + code
    }

    private static func isOpaqueCode(_ code: String) -> Bool {
        return (30...900).contains(code.utf8.count) && code.utf8.allSatisfy {
            (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 95
        }
    }
}
