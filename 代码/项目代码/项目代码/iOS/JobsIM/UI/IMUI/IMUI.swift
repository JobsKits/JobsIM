//
//  IMUI.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import AudioToolbox
import SnapKit               // 自动布局约束
import JobsToast             // 短时提示
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsIMTransport       // 即时通讯请求与实例信任
import JobsSwiftSearcher     // 列表查找与搜索
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
enum IMUI {

    private static let whooshSound: SystemSoundID? = {
        guard let file = Bundle.main.url(forResource: "chat-send-whoosh",
                                         withExtension: "wav") else {
            return nil
        }
        var sound: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(file as CFURL,
                                               &sound) == kAudioServicesNoError else {
            return nil
        }
        return sound
    }()

    static func playWhoosh() {
        if UIApplication.shared.applicationState == .active,
           let sound = whooshSound {
            AudioServicesPlaySystemSound(sound)
        }
    }

    @discardableResult
    static func cellTheme(_ cell: UITableViewCell) -> UITableViewCell {
        cell.byBackgroundColor(panel)
            .byIMThemeBackground(normal: panel,
                                 selected: selection)
            .byContentView {
                $0.byBackgroundColor(JobsCor.clear)
            }
            .byTitleCor(foreground)
            .byDetailTitleCor(secondary)
            .byTitleFont(font(.body))
            .byDetailTitleFont(font(.subheadline))
    }

    static func emptyButton(
        title: String? = nil,
        subtitle: String? = nil,
        action: @escaping () -> Void
    ) -> UIButton {
        let title = title ?? IMStrings.text("empty")
        let subtitle = subtitle ?? IMStrings.text("reload")
        return UIButton.sys().byAccessibilityIdentifier("empty.state")
            .byTitle(title,
                     for: .normal)
            .bySubTitle(subtitle,
                        for: .normal)
            .byAccessibilityLabel(title + ", " + subtitle)
            .byTitleFont(font(.headline))
            .bySubTitleFont(font(.subheadline))
            .byTitleColor(foreground,
                          for: .normal)
            .bySubTitleColor(secondary,
                             for: .normal)
            .byImage(UIImage.make(named: "Logo")?
                .withRenderingMode(.alwaysOriginal),
                     for: .normal)
            .byImagePlacement(.top)
            .byTitlePadding(6)
            .byTitleAlignment(.center)
            .byNumberOfLines(0)
            .onTap { _ in
                action()
            }
    }

    static func defaultListEmptyButton(action: (() -> Void)? = nil) -> UIButton {
        let title = "暂无数据".tr
        let subtitle = "下拉刷新或点我试试".tr
        let button = UIButton.sys().byAccessibilityIdentifier("empty.state.default")
            .byTitle(title,
                     for: .normal)
            .bySubTitle(subtitle,
                        for: .normal)
            .byAccessibilityLabel(title + ", " + subtitle)
            .byTitleFont(font(.headline))
            .bySubTitleFont(font(.subheadline))
            .byTitleColor(emptyTitle,
                          for: .normal)
            .bySubTitleColor(secondary,
                             for: .normal)
            .byTintColor(emptyTitle)
            .byImage("tray".sysImg.withRenderingMode(.alwaysTemplate),
                     for: .normal)
            .byImagePlacement(.top)
            .byTitleAlignment(.center)
            .byNumberOfLines(0)
        if let action {
            button.onTap { _ in
                action()
            }
        }
        return button
    }

    static func installPullRefresh(
        on scroll: UIScrollView,
        action: @escaping () -> Void
    ) {
        scroll.byAlwaysBounceVertical(true)
            .pullDown(action) { animator in
                animator.pullToRefreshDescription = IMStrings.text("pullToRefresh")
                animator.releaseToRefreshDescription = IMStrings.text("reload")
                animator.loadingDescription = IMStrings.text("reload") + "…"
                styleRefreshAnimator(animator)
            }
    }

    static func styleRefreshAnimator(_ animator: UIView) {
        // The ES animators build the label and spinner as direct subviews.
        for view in animator.subviews {
            if let label = view as? UILabel {
                label.byTextColor(secondary)
            } else if let indicator = view as? UIActivityIndicatorView {
                indicator.color = .white
                indicator.byBackgroundColor(refreshIndicatorFill)
                    .byCornerRadius(indicator.bounds.height / 2)
            }
        }
    }

    static func label(
        _ text: String = "",
        style: UIFont.TextStyle = .body,
        color: UIColor? = nil
    ) -> UILabel {
        UILabel.jobsMake { label in
            label.byText(text)
                .byDynamicFont(baseFont(style),
                               style: style)
                .byTextColor(color ?? IMUI.foreground)
                .byNumberOfLines(0)
        }
    }

    static func font(_ style: UIFont.TextStyle) -> UIFont {
        return UIFontMetrics(forTextStyle: style).scaledFont(for: baseFont(style))
    }

    static func baseFont(_ style: UIFont.TextStyle) -> UIFont {
        let role: (size: CGFloat, weight: UIFont.Weight)
        switch style {
        /// 页面大标题采用最大一档半粗体。
        case .largeTitle:
            role = (30, .semibold)
        /// 一级标题采用 24 点半粗体。
        case .title1:
            role = (24, .semibold)
        /// 二级标题采用 21 点半粗体。
        case .title2:
            role = (21, .semibold)
        /// 三级标题采用 19 点半粗体。
        case .title3:
            role = (19, .semibold)
        /// 段落标题用半粗体突出层次。
        case .headline:
            role = (17, .semibold)
        /// 副标题使用常规字重。
        case .subheadline:
            role = (14, .regular)
        /// 脚注使用较小的常规字体。
        case .footnote:
            role = (13, .regular)
        /// 一级图注采用 12 点中等字重。
        case .caption1:
            role = (12, .medium)
        /// 二级图注采用 11 点中等字重。
        case .caption2:
            role = (11, .medium)
        /// 未单独配置的文本样式沿用正文基准。
        default:
            role = (16, .regular)
        }
        let adjustment = CGFloat(UserDefaults.standard.integer(forKey: "fontScale"))
        return JobsFont.systemFont(ofSize: role.size + adjustment,
                                   weight: role.weight)
    }

    static func styleSearch(
        _ field: UISearchTextField,
        placeholder: String
    ) {
        field.byFont(font(.body))
            .byTextColor(foreground)
            .byAttributedPlaceholder(.make(string: placeholder,
                                           attributes: [
                                               .foregroundColor: secondary, .font: font(.body)
                                           ]))
    }

    static func match(
        _ query: String,
        in text: String
    ) -> Range<String.Index>? {
        guard !query.isEmpty else {
            return nil
        }
        return text.range(of: query,
                          options: [.caseInsensitive, .diacriticInsensitive])
    }

    static func searchQuery(_ text: String?) -> String {
        return (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func searchExcerpt(
        _ text: String,
        query: String
    ) -> String {
        let normalized = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard let range = match(query,
                                in: normalized) else {
            return text
        }
        let start = normalized.index(range.lowerBound,
                                     offsetBy: -12,
                                     limitedBy: normalized.startIndex)
            ?? normalized.startIndex
        let end = normalized.index(range.upperBound,
                                   offsetBy: 44,
                                   limitedBy: normalized.endIndex)
            ?? normalized.endIndex
        return (start == normalized.startIndex ? "" : "…") + normalized[start..<end]
            + (end == normalized.endIndex ? "" : "…")
    }

    static func highlight(
        _ text: String,
        query: String
    ) -> NSAttributedString? {
        guard let first = match(query,
                                in: text) else {
            return nil
        }
        let attributed = NSMutableAttributedString(string: text)
        var remaining = first.lowerBound..<text.endIndex
        while let range = text.range(of: query,
                                     options: [.caseInsensitive, .diacriticInsensitive],
                                     range: remaining) {
            attributed.byAddAttributes([
                .foregroundColor: green, .backgroundColor: selection,
                .underlineStyle: NSUnderlineStyle.single.rawValue,
            ],
                                       range: NSRange(range,
                                                      in: text))
            remaining = range.upperBound..<text.endIndex
        }
        return attributed
    }

    static func button(
        _ title: String,
        primary: Bool = false,
        action: @escaping () -> Void
    ) -> UIButton {
        UIButton.sys().byTitle(title)
            .byTitleColor(primary ? JobsCor.white : green)
            .byTitleFont(font(.headline))
            .byBackgroundColor(primary ? greenFill : JobsCor.clear)
            .byCornerRadius(14)
            .onTap { _ in
                action()
            }
    }

    static func showSuccessToast(
        _ title: String,
        in window: UIWindow,
        identifier: String
    ) {
        let reducesMotion = UIAccessibility.isReduceMotionEnabled
        let toast = JobsToast.show(text: "",
                                   in: window,
                                   config: .init().byDuration(2.4)
                                       .byHorizontalPadding(0)
                                       .byVerticalPadding(0)
                                       .byBackgroundColor(panel),
                                   showDuration: reducesMotion ? 0 : 0.18)
        toast.byUserInteractionEnabled(false)
            .byAccessibilityIdentifier(identifier)
        let check = UIImageView.jobsMake {
            $0.byImage("checkmark.circle.fill".sysImg(pointSize: 23).withRenderingMode(.alwaysTemplate))
                .byTintColor(successCheckmark)
                .byContentMode(.scaleAspectFit)
        }
        stack(spacing: 8).byAxis(.horizontal)
            .byAlignment(.center)
            .byAddArrangedSubviews([check,
                                    label(title,
                                          style: .subheadline)])
            .byAddTo(toast) { make in
                make.edges.equalToSuperview().inset(UIEdgeInsets(top: 10,
                                                                 left: 16,
                                                                 bottom: 10,
                                                                 right: 16))
            }
        check.snp.makeConstraints { make in
            make.size.equalTo(24)
        }
        guard !reducesMotion else {
            return
        }
        check.byTransform(CGAffineTransform(scaleX: 0.35,
                                            y: 0.35))
        UIView.animate(withDuration: 0.45,
                       delay: 0.06,
                       usingSpringWithDamping: 0.62,
                       initialSpringVelocity: 0,
                       options: [.allowUserInteraction]) {
            check.byTransform(.identity)
        }
    }

    static func searchEntry(
        identifier: String,
        action: @escaping () -> Void
    ) -> UIButton {
        let title = IMStrings.text("search")
        let button = UIButton.sys().byAccessibilityLabel(title)
            .byAccessibilityIdentifier(identifier)
            .byConfiguration { configuration in
                var style = configuration
                style.background = style.background.byBackgroundColor(IMUI.searchEntryFill)
                    .byCornerRadius(16)
                    .byBackgroundInsets(NSDirectionalEdgeInsets(top: 2,
                                                                leading: 0,
                                                                bottom: 10,
                                                                trailing: 0))
                return style
            }
            .onTap { _ in
                action()
            }
        let glyph = UIImageView.jobsMake {
            $0.byImage("magnifyingglass".sysImg(pointSize: 14).withRenderingMode(.alwaysTemplate))
                .byTintColor(searchEntryForeground)
                .byContentMode(.scaleAspectFit)
        }
        let caption = label(title,
                            style: .subheadline,
                            color: searchEntryForeground).byNumberOfLines(1)
        let pair = stack(spacing: 6)
            .byAxis(.horizontal)
            .byAlignment(.center)
            .byUserInteractionEnabled(false)
            .byAddArrangedSubviews([glyph,
                                    caption])
        pair.byAddTo(button) { make in
            make.centerX.equalToSuperview()
            make.centerY.equalToSuperview().offset(-4)
            make.leading.greaterThanOrEqualToSuperview().inset(8)
            make.trailing.lessThanOrEqualToSuperview().inset(8)
        }
        return button
    }

    static func searcher(
        placeholder: String,
        identifier: String,
        onChange: @escaping (String) -> Void,
        onSubmit: @escaping (String) -> Void
    ) -> JobsSwiftSearcherView {
        let configuration = JobsSwiftSearcherConfig.defaultConfig.byPlaceholder(placeholder)
            .byInputOnly(true)
            .byShowsSearchButton(false)
            .byPersistsHistory(false)
            .byAccessibilityIdentifierPrefix(identifier)
            .bySearchTextChangedBlock(onChange)
            .bySearchSubmittedBlock(onSubmit)
        let searcher = JobsSwiftSearcherView(config: configuration)
            .byActionColor(green)
            .byBackgroundColor(JobsCor.clear)
        // The input-only searcher inherits the currently presented JobsIM window's appearance.
        searcher.overrideUserInterfaceStyle = .unspecified
        searcher.textField.byTextColor(foreground)
            .byFont(font(.body))
        searcher.textField.leftView?.byTintColor(searchEntryForeground)
        return searcher
    }

    static let searchInputHeight: CGFloat = 64
    static let searchEntryHeight: CGFloat = 44

    static func field(
        _ placeholder: String,
        secure: Bool = false
    ) -> UITextField {
        UITextField.jobsMake { field in
            field.byAttributedPlaceholder(
                .make(string: placeholder,
                      attributes: [
                          .foregroundColor: IMUI.secondary, .font: font(.body),
                      ])
            )
                .bySecureTextEntry(secure)
                .byFont(font(.body))
                .byTextColor(IMUI.foreground)
                .byBackgroundColor(panel)
                .byCornerRadius(12)
                .byAutocorrectionType(.no)
                .byAutocapitalizationType(.none)
                .byAccessibilityLabel(placeholder)
        }
    }

    static func stack(spacing: CGFloat = 12) -> UIStackView {
        UIStackView.jobsMake { stack in
            stack.byAxis(.vertical)
                .bySpacing(spacing)
        }
    }

    static func alert(
        _ controller: UIViewController,
        title: String? = nil,
        message: String
    ) {
        let alert = UIAlertController.make(title: title,
                                           message: message,
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("done"),
                                           style: .cancel) {})
        presentDialog(alert,
                      on: controller)
    }

    static func presentFailure(
        _ error: Error,
        on controller: UIViewController,
        title: String? = nil
    ) {
        alert(controller,
              title: title,
              message: failureMessage(error))
    }

    static func failureMessage(_ error: Error) -> String {
        guard let failure = error as? IMAPIError else {
            return error.localizedDescription
        }
        let connection: String?
        switch failure.transportFailure {
        /// 提示服务器证书验证失败。
        case .certificate:
            connection = IMStrings.text("requestCertificateFailure",
                                        fallback: "The server certificate could not be verified. Check the certificate in Server Connection.")
        /// 提示服务不可达，引导检查连接。
        case .unreachable:
            connection = IMStrings.text("requestUnreachable",
                                        fallback: "The server could not be reached. Check Wi-Fi and the address in Server Connection.")
        /// 提示服务器未在限定时间内响应。
        case .timeout:
            connection = IMStrings.text("requestTimeout",
                                        fallback: "The server did not reply in time. Check the connection and try again.")
        /// 提示收到的响应无法解析。
        case .invalidResponse:
            connection = IMStrings.text("requestInvalidResponse",
                                        fallback: "The server returned an unreadable response. Check that the App and server versions match.")
        /// 提示接收完整响应前连接已中断。
        case .interrupted:
            connection = IMStrings.text("requestInterrupted",
                                        fallback: "The connection ended before a complete reply arrived. Check the connection and try again.")
        /// 没有传输故障时继续按业务错误码处理。
        case nil:
            connection = nil
        }
        if failure.code == "SAVED_ACCOUNT_REFRESH_UNKNOWN" ||
            (failure.code == "REFRESH_REAUTH_REQUIRED" && connection != nil) {
            let recovery = IMStrings.text("savedAccountRefreshUnknown",
                                          fallback: "Login renewal could not be confirmed. Once connected, sign in to this account again.")
            return [connection,
                    recovery].compactMap {
                        $0
                    }.joined(separator: "\n")
        }
        if let connection {
            return connection
        }
        switch failure.code {
        /// 传输结果不明时提示连接中断。
        case "TRANSPORT_UNKNOWN":
            return IMStrings.text("requestInterrupted",
                                  fallback: "The connection ended before a complete reply arrived. Check the connection and try again.")
        /// 所选联系人不满足好友关系要求时提示重新选择。
        case "FRIENDSHIP_REQUIRED":
            return IMStrings.text("groupFriendshipRequired",
                                  fallback: "Some selected people are no longer eligible contacts. Review your selection and try again.")
        /// 提示选择足够数量的有效联系人。
        case "GROUP_SIZE_INVALID":
            return IMStrings.text("groupSelectionInvalid",
                                  fallback: "Select at least two eligible contacts.")
        /// 已有登录凭据失效时提示重新验证身份。
        case "REFRESH_REAUTH_REQUIRED", "ACCESS_EXPIRED":
            return IMStrings.text("savedAccountReauthenticationRequired")
        /// 实例身份校验失败时显示证书错误提示。
        case "TLS_IDENTITY_INVALID":
            return IMStrings.text("requestCertificateFailure")
        /// 发送条件不可用、已变化或不受支持时提示暂停发送。
        case "SEND_ADMISSION_UNAVAILABLE", "SEND_ADMISSION_CHANGED", "SEND_ADMISSION_UNSUPPORTED", "ROLE_ADMISSION_UNSUPPORTED":
            return IMStrings.text("sendAdmissionPaused")
        /// 会话只读或已退出会话时提示无法发送。
        case "CONVERSATION_READ_ONLY", "NOT_A_MEMBER":
            return IMStrings.text("readOnly")
        /// 未知服务端异常显示通用提示，本地错误保留原消息。
        default:
            return failure.isServerResponse ? IMStrings.text("error") : failure.message
        }
    }

    static func presentDialog(
        _ dialog: UIViewController,
        on controller: UIViewController
    ) {
        let present = {
            guard controller.viewIfLoaded?.window != nil else {
                return
            }
            controller.present(dialog,
                               animated: true)
        }
        if let current = controller.presentedViewController {
            if current.isBeingDismissed,
               let coordinator = current.transitionCoordinator {
                coordinator.animate(alongsideTransition: nil) { _ in
                    present()
                }
            } else {
                current.dismiss(animated: true,
                                completion: present)
            }
        } else {
            present()
        }
    }

    static func confirm(
        _ controller: UIViewController,
        title: String,
        message: String,
        action: @escaping () -> Void
    ) {
        let alert = UIAlertController.make(title: title,
                                           message: message,
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        alert.addAction(UIAlertAction.make(IMStrings.text("continue"),
                                           style: .default,
                                           handler: action))
        presentDialog(alert,
                      on: controller)
    }

    static func prompt(
        _ controller: UIViewController,
        title: String,
        value: String = "",
        secure: Bool = false,
        action: @escaping (String) -> Void
    ) {
        let alert = UIAlertController.make(title: title,
                                           message: nil,
                                           style: .alert)
        alert.addTextField { field in
            field.byText(value)
                .bySecureTextEntry(secure)
        }
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        alert.addAction(
            UIAlertAction.make(IMStrings.text("continue")) {
                action(alert.textFields?.first?.text ?? "")
            })
        presentDialog(alert,
                      on: controller)
    }
}
