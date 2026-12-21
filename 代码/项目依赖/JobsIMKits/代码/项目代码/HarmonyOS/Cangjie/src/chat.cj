package jobsimkitschats

import std.collection.ArrayList
import std.collection.HashMap
import std.unicode.*

public enum ChatKind {
    | Direct
    | Group

    public func isGroup(): Bool {
        match (this) {
            case Direct => false
            case Group => true
        }
    }
}

public class ChatMessage {
    public let id: String
    public let conversationId: String
    public let senderId: String
    public let senderName: String
    public let clientMsgId: String
    public let text: String

    public init(id: String, conversationId: String, senderId: String,
        senderName: String, clientMsgId: String, text: String) {
        this.id = id
        this.conversationId = conversationId
        this.senderId = senderId
        this.senderName = senderName
        this.clientMsgId = clientMsgId
        this.text = text
    }
}

public interface ChatTransport {
    func listMessages(conversationId: String, complete: (Option<Array<ChatMessage>>) -> Unit): Unit
    func sendText(conversationId: String, text: String, clientMsgId: String,
        complete: (Option<ChatMessage>) -> Unit): Unit
}

public class ChatTarget {
    public let kind: ChatKind
    public let conversationId: String
    public let currentUserId: String
    public let title: String
    public let transport: ChatTransport

    public init(kind: ChatKind, conversationId: String, currentUserId: String,
        title: String, transport: ChatTransport) {
        this.kind = kind
        this.conversationId = conversationId
        this.currentUserId = currentUserId
        this.title = title
        this.transport = transport
    }
}

public class PendingMessage {
    public let clientMsgId: String
    public let text: String
    public let failed: Bool

    public init(clientMsgId: String, text: String, failed: Bool) {
        this.clientMsgId = clientMsgId
        this.text = text
        this.failed = failed
    }
}

public class ChatSession {
    private let createId: () -> String
    private let render: () -> Unit
    private var history = ArrayList<ChatMessage>()
    private var indices = HashMap<String, Int64>()
    private var historySize: Int64 = 0
    private var revision: Int64 = 0
    private var generation: Int64 = 0
    private var historyRequest: Int64 = 0
    private var sendRequest: Int64 = 0
    private var active: Option<ChatTarget> = None
    private var outgoing: Option<PendingMessage> = None
    private var historyLoading: Bool = false
    private var historyFailed: Bool = false

    public init(createId: () -> String, render: () -> Unit) {
        this.createId = createId
        this.render = render
    }

    public func messages(): Array<ChatMessage> {
        return this.history.toArray()
    }

    public func messageRevision(): Int64 {
        return this.revision
    }

    public func pending(): Option<PendingMessage> {
        return this.outgoing
    }

    public func loading(): Bool {
        return this.historyLoading
    }

    public func loadFailed(): Bool {
        return this.historyFailed
    }

    public func bind(target: ChatTarget, expectedKind: ChatKind): Bool {
        this.close()
        if (target.kind.isGroup() != expectedKind.isGroup() ||
            target.conversationId.trim().isEmpty() || target.currentUserId.trim().isEmpty()) {
            return false
        }
        this.active = Some(target)
        this.refresh()
        return true
    }

    public func close(): Unit {
        this.generation += 1
        this.active = None
        this.history.clear()
        this.historySize = 0
        this.revision += 1
        this.indices.clear()
        this.outgoing = None
        this.historyLoading = false
        this.historyFailed = false
        this.render()
    }

    public func refresh(): Unit {
        if (this.historyLoading) {
            return
        }
        if (let Some(target) <- this.active) {
            let generation = this.generation
            this.historyRequest += 1
            let request = this.historyRequest
            this.historyLoading = true
            this.historyFailed = false
            this.render()
            let complete = { result: Option<Array<ChatMessage>> =>
                if (generation == this.generation && request == this.historyRequest && this.historyLoading) {
                    this.historyLoading = false
                    this.historyFailed = !this.addHistory(target, result)
                    this.render()
                }
            }
            try {
                target.transport.listMessages(target.conversationId, complete)
            } catch (_: Exception) {
                complete(None)
            }
        }
    }

    public static func acceptsText(text: String): Bool {
        return !text.trim().isEmpty() && text.size <= 16384
    }

    public func send(text: String): Bool {
        if (this.outgoing.isSome() || !ChatSession.acceptsText(text)) {
            return false
        }
        if (let Some(target) <- this.active) {
            let clientMsgId = this.createId()
            if (clientMsgId.trim().isEmpty()) {
                return false
            }
            this.transmit(target, PendingMessage(clientMsgId, text, false))
            return true
        }
        return false
    }

    public func retry(): Unit {
        if (let Some(target) <- this.active) {
            this.retryPending(target)
        }
    }

    private func retryPending(target: ChatTarget): Unit {
        if (let Some(original) <- this.outgoing) {
            if (original.failed) {
                this.transmit(target, original)
            }
        }
    }

    private func transmit(target: ChatTarget, original: PendingMessage): Unit {
        let generation = this.generation
        this.sendRequest += 1
        let request = this.sendRequest
        this.outgoing = Some(PendingMessage(original.clientMsgId, original.text, false))
        this.render()
        let complete = { result: Option<ChatMessage> =>
            if (generation == this.generation && request == this.sendRequest) {
                this.sendRequest += 1
                this.applyReceipt(target, original, result)
                this.render()
            }
        }
        try {
            target.transport.sendText(target.conversationId, original.text, original.clientMsgId, complete)
        } catch (_: Exception) {
            complete(None)
        }
    }

    private func addHistory(target: ChatTarget, result: Option<Array<ChatMessage>>): Bool {
        if (let Some(items) <- result) {
            // 先在独立窗口校验，冲突页不能误清待发或覆盖已有回执。
            let rows = ArrayList<ChatMessage>()
            let positions = HashMap<String, Int64>()
            for (item in items) {
                if (!this.valid(item, target)) {
                    return false
                }
                if (let Some(index) <- positions.get(item.id)) {
                    if (!this.compatible(item, rows[index])) {
                        return false
                    }
                    rows[index] = item
                } else {
                    positions[item.id] = rows.size
                    rows.add(item)
                }
            }
            let historySize = rows.size
            for (index in this.historySize..this.history.size) {
                let receipt = this.history[index]
                if (positions.get(receipt.id).isNone()) {
                    positions[receipt.id] = rows.size
                    rows.add(receipt)
                }
            }
            if (this.outgoing.isSome()) {
                for (index in 0..historySize) {
                    this.reconcilePending(target, rows[index])
                }
            }
            this.history = rows
            this.indices = positions
            this.historySize = historySize
            this.revision += 1
            return true
        }
        return false
    }

    private func reconcilePending(target: ChatTarget, item: ChatMessage): Unit {
        if (let Some(original) <- this.outgoing) {
            if (item.senderId == target.currentUserId && item.clientMsgId == original.clientMsgId) {
                this.outgoing = None
                this.sendRequest += 1
            }
        }
    }

    private func applyReceipt(target: ChatTarget, original: PendingMessage, result: Option<ChatMessage>): Unit {
        if (let Some(item) <- result) {
            if (this.valid(item, target) && item.senderId == target.currentUserId &&
                item.clientMsgId == original.clientMsgId) {
                if (this.indices.get(item.id).isNone()) {
                    this.indices[item.id] = this.history.size
                    this.history.add(item)
                    this.revision += 1
                }
                this.outgoing = None
                return
            }
        }
        this.outgoing = Some(PendingMessage(original.clientMsgId, original.text, true))
    }

    private func compatible(item: ChatMessage, prior: ChatMessage): Bool {
        return item.senderId == prior.senderId &&
            (prior.clientMsgId.isEmpty() || item.clientMsgId.isEmpty() || prior.clientMsgId == item.clientMsgId)
    }

    private func valid(item: ChatMessage, target: ChatTarget): Bool {
        if (item.conversationId != target.conversationId ||
            item.id.trim().isEmpty() || item.senderId.trim().isEmpty()) {
            return false
        }
        if (let Some(index) <- this.indices.get(item.id)) {
            return this.compatible(item, this.history[index])
        }
        return true
    }
}
