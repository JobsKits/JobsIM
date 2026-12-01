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

import SnapKit

@MainActor
final class IMContactRequestsVC: IMBaseVC, UITableViewDataSource, UITableViewDelegate {
    enum Scope: String {
        case pending
        case recentlyAdded = "accepted"
    }

    private enum ThumbnailLane: CaseIterable {
        case images
        case posters
        case legacyVideos
    }

    static func incoming(_ requests: [IMJSON], user: IMJSON, namespace: IMNamespace, scope: Scope) -> [IMJSON] {
        guard !user["id"].text.isEmpty else {
            return []
        }
        let hidden = IMContactService.hiddenIncomingRequestIDs(namespace: namespace)
        return requests.filter {
            $0["recipientId"] == user["id"] && $0["state"].text == scope.rawValue && !hidden.contains($0["id"].text)
        }
    }

    private let namespace = IMSession.shared.namespace
    private let scope: Scope
    private var items: [IMJSON] = []
    private var expandedRequests = Set<String>()
    private var hasShownFirstRequest = false
    private var load: Task<Void, Never>?
    private var loadGeneration = UUID()
    private var deleting = Set<String>()
    private var resolving = Set<String>()
    private var thumbnailTasks: [ThumbnailLane: Task<Void, Never>] = [:]
    private var thumbnailGeneration = UUID()
    private var failedThumbnails = Set<String>()
    private var missingPosters = Set<String>()
    private lazy var thumbnails: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 24
        return cache
    }()
    private lazy var table = UITableView.make(style: .insetGrouped).byDataSource(self).byDelegate(self)
        .byRowHeight(UITableView.automaticDimension)
        .byBackgroundColor(IMUI.background)
        .bySectionHeaderTopPadding(0)
        .byEstimatedSectionHeaderHeight(0)
        .byEstimatedSectionFooterHeight(0)
        .bySeparatorStyle(.none)

    init(scope: Scope = .pending) {
        self.scope = scope
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override var preferredBackTitle: String? {
        return scope == .recentlyAdded ? IMStrings.text("requests") : nil
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text(scope == .pending ? "requests" : "contactRequestRecentlyAdded")
        if scope == .pending {
            rightActions = [IMUI.button("") { [weak self] in
                self?.byIMPush(IMContactRequestsVC(scope: .recentlyAdded))
            }.byImage("clock.arrow.circlepath".sysImg(pointSize: 19, weight: .medium))
                .byAccessibilityLabel(IMStrings.text("contactRequestRecentlyAdded"))
                .byAccessibilityIdentifier("contact-requests.recentlyAdded")]
        }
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
            self?.failedThumbnails.removeAll()
            self?.missingPosters.removeAll()
            self?.reload()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        loadVisibleThumbnails()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        clearThumbnails()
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
            let refreshed = Self.incoming(response?["requests"].list ?? saved, user: self.session.user,
                                          namespace: self.namespace, scope: self.scope)
            self.updateItems(refreshed)
            self.table.byReloadEmptyViewAuto()
            self.loadVisibleThumbnails()
        }
    }

    private func updateItems(_ requests: [IMJSON]) {
        guard items != requests else {
            return
        }
        expandedRequests.formIntersection(requests.map { $0["id"].text })
        if !hasShownFirstRequest, let first = requests.first {
            hasShownFirstRequest = true
            expandedRequests.insert(first["id"].text)
        }
        clearThumbnails()
        items = requests
        table.reloadData()
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        return items.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return 1
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return section == 0 ? 22 : 12
    }

    func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        return .leastNonzeroMagnitude
    }

    override func syncProjectionChanged() {
        if deleting.isEmpty, resolving.isEmpty {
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

    private func statusSummary(_ item: IMJSON) -> String {
        let state = item["state"].text == "accepted" ? "acceptedContact" : item["state"].text
        let date = IMSyncProtocol.date(item["createdAt"].text)?
            .formatted(.dateTime.year().month().day().hour().minute().locale(Locale(identifier: IMStrings.effectiveLanguage)))
        return [date, IMStrings.text(state)].compactMap { $0 }.joined(separator: " · ")
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let item = items[indexPath.section]
        let id = item["id"].text
        let cell = tableView.byDequeueReusableCell(withType: IMIncomingContactRequestCell.self, for: indexPath)
        let decide: ((Bool) -> Void)?
        if scope == .pending {
            decide = { [weak self] accept in self?.confirmDecision(for: id, accept: accept) }
        } else {
            decide = nil
        }
        cell.configure(id: id, title: requesterTitle(item),
                       summary: statusSummary(item), message: item["verificationText"].text,
                       expanded: expandedRequests.contains(id),
                       media: IMIncomingContactRequestMedia.attachments(in: item),
                       thumbnail: { thumbnails.object(forKey: $0 as NSString) },
                       toggle: { [weak self] in self?.toggleRequest(id) }, decide: decide) { [weak self] index in
            self?.openGallery(requestID: id, at: index)
        }
        cell.setDecisionEnabled(!resolving.contains(id))
        return cell
    }

    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        loadVisibleThumbnails()
    }

    private func toggleRequest(_ id: String) {
        guard let section = items.firstIndex(where: { $0["id"].text == id }) else {
            return
        }
        if !expandedRequests.insert(id).inserted {
            expandedRequests.remove(id)
        }
        table.reloadSections(IndexSet(integer: section), with: UIAccessibility.isReduceMotionEnabled ? .none : .automatic)
        loadVisibleThumbnails()
    }

    private func confirmDecision(for id: String, accept: Bool) {
        guard scope == .pending, session.namespace == namespace, presentedViewController == nil,
              !resolving.contains(id), !deleting.contains(id),
              let item = items.first(where: { $0["id"].text == id }) else {
            return
        }
        let title = IMStrings.text(accept ? "accept" : "reject")
        let alert = UIAlertController.make(title: title, message: requesterTitle(item), style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"), style: .cancel) {})
        alert.addAction(UIAlertAction.make(title, style: accept ? .default : .destructive) { [weak self] in
            self?.resolveRequest(id, accept: accept)
        })
        present(alert, animated: true)
    }

    private func resolveRequest(_ id: String, accept: Bool) {
        guard session.namespace == namespace, !deleting.contains(id),
              let item = items.first(where: { $0["id"].text == id }), resolving.insert(id).inserted else {
            return
        }
        let family = session.currentCredentialPair?.familyID
        let decision = accept ? "accept" : "reject"
        let state = accept ? "accepted" : "rejected"
        updateDecisionButtons(for: id)
        perform { [weak self] in
            guard let self else {
                return
            }
            defer {
                self.resolving.remove(id)
                self.updateDecisionButtons(for: id)
            }
            if !self.session.demo {
                let response = try await self.session.action("contacts/requests/" + id + "/" + decision, synchronizationFamily: family)
                guard self.session.namespace == self.namespace, self.session.currentCredentialPair?.familyID == family else {
                    return
                }
                guard response["state"].text == state else {
                    throw IMSession.SessionError.invalidInstance
                }
            }
            try? self.session.store.save([item.setting("state", .string(state))], collection: "contact-requests", namespace: self.namespace)
            self.updateItems(self.items.filter { $0["id"].text != id })
            self.reload()
        }
    }

    private func updateDecisionButtons(for id: String) {
        guard let section = items.firstIndex(where: { $0["id"].text == id }),
              let cell = table.cellForRow(at: IndexPath(row: 0, section: section)) as? IMIncomingContactRequestCell else {
            return
        }
        cell.setDecisionEnabled(!resolving.contains(id))
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
        -> UISwipeActionsConfiguration?
    {
        guard session.namespace == namespace, items.indices.contains(indexPath.section) else {
            return nil
        }
        let id = items[indexPath.section]["id"].text
        guard UUID(uuidString: id) != nil, !deleting.contains(id), !resolving.contains(id) else {
            return nil
        }
        let action = UIContextualAction.makeContactRemoval { [weak self] completion in
            guard let self, self.session.namespace == self.namespace, !self.resolving.contains(id),
                  self.deleting.insert(id).inserted else {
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
                    self.updateItems(self.items.filter { $0["id"].text != id })
                    completion(true)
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

    private func openGallery(requestID: String, at index: Int) {
        guard view.window != nil, navigationController?.topViewController === self,
              let family = session.currentCredentialPair?.familyID,
              session.ownsSynchronization(namespace: namespace, family: family),
              !deleting.contains(requestID),
              let request = items.first(where: { $0["id"].text == requestID }) else {
            return
        }
        let attachments = IMIncomingContactRequestMedia.attachments(in: request)
        guard attachments.indices.contains(index) else {
            return
        }
        let pages = attachments.map {
            let image = thumbnails.object(forKey: $0.id as NSString)
            return IMLocalMediaGalleryVC.Item(id: $0.id, url: nil, thumbnail: image, isVideo: $0.isVideo, isGIF: $0.isGIF)
        }
        let preview = IMLocalMediaGalleryVC(items: pages, page: index, accessibilityPrefix: "contact-request.preview",
                                         resolveTemporaryFile: { [session, namespace] id in
            guard let attachment = attachments.first(where: { $0.id == id }) else {
                throw IMSession.SessionError.invalidInstance
            }
            return try await attachment.download(in: session, namespace: namespace, family: family)
        }, resolvePoster: { [session] id in
            return await IMContactVerificationPoster.load(objectID: id, in: session, family: family)
        })
        byIMPush(preview)
    }

    private var visibleRequestCells: [IMIncomingContactRequestCell] {
        return table.visibleCells.compactMap { $0 as? IMIncomingContactRequestCell }
    }

    private func loadVisibleThumbnails() {
        guard view.window != nil, navigationController?.topViewController === self,
              let family = session.currentCredentialPair?.familyID,
              session.ownsSynchronization(namespace: namespace, family: family) else {
            return
        }
        for lane in ThumbnailLane.allCases where thumbnailTasks[lane] == nil && nextThumbnail(in: lane) != nil {
            startThumbnails(in: lane, family: family)
        }
    }

    private func nextThumbnail(in lane: ThumbnailLane) -> IMIncomingContactRequestMedia? {
        return visibleRequestCells.flatMap(\.missingThumbnails).first { attachment in
            guard !failedThumbnails.contains(attachment.id) else {
                return false
            }
            switch lane {
            case .images:
                return !attachment.isVideo
            case .posters:
                return attachment.isVideo && !missingPosters.contains(attachment.id)
            case .legacyVideos:
                return attachment.isVideo && missingPosters.contains(attachment.id)
            }
        }
    }

    private func startThumbnails(in lane: ThumbnailLane, family: String) {
        let generation = thumbnailGeneration
        thumbnailTasks[lane] = Task(priority: lane == .legacyVideos ? .utility : .userInitiated) { [weak self] in
            defer {
                if self?.thumbnailGeneration == generation {
                    self?.thumbnailTasks[lane] = nil
                }
            }
            while !Task.isCancelled, let self, self.thumbnailGeneration == generation,
                  self.session.ownsSynchronization(namespace: self.namespace, family: family),
                  let attachment = self.nextThumbnail(in: lane) {
                let downloaded: UIImage?
                if lane == .posters {
                    downloaded = await IMContactVerificationPoster.load(objectID: attachment.id, in: self.session, family: family)
                } else {
                    downloaded = await self.loadThumbnail(for: attachment, family: family)
                }
                guard !Task.isCancelled, self.thumbnailGeneration == generation,
                      self.session.ownsSynchronization(namespace: self.namespace, family: family) else {
                    return
                }
                guard let thumbnail = downloaded else {
                    if lane == .posters {
                        self.missingPosters.insert(attachment.id)
                        self.loadVisibleThumbnails()
                    } else {
                        self.failedThumbnails.insert(attachment.id)
                    }
                    continue
                }
                self.thumbnails.setObject(thumbnail, forKey: attachment.id as NSString)
                for cell in self.visibleRequestCells {
                    cell.setThumbnail(thumbnail, for: attachment)
                }
            }
        }
    }

    private func loadThumbnail(for attachment: IMIncomingContactRequestMedia, family: String) async -> UIImage? {
        guard let file = try? await attachment.download(in: session, namespace: namespace, family: family) else {
            return nil
        }
        defer {
            try? FileManager.default.removeItem(at: file)
        }
        return await attachment.thumbnail(at: file)
    }

    private func clearThumbnails() {
        thumbnailGeneration = UUID()
        thumbnailTasks.values.forEach { $0.cancel() }
        thumbnailTasks.removeAll()
        failedThumbnails.removeAll()
        missingPosters.removeAll()
        thumbnails.removeAllObjects()
        for cell in visibleRequestCells {
            for attachment in cell.media {
                cell.setThumbnail(nil, for: attachment)
            }
        }
    }
}
