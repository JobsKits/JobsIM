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
    return Array.from(this.history.values()).concat(Array.from(this.confirmedSends.values()));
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
      if (items.some((item: ChatMessage) => !this.valid(item, target))) {
        this.loadFailed = true;
        return;
      }
      items.forEach((item: ChatMessage) => {
        this.history.set(item.id, item);
        this.confirmedSends.delete(item.id);
        if (this.pending && item.senderId === target.currentUserId &&
          item.clientMsgId === this.pending.clientMsgId) {
          this.pending = undefined;
          this.sendRequest += 1;
        }
      });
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
    return this.active !== undefined && this.pending === undefined && text.trim().length > 0;
  }

  send(text: string): boolean {
    const target = this.active;
    if (!target || !this.canSend(text)) {
      return false;
    }
    const original: PendingMessage = { clientMsgId: this.createId(), text: text, failed: false };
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
      if (this.history.has(item.id)) {
        this.history.set(item.id, item);
      } else {
        // Use history order when the server includes this send in its next list.
        this.confirmedSends.set(item.id, item);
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
      message.id.trim().length > 0 && message.senderId.trim().length > 0;
  }
}
