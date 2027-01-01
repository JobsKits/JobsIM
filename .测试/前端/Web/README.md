# <span id="前言">JobsIM Web 测试</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、测试入口](#jobs-toc-heading-2)
- [二、信任与报告](#jobs-toc-heading-3)
- [三、标准版首批回归](#standard-edition-tests)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：53（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<img src="../../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg" width="72" alt="JobsIM">

核对标准版的免费会员、搜索／收藏与通话设备时，先看[标准版首批回归](#standard-edition-tests)。界面操作见[Web 使用说明](../../../项目代码/大前端代码/PC／Web端代码/Web/README.md#standard-edition)。

> 当前总行数：52（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、测试入口 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

| 入口 | 验证内容 | 依赖 |
| --- | --- | --- |
| [e2ee.cjs](./e2ee.cjs/README.md) | 加密收发、设备批准和撤销、指纹变化、本机查找、原密文待发与旧接口拒绝 | [**Chrome**](https://www.google.com/chrome/)、[**Playwright**](https://playwright.dev/) 和本地接口夹具 |
| [mobile-db.cjs](./mobile-db.cjs) | 按[构建说明](../../../项目代码/大前端代码/PC／Web端代码/Web/README.md)生成隔离验证入口，再执行 `node --test mobile-db.cjs`，重开及刷新后仅一条待发 | [**Playwright**](https://playwright.dev/) 和 [**Chrome**](https://www.google.com/chrome/)，可用 `JOBSIM_PLAYWRIGHT_MODULE` 指向已安装模块 |
| [browser.cjs](./browser.cjs/README.md) | 未登录入口、认证后发送、主题、十语言、字号、桌面／移动溢出、页面异常 | 已运行的 Web、Playwright、Chrome、独立会话接口夹具 |
| [integration.cjs](./integration.cjs/README.md) | 真实HTTPS注册、Cookie、好友、双向消息、原ID重试、头像持久操作／历史头像不回滚、举报／群治理、原发送资格与本人关系治理 | 已运行的 [**Go**](https://go.dev/) 网关、两套 [**PostgreSQL**](https://www.postgresql.org/)、CA／公开服务器证书 |
| [admin-integration.cjs](./admin-integration.cjs/README.md) | 管理员MFA、目标／版本绑定、写入丢响应原授权对账、开关恢复 | 独立测试服务、CA、私有管理员fixture；不要连接生产 |
| [auth-session.cjs](./auth-session.cjs/README.md) | 认证续期、跨标签页、原证明与退休链门禁；明确模拟 BFF | Vite、Chrome、Playwright |
| [auth-https.cjs](./auth-https.cjs/README.md) | 真实 BFF Cookie／原家族单次刷新／本人证明关联退休 | 生产 Dist、独立刷新环境及私密 seed |
| [sync-protocol.cjs](./sync-protocol.cjs/README.md) | 原始 envelope 摘要、完整页、版本与精确连续位置反例 | 既有 TypeScript CLI、Node WebCrypto；不请求 API |
| [sync-store.cjs](./sync-store.cjs/README.md) | 真实 IndexedDB／WebLocks 的逐页落盘、断点续拉、游标回环、创建顺序、身份隔离和原请求恢复 | Vite、Chrome、Playwright；明确模拟 API |
| [sync-view.cjs](./sync-view.cjs/README.md) | 普通／global 投影、未读、原队列保护和只读 proof 的事务再核 | 真实浏览器模块与 IndexedDB；不请求真实 API |
| [live-sync.cjs](./live-sync.cjs/live-sync.cjs) | 连接提示合并、追平期间让出、限流、降级、前后台、旧上下文与历史视口计数 | Node 24。由项目根运行 `node --test .测试/前端/Web/live-sync.cjs/live-sync.cjs`，协议和时钟采用本地夹具 |
| [outbox-proof.cjs](./outbox-proof.cjs/README.md) | 原完整请求的队列CAS、opaque client ID及完整DTO反例 | 真实IndexedDB，proof明确注入；全部API阻断 |
| [global-facts.cjs](./global-facts.cjs/README.md) | 跨设备／代际／隔离持有者的终态ledger、迟到保存围栏 | 真实IndexedDB，投影及上下文明示模拟 |
| [business-global.cjs](./business-global.cjs/README.md) | 业务DTO原路由绑定、迟到媒体、存储失败后的终态重试 | 真实浏览器模块／IDB，业务API明示模拟 |
| [sync-https.cjs](./sync-https.cjs/README.md) | 生产UI多页同步、未知发送查单、辅助503不阻global、空存储／撤权／历史global清理 | 独立同步环境／NATS、生产Dist、私密seed；辅助503明确注入 |
| [self-state.cjs](./self-state.cjs/README.md) | 本人原动作、版本／成员代际、草稿恢复与采纳CAS，实际组件和移动布局 | 真实Chrome／IDB／WebLocks，HTTP明确注入 |
| [draft-recovery.cjs](./draft-recovery.cjs/README.md) | 独立草稿发现、精确GET、复制／清空CAS、原单只读核对与迟到身份围栏 | 自启无代理私有Vite、真实Chrome／IDB／WebLocks；HTTP及剪贴板明确注入 |
| [data-export.cjs](./data-export.cjs/README.md) | 正式导出原创建／取消责任、未知纯查、下载ZIP校验、账号与能力围栏、十语主题 | 自启无代理私有Vite、真实Chrome／IDB／WebLocks；HTTP与保存端明确注入 |
| [contact-security.cjs](./contact-security.cjs/contact-security.cjs) | 登录置灰、注册图形码、密码两栏提示、找回时的调试和线上下限及缺省回退、十语切换时的密码提示与客服草稿保留、注册后四种绑定组合、限频、空用户名仅模拟短信时转客服、短信找回能力、国家号选择与国际号回填、档案更新 | `node .测试/前端/Web/contact-security.cjs/contact-security.cjs`，本地 Vite 和 Chrome，模拟接口，无真实邮件 |
| [password-change.cjs](./password-change.cjs/README.md) | 本人改密原责任、调试 3／4 与线上 14／15 边界、重试时策略变化、登录态双栏与管理员动态码、匿名纯查／显式续跑、冷context／后继Cookie及IDB／锁围栏 | 自启无代理私有Vite、真实Chrome／IDB／WebLocks；响应／密码与Cookie安全路由为隔离夹具 |
| [account-deletion.cjs](./account-deletion.cjs/README.md) | 当前本人申请、匿名原单、query/cancel用途隔离、原取消nonce、未知与冷family、十语及真实表单 | 自启无代理私有Vite、真实Chrome／IDB／WebLocks；密码／恢复码／证明及服务端响应为隔离夹具 |
| [group-governance.cjs](./group-governance.cjs/README.md) | 群原actor／target代际、原单纯查、明确同体重试、标准邀请token只RAM、独立恢复、申请人页及十语空态 | 自启无代理私有Vite、真实Chrome／IDB；群HTTP／identity／clipboard为明确夹具 |
| [migration.cjs](./migration.cjs/README.md) | 普通迁移原责任、密文／独立取钥、整批原子导入、global与引用门禁、完整空态／十语 | 真实Chrome／IDB／WebCrypto，HTTP／device／剪贴板为明确夹具；不授native资格 |
| [receipt-context.cjs](./receipt-context.cjs/README.md) | 当前store／schema、服务器保护与浏览器未验证边界、原声明只查／新旧7与9字段结果、DG／manifest、十语及真实表单 | 当前定向13组真实Chrome通过，pageErrors为空；TypeScript与私有Vite构建通过。HTTP／身份为明确夹具，不授native资格 |
| [self-state-https.cjs](./self-state-https.cjs/README.md) | 生产BFF／S2、可见／遮挡阅读、视图恢复、云草稿原单冷启、两浏览器及旧编辑清理 | 显式受管E2／生产Dist／指定CA，本轮新账号与退出核验 |
| [owned-web-runtime.cjs](./owned-web-runtime.cjs/README.md) | 固定后端同实例切换已构建Web目录，精确PID短启与失败恢复 | 显式允许自有App重启及全部客户端已关闭；不启停PG／NATS |

```sh
JOBSIM_WEB_URL=http://127.0.0.1:5178 node browser.cjs/browser.cjs
JOBSIM_CA_FILE=/private/ca.pem JOBSIM_TEST_CERT=/private/server.pem node integration.cjs/integration.cjs
```

测试从自身位置定位工程，默认按时间／进程号写入[中央执行记录](../../../.项目相关报告/测试/前端/Web/执行记录/)，不把启动工作目录当路径基准。可用 `JOBSIM_PLAYWRIGHT_MODULE` 指定用户级 Playwright 模块位置，`BROWSER_EXECUTABLE` 指定 Chrome；真实接口入口按各自 README 提供独立服务／证书或私密 seed。不会安装依赖或修改系统工具。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、信任与报告 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

真实联调的原生 HTTPS 对端校验指定 CA 和 SAN；独立浏览器仅信任测试提供的准确公开证书 SPKI，不安装 Mac 全局证书、不关闭应用的证书校验。生产使用可信证书或运维配置的私有 CA。

报告含截图及结构化结论，不保存密码、Token 或私钥。`browser-result.json` 只说明对应浏览器断言；`integration-result.json` 只说明真实接口链路。完整产品仍按[需求验收表](../../../.需求/IM功能验收表.md/IM功能验收表.md)逐项验收。

既有真实回归覆盖收藏／搜索50＋1分页及原消息撤回重鉴权、结构化成员选择原body丢响应重试、未读提及编辑去重／block后重新投影、公告原请求刷新核对／个人互动不失效／内容编辑失效和清除。历史截图见[查找](../../../.项目相关报告/测试/前端/Web/Web-Lookup-HTTPS.png)和[公告](../../../.项目相关报告/测试/前端/Web/Web-Announcement-HTTPS.png)，对应[当时结果](../../../.项目相关报告/测试/前端/Web/integration-result.json)不追认新构建；通知测试只证明浏览器协议，不宣称 OS 实际送达。

[普通转发真实联调](./forward.cjs/README.md)已验证两类未知结果的原ID／proof、源资格撤回后的无正文缓存和本人撤回入口；纯规则浏览器还核对错误附件原点／路径不回退源媒体ID。最终服务修订的复跑另留结果，不外推完整I。

各组数只描述对应源码、包和环境的定向断言；Node、模拟 API、真实 HTTPS、原生模拟器和真机分别记录，不相加为需求完成数。

当前源码的本地重跑、执行命令、源码摘要与未覆盖项集中在[Web／CLI回归报告](../../../.项目相关报告/测试/回归/20261116-全项目回归/Web-CLI.md)。各入口的报告环境变量以其就近说明为准，例如同步投影使用 `JOBSIM_SYNC_VIEW_REPORT`，不能用统一变量替代全部专项配置。真实HTTPS入口仍须显式隔离服务，不因本地组通过自动执行。

[独立草稿恢复专项](./draft-recovery.cjs/README.md)新增10组真实Chrome／React／IndexedDB／Web Locks注入检查，并完成TypeScript及私有生产构建；覆盖退群或未列出会话及只有retired原操作的候选、仅精确GET显示、复制／清空所见版本、原单404零重投、其它输入保持、能力撤回和旧family迟到／排队取消。全部`/api`路由阻断、Vite无API代理、剪贴板为注入接收端；无E2／真实后端／OS剪贴板证明。新候选及独立原输入见[本轮报告](../../../.项目相关报告/测试/前端/Web/20261116-独立草稿恢复/README.md)，旧D5的11真／26本地不追认该增量。

## 三、<span id="standard-edition-tests">标准版首批回归</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

> 以下入口已分别通过定向验证。会员和设备脚本在终端报告结果，截图按各自说明选择保存。数据库联调以指定用例的 `PASS` 为准，跳过不计通过。

| 验证入口 | 已核对 | 测试边界 |
| --- | --- | --- |
| [会员后台](./admin-membership.cjs/README.md#component-tests) | 初始等级、继承与缩级、到期时间、0 级影响提醒、预览失效、侧栏切换、原请求核对、发布成功但刷新失败、退出清理。十语覆盖 320、768、1280 像素宽度。 | 实际后台组件和浏览器，接口响应由本地测试提供。 |
| [搜索与收藏](./admin-membership.cjs/lookup.cjs) | 无会员能力时零额外请求，按权益选条数，降级重试保留游标与查询，停用和读取失败回到 50 条，普通拒绝不重试。十语覆盖 320 像素宽度。 | 使用实际查询组件和本地模拟接口。执行方式同[会员组件回归](./admin-membership.cjs/README.md#component-tests)。 |
| [浏览器发布联调](./admin-membership.cjs/README.md#browser-publication) | [`TestMembershipBrowserPublication`](../../后端/接口/membership_browser_test.go) 驱动 [`postgres.cjs`](./admin-membership.cjs/postgres.cjs)，核对预览、二次授权、发布、本人等级和搜索上限。 | 真实角色处理器和独立 [**PostgreSQL**](https://www.postgresql.org/) 测试库。回环桥提供测试身份，正式登录、多因素验证和生产网关另验。 |
| [通话设备与弱网](./video-call.cjs/README.md#标准版设备回归) | [设备脚本](./video-call.cjs/devices.cjs)核对音视频切换、静音、授权拒绝、热插拔、弱网提示与恢复、挂断清理和十语窄屏。 | 浏览器真实替换合成轨道，设备列表、音频输出、信令和网络统计由测试提供。实体设备及跨网质量另验。 |

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
