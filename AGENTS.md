# JobsIM · 项目维护规约

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、每次前端变更同步官网三期演示](#website-demo)
- [二、同步与验收](#checks)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：17（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[单系统交付](./部署/README.md#standalone)要求各平台的部署、反部署主脚本内嵌工具与锁清单，归零和快捷入口仅转交本平台实现。改动同轮同步六平台和两期。在仅含一个系统文件夹的部署副本核对[内嵌资源](./.测试/部署/内嵌资源.mjs)，其余系统的 README 缺失时也须能构建 Web。

两期均在 `项目代码/` 下并列 `服务端代码/`、`大前端代码/`、`项目依赖/`。极简对话客户端归 `大前端代码/CLI端代码/`，与 `移动端代码/`、`PC／Web端代码/` 平级。官网演示沿用现有分组。各期共用本规约。先核对工作区、分支和已有改动，读取[产品说明](./README.md)与本机 `.agents/skills/jobsim-project/SKILL.md`（如有）。新克隆没有本机 Skill 时仍执行以下规则。

## 一、<span id="website-demo">每次前端变更同步官网三期演示</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- <span id="offline-ui">**离线 UI 与前端平行维护**</span>　以[本期原型与正式前端对照](./.UI/README.md#screens)为入口。任一侧新增、修改、迁移或删除界面与交互，同一任务同步其余适用端、官网相关演示、需求、资产盘点和测试。公共改动从最低受影响期逐期向上，按本期实现分别重建。保留可直接双击的 [.UI/index.html](./.UI/index.html)，不向正式客户端添加演示数据或入口。
- 工作区已有改动时，先按[双向核对说明](./.测试/前端/离线预览/README.md#change)保存开工快照。修改后执行 `node .UI/build.mjs`、`node .测试/前端/离线预览/parity.mjs`（有快照时加 `--since` 和快照路径）与 `node .测试/前端/离线预览/browser.mjs`。逐端核对布局、文案、状态和恢复，分别记录预览与实际前端的验证结果、差异及待验项。
- 凡涉及 Web／H5、管理端、原生桌面、移动端、CLI 或其共用组件的新增、修改、迁移和移除，同一任务对照[各端源码](./项目代码/大前端代码/)、[分期需求](./.需求/IM需求明细表.md/IM需求明细表.md#edition-profiles)、[验收表](./.需求/IM功能验收表.md/IM功能验收表.md)与本地资产盘点。后端改动影响可见行为时同样执行。
- [官网](./.官网/index.html#demo)始终提供基础版、标准版、进阶版各一套可直接操作的 [**Three.js**](https://threejs.org/) 体验。访客无需安装或注册即可选标段、切换各端、执行操作、看到结果并重新体验。每期体现继承和本期增量，新增交互补入演示，移除功能同步撤下。不可只换标题、截图或日期。
- 按各期真实界面和交互尽量 1:1 更新 `.官网/Src/demo.js` 及相关场景、入口和翻译。一级入口为移动端、PC 端、Web 端。移动端不细分系统，PC 端再分 MacOS、WindowsOS、CLI。核对移动端登录、注册、找回密码、空会话、非文本消息和滚动条拖动。所有消息由访客输入或选取后明确提交，不能代发或点击填入样例。核对布局、控件、默认值、状态变化、异常恢复、CLI 命令与输出，保留平台差异。未实现内容依据需求明确标为规划预览，落地后换成实际流程。分别标明源码实现、实际验证和待核范围。
- 演示只在当前网页内模拟，明确标识，刷新清空。隔离正式账号、缓存、待发队列和访客咨询，不执行系统命令、不调用真实业务服务。遵守[产品演示退役要求](./.需求/IM需求明细表.md/IM需求明细表.md#project-web-and-deployment)，不恢复客户端或部署端的演示入口。

## 二、<span id="checks">同步与验收</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 修改 [JobsRelayKits](./项目代码/项目依赖/JobsRelayKits/AGENTS.md) 时，同轮核对独立工程、JobsRemote 和 JobsIM 各在用期。[按文件双向同步](./项目代码/项目依赖/JobsRelayKits/.测试/副本同步/README.md)后分别验证。保留源码和启用中继分开处理，基础版不启用。
- 逐期核对受影响的场景与源码，更新对应测试及其依据。在项目根运行 `node .测试/前端/项目官网/check-demo.mjs/check-demo.mjs` 检查本地差异，提交后追加 `--base <本轮开始前的提交>` 覆盖本轮全部改动。仅内部实现调整且可见行为未变时，按[核对说明](./.测试/前端/项目官网/check-demo.mjs/README.md)记录具体依据。禁止只刷新校验值。
- 按[构建说明](./.官网/README.md#deployment)重建离线、[**GitHub Pages**](https://pages.github.com/) 与自托管站。运行 `node .测试/前端/项目官网/demo.mjs/demo.mjs` 和[官网回归](./.测试/前端/项目官网/README.md#coverage)。在宽屏和窄屏实际操作三期，检查键盘、触控、三主题、十语、减少动效、无三维渲染时的可操作性和数据隔离。演示通过不代表真实客户端互通通过。
- 共用官网及对应测试、说明先在发布分支 `main` 更新，再同步到 `standard` 和已启动的 `advanced`，逐文件比对各期 `.官网/`。高期独有业务代码留在相应业务分支。同步需求、`.项目相关报告/资产盘点/`、工程及父仓总览，记录差异、验证范围与待验项。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
