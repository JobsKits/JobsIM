//
//  IMAuthLocalFilesVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import UIKit
import SnapKit       // 自动布局约束
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMAuthLocalFilesVC: IMBaseVC,
                                UITableViewDataSource,
                                UITableViewDelegate,
                                UIDocumentPickerDelegate {

    enum Kind: Sendable {

        case deploymentAddress
        case certificate

        func canSelect(_ file: URL) -> Bool {
            let fileType = file.pathExtension.lowercased()
            switch self {
            /// 部署地址文件只接受 JSON 扩展名。
            case .deploymentAddress:
                return fileType == "json"
            /// 证书允许常用证书扩展名和无扩展名文件。
            case .certificate:
                return ["crt",
                        "cer",
                        "der",
                        "pem",
                        ""].contains(fileType)
            }
        }
    }

    private let kind: Kind
    private let directory: URL
    private let allowOmittingCertificate: Bool
    private let select: (URL?) -> Void
    private var files: [(url: URL, isDirectory: Bool)] = []
    private var completingPicker = false
    private lazy var table = UITableView.make(style: .insetGrouped)
        .byRegisterCellOnID(CellCls: UITableViewCell.self,
                            ID: "file")
        .byDataSource(self)
        .byDelegate(self)
        .byBackgroundColor(IMUI.background)
        .byAccessibilityIdentifier("auth.localFiles")

    init(
        kind: Kind,
        directory: URL = IMDeploymentImportFiles.documents,
        allowOmittingCertificate: Bool = false,
        select: @escaping (URL?) -> Void
    ) {
        self.kind = kind
        self.directory = directory
        self.allowOmittingCertificate = allowOmittingCertificate
        self.select = select
        super.init(nibName: nil,
                   bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        let root = IMDeploymentImportFiles.documents.resolvingSymlinksInPath().standardizedFileURL
        let current = directory.resolvingSymlinksInPath().standardizedFileURL
        screenTitle = current.path == root.path ? "JobsIM" : directory.lastPathComponent
        if navigationController?.viewControllers.first === self {
            rightActions = [IMUI.button(IMStrings.text("cancel")) { [weak self] in
                self?.dismiss(animated: true)
            }.byAccessibilityIdentifier("auth.localFiles.cancel")]
        }
        super.viewDidLoad()
        table.byAddTo(content) { make in
            make.edges.equalToSuperview()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        loadFiles()
    }

    private func loadFiles() {
        let kind = kind
        let directory = directory
        Task { [weak self] in
            let files = await Task.detached(priority: .userInitiated) {
                let manager = FileManager.default
                let keys: Set<URLResourceKey> = [.isDirectoryKey,
                                                 .isRegularFileKey,
                                                 .isSymbolicLinkKey]
                let entries = (try? manager.contentsOfDirectory(at: directory,
                                                                includingPropertiesForKeys: Array(keys),
                                                                options: .skipsHiddenFiles)) ?? []
                return entries.compactMap { file -> (url: URL, isDirectory: Bool)? in
                    guard let values = try? file.resourceValues(forKeys: keys),
                          values.isSymbolicLink != true else {
                        return nil
                    }
                    if values.isDirectory == true {
                        return (file, true)
                    }
                    guard values.isRegularFile == true,
                          kind.canSelect(file) else {
                        return nil
                    }
                    return (file, false)
                }.sorted {
                    if $0.isDirectory != $1.isDirectory {
                        return $0.isDirectory
                    }
                    return $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending
                }
            }.value
            self?.files = files
            self?.table.reloadData()
        }
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return files.count + (allowOmittingCertificate ? 2 : 1)
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let browsing = indexPath.row == files.count
        let omitting = indexPath.row > files.count
        let file = indexPath.row < files.count ? files[indexPath.row] : nil
        let cell = tableView.dequeueReusableCell(withIdentifier: "file",
                                                 for: indexPath)
        var row = cell.defaultContentConfiguration()
        row.text = file?.url.lastPathComponent ?? IMStrings.text(omitting ? "authImportNoCertificate" : "authBrowseFiles")
        row.textProperties.font = IMUI.font(.body)
        row.textProperties.color = file == nil ? IMUI.green : IMUI.foreground
        let symbol = omitting ? "xmark.circle" : (browsing || file?.isDirectory == true ? "folder" : "doc")
        row.image = UIImage.make(symbol: symbol)
        row.imageProperties.tintColor = IMUI.green
        cell.contentConfiguration = row
        cell.backgroundColor = IMUI.panel
        cell.byIMThemeAccessoryType(file?.isDirectory == true ? .disclosureIndicator : .none)
        cell.isAccessibilityElement = true
        cell.accessibilityLabel = row.text
        cell.accessibilityIdentifier = browsing ? "auth.localFiles.browse"
            : (omitting ? "auth.localFiles.omitCA" : "auth.localFiles.entry")
        return cell
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath,
                              animated: false)
        guard !completingPicker,
              presentedViewController == nil,
              navigationController?.topViewController === self,
              transitionCoordinator == nil else {
            return
        }
        if indexPath.row == files.count {
            let picker = kind == .deploymentAddress
                ? UIDocumentPickerViewController.makeDeploymentAddress(delegate: self)
                : UIDocumentPickerViewController.makeImporting(delegate: self)
            present(picker,
                    animated: true)
            return
        }
        if allowOmittingCertificate,
           indexPath.row == files.count + 1 {
            select(nil)
            return
        }
        guard files.indices.contains(indexPath.row) else {
            return
        }
        let file = files[indexPath.row]
        if file.isDirectory {
            let next = IMAuthLocalFilesVC(kind: kind,
                                          directory: file.url,
                                          allowOmittingCertificate: allowOmittingCertificate,
                                          select: select)
            byIMPush(next)
        } else {
            select(file.url)
        }
    }

    func documentPicker(
        _ controller: UIDocumentPickerViewController,
        didPickDocumentsAt urls: [URL]
    ) {
        guard !completingPicker,
              let file = urls.first else {
            return
        }
        completingPicker = true
        // Copy provider data while its selection URL is still valid for this callback.
        let staged = Result {
            guard kind.canSelect(file) else {
                throw URLError(.cannotDecodeContentData)
            }
            return try IMDeploymentImportFiles.stagePickedFile(file)
        }
        let complete: @MainActor @Sendable () -> Void = { [weak self] in
            guard let self else {
                return
            }
            completingPicker = false
            guard navigationController?.topViewController === self else {
                return
            }
            switch staged {
            /// 读取成功后选中返回的文件。
            case .success(let url):
                select(url)
            /// 按文件用途提示部署地址或证书无效。
            case .failure:
                let key = kind == .deploymentAddress ? "authInvalidDeploymentAddressFile" : "authInvalidDeploymentCertificateFile"
                IMUI.alert(self,
                           message: IMStrings.text(key))
            }
        }
        if let transition = controller.transitionCoordinator,
           controller.isBeingDismissed,
           transition.animate(alongsideTransition: nil,
                              completion: { _ in
                                  complete()
                              }) {
            return
        }
        if controller.presentingViewController != nil,
           !controller.isBeingDismissed {
            controller.dismiss(animated: true,
                               completion: complete)
            return
        }
        DispatchQueue.main.async(execute: complete)
    }
}

@MainActor
final class IMDeploymentImportFilesVC: IMBaseVC {

    private var files = IMDeploymentImportFiles.defaults()
    private let onApply: (IMDeploymentImportFiles) -> Void
    private lazy var address = field(.deploymentAddress,
                                     label: "authImportDeploymentFile",
                                     identifier: "auth.deploymentImport.address")
    private lazy var certificate = field(.certificate,
                                         label: "authImportCertificateFile",
                                         identifier: "auth.deploymentImport.certificate")

    init(onApply: @escaping (IMDeploymentImportFiles) -> Void) {
        self.onApply = onApply
        super.init(nibName: nil,
                   bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("authImport")
        super.viewDidLoad()
        let scroll = UIScrollView.jobsMake { _ in }
            .byAddTo(content) { make in
                make.edges.equalToSuperview()
            }
        let fields = IMUI.stack(spacing: 16).byAddArrangedSubviews([IMUI.stack(spacing: 6).byAddArrangedSubviews([IMUI.label(IMStrings.text("authImportDeploymentFile"),
                                                                                                                             style: .headline),
                                                                                                                  address,]),
                                                                    IMUI.stack(spacing: 6).byAddArrangedSubviews([IMUI.label(IMStrings.text("authImportCertificateFile"),
                                                                                                                             style: .headline),
                                                                                                                  certificate,]),])
        fields.byAddTo(scroll) { make in
            make.edges.equalTo(scroll.contentLayoutGuide).inset(20)
            make.width.equalTo(scroll.frameLayoutGuide).offset(-40)
        }
        updatePaths()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        guard isMovingFromParent else {
            return
        }
        let files = files
        if let transitionCoordinator {
            transitionCoordinator.animate(alongsideTransition: nil) { [onApply] context in
                guard !context.isCancelled else {
                    return
                }
                onApply(files)
            }
        } else {
            DispatchQueue.main.async { [onApply] in
                onApply(files)
            }
        }
    }

    private func field(
        _ kind: IMAuthLocalFilesVC.Kind,
        label: String,
        identifier: String
    ) -> UIButton {
        let button = IMAuthAppearance.button("",
                                             symbol: "folder",
                                             toned: true) { [weak self] in
            self?.chooseFile(kind)
        }.byAccessibilityIdentifier(identifier)
            .byAccessibilityLabel(IMStrings.text(label))
            .byContentHorizontalAlignment(.leading)
            .byNumberOfLines(1)
            .byLineBreakMode(.byTruncatingMiddle)
        button.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(48)
        }
        return button
    }

    private func updatePaths() {
        for (button, file) in [(address, files.address),
                               (certificate, files.certificate)] {
            let name = file.map(IMDeploymentImportFiles.displayPath) ?? IMStrings.text("authImportChooseFile")
            button.byTitle(name)
            button.accessibilityValue = name
        }
    }

    private func chooseFile(_ kind: IMAuthLocalFilesVC.Kind) {
        guard let navigationController,
              navigationController.topViewController === self,
              transitionCoordinator == nil else {
            return
        }
        let selected = kind == .deploymentAddress ? files.address : files.certificate ?? files.address
        let folders = IMDeploymentImportFiles.browsingFolders(for: selected)
        let screens = folders.map {
            IMAuthLocalFilesVC(kind: kind,
                               directory: $0,
                               allowOmittingCertificate: kind == .certificate) { [weak self] file in
                guard let self else {
                    return
                }
                if kind == .deploymentAddress {
                    self.files.address = file
                } else {
                    self.files.certificate = file
                }
                self.updatePaths()
                self.navigationController?.popToViewControllerByAnimated(self)
            }
        }
        navigationController.setViewControllers(navigationController.viewControllers + screens,
                                                animated: true)
    }
}
