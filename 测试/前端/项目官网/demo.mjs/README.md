# <span id="前言">JobsIM 三期官网交互回归</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、运行](#run)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

按[官网测试说明](../README.md#run)完成构建，使用官网锁定的 Playwright Core 和 Chrome。可以用环境变量 `BROWSER_EXECUTABLE` 指定浏览器。此回归不启动业务服务。

## 一、<span id="run">运行</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

在 JobsIM 工程根运行 `node 测试/前端/项目官网/demo.mjs/demo.mjs`。默认检查[离线首页](../../../../官网/index.html#demo)与 Pages 产物，设置 `JOBSIM_TEST_WEB_DIST` 时核对指定的自托管 Web 构建。检查[三期交互](../../../../需求/IM需求明细表.md/IM需求明细表.md#website-demo)、页面状态隔离、不同屏宽、语言、外观与图形回退。测试使用本机文件响应浏览器请求，不能替代真实部署、真实通信或原生端验收。

三期都从移动端登录页进入。顶部依次提供移动端、PC 端、Web 端。PC 端切换 MacOS、WindowsOS 和 CLI，并记住最近使用的模式。检查手动输入、空白禁发、草稿保留、桌面快捷键、手输 `send 42 文本`、断网重试和窄屏未读提示。切换终端、操作纸飞机和执行只读命令都不能代填或发送消息。

基础版同时显示移动端和 MacOS 的预填登录表单。检查两端分别提交、无游客入口、注册及找回密码校验、找回不出现恢复码、背景延伸至状态栏。核对个人中心头像预览和释放、档案修改、收藏、设置、账号切换和退出确认。窄屏切到 WindowsOS 后可直接登录，刷新回到预填状态。移动端消息超过一屏后，拖动滚动条、滚轮和回到最新消息按钮均可到达底部，来信不打断阅读，自己回复后最后一条消息完整可见。

附件测试使用内存图片、文本文件及项目已有的 WAV 和 MP4 样本，检查手动发送、断网后补发一次、图片预览、下载入口、名片、手填位置和表情。音视频核对草稿、气泡、浏览器元数据、有效时长、预载和重置后地址释放，不自动播放。进阶版另测限时图片，查看前对端不显示文件名和地址，到期后关闭预览、释放地址并检查聊天区与 CLI 历史。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
