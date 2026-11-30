//
//  IMContactRequestsVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import UIKit

import JobsByUIKit
import JobsIMCore
import JobsSwiftBaseDefines
import JobsSwiftDSL

import QuickLook
import SnapKit
import UniformTypeIdentifiers

@MainActor
final class IMContactRequestsVC: IMBaseVC, UITableViewDataSource, UITableViewDelegate,
    QLPreviewControllerDataSource, @preconcurrency QLPreviewControllerDelegate
{
    static func incoming(_ requests: [IMJSON], user: IMJSON, namespace: IMNamespace) -> [IMJSON] {
        guard !user["id"].text.isEmpty else {
            return []
        }
        let hidden = IMContactService.hiddenIncomingRequestIDs(namespace: namespace)
        return requests.filter { $0["recipientId"] == user["id"] && !hidden.contains($0["id"].text) }
    }

    private let namespace = IMSession.shared.namespace
    private var items: [IMJSON] = []
    private var load: Task<Void, Never>?
    private var loadGeneration = UUID()
    private var previewFile: URL?
    private var previewIdentity: ObjectIdentifier?
    private var deleting = Set<String>()
    private var openingPreview = false
    private lazy var table = UITableView.make(style: .insetGrouped).byDataSource(self).byDelegate(self)
        .byRowHeight(UITableView.automaticDimension)
        .byBackgroundColor(IMUI.background)
    override func viewDidLoad() {
        screenTitle = IMStrings.text("requests")
        super.viewDidLoad()
        table.byAddTo(content) {
            make in make.edges.equalToSuperview()
        }
        table.byEmptyButtonProvider { [weak self] in
            IMUI.emptyButton {
                self?.table.pullDownStart()
            }
        }
        IMUI.installPullRefresh(on: table) { [weak self] in
            self?.reload()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    private func reload() {
        load?.cancel()
        let generation = UUID()
        loadGeneration = generation
        load = Task { [weak self] in
            guard let self else {
                return
            }
            defer {
                if self.loadGeneration == generation {
                    self.table.pullDownStop()
                }
            }
            guard self.session.namespace == self.namespace else {
                return
            }
            let response = self.session.demo ? nil : try? await self.session.action("contacts", method: "GET")
            guard !Task.isCancelled, self.loadGeneration == generation, self.session.namespace == self.namespace else {
                return
            }
            let saved = (try? self.session.store.list("contact-requests", namespace: self.namespace)) ?? []
            self.items = Self.incoming(response?["requests"].list ?? saved, user: self.session.user,
                                       namespace: self.namespace)
            self.table.reloadData()
            self.table.byReloadEmptyViewAuto()
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return items.count
    }

    override func syncProjectionChanged() {
        if deleting.isEmpty {
            reload()
        }
    }

    private func requesterTitle(_ item: IMJSON) -> String {
        let username = item.firstText("requesterName")
        if !username.isEmpty {
            return username
        }
        let nested = item["requester"]["username"].text
        return nested.isEmpty ? IMStrings.text("contactApplicantUnavailable") : nested
    }

    private func detail(_ item: IMJSON) -> String {
        let state = item["state"].text == "accepted" ? "acceptedContact" : item["state"].text
        let date = IMSyncProtocol.date(item["createdAt"].text)?
            .formatted(.dateTime.year().month().day().hour().minute().locale(Locale(identifier: IMStrings.effectiveLanguage)))
        let summary = [date, IMStrings.text(state)].compactMap { $0 }.joined(separator: " · ")
        let text = item["verificationText"].text
        let names = IMContactService.verificationAttachments(in: item).map { $0["name"].text }
        return ([summary, text] + names).filter { !$0.isEmpty }.joined(separator: "\n")
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let item = items[indexPath.row]
        var configuration = UIListContentConfiguration.subtitleCell()
        configuration.text = requesterTitle(item)
        configuration.textProperties.color = IMUI.foreground
        configuration.textProperties.font = IMUI.font(.headline)
        configuration.secondaryText = detail(item)
        configuration.secondaryTextProperties.color = IMUI.secondary
        configuration.secondaryTextProperties.font = IMUI.font(.subheadline)
        configuration.secondaryTextProperties.numberOfLines = 0
        let cell = UITableViewCell.make()
            .byIMThemeBackground(normal: IMUI.panel, selected: IMUI.selection)
            .byAccessibilityIdentifier("contact-request-" + item["id"].text)
        cell.contentConfiguration = configuration
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = items[indexPath.row]
        let canResolve = item["state"].text == "pending"
        let attachments = IMContactService.verificationAttachments(in: item).filter {
            UUID(uuidString: $0["id"].text) != nil
        }
        guard session.namespace == namespace, canResolve || !attachments.isEmpty else {
            return
        }
        let sheet = UIAlertController.make(title: requesterTitle(item), message: nil, style: .actionSheet)
        for (index, attachment) in attachments.enumerated() {
            let preview = IMStrings.text("contactVerificationPreview")
            let title = attachments.count == 1 ? preview : "\(index + 1) · " + attachment["name"].text
            sheet.addAction(UIAlertAction.make(title) { [weak self] in
                self?.previewAttachment(attachment)
            })
        }
        if canResolve {
            for action in ["accept", "reject"] {
                sheet.addAction(
                    UIAlertAction.make(
                        IMStrings.text(action), style: action == "reject" ? .destructive : .default
                    ) { [weak self] in
                        self?.perform {
                            guard let self, self.session.namespace == self.namespace else { return }
                            _ = try await self.session.action(
                                "contacts/requests/" + item["id"].text + "/" + action)
                            self.reload()
                        }
                    })
            }
        }
        sheet.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        sheet.popoverPresentationController?.sourceView = tableView.cellForRow(at: indexPath)
        present(sheet, animated: true)
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
        -> UISwipeActionsConfiguration?
    {
        guard session.namespace == namespace, items.indices.contains(indexPath.row) else {
            return nil
        }
        let id = items[indexPath.row]["id"].text
        guard UUID(uuidString: id) != nil, !deleting.contains(id) else {
            return nil
        }
        let action = UIContextualAction.makeContactRemoval { [weak self] completion in
            guard let self, self.session.namespace == self.namespace, self.deleting.insert(id).inserted else {
                completion(false)
                return
            }
            Task {
                defer {
                    self.deleting.remove(id)
                }
                do {
                    try await IMContactService().deleteIncomingRequest(id)
                    guard self.session.namespace == self.namespace else {
                        completion(false)
                        return
                    }
                    self.load?.cancel()
                    self.items.removeAll { $0["id"].text == id }
                    completion(true)
                    self.table.reloadData()
                    self.table.byReloadEmptyViewAuto()
                } catch {
                    completion(false)
                    if self.session.namespace == self.namespace, self.view.window != nil {
                        IMUI.alert(self, message: error.localizedDescription)
                    }
                }
            }
        }
        return UISwipeActionsConfiguration.makeContactActions([action])
    }

    private func previewAttachment(_ attachment: IMJSON) {
        let id = attachment["id"].text
        let mime = attachment["contentType"].text
        let fallbackExtension = mime.hasPrefix("video/") ? "mp4" : "jpg"
        let suffix = UTType(mimeType: mime)?.preferredFilenameExtension ?? fallbackExtension
        guard !openingPreview, UUID(uuidString: id) != nil else {
            return
        }
        openingPreview = true
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.openingPreview = false
            }
            guard self.session.namespace == self.namespace else {
                return
            }
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(suffix)
            do {
                _ = try await self.session.authorized { api, token in
                    return try await api.download(id, to: file, token: token, collection: "media/contact-verification")
                }
                guard self.session.namespace == self.namespace, self.view.window != nil,
                    self.navigationController?.topViewController === self
                else {
                    try? FileManager.default.removeItem(at: file)
                    return
                }
                try FileManager.default.setAttributes(
                    [.posixPermissions: 0o600, .protectionKey: FileProtectionType.complete],
                    ofItemAtPath: file.path)
                self.clearPreview()
                self.previewFile = file
                let preview = QLPreviewController.make(dataSource: self)
                preview.delegate = self
                self.previewIdentity = ObjectIdentifier(preview)
                self.present(preview, animated: true)
            } catch {
                try? FileManager.default.removeItem(at: file)
                throw error
            }
        }
    }

    private func clearPreview() {
        if let previewFile {
            try? FileManager.default.removeItem(at: previewFile)
        }
        previewFile = nil
        previewIdentity = nil
    }

    func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
        return previewFile == nil ? 0 : 1
    }

    func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
        return previewFile! as NSURL
    }

    func previewControllerDidDismiss(_ controller: QLPreviewController) {
        guard previewIdentity == ObjectIdentifier(controller) else {
            return
        }
        clearPreview()
    }
}
