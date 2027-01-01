# JobsIM · 离线预览双向核对

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、按本轮改动核对](#change)
- [二、检查范围](#coverage)
- [三、内部改动的核对依据](#evidence)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：27（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

查看效果直接打开[本期 UI](../../../.UI/index.html)。下面的命令供维护者使用，从本期根目录运行，使用 Node.js 24、[官网](../../../.官网/package-lock.json)与 [Web](../../../项目代码/大前端代码/PC／Web端代码/Web/package-lock.json)的锁定依赖。浏览器回归还需本机 Chrome。

## 一、<span id="change">按本轮改动核对</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

工作区有旧改动时，在编辑前记录外部快照，每期单独保存。在同一终端执行后续检查。

```sh
baseline="$(mktemp)"
node .测试/前端/离线预览/parity.mjs --snapshot > "$baseline"
```

对照[页面和客户端](../../../.UI/README.md#screens)，从最低受影响期开始改。共用交互在[官网场景](../../../.官网/Src/demo.js)，分期入口、模拟数据和适配层在 [UI/Src](../../../.UI/Src/)。管理和搜索直接打包本期 Web 组件。只改源文件，按本期实际依赖重建。

```sh
node .UI/build.mjs
node .测试/前端/离线预览/parity.mjs --since "$baseline"
node --test .测试/前端/离线预览/parity.test.mjs
node .测试/前端/离线预览/browser.mjs
```

开工时干净且还未提交，可省略快照，第二条改为 `node .测试/前端/离线预览/parity.mjs`。提交后用 `--base <开工前提交>` 核对本轮全部改动。在两个版本分别执行，并按照[官网验收](../../../AGENTS.md#checks)核对三期演示，逐端记录真实客户端的实测结果与待验项。

## 二、<span id="coverage">检查范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- [构建](../../../.UI/build.mjs)加 `--check` 在内存重建，逐字节核对成品。禁止引入真实业务网络和会话存储。初次增加整套 UI 时允许以原有前端为基准。
- [双向检查](./parity.mjs)按移动、桌面、Web、管理、CLI 查找未配对改动。共用组件按实际打包输入与变化的成品核对。预览导航和样例数据不充当正式端改动。路径和代码差异只能帮助定位遗漏，界面、交互、权限、文案与恢复行为须逐端核验。

- 手机版单聊打开「分享已读状态」后，模拟断网、对端待发与恢复。对端消息只出现一次，手机等待确认时不提示重试，对端随后自动显示双勾。页面不访问真实回执服务。
- [浏览器回归](./browser.mjs)只复制运行文件到改名的临时目录，断网逐页操作，检查外部请求、消息收发、管理端搜索开关即时保存、查找定位、十语与宽窄屏。展开日志明细后，逐语核对标题和工具栏提示，确认条件、排查码与展开状态保留。设置 `JOBSIM_UI_SHOTS=.项目相关报告/资产盘点/离线预览` 可保留截图。标准版另查设备与会员上限联动。
- 在 1440 和 320 像素下从「管理端 → 设置 → 内部日志平台」进入，核对管理员默认视图与近 15 分钟时段。选「消息服务」点 503，展开明细，检查 12 段分布。切到 4xx、全部、单条排查码后分别核对命中，改查 599 验证空态，再查身份认证 401 和清空。用[管理员直达入口](../../../.UI/管理端.html#admin-section-support-logs)核对身份认证 503。独立客服演示只显示两套已授权样例视图。离线测试不访问真实日志服务。
- 在管理端点消息发送失败、按故障汇总反筛、展开当前请求与相邻操作，验证规则建议、提交并解决工单、配置并确认 5xx 告警。另测网络自报、用户与版本组合、时段前后切换、柱状图、收藏和清除条件。客服不显示用户筛选及相邻账号操作。
- [CI](../../../.github/workflows/CI.yml)在 Web 构建后运行[同步测试](./parity.test.mjs)与成品核对。分支推送和拉取请求有有效比较基线时执行双向检查。浏览器操作和真机验收单独执行。

## 三、<span id="evidence">内部改动的核对依据</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

只有行为确实未变且检查报告缺少配对时，才在本节按本次差异新增记录。分别用「无可见变化」和「验证依据」开头，接中文冒号和至少八个字的具体说明。逐个用反引号标出未配对文件在本期仓内的完整相对路径。给双向检查加 `--evidence .测试/前端/离线预览/README.md`。历史说明不能复用，涉及可见变化必须同步实现。

- 无可见变化：`.官网/Src/demo.js` 中仅调整内部日志平台使用的标题和引导语。移动、桌面、普通 Web 聊天与 CLI 仍走各自原有的文案和交互分支。
- 验证依据：[管理端词表](../../../项目代码/大前端代码/PC／Web端代码/Web/Src/SupportLogLabels.ts)和[查询页](../../../项目代码/大前端代码/PC／Web端代码/Web/Src/SupportLogs.tsx)已同步，离线工具栏与[官网日志面板](../../../.官网/Src/demo-discover.js)读取同一译名。[断网回归](./browser.mjs)与[三期交互回归](../项目官网/demo.mjs/demo.mjs)分别核对切换语言后的标题、已展开明细及返回聊天的行为。

- 无可见变化：对普通移动、桌面、Web 聊天与 CLI，`.官网/Src/demo.js` 在 `s.discover` 成立时才展示「设置 → 内部日志平台」路径，其余分支仍按原版本显示引导。
- 验证依据：[管理端](../../../项目代码/大前端代码/PC／Web端代码/Web/Src/AdminWorkspace.tsx)与[离线管理入口](../../../.UI/Src/admin.tsx)共用设置菜单。按[断网回归](./browser.mjs)分别验证管理员默认视图、技术客服授权视图及普通用户的跨端收发与离线恢复。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
