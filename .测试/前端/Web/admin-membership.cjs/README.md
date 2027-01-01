# JobsIM 标准版 · Web 免费会员回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、本地组件测试](#component-tests)
- [二、浏览器发布联调](#browser-publication)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：29（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

核对[会员后台和用户查询](../../../../项目代码/大前端代码/PC／Web端代码/Web/README.md#standard-edition)时，可先运行两项[本地组件测试](#component-tests)。需要确认发布后的实际搜索权限时，再运行[浏览器发布联调](#browser-publication)。通话设备另见[设备测试](../video-call.cjs/README.md#标准版设备回归)。

## 一、<span id="component-tests">本地组件测试</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

先按 [Web 工程说明](../../../../项目代码/大前端代码/PC／Web端代码/Web/README.md)准备依赖，使用 [**Node.js**](https://nodejs.org) 22.12 以上版本。脚本默认加载 [**Playwright**](https://playwright.dev/) 及其 [**Chromium**](https://www.chromium.org/) 浏览器。使用已安装的模块或 [**Chrome**](https://www.google.com/chrome/) 时，分别通过 `JOBSIM_PLAYWRIGHT_MODULE` 和 `BROWSER_EXECUTABLE` 指定模块和可执行文件路径。

在本目录执行。脚本通过 [**Vite**](https://vite.dev/) 启动临时回环页面，加载实际组件，拦截业务接口并阻止外部请求。无需已有账号或运行中的业务服务。

```sh
node ./admin-membership.cjs
node ./lookup.cjs
```

| 脚本 | 操作与断言 |
| --- | --- |
| [会员管理](./admin-membership.cjs) | 能力关闭时隐藏入口。开启后调整 0～100 级、检查继承来源与下限，缩级时显式重分配，校验到期时间和历史草稿。预览只统计显式分配，另提示 0 级变化及停用项。修改、冲突或预览过期后须重新预览。 |
| [发布与恢复](./admin-membership.cjs) | 验证授权绑定原请求及预览。模拟连续 `503` 与 `500 INTERNAL`，切换后台栏目并核对原请求，确认授权和请求标识保持一致。发布成功后读取失败仍保留版本，再次加载不重复发布。退出登录清除编辑状态。返回功能开关后，验证搜索开关即时保存、状态变化与成功提示，调试模式的请求不含动态码。 |
| [搜索与收藏](./lookup.cjs) | 不提供会员能力时沿用每页 50 条，无额外查询。会员可选 100 条及有效上限。超额或依赖不可用时保留已提交的查询和游标，按 50 条重试一次，保留尚未提交的输入。一般权限拒绝不重试。 |

终端分别显示 `PASS AdminMembership` 和 `PASS MessageLookup`。十种语言下，后台检查 320、768、1280 像素宽度，查询页检查 320 像素宽度。需要截图时，运行前将 `JOBSIM_MEMBERSHIP_SCREENSHOTS` 设为可写目录。默认不保存截图，同名文件会被覆盖。结束时关闭测试浏览器和临时服务，清理临时缓存。

## 二、<span id="browser-publication">浏览器发布联调</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[`TestMembershipBrowserPublication`](../../../后端/接口/membership_browser_test.go) 通过 [**Go**](https://go.dev/) 测试启动 `admin-membership.cjs --postgres`，再加载 [`postgres.cjs`](./postgres.cjs)。测试临时创建并清理独立 [**PostgreSQL**](https://www.postgresql.org/) 数据库，使用真实的身份、控制和消息处理器。**仅使用隔离测试环境，禁止连接生产库。** 回环桥自动提供测试账号、临时地址与凭据，不要单独运行 `postgres.cjs`。

使用[后端测试运行器](../../../后端/运行测试.py)前，准备 [**Python**](https://www.python.org) 3、工程指定的 Go 工具链和上述浏览器依赖。若 `go` 不在命令搜索路径中，可用 `GO_BINARY` 指向其可执行文件。由隔离环境预先提供以下变量，连接凭据留在私有环境中。

| 变量 | 要求 |
| --- | --- |
| `JOBS_IM_SYNC_SCHEMAS_REALM_URL` | 带端口的回环 IP 地址，使用 HTTPS，端口不能为 `44443`。 |
| `JOBS_IM_SYNC_SCHEMAS_ADMIN_URL` | 测试实例 `127.0.0.1:62381` 的 `postgres` 维护库连接地址，使用本次隔离运行的专属账号。 |
| `PGPASSFILE` | 本次隔离运行专属的 `Safety/Secrets/pgpass` 绝对路径，权限 `0600`。账号、路径和数据库限制见[隔离校验](../../../后端/接口/s2_pg_guard_test.go)及[测试库创建与清理](../../../后端/接口/sync_schemas_test.go)。 |

在本目录运行指定用例。运行器临时挂载外置测试，`--backend-only` 跳过命令行客户端测试。缺少浏览器或数据库启用标记时用例会跳过。

```sh
JOBS_IM_MEMBERSHIP_BROWSER=1 JOBS_IM_SYNC_SCHEMAS_TEST=1 \
GOFLAGS='-count=1 -v -run=^TestMembershipBrowserPublication$' \
python3 ../../../后端/运行测试.py --backend-only
```

确认输出含 `--- PASS: TestMembershipBrowserPublication`。单看进程退出码或 `SKIP` 无法证明联调成功。浏览器将 1 级搜索上限设为 165，把测试账号分配到 3 级，预览并确认发布。三次写入应各成功一次，本人权益应显示 3 级、搜索 165 条。搜索请求分别指定 165、166、100 条，预期状态码依次为 `200`、`403`、`200`。成功页须分别返回 165 和 100 条可读消息，拒绝时无消息。

该用例已在隔离环境通过。它使用调试模式、测试会话和模拟的防跨站请求令牌。正式登录、多因素验证、生产 HTTPS 网关、跨端显示和浏览器收藏翻页仍需单独验收。收藏分页另有[数据库回归](../../../后端/README.md#standard-membership-tests)。更多入口见[Web 测试](../README.md#standard-edition-tests)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
