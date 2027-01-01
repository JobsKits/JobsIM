//
//  IMRecoveryMaterialsVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

import UIKit
import Foundation
import LocalAuthentication
import SnapKit       // 自动布局约束
import JobsToast     // 短时提示
import JobsIMCore    // 即时通讯基础模型与协议
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMRecoveryMaterialsVC: IMBaseVC {

    private let namespace = IMSession.shared.namespace
    private let family = IMSession.shared.currentCredentialPair?.familyID
    private var materials = ""
    private var pending: Task<Void, Never>?
    private lazy var copyTap = UITapGestureRecognizer.byConfig { [weak self] (_: UITapGestureRecognizer) in
        self?.copyMaterials()
    }
    private lazy var text = UITextView.jobsMake {
        $0.byEditable(false)
            .bySelectable(false)
            .byFont(IMUI.font(.body))
            .byTextColor(IMUI.foreground)
            .byBackgroundColor(IMUI.panel)
            .byCornerRadius(12)
            .byAccessibilityIdentifier("settings.recovery.materials")
            .jobs_addGestureRetView(copyTap)
    }
    private lazy var generate = IMUI.button(IMStrings.text("settingsRecoveryGenerate"),
                                            primary: true) { [weak self] in
        self?.confirmGeneration()
    }.byAccessibilityIdentifier("settings.recovery.generate")

    override func viewDidLoad() {
        screenTitle = IMStrings.text("recoveryCodes")
        super.viewDidLoad()
        let stack = IMUI.stack(spacing: 12).byAddArrangedSubviews([text,
                                                                   generate])
        stack.byAddTo(content) { make in
            make.edges.equalToSuperview().inset(16)
        }
        generate.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(44)
        }
        onNotification(UIApplication.didEnterBackgroundNotification.rawValue,
                       queue: .main) { [weak self] _ in
            self?.hideMaterials()
        }
        updateContent()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isMovingFromParent || navigationController?.isBeingDismissed == true {
            hideMaterials()
        }
    }

    override func syncProjectionChanged() {
        if !hasCurrentOwner {
            hideMaterials()
        }
    }

    private var hasCurrentOwner: Bool {
        return !session.demo && family != nil && session.namespace == namespace
            && session.currentCredentialPair?.familyID == family
    }

    private func updateContent() {
        text.byText(materials.isEmpty ? IMStrings.text("settingsRecoveryAvailability") : materials)
        text.accessibilityHint = materials.isEmpty ? nil : IMStrings.text("settingsRecoveryCopiedHint")
        generate.byEnabled(hasCurrentOwner && pending == nil)
    }

    private func hideMaterials() {
        pending?.cancel()
        materials = ""
        updateContent()
    }

    private func copyMaterials() {
        guard hasCurrentOwner,
              !materials.isEmpty else {
            return
        }
        UIPasteboard.general.setItems([["public.utf8-plain-text": materials]],
                                      options: [
                                          .localOnly: true, .expirationDate: Date().addingTimeInterval(60),
                                      ])
        JobsToast.show(text: IMStrings.text("settingsRecoveryCopied"),
                       in: view.window,
                       config: JobsToast.Config().byDuration(1.6)
                           .byBackgroundColor(IMUI.greenFill))
    }

    private func confirmGeneration() {
        guard hasCurrentOwner,
              pending == nil else {
            return
        }
        IMUI.confirm(self,
                     title: IMStrings.text("settingsRecoveryGenerate"),
                     message: IMStrings.text("settingsRecoveryReplaceWarning")) { [weak self] in
            self?.generateMaterials()
        }
    }

    private func generateMaterials() {
        guard hasCurrentOwner,
              let pair = session.currentCredentialPair else {
            return
        }
        pending = Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.pending = nil
                self.updateContent()
            }
            do {
                let authentication = LAContext.jobsMake { _ in }
                guard authentication.canEvaluatePolicy(.deviceOwnerAuthentication,
                                                       error: nil) else {
                    IMUI.alert(self,
                               message: IMStrings.text("settingsRecoveryOwnerUnavailable"))
                    return
                }
                let verified = try await authentication.evaluatePolicy(.deviceOwnerAuthentication,
                                                                       localizedReason: IMStrings.text("settingsRecoveryVerify"))
                guard verified,
                      self.hasCurrentOwner,
                      !Task.isCancelled else {
                    return
                }
                guard let saved = try IMRememberedLoginStore.shared.restore(for: pair.profile,
                                                                            username: pair.username),
                      saved.userID == pair.userID else {
                    IMUI.alert(self,
                               message: IMStrings.text("settingsRecoveryAvailability"))
                    return
                }
                let result = try await self.session.action("auth/recovery-codes",
                                                           body: [
                                                               "password": .string(saved.password), "requestId": .string(UUID().uuidString),
                                                           ])
                guard self.hasCurrentOwner,
                      !Task.isCancelled,
                      self.viewIfLoaded?.window != nil else {
                    return
                }
                let issued = result["codes"].list.map(\.text).filter {
                    !$0.isEmpty
                }
                guard !issued.isEmpty else {
                    IMUI.alert(self,
                               message: IMStrings.text("codesUnavailable"))
                    return
                }
                self.materials = issued.joined(separator: "\n")
            } catch let error as LAError where error.code == .userCancel || error.code == .systemCancel {
                return
            } catch {
                guard self.hasCurrentOwner,
                      !Task.isCancelled,
                      self.viewIfLoaded?.window != nil else {
                    return
                }
                IMUI.alert(self,
                           message: error.localizedDescription)
            }
        }
        updateContent()
    }
}
