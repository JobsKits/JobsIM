import { util } from '@kit.ArkTS';
import { ChatKind, ChatMessage, ChatSession, ChatTarget, PendingMessage } from './ChatSession';

class MessageSource implements IDataSource {
  private session: ChatSession;
  private revision: number = -1;
  private listeners: DataChangeListener[] = [];

  constructor(session: ChatSession) {
    this.session = session;
  }

  totalCount(): number {
    return this.session.messageCount;
  }

  getData(index: number): ChatMessage {
    return this.session.messageAt(index);
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (!this.listeners.includes(listener)) {
      this.listeners.push(listener);
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const index = this.listeners.indexOf(listener);
    if (index >= 0) {
      this.listeners.splice(index, 1);
    }
  }

  refresh(): void {
    if (this.revision === this.session.messageRevision) {
      return;
    }
    this.revision = this.session.messageRevision;
    this.listeners.forEach((listener: DataChangeListener) => listener.onDataReloaded());
  }
}

@ComponentV2
export struct JobsIMDirectChat {
  @Param @Require target: ChatTarget;
  @Event onClose: () => void = () => {};

  build() {
    ChatPanel({ target: this.target, expectedKind: ChatKind.Direct, onClose: this.onClose })
  }
}

@ComponentV2
export struct JobsIMChatRoom {
  @Param @Require target: ChatTarget;
  @Event onClose: () => void = () => {};

  build() {
    ChatPanel({ target: this.target, expectedKind: ChatKind.Group, onClose: this.onClose })
  }
}

@ComponentV2
struct ChatPanel {
  @Param @Require target: ChatTarget;
  @Param @Require expectedKind: ChatKind;
  @Event onClose: () => void = () => {};
  @Local private messageCount: number = 0;
  @Local private pending: PendingMessage | undefined = undefined;
  @Local private draft: string = '';
  @Local private loading: boolean = false;
  @Local private loadFailed: boolean = false;
  @Local private available: boolean = false;
  private visible: boolean = false;
  private session: ChatSession = new ChatSession(
    () => util.generateRandomUUID(true), () => this.renderSession()
  );
  private source: MessageSource = new MessageSource(this.session);

  aboutToAppear(): void {
    this.visible = true;
    this.bindTarget();
  }

  aboutToDisappear(): void {
    this.visible = false;
    this.session.close();
  }

  @Monitor('target')
  onTargetChanged(): void {
    if (this.visible) {
      this.bindTarget();
    }
  }

  private bindTarget(): void {
    this.draft = '';
    this.available = this.session.bind(this.target, this.expectedKind);
  }

  private renderSession(): void {
    this.messageCount = this.session.messageCount;
    this.source.refresh();
    this.pending = this.session.pending;
    this.loading = this.session.loading;
    this.loadFailed = this.session.loadFailed;
  }

  private closePanel(): void {
    this.available = false;
    this.draft = '';
    this.session.close();
    this.onClose();
  }

  private title(): string {
    if (this.available) {
      return this.target.title?.trim() || (this.expectedKind === ChatKind.Group ? '聊天室' : '单聊');
    }
    return this.expectedKind === ChatKind.Group ? '聊天室' : '单聊';
  }

  private canSend(): boolean {
    return this.available && !this.pending && this.session.canSend(this.draft);
  }

  @Builder
  private messageRow(item: ChatMessage) {
    Column({ space: 4 }) {
      if (this.expectedKind === ChatKind.Group) {
        Text(item.senderId === this.target.currentUserId ? '我' : (item.senderName?.trim() || item.senderId))
          .fontSize(13)
          .opacity(0.75)
      }
      Text(item.text)
        .fontSize(16)
        .copyOption(CopyOptions.LocalDevice)
    }
    .alignItems(item.senderId === this.target.currentUserId ? HorizontalAlign.End : HorizontalAlign.Start)
    .width('100%')
    .padding({ top: 8, bottom: 8 })
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text(this.title())
          .layoutWeight(1)
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.available) {
          Button('刷新')
            .height(44)
            .enabled(!this.loading)
            .onClick(() => { void this.session.refresh(); })
        }
        Button('关闭')
          .height(44)
          .onClick(() => this.closePanel())
      }
      .width('100%')

      if (!this.available) {
        Text('会话不可用')
      } else {
        if (this.loading) {
          Text('正在加载历史')
        } else if (this.loadFailed) {
          Text('加载失败，请刷新')
        } else if (this.messageCount === 0) {
          Text('暂无消息')
        }
        List() {
          LazyForEach(this.source, (item: ChatMessage) => {
            ListItem() {
              this.messageRow(item)
            }
          }, (item: ChatMessage) => JSON.stringify([item.conversationId, item.id, item.senderId,
            item.senderName ?? '', item.text]))
        }
        .maintainVisibleContentPosition(true)
        .width('100%')
        .layoutWeight(1)

        if (this.pending) {
          Column({ space: 4 }) {
            Text(this.pending.text).maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
            if (this.pending.failed) {
              Button('发送失败，重试')
                .height(44)
                .onClick(() => this.session.retry())
            } else {
              Text('发送中')
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.End)
        }
        Row({ space: 8 }) {
          TextInput({ text: this.draft, placeholder: '输入消息' })
            .layoutWeight(1)
            .height(44)
            .maxLength(16384)
            .enabled(!this.pending)
            .onChange((value: string) => { this.draft = value; })
          Button('发送')
            .height(44)
            .enabled(this.canSend())
            .onClick(() => {
              if (this.canSend() && this.session.send(this.draft)) {
                this.draft = '';
              }
            })
        }
        .width('100%')
      }
    }
    .width('100%')
    .height('100%')
    .padding(12)
    .alignItems(HorizontalAlign.Start)
  }
}
