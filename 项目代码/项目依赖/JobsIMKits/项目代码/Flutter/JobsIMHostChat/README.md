# JobsIM Flutter 宿主聊天

## 🔥 <span id="前言">前言</span>

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

宿主依赖 `jobsim_host_chat`，在页面 body 挂载 `JobsIMHostChat` 并实现 `JobsIMTransport`。默认同页展示。传入 `JobsIMOpeningMode.newPage` 时，由 `onNavigate` 打开承载 `JobsIMChatPanel` 的页面，页面导航由宿主选择。

## 一、<span id="会话界面与交互">会话界面与交互</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

入口默认使用可拖动的蓝底白色耳麦，图形与 Web 的 `createSupportIcon()` 共用 48 × 48 坐标。宿主用 `contactLabel` 提供本地化提示和读屏名称。

空会话提示在消息区居中。输入栏支持一至三行文字，底部留出操作间距，发送按钮使用宿主主题色填充。

鼠标悬停或键盘聚焦时展开入口文字。选择图片后先预览，点击发送再提交。宿主实现 `sendImage` 时将 `JobsIMImage.caption` 作为同一条图片消息的 `text` 发出，重试保留同一个客户端 ID。历史记录提供 `senderName` 和 `hasImage`，组件按消息编号自动加载图片。`selfName` 用作发送中的本人名称。

## 二、<span id="消息传输与账号切换">消息传输与账号切换</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

宿主提供会话授权后的消息、图片、打开目标及本地图片选取。若有业务操作，通过目标的 `actions` 插槽展示，由宿主服务维护业务对象和权限。宿主切换账号或接入环境时清空控制器并撤销旧传输。JobsIM 会话与消息服务独立运行。

切换账号或路由时调用 `controller.close()`。即使旧的 `resolveTarget` 仍在等待，关闭、主动打开另一会话或换用新的控制器都会使旧结果失效。宿主继续负责取消底层请求和校验授权。

历史消息标记 `own: true` 并携带相同的 `clientId` 时，组件立即接受该条确认并允许下一次发送。原请求稍后失败也不会改变新消息状态。历史记录忽略空编号和重复编号，空白回执可按原编号重试。单聊与聊天室即使复用同一个传输对象，切换时也会清空本次会话、关闭所属预览并隔离迟到响应。组件为每个面板保留最多 24 个图片加载结果，按条数限制，Flutter 的全局图片缓存另行管理。

## 三、<span id="测试与宿主接入">测试与宿主接入</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本包目录执行 `flutter test`，运行[会话生命周期测试](./test/chat_lifecycle_test.dart)与[历史和预览测试](./test/chat_history_test.dart)。15 项覆盖关闭后立即重开、新页面导航防连点、原标识重试、历史先确认、5,000 条历史、80 张图片滚动、24 次切换后的逆序响应及停止轮询。

学术服务平台消费同版本源码副本，发布同步时核对 `pubspec.yaml` 与 `lib/jobsim_host_chat.dart`。包只依赖 Flutter。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
