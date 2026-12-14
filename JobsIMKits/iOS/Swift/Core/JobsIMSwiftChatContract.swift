//
//  JobsIMSwiftChatContract.swift
//  JobsIMKitsSwift
//
//  Created by Jobs on 2026年12月4日，星期五.
//

import UIKit

public enum JobsIMSwiftConversationKind: Sendable {
    case direct
    case group
}

public struct JobsIMSwiftConversation: Sendable {
    public let id: String
    public let title: String
    public let kind: JobsIMSwiftConversationKind
    public let currentUserID: String

    public init(
        id: String,
        title: String,
        kind: JobsIMSwiftConversationKind,
        currentUserID: String
    ) {
        self.id = id
        self.title = title
        self.kind = kind
        self.currentUserID = currentUserID
    }
}

public struct JobsIMSwiftMessage: Sendable {
    public let id: String
    public let conversationID: String
    public let clientMessageID: String?
    public let senderID: String
    public let senderName: String
    public let text: String
    public let imageData: Data?

    public init(
        id: String,
        conversationID: String,
        clientMessageID: String? = nil,
        senderID: String,
        senderName: String,
        text: String,
        imageData: Data? = nil
    ) {
        self.id = id
        self.conversationID = conversationID
        self.clientMessageID = clientMessageID
        self.senderID = senderID
        self.senderName = senderName
        self.text = text
        self.imageData = imageData
    }
}

@MainActor
public protocol JobsIMSwiftChatTransport: AnyObject {
    /// Return the current authorized history in display order.
    func loadMessages(conversationID: String) async throws -> [JobsIMSwiftMessage]

    /// Return the accepted message with its original clientMessageID.
    func sendText(
        _ text: String,
        conversationID: String,
        clientMessageID: String
    ) async throws -> JobsIMSwiftMessage
}

@MainActor
public protocol JobsIMSwiftMediaTransport: JobsIMSwiftChatTransport {
    func pickImage(from presenter: UIViewController) async throws -> Data?
    func sendImage(
        _ image: Data,
        conversationID: String,
        clientMessageID: String
    ) async throws -> JobsIMSwiftMessage
}

public enum JobsIMSwiftChatLabel: String,
                                  Sendable {
    case refresh, send, writeMessage, addImage, image, loading, empty, loadFailed
    case sending, sendFailed, retry, closed, imageFailed, unknownSender

    var defaultText: String {
        let chinese = Locale.preferredLanguages.first?.hasPrefix("zh") == true
        switch self {
        case .refresh:
            return chinese ? "刷新" : "Refresh"
        case .send:
            return chinese ? "发送" : "Send"
        case .writeMessage:
            return chinese ? "输入消息" : "Write a message"
        case .addImage:
            return chinese ? "添加图片" : "Add image"
        case .image:
            return chinese ? "图片" : "Image"
        case .loading:
            return chinese ? "正在加载消息" : "Loading messages"
        case .empty:
            return chinese ? "暂无消息" : "No messages yet"
        case .loadFailed:
            return chinese ? "加载失败，请刷新" : "Could not load messages. Refresh to try again."
        case .sending:
            return chinese ? "正在发送" : "Sending"
        case .sendFailed:
            return chinese ? "发送结果待核对，可以重试原消息" : "Send unconfirmed. You can retry the original message."
        case .retry:
            return chinese ? "重试原消息" : "Retry original message"
        case .closed:
            return chinese ? "会话已关闭" : "Conversation closed"
        case .imageFailed:
            return chinese ? "无法选择图片" : "Could not select an image"
        case .unknownSender:
            return chinese ? "群成员" : "Group member"
        }
    }
}
