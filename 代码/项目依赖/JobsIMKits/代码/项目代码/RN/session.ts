export interface ChatMessage {
  id: string
  conversationId: string
  senderId: string
  senderName?: string
  clientMsgId?: string
  text: string
}

export interface Transport {
  listMessages(conversationId: string): Promise<readonly ChatMessage[]>
  sendText(conversationId: string, text: string, clientMsgId: string): Promise<ChatMessage>
}

export interface ChatTarget {
  kind: 'direct' | 'group'
  conversationId: string
  currentUserId: string
  title: string
  transport: Transport
}

interface Request { text: string, clientMsgId: string }
export interface Snapshot {
  messages: readonly ChatMessage[]
  pending?: Request
  state: 'loading' | 'ready' | 'sending' | 'sendFailed' | 'loadFailed'
}

let serial = 0

// 每次挂载绑定一份授权。请求结束后先检查版本，再修改画面。
export class ChatSession {
  private readonly target: ChatTarget
  private readonly publish: (value: Snapshot) => void
  private snapshot: Snapshot = { messages: [], state: 'ready' }
  private revision = 0
  private closed = false

  constructor(target: ChatTarget, publish: (value: Snapshot) => void) {
    if (!target.conversationId.trim() || !target.currentUserId.trim()) throw Error('Missing identity')
    this.target = { ...target }
    this.publish = publish
  }

  close() {
    this.closed = true
    this.revision++
  }

  private update(value: Snapshot) {
    this.snapshot = value
    this.publish(value)
  }

  private merge(rows: readonly ChatMessage[]) {
    const messages = new Map<string, ChatMessage>()
    for (const row of rows) {
      if (row.conversationId !== this.target.conversationId || !row.id.trim() ||
          !row.senderId.trim() || typeof row.text !== 'string') throw Error('Invalid message')
      const old = messages.get(row.id)
      if (old && (old.senderId !== row.senderId ||
          (old.clientMsgId && row.clientMsgId && old.clientMsgId !== row.clientMsgId))) {
        throw Error('Conflicting message')
      }
      messages.set(row.id, { ...row })
    }
    return [...messages.values()]
  }

  async refresh() {
    if (this.closed || this.snapshot.state === 'sending') return
    const version = ++this.revision
    const { pending, messages } = this.snapshot
    this.update({ messages, pending, state: 'loading' })
    try {
      const rows = await this.target.transport.listMessages(this.target.conversationId)
      if (version !== this.revision) return
      const history = this.merge(rows)
      const unresolved = pending && !history.some(row => row.senderId === this.target.currentUserId &&
        row.clientMsgId === pending.clientMsgId)
      this.update(unresolved ? { messages: history, pending, state: 'sendFailed' }
        : { messages: history, state: 'ready' })
    } catch {
      if (version === this.revision) this.update({ messages, pending, state: 'loadFailed' })
    }
  }

  async send(input: string) {
    const text = input.trim()
    if (this.closed || this.snapshot.state !== 'ready' || !text || text.length > 4000) return
    const clientMsgId = [Date.now(), ++serial, Math.random().toString(36).slice(2)].join('-')
    await this.submit({ text, clientMsgId })
  }

  async retry() {
    if (!this.closed && this.snapshot.pending && this.snapshot.state === 'sendFailed') {
      await this.submit(this.snapshot.pending)
    }
  }

  private async submit(pending: Request) {
    const version = ++this.revision
    const { messages } = this.snapshot
    const { transport, conversationId, currentUserId } = this.target
    this.update({ messages, pending, state: 'sending' })
    try {
      const row = await transport.sendText(conversationId, pending.text, pending.clientMsgId)
      if (version !== this.revision) return
      if (row.senderId !== currentUserId || row.clientMsgId !== pending.clientMsgId) throw Error('Wrong receipt')
      this.update({ messages: this.merge([...messages, row]), state: 'ready' })
    } catch {
      if (version === this.revision) this.update({ messages, pending, state: 'sendFailed' })
    }
  }
}
