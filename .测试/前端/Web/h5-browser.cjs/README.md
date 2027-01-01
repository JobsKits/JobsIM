# <span id="前言">H5 浏览器专项</span>

![JobsIM](../../../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、运行与范围](#jobs-toc-heading-2)
- [二、证据边界](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与范围 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

运行 `node h5-browser.cjs`，从脚本位置解析工程。需要已准备的 Web 依赖、Playwright 与 Chrome；`JOBSIM_PLAYWRIGHT_MODULE`、`BROWSER_EXECUTABLE` 可指定已有工具，`JOBSIM_H5_OUTPUT` 指定本轮新报告目录。入口启动私有随机端口 Vite，由[测试接口夹具](../会话接口夹具.cjs)响应浏览器请求。

覆盖 320／390／430 竖屏和 844 横屏、真实触控点击、发送／返回／认证／设置、三档字号与十语言、三主题、可见视口 300 与布局和可见视口同时缩到 230、偏移／捏合、附件选择、合成麦克风录音预览与取消、短视口消息阅读区、滚到完整且无遮挡的消息文字行和可见已读裁剪。监听全部 pageerror，异常使套件失败。

当日移动回归另覆盖好友按申请人清零、星标折叠与账号隔离、群目录与即时发信、位置的等待与原单重试、撤回计时、头像轮播二次下拉限位、工具面板和时间线联动、相册视频分片与中断恢复，以及按住录音松手发送。附件选取使用真实 Chromium 文件选择器，位置与后端确认由夹具提供。

设置用例从真实齿轮进入，覆盖 iOS 分组、组头折叠、语言子页、字号底部面板、返回与刷新、通知预览、隐私开关读回和群邀请丢响应后沿原 ID 重试。账号切换页覆盖登录失败后返回、注册返回和找回密码。绑定开关全关时，找回密码应在原页面显示「联系 JobsIM 客服」，关闭或返回登录不打开新页面。涉及服务器的调用由同源接口夹具响应。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、证据边界 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[2026-11-18 原件与最终摘要](../../../../.项目相关报告/测试/前端/Web/20261118-H5适配/summary.json)保留阅读区修前 23 过／2 失败与修后 52 过；另有 self-state、桌面 browser、类型检查和私有构建日志。截图已实际查看。套件计数分别记录，不合并为需求验收总数。

Chrome 移动与触控模拟、显式 visualViewport 夹具不等于 iOS／Android 真机键盘或刘海安全区；合成麦克风使用真实 MediaRecorder，但不是物理麦克风或公网 HTTPS 验收。

<a id="🔚" href="#前言">回到首页</a>
