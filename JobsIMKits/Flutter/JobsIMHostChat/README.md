# JobsIM Flutter 宿主聊天

宿主依赖 `jobsim_host_chat`，在页面 body 挂载 `JobsIMHostChat` 并实现 `JobsIMTransport`。默认同页展示。传入 `JobsIMOpeningMode.newPage` 时，由 `onNavigate` 打开承载 `JobsIMChatPanel` 的页面，页面导航由宿主选择。

宿主提供会话授权后的消息、图片、打开目标及本地图片选取。若有业务操作，通过目标的 `actions` 插槽展示，由宿主服务维护业务对象和权限。宿主切换账号或接入环境时清空控制器并撤销旧传输。JobsIM 会话与消息服务独立运行。

学术服务平台消费同版本源码副本，发布同步时核对 `pubspec.yaml` 与 `lib/jobsim_host_chat.dart`。包只依赖 Flutter。
