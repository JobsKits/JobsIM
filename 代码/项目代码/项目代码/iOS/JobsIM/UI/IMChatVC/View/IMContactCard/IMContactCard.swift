//
//  IMContactCard.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import UIKit
import SnapKit               // 自动布局约束
import GKNavigationBarSwift  // 自定义导航栏与页面转场
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展

struct IMContactCard {

    let nickname: String
    let username: String
    let sender: IMJSON

    var text: String {
        return [nickname,
                username.isEmpty ? "" : "@" + username]
            .filter {
                !$0.isEmpty
            }
            .joined(separator: "\n")
    }

    static func own(_ user: IMJSON) -> IMContactCard {
        return IMContactCard(nickname: user["displayName"].text,
                             username: user["username"].text,
                             sender: user)
    }

    static func message(
        _ item: IMJSON,
        sender: IMJSON
    ) -> IMContactCard? {
        guard item["type"].text == "text",
              !item["senderId"].text.isEmpty,
              item["senderId"] == sender["id"],
              item["deleted"] != .bool(true),
              item["contentUnavailable"] != .bool(true),
              item["forwarded"] != .bool(true) else {
            return nil
        }
        let text = item["text"].text
        let known = own(sender)
        if item["contactCard"] == .bool(true) {
            let parts = text.split(separator: "\n",
                                   omittingEmptySubsequences: false)
            if let last = parts.last,
               last.hasPrefix("@") {
                return IMContactCard(nickname: parts.dropLast().joined(separator: "\n"),
                                     username: String(last.dropFirst()),
                                     sender: sender)
            }
            return IMContactCard(nickname: text,
                                 username: "",
                                 sender: sender)
        }
        // Older clients sent only the sender's nickname and @username as a regular text message.
        guard !known.nickname.isEmpty,
              !known.username.isEmpty,
              known.text == text else {
            return nil
        }
        return known
    }
}

@MainActor
final class IMContactCardDetailVC: IMBaseVC {

    let messageID: String
    private let message: IMJSON
    private let card: IMContactCard
    private let family = IMSession.shared.currentCredentialPair?.familyID
    private let namespace = IMSession.shared.namespace
    private let identity = IMSession.shared.user["id"]
    private var request: Task<Void, Never>?
    private var expiration: Task<Void, Never>?
    private let qrRenderer = IMProfileQRCodeDisk()

    private lazy var rows = IMUI.stack(spacing: 18).byAlignment(.fill)
    private lazy var avatar = IMAvatarView.make(pointSize: 74)
    private lazy var avatarRow: UIStackView = {
        let row = IMUI.stack(spacing: 0).byAlignment(.leading)
            .byAddArrangedSubview(avatar)
            .byAccessibilityIdentifier("chat.contactCard.avatar")
            .byAccessibilityLabel(IMStrings.text("avatar"))
        row.isAccessibilityElement = true
        return row
    }()
    private lazy var scroll = UIScrollView.jobsMake { scroll in
        scroll.byAccessibilityIdentifier("chat.contactCard.details")
    }
    private lazy var closeItem = UIBarButtonItem.make(title: IMStrings.text("close"))
        .byAccessibilityIdentifier("chat.contactCard.close")
        .onTap { [weak self] _ in
            self?.dismiss(animated: true)
        }

    init(
        message: IMJSON,
        card: IMContactCard
    ) {
        self.message = message
        self.card = card
        messageID = message["id"].text
        super.init(nibName: nil,
                   bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    isolated deinit {
        request?.cancel()
        expiration?.cancel()
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("composerContactCard")
        super.viewDidLoad()
        scroll.byAddTo(content) { make in
            make.edges.equalToSuperview()
        }
        rows.byAddTo(scroll) { make in
            make.edges.equalTo(self.scroll.contentLayoutGuide).inset(UIEdgeInsets(top: 22,
                                                                                  left: 20,
                                                                                  bottom: 24,
                                                                                  right: 20))
            make.width.equalTo(self.scroll.frameLayoutGuide).offset(-40)
        }
        avatar.snp.makeConstraints {
            $0.width.height.equalTo(74)
        }
        render(card.sender.setting("username",
                                   .string(card.username))
            .setting("displayName",
                     .string(card.nickname)),
               includeDetails: false)
    }

    override func applyNavigationAppearance() {
        super.applyNavigationAppearance()
        gk_navRightBarButtonItem = closeItem
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard request == nil else {
            return
        }
        request = Task { [weak self] in
            await self?.requestDetails()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed || navigationController?.isBeingDismissed == true {
            request?.cancel()
            expiration?.cancel()
        }
    }

    override func accessibilityPerformEscape() -> Bool {
        dismiss(animated: true)
        return true
    }

    func invalidate() {
        request?.cancel()
        expiration?.cancel()
        rows.arrangedSubviews.forEach {
            $0.removeFromSuperview()
        }
        dismiss(animated: true)
    }

    private var canUpdate: Bool {
        return !Task.isCancelled && view.window != nil && !isBeingDismissed
            && session.namespace == namespace && session.currentCredentialPair?.familyID == family
            && session.user["id"] == identity
    }

    private func requestDetails() async {
        do {
            let own = card.sender["id"] == identity
            let structured = message["contactCard"] == .bool(true)
            let includeDemoDetails = message["contactCardDetails"] == .bool(true)
            var profile: IMJSON
            if structured,
               !session.demo {
                profile = try await session.action("messages/" + messageID + "/contact-card",
                                                   method: "GET")
                if let current = try? await session.fetchUserProfile(card.sender["id"].text),
                   current["id"] == card.sender["id"] {
                    profile = profile.setting("avatarURL",
                                              current["avatarURL"])
                        .setting("avatarThumbnailURL",
                                 current["avatarThumbnailURL"])
                        .setting("contentType",
                                 current["contentType"])
                }
            } else {
                profile = try await session.fetchUserProfile(card.sender["id"].text)
                if own && (!structured || includeDemoDetails) {
                    let service = IMProfileContactDetailsService()
                    let details = (try? await service.list()) ?? service.cached()
                    profile = profile.setting("emails",
                                              contactValues(.email,
                                                            in: profile,
                                                            details: details))
                        .setting("phones",
                                 contactValues(.phone,
                                               in: profile,
                                               details: details))
                    if let qr = IMProfileQRCodeCache.shared.code(for: .contact) {
                        profile = profile.setting("qrLink",
                                                  .string(qr.link))
                            .setting("qrExpires",
                                     .string(String(qr.expires.timeIntervalSince1970)))
                    }
                } else if structured {
                    profile = profile.setting("address",
                                              .null)
                }
            }
            guard canUpdate,
                  profile["id"] == card.sender["id"] else {
                return
            }
            render(profile,
                   includeDetails: true)
            await showQRCode(profile)
        } catch {
            // Preserve the basic card already shown when the details are unavailable.
        }
    }

    private func contactValues(
        _ kind: IMProfileContactKind,
        in profile: IMJSON,
        details: IMProfileContactDetails
    ) -> IMJSON {
        let binding = profile["contactBindings"][kind.rawValue]
        let verified = binding["state"].text == "bound" ? binding["value"].text : ""
        let values = [verified] + details.listed(kind).filter {
            $0 != verified
        }
        return .array(values.filter {
            !$0.isEmpty
        }.map(IMJSON.string))
    }

    private func render(
        _ profile: IMJSON,
        includeDetails: Bool
    ) {
        rows.arrangedSubviews.forEach {
            $0.removeFromSuperview()
        }
        avatar.show(profile)
        rows.addArrangedSubview(avatarRow)
        addRow("username",
               profile["username"].text.isEmpty ? "" : "@" + profile["username"].text)
        addRow("displayName",
               profile["displayName"].text)
        guard includeDetails else {
            return
        }
        let raw = profile["createdAt"].text
        if let date = IMSyncProtocol.date(raw) ?? ISO8601DateFormatter().date(from: raw) {
            addRow("profileRegisteredAt",
                   date.formatted(.dateTime.year().month().day().hour().minute()
                       .locale(Locale(identifier: IMStrings.effectiveLanguage))))
        }
        addRow("profileEmail",
               profile["emails"].list.map(\.text).filter {
                   !$0.isEmpty
               }.joined(separator: "\n"))
        addRow("profilePhone",
               profile["phones"].list.map(\.text).filter {
                   !$0.isEmpty
               }.joined(separator: "\n"))
        addRow("contactCardAddress",
               profile["address"].text)
    }

    private func addRow(
        _ key: String,
        _ value: String
    ) {
        guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        rows.addArrangedSubview(IMUI.stack(spacing: 4).byAddArrangedSubviews([IMUI.label(IMStrings.text(key),
                                                                                         style: .caption1,
                                                                                         color: IMUI.secondary),
                                                                              IMUI.label(value,
                                                                                         style: .body).byAccessibilityIdentifier("chat.contactCard." + key),]))
    }

    private func showQRCode(_ profile: IMJSON) async {
        guard let seconds = TimeInterval(profile["qrExpires"].text),
              seconds.isFinite else {
            return
        }
        let generated = IMProfileQRPayload.url(kind: .contact,
                                               deployment: session.deployment,
                                               code: profile["qrCode"].text)
        let link = generated ?? profile["qrLink"].text
        let expires = Date(timeIntervalSince1970: seconds)
        guard expires > Date(),
              !link.isEmpty,
              let bytes = await qrRenderer.render(link),
              canUpdate,
              expires > Date(),
              let image = UIImage(data: bytes) else {
            return
        }
        let code = UIImageView.jobsMake {
            $0.byImage(image)
                .byContentMode(.scaleAspectFit)
                .byAccessibilityIdentifier("chat.contactCard.qr")
        }
        code.isAccessibilityElement = true
        code.accessibilityLabel = IMStrings.text("contactCardQRCode")
        code.layer.magnificationFilter = .nearest
        let group = IMUI.stack(spacing: 6).byAlignment(.leading)
            .byAddArrangedSubviews([IMUI.label(IMStrings.text("contactCardQRCode"),
                                               style: .caption1,
                                               color: IMUI.secondary),
                                    code,])
        rows.addArrangedSubview(group)
        code.snp.makeConstraints { make in
            make.width.equalTo(224).priority(.high)
            make.width.lessThanOrEqualToSuperview()
            make.height.equalTo(code.snp.width)
        }
        expiration?.cancel()
        expiration = Task { [weak group] in
            do {
                try await Task.sleep(for: .seconds(max(0,
                                                       expires.timeIntervalSinceNow)))
                group?.removeFromSuperview()
            } catch {
                return
            }
        }
    }
}
