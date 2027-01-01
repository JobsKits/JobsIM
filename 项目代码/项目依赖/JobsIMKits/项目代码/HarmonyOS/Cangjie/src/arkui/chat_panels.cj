package jobsimkitschats.arkui

import jobsimkitschats.*
import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*
import std.unicode.*

public class ChatConfig {
    public let target: ChatTarget
    public let makeClientId: () -> String
    public let onClose: () -> Unit

    public init(target: ChatTarget, makeClientId: () -> String, onClose: () -> Unit) {
        this.target = target
        this.makeClientId = makeClientId
        this.onClose = onClose
    }
}

@Component
public class JobsIMDirectChat {
    let config: ChatConfig

    func build() {
        ChatPanel(config: this.config, kind: ChatKind.Direct)
    }
}

@Component
public class JobsIMChatRoom {
    let config: ChatConfig

    func build() {
        ChatPanel(config: this.config, kind: ChatKind.Group)
    }
}

@Component
class ChatPanel {
    let config: ChatConfig
    let kind: ChatKind

    @State var messages: Array<ChatMessage> = []
    @State var draft: String = ""
    @State var available: Bool = false
    @State var loading: Bool = false
    @State var loadFailed: Bool = false
    @State var pendingText: String = ""
    @State var sendFailed: Bool = false

    var session: Option<ChatSession> = None
    var messageRevision: Int64 = -1

    protected override func aboutToAppear(): Unit {
        let active = ChatSession(this.config.makeClientId, { => this.renderSession() })
        this.messageRevision = -1
        this.session = Some(active)
        this.available = active.bind(this.config.target, this.kind)
    }

    protected override func aboutToDisappear(): Unit {
        this.endSession()
    }

    func renderSession(): Unit {
        if (let Some(active) <- this.session) {
            if (this.messageRevision != active.messageRevision()) {
                this.messageRevision = active.messageRevision()
                this.messages = active.messages()
            }
            this.loading = active.loading()
            this.loadFailed = active.loadFailed()
            if (let Some(pending) <- active.pending()) {
                this.pendingText = pending.text
                this.sendFailed = pending.failed
            } else {
                this.pendingText = ""
                this.sendFailed = false
            }
        }
    }

    func endSession(): Unit {
        this.available = false
        this.draft = ""
        if (let Some(active) <- this.session) {
            active.close()
            this.session = None
        }
    }

    func refresh(): Unit {
        if (let Some(active) <- this.session) {
            active.refresh()
        }
    }

    func send(): Unit {
        if (let Some(active) <- this.session) {
            if (active.send(this.draft)) {
                this.draft = ""
            }
        }
    }

    func retry(): Unit {
        if (let Some(active) <- this.session) {
            active.retry()
        }
    }

    func title(): String {
        if (this.available && !this.config.target.title.trim().isEmpty()) {
            return this.config.target.title
        }
        return if (this.kind.isGroup()) { "聊天室" } else { "单聊" }
    }

    func senderName(item: ChatMessage): String {
        if (item.senderId == this.config.target.currentUserId) {
            return "我"
        }
        return if (item.senderName.trim().isEmpty()) { item.senderId } else { item.senderName }
    }

    @Builder
    func messageRow(item: ChatMessage): Unit {
        Column(space: 4) {
            if (this.kind.isGroup()) {
                Text(this.senderName(item)).fontSize(13)
            }
            Text(item.text).fontSize(16)
        }
        .width(100.percent)
        .alignItems(if (item.senderId == this.config.target.currentUserId) {
            HorizontalAlign.End
        } else {
            HorizontalAlign.Start
        })
        .padding(top: 8.vp, bottom: 8.vp)
    }

    func build() {
        Column(space: 8) {
            Row(space: 8) {
                Text(this.title()).fontSize(18).fontWeight(FontWeight.Medium).layoutWeight(1).maxLines(1)
                if (this.available) {
                    Button("刷新").height(44).enabled(!this.loading).onClick({ _ => this.refresh() })
                }
                Button("关闭").height(44).onClick({ _ =>
                    this.endSession()
                    this.config.onClose()
                })
            }
            .width(100.percent)

            if (!this.available) {
                Text("会话不可用")
            } else {
                if (this.loading) {
                    Text("正在加载历史")
                } else if (this.loadFailed) {
                    Text("加载失败，请刷新")
                } else if (this.messages.isEmpty()) {
                    Text("暂无消息")
                }

                Scroll() {
                    Column() {
                        ForEach(this.messages, itemGeneratorFunc: { item: ChatMessage, _: Int64 =>
                            this.messageRow(item)
                        }, keyGeneratorFunc: { item: ChatMessage, _: Int64 => item.id })
                    }
                    .width(100.percent)
                }
                .width(100.percent)
                .layoutWeight(1)

                if (!this.pendingText.isEmpty()) {
                    Column(space: 4) {
                        Text(this.pendingText).maxLines(3)
                        if (this.sendFailed) {
                            Button("发送失败，重试").height(44).onClick({ _ => this.retry() })
                        } else {
                            Text("发送中")
                        }
                    }
                    .width(100.percent)
                    .alignItems(HorizontalAlign.End)
                }

                Row(space: 8) {
                    TextInput(text: this.draft, placeholder: "输入消息")
                        .layoutWeight(1)
                        .height(44)
                        .enabled(this.pendingText.isEmpty())
                        .onChange({ value: String => this.draft = value })
                    Button("发送")
                        .height(44)
                        .enabled(this.pendingText.isEmpty() && ChatSession.acceptsText(this.draft))
                        .onClick({ _ => this.send() })
                }
                .width(100.percent)
            }
        }
        .width(100.percent)
        .height(100.percent)
        .padding(12)
        .alignItems(HorizontalAlign.Start)
    }
}
