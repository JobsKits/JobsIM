//
//  IMLocalMediaGalleryVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月30日，星期一.
//

import AVKit
import GKNavigationBarSwift
import JobsByUIKit
import JobsSwiftDSL
import SDWebImage
import SnapKit
import UIKit

@MainActor
class IMLocalMediaGalleryVC: IMBaseVC, UIScrollViewDelegate {
    struct Item: Sendable {
        let id: String
        let url: URL
        let thumbnail: UIImage?
        let isVideo: Bool
        let isGIF: Bool
    }

    private var items: [Item]
    private var page: Int
    private let accessibilityPrefix: String
    private let remove: ((String) -> Void)?
    private var photos: [SDAnimatedImageView] = []
    private var photoTask: Task<Void, Never>?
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
    private lazy var delete = UIButton.sys()
        .byImage(UIImage.make(symbol: "trash"))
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

    init(items: [Item], page: Int, accessibilityPrefix: String, remove: ((String) -> Void)? = nil) {
        self.items = items
        self.page = min(max(page, 0), max(0, items.count - 1))
        self.accessibilityPrefix = accessibilityPrefix
        self.remove = remove
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = pageTitle
        if remove != nil {
            delete.frame.size = CGSize(width: 44, height: 44)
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
        renderPages()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let width = pages.bounds.width
        guard width > 0, width != laidOutWidth else {
            return
        }
        laidOutWidth = width
        pages.setContentOffset(CGPoint(x: width * CGFloat(page), y: 0), animated: false)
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

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate {
            adoptVisiblePage()
        }
    }

    private var pageTitle: String {
        return "\(page + 1)/\(items.count)"
    }

    private func renderPages() {
        photos.forEach { $0.removeFromSuperview() }
        photos = items.enumerated().map { index, item in
            let photo = SDAnimatedImageView.jobsMake { imageView in
                imageView.maxBufferSize = 24 * 1024 * 1024
                imageView.byImage(item.thumbnail)
                    .byContentMode(.scaleAspectFit)
                    .byAccessibilityIdentifier(accessibilityPrefix + ".page.\(index)")
            }
            contentRow.byAddArrangedSubview(photo)
            photo.snp.makeConstraints { [unowned self] make in
                make.width.equalTo(pages.frameLayoutGuide)
            }
            return photo
        }
        dots.byNumberOfPages(items.count).byCurrentPage(page)
        laidOutWidth = 0
        view.setNeedsLayout()
    }

    private func adoptVisiblePage() {
        guard pages.bounds.width > 0, !items.isEmpty else {
            return
        }
        let visible = Int((pages.contentOffset.x / pages.bounds.width).rounded())
        let index = min(max(visible, 0), items.count - 1)
        guard index != page else {
            return
        }
        photos[page].byImage(items[page].thumbnail)
        page = index
        loadPage()
    }

    private func loadPage() {
        clearPageContent()
        guard items.indices.contains(page), photos.indices.contains(page) else {
            return
        }
        screenTitle = pageTitle
        gk_navTitle = pageTitle
        dots.byCurrentPage(page)
        let item = items[page]
        let photo = photos[page]
        if item.isVideo {
            let controller = AVPlayerViewController.jobsMake { viewController in
                viewController.player = AVPlayer(url: item.url)
                viewController.videoGravity = .resizeAspect
            }
            player = controller
            addChild(controller)
            controller.view.byAddTo(photo) { $0.edges.equalToSuperview() }
            photo.byUserInteractionEnabled(true)
            controller.didMove(toParent: self)
        } else {
            photoTask = Task { [weak photo] in
                let image: UIImage?
                if item.isGIF, !UIAccessibility.isReduceMotionEnabled {
                    image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                        return SDAnimatedImage(contentsOfFile: item.url.path)
                    }.value
                } else {
                    image = await IMContactRequestMediaItem.photo(at: item.url, maxPixelSize: 2048)
                }
                guard !Task.isCancelled, let image else {
                    return
                }
                photo?.byImage(image)
            }
        }
    }

    private func clearPageContent() {
        photoTask?.cancel()
        photoTask = nil
        if photos.indices.contains(page) {
            photos[page].stopAnimating()
        }
        if let player {
            player.player?.pause()
            player.willMove(toParent: nil)
            player.view.removeFromSuperview()
            player.removeFromParent()
            self.player = nil
        }
    }

    private func deletePage() {
        guard let remove, items.indices.contains(page) else {
            return
        }
        clearPageContent()
        remove(items.remove(at: page).id)
        guard !items.isEmpty else {
            byIMPop()
            return
        }
        page = min(page, items.count - 1)
        renderPages()
        loadPage()
    }
}
