export enum ChatKind {
  Direct,
  Group
}

export interface ChatMessage {
  readonly id: string;
  readonly conversationId: string;
  readonly senderId: string;
  readonly senderName?: string;
  readonly clientMsgId?: string;
  readonly text: string;
}

export interface ChatTransport {
  /** 当前授权窗口的完整快照，按从旧到新排序。 */
  listMessages(conversationId: string): Promise<ChatMessage[]>;
  sendText(conversationId: string, text: string, clientMsgId: string): Promise<ChatMessage>;
}

export interface ChatTarget {
  readonly kind: ChatKind;
  readonly conversationId: string;
  readonly currentUserId: string;
  readonly title?: string;
  readonly transport: ChatTransport;
}

export interface PendingMessage {
  readonly clientMsgId: string;
  readonly text: string;
  readonly failed: boolean;
}

export class ChatSession {
  private generation: number = 0;
  private sendRequest: number = 0;
  private active?: ChatTarget;
  private history: Map<string, ChatMessage> = new Map<string, ChatMessage>();
  private confirmedSends: Map<string, ChatMessage> = new Map<string, ChatMessage>();
  private ordered: ChatMessage[] = [];
  private revision: number = 0;
  private createId: () => string;
  private render: () => void;
  pending?: PendingMessage;
  loading: boolean = false;
  loadFailed: boolean = false;

  constructor(createId: () => string, render: () => void) {
    this.createId = createId;
    this.render = render;
  }

  get messages(): ChatMessage[] {
    return this.ordered.slice();
  }

  get messageRevision(): number {
    return this.revision;
  }

  get messageCount(): number {
    return this.ordered.length;
  }

  messageAt(index: number): ChatMessage {
    return this.ordered[index];
  }

  bind(target: ChatTarget, expectedKind: ChatKind): boolean {
    this.close();
    if (target.kind !== expectedKind || !target.conversationId.trim() || !target.currentUserId.trim()) {
      return false;
    }
    this.active = target;
    void this.refresh();
    return true;
  }

  close(): void {
    this.generation += 1;
    this.active = undefined;
    this.history.clear();
    this.confirmedSends.clear();
    this.ordered = [];
    this.revision += 1;
    this.pending = undefined;
    this.loading = false;
    this.loadFailed = false;
    this.render();
  }

  async refresh(): Promise<void> {
    const target = this.active;
    if (!target || this.loading) {
      return;
    }
    const generation = this.generation;
    this.loading = true;
    this.loadFailed = false;
    this.render();
    try {
      const items = await target.transport.listMessages(target.conversationId);
      if (this.generation !== generation) {
        return;
      }
      const next = new Map<string, ChatMessage>();
      for (const item of items) {
        if (!this.valid(item, target) || !this.compatible(item, next.get(item.id))) {
          this.loadFailed = true;
          return;
        }
        next.set(item.id, item);
      }
      // 冲突页不能确认任何待发消息，也不能覆盖最后一份有效历史。
      this.history = next;
      this.ordered = Array.from(next.values());
      this.ordered.forEach((item: ChatMessage) => {
        this.confirmedSends.delete(item.id);
        if (this.pending && item.senderId === target.currentUserId &&
          item.clientMsgId === this.pending.clientMsgId) {
          this.pending = undefined;
          this.sendRequest += 1;
        }
      });
      this.confirmedSends.forEach((item: ChatMessage) => {
        this.ordered.push(item);
      });
      this.revision += 1;
    } catch (_) {
      if (this.generation === generation) {
        this.loadFailed = true;
      }
    } finally {
      if (this.generation === generation) {
        this.loading = false;
        this.render();
      }
    }
  }

  canSend(text: string): boolean {
    if (!this.active || this.pending || text.length > 16384 || !text.trim()) {
      return false;
    }
    // UTF-8 字节上限由会话核心执行，避免宿主直接调用绕过输入框限制。
    let bytes = 0;
    for (let index = 0; index < text.length; index++) {
      const point = text.codePointAt(index) ?? 0;
      if (point > 0xffff) {
        bytes += 4;
        index += 1;
      } else {
        bytes += point < 0x80 ? 1 : (point < 0x800 ? 2 : 3);
      }
      if (bytes > 16384) {
        return false;
      }
    }
    return true;
  }

  send(text: string): boolean {
    const target = this.active;
    if (!target || !this.canSend(text)) {
      return false;
    }
    const clientMsgId = this.createId();
    if (!clientMsgId.trim()) {
      return false;
    }
    const original: PendingMessage = { clientMsgId: clientMsgId, text: text, failed: false };
    void this.transmit(target, original);
    return true;
  }

  retry(): void {
    if (this.active && this.pending?.failed) {
      void this.transmit(this.active, this.pending);
    }
  }

  private async transmit(target: ChatTarget, original: PendingMessage): Promise<void> {
    const generation = this.generation;
    const request = ++this.sendRequest;
    this.pending = { clientMsgId: original.clientMsgId, text: original.text, failed: false };
    this.render();
    try {
      const item = await target.transport.sendText(target.conversationId, original.text, original.clientMsgId);
      if (this.generation !== generation || this.sendRequest !== request) {
        return;
      }
      if (!this.valid(item, target) || item.senderId !== target.currentUserId ||
        item.clientMsgId !== original.clientMsgId) {
        throw new Error('Unexpected chat receipt');
      }
      if (!this.history.has(item.id) && !this.confirmedSends.has(item.id)) {
        this.confirmedSends.set(item.id, item);
        this.ordered.push(item);
        this.revision += 1;
      }
      this.pending = undefined;
    } catch (_) {
      if (this.generation === generation && this.sendRequest === request) {
        this.pending = { clientMsgId: original.clientMsgId, text: original.text, failed: true };
      }
    } finally {
      if (this.generation === generation && this.sendRequest === request) {
        this.render();
      }
    }
  }

  private valid(message: ChatMessage, target: ChatTarget): boolean {
    return message.conversationId === target.conversationId &&
      message.id.trim().length > 0 && message.senderId.trim().length > 0 &&
      this.compatible(message, this.history.get(message.id) ?? this.confirmedSends.get(message.id));
  }

  private compatible(item: ChatMessage, prior?: ChatMessage): boolean {
    return !prior || (item.senderId === prior.senderId &&
      (!prior.clientMsgId || !item.clientMsgId || prior.clientMsgId === item.clientMsgId));
  }
}
