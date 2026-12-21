# JobsIMKits Android · Kotlin

## 🔥 <span id="前言">前言</span>

> 当前总行数：31（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

原生 Android View，提供 `JobsIMDirectChatView` 和 `JobsIMChatRoomView`，组件由 Kotlin 实现。可以独立复制和改名，按 Gradle library module 加入 Kotlin 宿主。模块以 Android API 26 为最低系统，使用 JVM 17。验证工具链为 Android SDK 37、AGP 9.3.1 的内置 Kotlin 和 Gradle 9.5.0。[内置 Kotlin 配置](https://developer.android.com/build/migrate-to-built-in-kotlin)

## 接入宿主

把本目录整体复制到宿主的 `Kits/JobsIM Kotlin`。宿主的 `settings.gradle.kts` 在 `pluginManagement` 中提供与宿主一致的 `com.android.library` 插件版本：

```kotlin
include(":jobsimKotlin")
project(":jobsimKotlin").projectDir = file("Kits/JobsIM Kotlin")
```

在宿主 App 模块添加 `implementation(project(":jobsimKotlin"))`。也可在库目录用上述版本的 Gradle 运行 `gradle assembleRelease testDebugUnitTest`。AAR 输出到模块的 `build/outputs/aar/`。

```kotlin
import com.jobs.im.kits.kotlin.ChatTarget
import com.jobs.im.kits.kotlin.JobsIMChatRoomView
import com.jobs.im.kits.kotlin.JobsIMDirectChatView

// container、verifiedId、viewerId 和 authorizedTransport 由宿主提供。
val chat = JobsIMDirectChatView(activity)
container.addView(chat)
chat.setOnClose { container.removeView(chat) }
chat.bind(
    ChatTarget(ChatTarget.Kind.DIRECT, verifiedId, viewerId, "联系协调员", authorizedTransport)
)

// 获授权的群会话使用对应入口。
val room = JobsIMChatRoomView(activity)
room.bind(
    ChatTarget(ChatTarget.Kind.GROUP, verifiedGroupId, viewerId, "工作组", authorizedGroupTransport)
)
```

View 宿主可直接使用上述挂载方式。Compose 宿主可在 `AndroidView` 中创建并调用 `bind`，退出组合或切换目标时释放这个 View。

`ChatTarget.Transport` 由宿主实现。`listMessages(conversationId)` 异步返回从旧到新的当前窗口完整快照。`sendText(conversationId, text, clientMsgId)` 异步返回服务端确认的 `ChatTarget.Message`，同一发送返回相同消息 ID、会话 ID、发送者 ID 和原 `clientMsgId`。群聊历史带 `senderName`。接口调用从主线程发起，宿主应在后台执行网络操作，并在合适的期限内完成 future。

宿主在服务端校验当前身份、业务资源和会话资格。文本发送失败后，界面保留原文本与 `clientMsgId`，用户点重试沿用原请求。刷新历史若查到同一会话、同一发送者与同一 `clientMsgId` 的权威结果，会收起原待发。宿主判断请求结果未知时，可先查原结果，再按服务端的幂等合同处理。组件的待发存在当前 View 内存，宿主可在传输适配器持久化原请求。

使用宿主 Activity 的主题 Context 创建 View。默认资源随系统语言切换，提供简体中文、繁体中文和英文。若宿主另有语言状态，调用 `setLabels { label -> … }` 替换对应文案，返回 `null` 时采用组件资源。宿主决定在当前页挂载还是打开新页，并为面板分配避开系统栏和键盘的可用高度。

组件离开页面或宿主更换账号时，在主线程调用 `close()`。移出父布局也会自动关闭。切换合法会话可再次 `bind`，旧请求即使迟到也无法填入当前 View。关闭后由宿主决定是否取消底层网络操作。

首版提供文本历史与收发、群成员名、发送中和失败重试状态。图片、后台同步、跨进程待发恢复需由宿主扩展。

## 验证

两个 Release AAR 和独立宿主 Debug APK 构建通过。Java、Kotlin 各 8 项单元测试通过，覆盖 10,000 条历史后连续 1,000 次回执、身份冲突恢复、缩窗、清空、重试、迟到结果和文本限制。组件按服务端消息 ID 去重，同一 ID 出现不同发送者或不同的非空 `clientMsgId` 时整页拒收。回执冲突保留原请求供重试。新回执追加到历史末尾，直到服务端快照给出正式次序。

2026-12-20 在 [**Android**](https://developer.android.com/) API 36、37 两个只读模拟器验证长历史。10,000 条消息完整保留，两处视口分别显示 13 行和 17 行。向前补入 7 条并连续发送 32 条后，原索引 5,000 变为 5,007，顶部偏移保持 −17 像素。回执追加复用已有历史，列表按消息 ID 定位阅读位置，同一帧仅恢复一次。在底部刷新时继续跟随最新消息。

此前的宿主 APK 已在 Android API 37 只读模拟器副本运行。实际点开两种语言的单聊与聊天室四个入口，核对文本历史、群成员名称、宿主文案、失败重试、重试后仅一条消息及关闭回宿主。此轮使用宿主传输夹具，真实业务后端与真机另行验收。

许可随模块分发。[Apache-2.0](./LICENSE)
