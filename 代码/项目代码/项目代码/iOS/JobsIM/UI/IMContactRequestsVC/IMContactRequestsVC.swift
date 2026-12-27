//
//  IMContactRequestsVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import UIKit
import SnapKit               // 自动布局约束
import JobsIMCore            // 即时通讯基础模型与协议
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展
import JobsMediaGrid         // 媒体网格与预览
import JobsSwiftBaseDefines  // 基础常量与系统工具

@MainActor
final class IMContactRequestsVC: IMBaseVC,
                                 UITableViewDataSource,
                                 UITableViewDelegate {

    enum Scope: String {

        case pending
        case recentlyAdded = "accepted"
    }

    private enum ThumbnailLane: CaseIterable {

        case images
        case posters
        case legacyVideos
    }

    static func incoming(
        _ requests: [IMJSON],
        user: IMJSON,
        namespace: IMNamespace,
        scope: Scope
    ) -> [IMJSON] {
        guard !user["id"].text.isEmpty else {
            return []
        }
        let hidden = IMContactService.hiddenIncomingRequestIDs(namespace: namespace)
        return requests.filter {
            $0["recipientId"] == user["id"] && $0["state"].text == scope.rawValue && !hidden.contains($0["id"].text)
        }
    }

    static func pendingRequesterCount(
        _ requests: [IMJSON],
        user: IMJSON,
        namespace: IMNamespace
    ) -> Int {
        let pending = incoming(requests,
                               user: user,
                               namespace: namespace,
                               scope: .pending)
        return Set(pending.map {
            $0["requesterId"].text.lowercased()
        }.filter {
            !$0.isEmpty
        }).count
    }

    private let namespace = IMSession.shared.namespace
    private let family = IMSession.shared.currentCredentialPair?.familyID
    private let scope: Scope
    private var items: [IMJSON] = []
    private var expandedRequests = Set<String>()
    private var hasShownFirstRequest = false
    private lazy var refresh = IMContactsRefresh(isCurrent: { [weak self] in
        guard let self else {
            return false
        }
        return session.namespace == namespace && session.currentCredentialPair?.familyID == family
    },
                                                 load: { [weak self] _ in
                                                     await self?.session.contactRequestsSnapshot() ?? []
                                                 },
                                                 apply: { [weak self] rows in
                                                     guard let self else {
                                                         return
                                                     }
                                                     updateItems(Self.incoming(rows,
                                                                               user: session.user,
                                                                               namespace: namespace,
                                                                               scope: scope))
                                                     table.byReloadEmptyViewAuto()
                                                     loadVisibleThumbnails()
                                                 },
                                                 didFinish: { [weak self] in
                                                     self?.table.pullDownStop()
                                                 })
    private var deleting = Set<String>()
    private var resolving = Set<String>()
    private var thumbnailTasks: [ThumbnailLane: Task<Void, Never>] = [:]
    private var thumbnailGeneration = UUID()
    private var mediaPreviewVisible = false
    private var failedThumbnails = Set<String>()
    private var missingPosters = Set<String>()
    private lazy var thumbnails: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 24
        return cache
    }()
    private lazy var table = UITableView.make(style: .insetGrouped)
        .byDataSource(self)
        .byDelegate(self)
        .byRowHeight(UITableView.automaticDimension)
        .byBackgroundColor(IMUI.background)
        .bySectionHeaderTopPadding(0)
        .byEstimatedSectionHeaderHeight(0)
        .byEstimatedSectionFooterHeight(0)
        .bySeparatorStyle(.none)

    init(scope: Scope = .pending) {
        self.scope = scope
        super.init(nibName: nil,
                   bundle: nil)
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
            }.byImage("clock.arrow.circlepath".sysImg(pointSize: 19,
                                                      weight: .medium))
                .byAccessibilityLabel(IMStrings.text("contactRequestRecentlyAdded"))
                .byAccessibilityIdentifier("contact-requests.recentlyAdded")]
        }
        super.viewDidLoad()
        table.byAddTo(content) { make in
            make.edges.equalToSuperview()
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
        refresh.cancel()
        clearThumbnails()
    }

    private func reload() {
        refresh.reload()
    }

    private func updateItems(_ requests: [IMJSON]) {
        guard items != requests else {
            return
        }
        expandedRequests.formIntersection(requests.map {
            $0["id"].text
        })
        if !hasShownFirstRequest,
           let first = requests.first {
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

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return 1
    }

    func tableView(
        _ tableView: UITableView,
        heightForHeaderInSection section: Int
    ) -> CGFloat {
        return section == 0 ? 22 : 12
    }

    func tableView(
        _ tableView: UITableView,
        heightForFooterInSection section: Int
    ) -> CGFloat {
        return .leastNonzeroMagnitude
    }

    override func syncProjectionChanged() {
        if deleting.isEmpty,
           resolving.isEmpty {
            refresh.projectionChanged()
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
        return [date,
                IMStrings.text(state)].compactMap {
                    $0
                }.joined(separator: " · ")
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let item = items[indexPath.section]
        let id = item["id"].text
        let cell = tableView.byDequeueReusableCell(withType: IMIncomingContactRequestCell.self,
                                                   for: indexPath)
        let decide: ((Bool) -> Void)?
        if scope == .pending {
            decide = { [weak self] accept in
                self?.confirmDecision(for: id,
                                      accept: accept)
            }
        } else {
            decide = nil
        }
        let media = IMIncomingContactRequestMedia.attachments(in: item)
        let family = session.currentCredentialPair?.familyID
        cell.configure(id: id,
                       title: requesterTitle(item),
                       summary: statusSummary(item),
                       message: item["verificationText"].text,
                       expanded: expandedRequests.contains(id),
                       media: media,
                       thumbnail: {
                           thumbnails.object(forKey: $0 as NSString)
                       },
                       presenter: self,
                       canPreview: { [weak self] in
                           self?.canPreview(requestID: id,
                                            family: family) ?? false
                       },
                       load: { [weak self] item in
                           guard let self,
                                 let family,
                                 canAccess(requestID: id,
                                           family: family),
                                 let attachment = media.first(where: {
                                     $0.id == item.id.uuidString.lowercased()
                                 }) else {
                               throw IMSession.SessionError.noInstance
                           }
                           let file = try await attachment.download(in: session,
                                                                    namespace: namespace,
                                                                    family: family)
                           let ready = try await IMContactRequestGridMedia.resolve(item,
                                                                                   at: file,
                                                                                   deletingWhenFinished: true)
                           guard canAccess(requestID: id,
                                           family: family) else {
                               throw IMSession.SessionError.noInstance
                           }
                           return ready
                       },
                       onPreviewVisibilityChange: { [weak self] isVisible in
                           self?.previewVisibilityChanged(isVisible)
                       },
                       toggle: { [weak self] in
                           self?.toggleRequest(id)
                       },
                       decide: decide)
        cell.setDecisionEnabled(!resolving.contains(id))
        return cell
    }

    func tableView(
        _ tableView: UITableView,
        willDisplay cell: UITableViewCell,
        forRowAt indexPath: IndexPath
    ) {
        loadVisibleThumbnails()
    }

    private func toggleRequest(_ id: String) {
        guard let section = items.firstIndex(where: {
            $0["id"].text == id
        }) else {
            return
        }
        if !expandedRequests.insert(id).inserted {
            expandedRequests.remove(id)
        }
        table.reloadSections(IndexSet(integer: section),
                             with: UIAccessibility.isReduceMotionEnabled ? .none : .automatic)
        loadVisibleThumbnails()
    }

    private func confirmDecision(
        for id: String,
        accept: Bool
    ) {
        guard scope == .pending,
              session.namespace == namespace,
              session.currentCredentialPair?.familyID == family,
              presentedViewController == nil,
              !resolving.contains(id),
              !deleting.contains(id),
              let item = items.first(where: {
                  $0["id"].text == id
              }) else {
            return
        }
        let title = IMStrings.text(accept ? "accept" : "reject")
        let alert = UIAlertController.make(title: title,
                                           message: requesterTitle(item),
                                           style: .alert)
        alert.addAction(UIAlertAction.make(IMStrings.text("cancel"),
                                           style: .cancel) {})
        alert.addAction(UIAlertAction.make(title,
                                           style: accept ? .default : .destructive) { [weak self] in
            self?.resolveRequest(id,
                                 accept: accept)
        })
        present(alert,
                animated: true)
    }

    func resolveRequest(
        _ id: String,
        accept: Bool
    ) {
        guard session.namespace == namespace,
              session.currentCredentialPair?.familyID == family,
              !deleting.contains(id),
              let item = items.first(where: {
                  $0["id"].text == id
              }),
              resolving.insert(id).inserted else {
            return
        }
        let family = self.family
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
            guard self.session.namespace == self.namespace,
                  self.session.currentCredentialPair?.familyID == family else {
                return
            }
            if !self.session.demo {
                let response = try await self.session.action("contacts/requests/" + id + "/" + decision,
                                                             synchronizationFamily: family)
                guard self.session.namespace == self.namespace,
                      self.session.currentCredentialPair?.familyID == family else {
                    return
                }
                guard response["state"].text == state else {
                    throw IMSession.SessionError.invalidInstance
                }
            }
            try? self.session.store.save([item.setting("state",
                                                       .string(state))],
                                         collection: "contact-requests",
                                         namespace: self.namespace)
            self.session.updateContactRequestState(item,
                                                   state: state,
                                                   namespace: self.namespace,
                                                   family: family)
            self.updateItems(Self.incoming(self.session.cachedContactRequests(namespace: self.namespace),
                                           user: self.session.user,
                                           namespace: self.namespace,
                                           scope: self.scope))
            self.finishPendingDecision()
        }
    }

    private func finishPendingDecision() {
        (tabBarController as? IMRootVC)?.refreshMessageBadge()
        guard scope == .pending,
              items.isEmpty,
              let navigation = navigationController,
              navigation.topViewController === self,
              let contacts = navigation.viewControllers.last(where: {
                  $0 is IMContactsVC
              }) else {
            reload()
            return
        }
        navigation.popToViewController(contacts,
                                       animated: true)
    }

    private func updateDecisionButtons(for id: String) {
        guard let section = items.firstIndex(where: {
            $0["id"].text == id
        }),
              let cell = table.cellForRow(at: IndexPath(row: 0,
                                                        section: section)) as? IMIncomingContactRequestCell else {
            return
        }
        cell.setDecisionEnabled(!resolving.contains(id))
    }

    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    )
        -> UISwipeActionsConfiguration? {
        guard session.namespace == namespace,
              items.indices.contains(indexPath.section) else {
            return nil
        }
        let id = items[indexPath.section]["id"].text
        guard UUID(uuidString: id) != nil,
              !deleting.contains(id),
              !resolving.contains(id) else {
            return nil
        }
        let action = UIContextualAction.makeContactRemoval { [weak self] completion in
            guard let self,
                  self.session.namespace == self.namespace,
                  !self.resolving.contains(id),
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
                    self.refresh.cancel()
                    self.updateItems(self.items.filter {
                        $0["id"].text != id
                    })
                    completion(true)
                    self.table.byReloadEmptyViewAuto()
                    self.finishPendingDecision()
                } catch {
                    completion(false)
                    if self.session.namespace == self.namespace,
                       self.view.window != nil {
                        IMUI.alert(self,
                                   message: error.localizedDescription)
                    }
                }
            }
        }
        return UISwipeActionsConfiguration.makeContactActions([action])
    }

    private func canPreview(
        requestID: String,
        family: String?
    ) -> Bool {
        guard let family,
              viewIfLoaded?.window != nil,
              navigationController?.topViewController === self else {
            return false
        }
        return canAccess(requestID: requestID,
                         family: family)
    }

    private func canAccess(
        requestID: String,
        family: String
    ) -> Bool {
        return session.ownsSynchronization(namespace: namespace,
                                           family: family)
            && !deleting.contains(requestID) && items.contains(where: {
                $0["id"].text == requestID
            })
    }

    private var visibleRequestCells: [IMIncomingContactRequestCell] {
        return table.visibleCells.compactMap {
            $0 as? IMIncomingContactRequestCell
        }
    }

    private func previewVisibilityChanged(_ isVisible: Bool) {
        mediaPreviewVisible = isVisible
        if isVisible {
            cancelThumbnailTasks()
        } else {
            loadVisibleThumbnails()
        }
    }

    private func loadVisibleThumbnails() {
        guard !mediaPreviewVisible,
              view.window != nil,
              navigationController?.topViewController === self,
              let family = session.currentCredentialPair?.familyID,
              session.ownsSynchronization(namespace: namespace,
                                          family: family) else {
            return
        }
        for lane in ThumbnailLane.allCases where thumbnailTasks[lane] == nil && nextThumbnail(in: lane) != nil {
            startThumbnails(in: lane,
                            family: family)
        }
    }

    private func nextThumbnail(in lane: ThumbnailLane) -> IMIncomingContactRequestMedia? {
        return visibleRequestCells.flatMap(\.missingThumbnails).first { attachment in
            guard !failedThumbnails.contains(attachment.id) else {
                return false
            }
            switch lane {
            /// 图片分组排除视频附件。
            case .images:
                return !attachment.isVideo
            /// 封面分组仅保留有封面的视频。
            case .posters:
                return attachment.isVideo && !missingPosters.contains(attachment.id)
            /// 将缺少封面的视频放入旧版视频分组。
            case .legacyVideos:
                return attachment.isVideo && missingPosters.contains(attachment.id)
            }
        }
    }

    private func startThumbnails(
        in lane: ThumbnailLane,
        family: String
    ) {
        let generation = thumbnailGeneration
        thumbnailTasks[lane] = Task(priority: lane == .legacyVideos ? .utility : .userInitiated) { [weak self] in
            defer {
                if self?.thumbnailGeneration == generation {
                    self?.thumbnailTasks[lane] = nil
                }
            }
            while !Task.isCancelled,
                  let self,
                  self.thumbnailGeneration == generation,
                  self.session.ownsSynchronization(namespace: self.namespace,
                                                   family: family),
                  let attachment = self.nextThumbnail(in: lane) {
                let downloaded: UIImage?
                if lane == .posters {
                    downloaded = await IMContactVerificationPoster.load(objectID: attachment.id,
                                                                        in: self.session,
                                                                        family: family)
                } else {
                    downloaded = await self.loadThumbnail(for: attachment,
                                                          family: family)
                }
                guard !Task.isCancelled,
                      self.thumbnailGeneration == generation,
                      self.session.ownsSynchronization(namespace: self.namespace,
                                                       family: family) else {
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
                self.thumbnails.setObject(thumbnail,
                                          forKey: attachment.id as NSString)
                for cell in self.visibleRequestCells {
                    cell.setThumbnail(thumbnail,
                                      for: attachment)
                }
            }
        }
    }

    private func loadThumbnail(
        for attachment: IMIncomingContactRequestMedia,
        family: String
    ) async -> UIImage? {
        guard let file = try? await attachment.download(in: session,
                                                        namespace: namespace,
                                                        family: family) else {
            return nil
        }
        defer {
            try? FileManager.default.removeItem(at: file)
        }
        return await attachment.thumbnail(at: file)
    }

    private func cancelThumbnailTasks() {
        thumbnailGeneration = UUID()
        thumbnailTasks.values.forEach {
            $0.cancel()
        }
        thumbnailTasks.removeAll()
    }

    private func clearThumbnails() {
        cancelThumbnailTasks()
        failedThumbnails.removeAll()
        missingPosters.removeAll()
        thumbnails.removeAllObjects()
        for cell in visibleRequestCells {
            for attachment in cell.media {
                cell.setThumbnail(nil,
                                  for: attachment)
            }
        }
    }
}
