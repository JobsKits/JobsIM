//
//  JobsIMSwiftChatPanel.swift
//  JobsIMKitsSwift
//
//  Created by Jobs on 2026年12月4日，星期五.
//

import UIKit

@MainActor
public final class JobsIMSwiftChatPanel: UIViewController,
                                         UITableViewDataSource,
                                         UITextFieldDelegate {

    private enum Content {

        case text(String)
        case image(Data)
    }

    private struct Pending {

        let id = UUID().uuidString.lowercased()
        let content: Content
    }

    private enum PanelError: Error {

        case invalidResult
        case imageUnavailable
    }

    public static func direct(
        _ conversation: JobsIMSwiftConversation,
        transport: any JobsIMSwiftChatTransport,
        text: ((JobsIMSwiftChatLabel) -> String?)? = nil
    ) -> JobsIMSwiftChatPanel? {
        return make(conversation,
                    kind: .direct,
                    transport: transport,
                    text: text)
    }

    public static func room(
        _ conversation: JobsIMSwiftConversation,
        transport: any JobsIMSwiftChatTransport,
        text: ((JobsIMSwiftChatLabel) -> String?)? = nil
    ) -> JobsIMSwiftChatPanel? {
        return make(conversation,
                    kind: .group,
                    transport: transport,
                    text: text)
    }

    private static func make(
        _ conversation: JobsIMSwiftConversation,
        kind: JobsIMSwiftConversationKind,
        transport: any JobsIMSwiftChatTransport,
        text: ((JobsIMSwiftChatLabel) -> String?)?
    ) -> JobsIMSwiftChatPanel? {
        guard conversation.kind == kind,
              !conversation.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !conversation.currentUserID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return nil
        }
        return JobsIMSwiftChatPanel(conversation: conversation,
                                    transport: transport,
                                    text: text)
    }

    private let conversation: JobsIMSwiftConversation
    private let customText: ((JobsIMSwiftChatLabel) -> String?)?
    private var transport: (any JobsIMSwiftChatTransport)?
    private var messages: [JobsIMSwiftMessage] = []
    private var pending: Pending?
    private var work: Task<Void, Never>?
    private var history: Task<Void, Never>?
    private var acceptedDuringRefresh: [JobsIMSwiftMessage] = []
    private var generation = UUID()
    private var mounted = false
    private var status: JobsIMSwiftChatLabel?

    private lazy var heading: UILabel = {
        let label = UILabel()
        label.text = transport == nil ? nil : conversation.title
        label.font = .preferredFont(forTextStyle: .headline)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        label.accessibilityTraits.insert(.header)
        return label
    }()

    private lazy var statusLabel: UILabel = {
        let label = UILabel()
        label.textColor = .secondaryLabel
        label.font = .preferredFont(forTextStyle: .footnote)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        label.accessibilityIdentifier = "JobsIMKits.status"
        return label
    }()

    private lazy var table: UITableView = {
        let table = UITableView(frame: .zero,
                                style: .plain)
        table.dataSource = self
        table.allowsSelection = false
        table.keyboardDismissMode = .interactive
        table.rowHeight = UITableView.automaticDimension
        table.accessibilityIdentifier = "JobsIMKits.messages"
        return table
    }()

    private lazy var input: UITextField = {
        let field = UITextField()
        field.borderStyle = .roundedRect
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.placeholder = localized(.writeMessage)
        field.accessibilityIdentifier = "JobsIMKits.text"
        field.returnKeyType = .send
        field.delegate = self
        let editing = UIAction { [weak self] _ in
            self?.render(reload: false)
        }
        field.addAction(editing,
                        for: .editingChanged)
        return field
    }()

    private lazy var refreshButton = makeButton(.refresh) { [weak self] _ in
        self?.refresh()
    }
    private lazy var sendButton = makeButton(.send) { [weak self] _ in
        self?.sendInput()
    }
    private lazy var retryButton = makeButton(.retry) { [weak self] _ in
        self?.retry()
    }
    private lazy var imageButton = makeButton(.addImage) { [weak self] _ in
        self?.selectImage()
    }
    private lazy var top = UIStackView(arrangedSubviews: [heading,
                                                          refreshButton])
    private lazy var composer = UIStackView(arrangedSubviews: [imageButton,
                                                               input,
                                                               sendButton])
    private lazy var content = UIStackView(arrangedSubviews: [top,
                                                              table,
                                                              statusLabel,
                                                              retryButton,
                                                              composer])

    private init(
        conversation: JobsIMSwiftConversation,
        transport: any JobsIMSwiftChatTransport,
        text: ((JobsIMSwiftChatLabel) -> String?)?
    ) {
        self.conversation = conversation
        self.transport = transport
        self.customText = text
        super.init(nibName: nil,
                   bundle: nil)
        title = conversation.title
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        return nil
    }

    deinit {
        work?.cancel()
        history?.cancel()
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        view.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 8,
                                                                leading: 12,
                                                                bottom: 8,
                                                                trailing: 12)
        top.alignment = .center
        composer.alignment = .center
        composer.spacing = 8
        top.spacing = 8
        content.axis = .vertical
        content.spacing = 6
        content.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(content)
        let margins = view.layoutMarginsGuide
        let bottom = content.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor,
                                                     constant: -8)
        bottom.priority = .defaultHigh
        NSLayoutConstraint.activate([content.topAnchor.constraint(equalTo: margins.topAnchor),
                                     content.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
                                     content.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
                                     content.bottomAnchor.constraint(lessThanOrEqualTo: margins.bottomAnchor),
                                     bottom,
                                     input.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
                                     table.heightAnchor.constraint(greaterThanOrEqualToConstant: 1)])
        render(reload: false)
        refresh()
    }

    public override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        if parent != nil {
            mounted = true
        } else if mounted {
            invalidate()
        }
    }

    public override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed || navigationController?.isBeingDismissed == true {
            invalidate()
        }
    }

    /// Call before removing an authorized panel or changing the host session.
    public func invalidate() {
        generation = UUID()
        work?.cancel()
        work = nil
        history?.cancel()
        history = nil
        acceptedDuringRefresh = []
        transport = nil
        messages = []
        pending = nil
        status = .closed
        title = nil
        guard isViewLoaded else {
            return
        }
        heading.text = nil
        input.text = nil
        view.endEditing(true)
        render()
    }

    @objc public func refresh() {
        guard let transport,
              history == nil else {
            return
        }
        let stamp = generation
        let id = conversation.id
        status = pending == nil ? .loading : work == nil ? .sendFailed : .sending
        history = Task { @MainActor [weak self, transport] in
            do {
                let received = try await transport.loadMessages(conversationID: id)
                guard let self,
                      self.generation == stamp else {
                    return
                }
                var ids: Set<String> = []
                self.messages = (received + self.acceptedDuringRefresh).filter {
                    $0.conversationID == id && !$0.id.isEmpty && ids.insert($0.id).inserted
                }
                if let original = self.pending,
                   self.messages.contains(where: {
                       self.isAccepted($0,
                                       original: original)
                   }) {
                    self.pending = nil
                    self.work?.cancel()
                    self.work = nil
                }
                self.status = self.messages.isEmpty ? .empty : nil
                self.finishHistory()
            } catch {
                guard let self,
                      self.generation == stamp else {
                    return
                }
                self.status = .loadFailed
                self.finishHistory()
            }
        }
        render(reload: false)
    }

    private func finishHistory() {
        history = nil
        acceptedDuringRefresh = []
        if pending != nil {
            status = work == nil ? .sendFailed : .sending
        }
        render()
    }

    private func isAccepted(
        _ message: JobsIMSwiftMessage,
        original: Pending
    ) -> Bool {
        return message.conversationID == conversation.id && message.senderID == conversation.currentUserID
            && message.clientMessageID == original.id && !message.id.isEmpty
    }

    public func sendText(_ text: String) {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty,
              transport != nil,
              work == nil,
              history == nil,
              pending == nil else {
            return
        }
        if isViewLoaded,
           input.text?.trimmingCharacters(in: .whitespacesAndNewlines) == body {
            input.text = ""
        }
        transmit(Pending(content: .text(body)))
    }

    @objc public func retry() {
        guard let pending,
              work == nil,
              history == nil else {
            return
        }
        transmit(pending)
    }

    private func transmit(_ original: Pending) {
        guard let transport,
              work == nil else {
            return
        }
        pending = original
        let stamp = generation
        let id = conversation.id
        status = .sending
        work = Task { @MainActor [weak self, transport] in
            do {
                let accepted: JobsIMSwiftMessage
                switch original.content {
                /// 通过文本通道发送消息正文。
                case .text(let body):
                    accepted = try await transport.sendText(body,
                                                            conversationID: id,
                                                            clientMessageID: original.id)
                /// 确认传输层支持媒体后再发送图片。
                case .image(let data):
                    guard let media = transport as? any JobsIMSwiftMediaTransport else {
                        throw PanelError.imageUnavailable
                    }
                    accepted = try await media.sendImage(data,
                                                         conversationID: id,
                                                         clientMessageID: original.id)
                }
                guard let self,
                      self.generation == stamp,
                      self.pending?.id == original.id else {
                    return
                }
                guard self.isAccepted(accepted,
                                      original: original) else {
                    throw PanelError.invalidResult
                }
                if let index = self.messages.firstIndex(where: {
                    $0.id == accepted.id
                }) {
                    self.messages[index] = accepted
                } else {
                    self.messages.append(accepted)
                }
                if self.history != nil {
                    self.acceptedDuringRefresh.append(accepted)
                }
                self.pending = nil
                self.status = nil
                self.finish()
                if self.isViewLoaded {
                    self.table.scrollToRow(at: IndexPath(row: self.messages.count - 1,
                                                         section: 0),
                                           at: .bottom,
                                           animated: false)
                }
            } catch {
                guard let self,
                      self.generation == stamp,
                      self.pending?.id == original.id else {
                    return
                }
                self.status = .sendFailed
                self.finish()
            }
        }
        render()
    }

    private func selectImage() {
        guard let transport = transport as? any JobsIMSwiftMediaTransport,
              work == nil,
              history == nil,
              pending == nil else {
            return
        }
        let stamp = generation
        work = Task { @MainActor [weak self, transport] in
            do {
                guard let self else {
                    return
                }
                let data = try await transport.pickImage(from: self)
                guard self.generation == stamp else {
                    return
                }
                self.finish()
                if let data,
                   !data.isEmpty {
                    self.transmit(Pending(content: .image(data)))
                }
            } catch {
                guard let self,
                      self.generation == stamp else {
                    return
                }
                self.status = .imageFailed
                self.finish()
            }
        }
        render(reload: false)
    }

    private func finish() {
        work = nil
        render()
    }

    private func render(reload: Bool = true) {
        guard isViewLoaded else {
            return
        }
        let available = transport != nil && work == nil && history == nil
        refreshButton.isEnabled = transport != nil && history == nil
        input.isEnabled = available && pending == nil
        sendButton.isEnabled = input.isEnabled
            && !(input.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        retryButton.isHidden = !available || pending == nil
        composer.isHidden = transport == nil
        imageButton.isHidden = !(transport is any JobsIMSwiftMediaTransport)
        imageButton.isEnabled = input.isEnabled
        statusLabel.text = status.map(localized)
        statusLabel.isHidden = status == nil
        if reload {
            table.reloadData()
        }
    }

    private func localized(_ key: JobsIMSwiftChatLabel) -> String {
        return customText?(key) ?? key.defaultText
    }

    private func makeButton(
        _ key: JobsIMSwiftChatLabel,
        action: @escaping UIActionHandler
    ) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(localized(key),
                        for: .normal)
        button.titleLabel?.font = .preferredFont(forTextStyle: .callout)
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.titleLabel?.numberOfLines = 0
        button.addAction(UIAction(handler: action),
                         for: .touchUpInside)
        button.accessibilityIdentifier = "JobsIMKits." + key.rawValue
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        return button
    }

    private func sendInput() {
        sendText(input.text ?? "")
    }

    public func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        sendInput()
        return true
    }

    public func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return messages.count + (pending == nil ? 0 : 1)
    }

    public func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let reuse = "JobsIMKitsMessage"
        let cell = tableView.dequeueReusableCell(withIdentifier: reuse) ?? UITableViewCell(style: .default,
                                                                                           reuseIdentifier: reuse)
        var configuration = UIListContentConfiguration.subtitleCell()
        configuration.textProperties.numberOfLines = 0
        configuration.secondaryTextProperties.numberOfLines = 0
        configuration.imageProperties.maximumSize = CGSize(width: 64,
                                                           height: 64)
        if indexPath.row < messages.count {
            let message = messages[indexPath.row]
            configuration.text = message.text.isEmpty && message.imageData != nil ? localized(.image) : message.text
            if let photo = message.imageData {
                configuration.image = UIImage(data: photo)
            }
            if conversation.kind == .group {
                configuration.secondaryText = message.senderName.isEmpty ? localized(.unknownSender) : message.senderName
            }
        } else if let pending {
            switch pending.content {
            /// 文本消息直接显示正文。
            case .text(let text):
                configuration.text = text
            /// 图片消息显示本地化的图片标签。
            case .image:
                configuration.text = localized(.image)
            }
            configuration.secondaryText = localized(status == .sending ? .sending : .sendFailed)
        }
        cell.contentConfiguration = configuration
        return cell
    }
}
