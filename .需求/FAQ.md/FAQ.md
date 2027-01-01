# JobsIM 常见问题

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、聊天消息怎样防止丢失？](#message-loss)
- [二、弱网下重试为什么不会多出一条消息？](#weak-network-dedup)
- [三、JobsIM 现在使用什么通信协议？](#transport-stack)
- [四、JobsIM 用的是 SIP 吗？](#is-jobsim-sip)
- [五、SIP 现在被淘汰了吗？](#is-sip-obsolete)
- [六、JobsIM 的方案和 SIP，哪个更适合？](#jobsim-versus-sip)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：31（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

这里回答 JobsIM 的消息可靠性和通信选型问题。自托管实例部署后，可从官网的「常见问题」查看，Web 客户端也可从设置打开。[项目首页](../../README.md) · [现行需求](../README.md)

## 一、<span id="message-loss">聊天消息怎样防止丢失？</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- **发送端先落盘。** 新消息进入本地待发队列（Outbox）后才提交。队列保存原始请求及消息 ID，网络中断或进程退出后仍能查原单。各端首次入队的联网要求见下一节。
- **服务端先提交。** 消息、会话序号与同步事件记录写入 [**PostgreSQL**](https://www.postgresql.org/) 的同一个事务。成功提交后才返回接受结果。服务端已接受、接收设备已送达和用户已读是三个独立状态。[服务端写入](../../项目代码/服务端代码/Go/message.go#L373) · [弱网收发合同](../IM需求明细表.md/IM需求明细表.md#weak-network-message-contract)
- **接收端断点补拉。** 客户端按最后一次已持久化的同步游标补齐，正文与游标随权威同步一起提交。通知漏掉也能重拉。游标过期时按当前权限用权威快照重建。[弱网消息时序](../IM通信方式图解.md/IM通信方式图解.md#weak-network-message-flow)

防丢链路覆盖正常存储条件下的网络中断、进程退出和同步遗漏。只存在于原设备的待发消息需要该设备的本地库仍可用。服务端存储损坏或整机丢失时，能恢复到哪个时间点取决于该实例的备份与灾备配置。[正式灾备合同](../IM需求明细表.md/IM需求明细表.md#disaster-recovery-requirements)

## 二、<span id="weak-network-dedup">弱网下重试为什么不会多出一条消息？</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

例如，服务器已经保存了“收到”，但成功回包在切网时丢了。客户端可带上原会话、原请求体与原 `clientMsgId` 查询结果，查到后用已接受消息更新原待发记录。若重投同一请求，数据库用 `(sender_id, client_msg_id)` 唯一约束限制为一条逻辑消息。同一发送者和 ID 对应同一内容时返回原结果，换内容或换会话会发生冲突。连续新发两次相同文字会得到两个 ID，属于两条消息。未提交的原请求若遇到发送资格或恢复代际失效，会被服务端拒绝。[原结果查询](../../项目代码/服务端代码/Go/mentions_announcements.go#L524) · [发送幂等](../../项目代码/服务端代码/Go/message.go#L289) · [数据库约束](../../项目代码/服务端代码/Go/migrations.go#L34)

| 端 | 普通消息的首次入队和弱网恢复 |
| --- | --- |
| [**iOS**](https://developer.apple.com/ios/) | 已有可用发送准入时可离线入队。点待发消息可查单或重试原消息，重试先查原结果。 [发送与查单](../../项目代码/大前端代码/移动端代码/iOS/JobsIM/Services/IMSession/IMSession.swift#L1489) |
| Web | 已打开且有发送准入的会话可离线入队。发请求前持久记录发送尝试。用户点待发项重试时，已尝试的原单先查结果，查无后才沿原 ID 提交。 [发送与重试](../../项目代码/大前端代码/PC／Web端代码/Web/Src/App.tsx#L1495) |
| [**Android**](https://developer.android.com/) | 已有可用发送准入时可离线入队，未获准入时保留草稿。待发消息支持原单查询，重试先查原结果。 [发送与重试](../../项目代码/大前端代码/移动端代码/Android/app/src/main/java/com/jobs/im/ChatModel.kt) |
| [**HarmonyOS**](https://developer.huawei.com/consumer/cn/) | 已有可用发送准入时可离线入队，未获准入时保留草稿。待发消息支持原单查询，重试先查原结果。 [提交与核对](../../项目代码/大前端代码/移动端代码/HarmonyOS/entry/src/main/ets/pages/Index.ets) |
| CLI | 已登录的命令行会话可以使用缓存准入离线入队。缺少准入时先保留草稿，启动登录仍需联网。 `reconcile` 只查询，`retry` 在服务端明确查无后重投原请求。 [入队与重试](../../项目代码/大前端代码/CLI端代码/cmd/jobsim/local.go#L67) |

Chrome 的 TLS／WSS 专项已有硬断线后恢复、按原 ID 查单且界面最终只有一条的记录。五端真机弱网、强退、满盘等组合场景仍以专项验收台账为准。[实测记录](../../.项目相关报告/资产盘点/README.md#foreground-live-sync) · [弱网专项](../IM功能验收表.md/IM功能验收表.md#weak-network-cases)

## 三、<span id="transport-stack">JobsIM 现在使用什么通信协议？</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 链路 | 当前选型与用途 |
| --- | --- |
| 客户端提交与补拉 | [**HTTPS**](https://www.rfc-editor.org/rfc/rfc9110.html#name-https-uri-scheme) API。聊天发送、结果查询和同步使用 HTTP 请求，应用结构化数据通常是 JSON。五端可复用同一套服务接口和访问控制，连接断开后按游标重试拉取。 |
| 前台及时发现更新 | Web、iOS、Android 和 HarmonyOS 使用加密的 [**WebSocket**](https://www.rfc-editor.org/info/rfc6455/)（WSS）接收更新提示，再走 HTTPS 补拉。WSS 不通时回退到 HTTPS 轮询。[命令行用户端](../../项目代码/大前端代码/CLI端代码/README.md#terminal-chat)支持单聊和群聊。进入会话时同步一次，之后输入 `/sync` 补收新消息。 |
| 服务端内部事件传递 | [**NATS JetStream**](https://docs.nats.io/concepts/jetstream) 传递持久同步事件的引用。发布工作进程在数据库事务外等待确认，以连续确认的前缀推进发布位置。 |
| 前台一对一通话 | HTTPS 提供身份、邀请、应答及挂断信令，[**WebRTC**](https://www.w3.org/TR/webrtc/) 传输实时音视频。iOS、Web 和 [CLI](../../项目代码/大前端代码/CLI端代码/README.md#cli-calls) 可以语音或视频通话，Android 和 HarmonyOS 可视频通话。语音只需音频设备，视频另需摄像头。CLI 用本机浏览器检测，检测不通过就不拨号、不接听。按实例配置使用 STUN 探测或 TURN 中继。 |

长连接让前台更快发现消息。提交和断线补拉走既有 HTTPS 路径，便于浏览器、移动端和命令行复用，也便于自托管环境沿用自己的域名与证书配置。[实时提示实现](../../项目代码/服务端代码/Go/sync_live.go) · [后端同步说明](../../项目代码/服务端代码/Go/README.md) · [各端实时覆盖](../../.项目相关报告/资产盘点/README.md#foreground-live-sync)

## 四、<span id="is-jobsim-sip">JobsIM 用的是 SIP 吗？</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

JobsIM 的日常聊天走 HTTPS 与 WSS，应用内实时通话走 HTTPS 信令和 WebRTC 媒体。SIP（Session Initiation Protocol，会话发起协议）是用于建立、修改和结束语音、视频等实时会话的信令协议，也有 `MESSAGE` 即时消息扩展。[SIP 基础规范 RFC 3261](https://datatracker.ietf.org/doc/html/rfc3261) · [SIP MESSAGE 扩展 RFC 3428](https://www.rfc-editor.org/info/rfc3428/) · [JobsIM 基础版通话合同](../IM需求明细表.md/IM需求明细表.md#single-node-sync-webrtc)

## 五、<span id="is-sip-obsolete">SIP 现在被淘汰了吗？</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

SIP 仍用于运营商与企业语音互通。运营商 IMS（IP 多媒体子系统）的呼叫控制仍有 SIP 规范，ETSI 发布于 2026 年 8 月的 3GPP Release 18 规范就是一例。企业侧 Microsoft Teams Phone Direct Routing 用 SIP over TLS 在会话边界控制器与 SIP 代理之间传递信令，并用单独的媒体通道传输音视频。[ETSI TS 124 229 V18.11.0](https://www.etsi.org/deliver/etsi_ts/124200_124299/124229/18.11.00_60/ts_124229v181100p.pdf) · [Teams Phone Direct Routing](https://learn.microsoft.com/en-us/microsoftteams/direct-routing-protocols)

## 六、<span id="jobsim-versus-sip">JobsIM 的方案和 SIP，哪个更适合？</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- **做 JobsIM 这样的多端持久聊天**，当前方案更贴合目标。应用能直接对消息、附件、离线补齐及去重定义统一行为。接入 SIP 的 `MESSAGE` 扩展仍需另做这些业务机制。[JobsIM 同步与投递](../IM后端架构表.md/IM后端架构表.md#weak-network-delivery-architecture) · [SIP MESSAGE 扩展](https://www.rfc-editor.org/info/rfc3428/)
- **做电话互通或接入现有企业语音系统**，SIP 更合适，因为可对接已使用 SIP 的运营商、企业交换系统与会话边界控制器。[Teams 的 SIP 接入](https://learn.microsoft.com/en-us/microsoftteams/direct-routing-protocols)
- **做 App 内实时通话**，JobsIM 基础版采用 WebRTC。它面向低延迟双向媒体，提供传输加密、带宽适应和丢包反馈。ICE 用来选择双方可用的网络路径，直连受限时可由实例配置的 TURN 中继。跨网体验取决于网络和中继可用性。多人会议和电话互通另行规划。[W3C WebRTC](https://www.w3.org/TR/webrtc/) · [IETF WebRTC 传输规范](https://www.rfc-editor.org/rfc/rfc8835.html) · [JobsIM 基础版通话合同](../IM需求明细表.md/IM需求明细表.md#single-node-sync-webrtc)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
