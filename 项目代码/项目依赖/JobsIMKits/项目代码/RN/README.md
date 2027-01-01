# JobsIMKits · React Native

用 npm 安装本目录的本地包，宿主提供 React 与 React Native。可运行的 [Expo 示例](../../.测试/接入验证/RN/App.tsx) 展示两种会话。该组件只处理文本和当前窗口的内存状态。

```tsx
import { JobsIMChatRoomView, type ChatTarget } from '@jobs/im-kits'

export function Room({ target }: { target: ChatTarget }) {
  return <JobsIMChatRoomView target={target} />
}
```

- 群聊使用 `kind: 'group'`，单聊使用 `kind: 'direct'` 和 `JobsIMDirectChatView`。将组件放入有可用高度的容器，宿主处理键盘和安全区。
- 登录后由宿主在服务端验证账号与会话资格，再构建 [ChatTarget](./session.ts)。在当前会话复用同一对象，切换用户、会话或授权时换新对象。卸载会丢弃草稿和待发，忽略迟到结果。
- `listMessages` 按时间升序返回窗口快照。`sendText` 返回服务端确认的消息，保留原会话、发送人和请求编号。宿主应按这三个字段做幂等处理。未知结果可先刷新，仍未确认时沿用原请求重试。
- 在本目录运行 `node --test session.test.mjs`，使用 Node.js 24 或更高版本。测试使用合成数据。
