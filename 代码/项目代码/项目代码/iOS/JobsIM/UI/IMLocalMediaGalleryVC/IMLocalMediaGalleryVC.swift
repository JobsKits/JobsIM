//
//  IMLocalMediaGalleryVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月30日，星期一.
//

import AVKit
import UIKit
import SnapKit               // 自动布局约束
import SDWebImage            // 图片加载与动图解码
import GKNavigationBarSwift  // 自定义导航栏与页面转场
import JobsByUIKit           // UIKit 控件与配置封装
import JobsSwiftDSL          // 链式配置扩展

@MainActor
class IMLocalMediaGalleryVC: IMBaseVC,
                             UIScrollViewDelegate {

    struct Item: Sendable {

        let id: String
        let url: URL?
        let thumbnail: UIImage?
        let isVideo: Bool
        let isGIF: Bool
    }

    private var items: [Item]
    private var page: Int
    private let accessibilityPrefix: String
    private let remove: ((String) -> Void)?
    private let resolveTemporaryFile: ((String) async throws -> URL)?
    private let resolvePoster: ((String) async -> UIImage?)?
    private var photos: [SDAnimatedImageView] = []
    private var photoTask: Task<Void, Never>?
    private var remoteTask: Task<Void, Never>?
    private var temporaryFile: URL?
    private var player: AVPlayerViewController?
    private var laidOutWidth: CGFloat = 0

    private lazy var pages = UIScrollView.jobsMake { scroll in
        scroll.byPagingEnabled(true)
            .byDelegate(self)
            .byShowsHorizontalScrollIndicator(false)
            .byShowsVerticalScrollIndicator(false)
            .byAccessibilityIdentifier(accessibilityPrefix + ".pages")
    }
    private lazy var contentRow = IMUI.stack(spacing: 0).byAxis(.horizontal)
    private lazy var dots = UIPageControl.jobsMake { control in
        control.byCurrentPageIndicatorTintColor(IMUI.green)
            .byPageIndicatorTintColor(IMUI.secondary)
            .byUserInteractionEnabled(false)
            .byAccessibilityIdentifier(accessibilityPrefix + ".dots")
    }
    private lazy var delete = UIButton.sys().byImage(UIImage.make(symbol: "trash"))
        .byAccessibilityLabel(IMStrings.text("contactVerificationRemove"))
        .byAccessibilityIdentifier(accessibilityPrefix + ".delete")
        .onTap { [weak self] _ in
            self?.deletePage()
        }

    private lazy var close = IMUI.button(IMStrings.text("done")) { [weak self] in
        self?.byIMPop()
    }
    .byAccessibilityIdentifier(accessibilityPrefix + ".close")
        .byTitleFont(IMUI.font(.body))
        .byNumberOfLines(1)
        .byAddConstraintsClosure { make in
            make.width.greaterThanOrEqualTo(68)
            make.height.equalTo(44)
        }
    private lazy var loading = UIActivityIndicatorView.jobsMake { indicator in
        indicator.byColor(IMUI.secondary)
            .byAccessibilityIdentifier(accessibilityPrefix + ".loading")
            .byHidden(true)
    }
    private lazy var retry = IMUI.button(IMStrings.text("retryConnection")) { [weak self] in
        self?.loadPage()
    }.byAccessibilityIdentifier(accessibilityPrefix + ".retry")
        .byHidden(true)

    init(
        items: [Item],
        page: Int,
        accessibilityPrefix: String,
        remove: ((String) -> Void)? = nil,
        resolveTemporaryFile: ((String) async throws -> URL)? = nil,
        resolvePoster: ((String) async -> UIImage?)? = nil
    ) {
        self.items = items
        self.page = min(max(page,
                            0),
                        max(0,
                            items.count - 1))
        self.accessibilityPrefix = accessibilityPrefix
        self.remove = remove
        self.resolveTemporaryFile = resolveTemporaryFile
        self.resolvePoster = resolvePoster
        super.init(nibName: nil,
                   bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = pageTitle
        if remove != nil {
            delete.frame.size = CGSize(width: 44,
                                       height: 44)
            rightActions = [delete]
        } else {
            rightActions = [close]
        }
        super.viewDidLoad()
        pages.byAddTo(content) { make in
            make.leading.trailing.top.equalToSuperview()
        }
        dots.byAddTo(content) { [unowned self] make in
            make.leading.trailing.bottom.equalToSuperview()
            make.height.equalTo(36)
            make.top.equalTo(pages.snp.bottom)
        }
        contentRow.byAddTo(pages) { [unowned self] make in
            make.edges.equalTo(pages.contentLayoutGuide)
            make.height.equalTo(pages.frameLayoutGuide)
        }
        if resolveTemporaryFile != nil {
            loading.byAddTo(content) { make in
                make.center.equalToSuperview()
            }
            retry.byAddTo(content) { make in
                make.center.equalToSuperview()
                make.height.greaterThanOrEqualTo(44)
            }
        }
        renderPages()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let width = pages.bounds.width
        guard width > 0,
              width != laidOutWidth else {
            return
        }
        laidOutWidth = width
        pages.setContentOffset(CGPoint(x: width * CGFloat(page),
                                       y: 0),
                               animated: false)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        loadPage()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        clearPageContent()
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        player?.player?.pause()
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        adoptVisiblePage()
    }

    func scrollViewDidEndDragging(
        _ scrollView: UIScrollView,
        willDecelerate decelerate: Bool
    ) {
        if !decelerate {
            adoptVisiblePage()
        }
    }

    private var pageTitle: String {
        return "\(page + 1)/\(items.count)"
    }

    private func renderPages() {
        photos.forEach {
            $0.removeFromSuperview()
        }
        photos = items.enumerated().map { index, item in
            let photo = SDAnimatedImageView(frame: .zero).byMaxBufferSize(24 * 1024 * 1024)
                .byImage(item.thumbnail)
                .byContentMode(.scaleAspectFit)
                .byAccessibilityIdentifier(accessibilityPrefix + ".page.\(index)")
            contentRow.byAddArrangedSubview(photo)
            photo.snp.makeConstraints { [unowned self] make in
                make.width.equalTo(pages.frameLayoutGuide)
            }
            return photo
        }
        dots.byNumberOfPages(items.count)
            .byCurrentPage(page)
        laidOutWidth = 0
        view.setNeedsLayout()
    }

    private func adoptVisiblePage() {
        guard pages.bounds.width > 0,
              !items.isEmpty else {
            return
        }
        let visible = Int((pages.contentOffset.x / pages.bounds.width).rounded())
        let index = min(max(visible,
                            0),
                        items.count - 1)
        guard index != page else {
            return
        }
        photos[page].byImage(items[page].thumbnail)
        page = index
        loadPage()
    }

    private func loadPage() {
        clearPageContent()
        guard items.indices.contains(page),
              photos.indices.contains(page) else {
            return
        }
        screenTitle = pageTitle
        gk_navTitle = pageTitle
        dots.byCurrentPage(page)
        let item = items[page]
        let photo = photos[page]
        photo.byImage(item.thumbnail)
        if let url = item.url {
            show(item,
                 at: url,
                 in: photo)
        } else if let resolveTemporaryFile {
            loadRemote(item,
                       in: photo,
                       resolve: resolveTemporaryFile)
        }
    }

    private func loadRemote(
        _ item: Item,
        in photo: SDAnimatedImageView,
        resolve: @escaping (String) async throws -> URL
    ) {
        loading.byHidden(false)
        loading.startAnimating()
        remoteTask = Task { [weak self, weak photo, resolvePoster] in
            if item.isVideo,
               item.thumbnail == nil,
               let resolvePoster {
                let image = await resolvePoster(item.id)
                guard !Task.isCancelled else {
                    return
                }
                photo?.byImage(image)
            }
            do {
                let url = try await resolve(item.id)
                guard !Task.isCancelled,
                      let self,
                      let photo else {
                    try? FileManager.default.removeItem(at: url)
                    return
                }
                self.loading.stopAnimating()
                self.loading.byHidden(true)
                self.temporaryFile = url
                self.show(item,
                          at: url,
                          in: photo)
            } catch {
                guard !Task.isCancelled,
                      let self else {
                    return
                }
                self.loading.stopAnimating()
                self.loading.byHidden(true)
                self.retry.byHidden(false)
            }
        }
    }

    private func show(
        _ item: Item,
        at url: URL,
        in photo: SDAnimatedImageView
    ) {
        if item.isVideo {
            let controller = AVPlayerViewController.make(player: .make(url: url),
                                                         videoGravity: .resizeAspect)
            player = controller
            addChild(controller)
            controller.view.byAddTo(photo) {
                $0.edges.equalToSuperview()
            }
            photo.byUserInteractionEnabled(true)
            controller.didMove(toParent: self)
        } else {
            photoTask = Task { [weak self, weak photo] in
                let image: UIImage?
                if item.isGIF,
                   !UIAccessibility.isReduceMotionEnabled {
                    image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                        return SDAnimatedImage(contentsOfFile: url.path)
                    }.value
                } else {
                    image = await IMContactRequestMediaItem.photo(at: url,
                                                                  maxPixelSize: 2048)
                }
                guard !Task.isCancelled else {
                    return
                }
                guard let image else {
                    if item.url == nil {
                        self?.retry.byHidden(false)
                    }
                    return
                }
                photo?.byImage(image)
            }
        }
    }

    private func clearPageContent() {
        if resolveTemporaryFile != nil {
            remoteTask?.cancel()
            remoteTask = nil
            loading.stopAnimating()
            loading.byHidden(true)
            retry.byHidden(true)
        }
        photoTask?.cancel()
        photoTask = nil
        if photos.indices.contains(page) {
            photos[page].stopAnimating()
            if items.indices.contains(page),
               items[page].url == nil {
                photos[page].byImage(nil)
            }
        }
        if let player {
            player.player?.pause()
            player.willMove(toParent: nil)
            player.view.removeFromSuperview()
            player.removeFromParent()
            self.player = nil
        }
        if let temporaryFile {
            try? FileManager.default.removeItem(at: temporaryFile)
            self.temporaryFile = nil
        }
    }

    private func deletePage() {
        guard let remove,
              items.indices.contains(page) else {
            return
        }
        clearPageContent()
        remove(items.remove(at: page).id)
        guard !items.isEmpty else {
            byIMPop()
            return
        }
        page = min(page,
                   items.count - 1)
        renderPages()
        loadPage()
    }
}
