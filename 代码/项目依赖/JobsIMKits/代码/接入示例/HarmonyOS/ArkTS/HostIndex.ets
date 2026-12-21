import { ChatKind, ChatMessage, ChatTarget, ChatTransport } from 'jobsim_kits';
import { PortableChat } from './PortableChat';

class FixtureTransport implements ChatTransport {
  async listMessages(conversationId: string): Promise<ChatMessage[]> {
    const saved: ChatMessage = {
      id: 'one',
      conversationId: conversationId,
      senderId: 'peer',
      senderName: '同事',
      text: '一条历史消息'
    };
    return [saved, saved];
  }

  async sendText(conversationId: string, text: string, clientMsgId: string): Promise<ChatMessage> {
    return { id: clientMsgId, conversationId: conversationId, senderId: 'me', clientMsgId: clientMsgId, text: text };
  }
}

@Entry
@ComponentV2
struct Index {
  private transport: ChatTransport = new FixtureTransport();
  private direct: ChatTarget = {
    kind: ChatKind.Direct,
    conversationId: 'test-direct',
    currentUserId: 'me',
    title: '同事',
    transport: this.transport
  };
  private room: ChatTarget = {
    kind: ChatKind.Group,
    conversationId: 'test-room',
    currentUserId: 'me',
    title: '协作聊天室',
    transport: this.transport
  };

  build() {
    Column() {
      PortableChat({ direct: this.direct, room: this.room })
    }
    .width('100%')
    .height('100%')
  }
}
