# <span id="前言">【MacOS】反部署.command</span>

<img src="../../../%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [反部署流程图](#undeployment-flow)
- [一、职责与边界](#jobs-toc-heading-3)
- [二、选择与确认](#jobs-toc-heading-4)
- [三、归属与保留](#jobs-toc-heading-5)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：50（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[实施脚本](./【MacOS】反部署.command) · [平台说明](../README.md) · [终端配色与无色排查](../README.md#terminal-colors)

仅停止或归零会保留[移动端构建资料](../../README.md#mobile-build-handoff)。反部署清理核验本实例收据和资料摘要后才撤回本机构建文件，已修改的资料及设备文件保留。

## <span id="undeployment-flow">反部署流程图</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

```mermaid
flowchart TD
  A["核对 MacOS 本机实例"] --> M{"选择反部署操作"}
  M -->|取消| X["退出本次操作"]
  M -->|默认| T["仅停止本实例，保留数据与部署资料"]
  M -->|清理| C{"核对撤回范围，单独回车确认"}
  C -->|未确认| X
  C -->|确认| P{"已有清理断点？"}
  P -->|有| R["复核原快照、卷标识和未完成计划"]
  R -->|不匹配| F["停止处理，保留现场供核查"]
  R -->|校验通过| V
  P -->|无| D{"本地调试实例是否进入归零菜单？"}
  D -->|输入字符跳过或不适用| S["停止本实例服务，核对卷标识与资源原点"]
  D -->|回车| B{"选择归零方式并确认"}
  B -->|返回| D
  B -->|备份后归零| H["备份并验真"]
  H -->|失败| F
  H -->|通过| Z["归零业务数据"]
  B -->|确认不备份| Z
  Z -->|未完成| F
  Z -->|完成| S
  S -->|异常| F
  S -->|通过| N["记录本次撤回计划和检查点"]
  N --> V{"待撤回资源仍与原清单一致？"}
  V -->|否| F
  V -->|是| U["仅撤回计划内的本实例资源"]
  U -->|中断| E["保留断点，重试时沿用原计划"]
  U -->|核对剩余项| O["报告部分完成，保留双库、应用数据和恢复资料"]
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">一、职责与边界 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

同名[原生入口](./【MacOS】反部署.command)内嵌生命周期及资源原点，按[平台说明](../README.md)操作。先选择仅停保留或进入清理，再确认要撤回的范围。随后按回车进入[共用归零流程](../../README.md#database-reset)，输入任意字符再回车跳过。普通stop/backup为运维子动作，不代替反部署。

选择器使用备用屏全屏重绘，退出归还原屏；窗口缩放及已有运行会话的生效边界见[平台菜单说明](../README.md)，清理选择、默认取消与最终确认保持原合同。

无参数双击快捷入口默认使用彩色提示。部署时主站和[两个组件官网](../../../官网/README.md#self-hosted-sites)共同发布，终端在原有三个入口后列出子站直达地址。

可扫码的运行生成本轮本地网页二维码。在运行菜单选择「打开网页二维码」后，默认浏览器打开包含官网、后台与用户端图片的页面。终端保留单行标题、完整 HTTPS 网址和一处扫码页路径。调试穿透通过公网 HTTPS 校验后，彩色交互终端在各网址下选择整方格或紧凑码。较矮而够宽的终端仍可在滚动记录中查看整方格码。无法绘制时提示原因，可使用浏览器扫码页。交互调试在后台卡片内显示已核对的账号和密码，包含成功穿透。地址变化或会话结束后原页面标为失效。回环地址仅供本机使用。
[工具缓存](../README.md#tool-cache)跨部署会话保留。入口核验版本和可用性，复用已安装的 [**NATS**](https://nats.io/) 等工具，不随实例数据一起清理。

本入口同样自包含自托管NATS生命周期：只读check不运行工具探针；正常部署执行官方目标与能力核验；仅loopback、私有token／配置、Application/JetStream持久化，先应用后broker停止，备份范围明确含broker。角色／端口按当前Go源码发现，当前9内部角色。参数、私密路径及原生未验边界见[平台完整说明](../README.md#nats)。

备份所需的临时双 [**PostgreSQL**](https://www.postgresql.org/) 启动同样使用回环 TCP，禁用 Unix socket；兼容较长实例目录。停止后保留数据库、集群标识和密钥。

显式选择 `run` 时沿用平台 TLS 私有暂存与严格验真；`stop / backup` 不生成或替换 TLS。旧材料不合格或残缺时保留并停止，不自动重置 CA。

本机默认调试实例通过 Git 忽略的 `.jobsim-local/instance.ref` 识别。按[分期目录搬迁](../../README.md#edition-state)核对旧根、用户和原部署身份。只读不写收据，确认操作并持锁后才接续，显式路径与克隆工作树不借用本机引用接管。见[搬迁测试](../../../测试/部署/MacOS/工作树搬迁.py/README.md)。

清理默认保留独立journal、Application/instance.json、Secrets、TLS、外置备份/恢复钥及原点审计，结果为partial；链接、未知归属、备份失败或确认后变化均保留并停止。已有反部署断点不能用run重新初始化。

归档中断时，请按[备份与恢复说明](../README.md#backup)保留原实例、恢复密钥和隐藏的 `.staging-*` 目录。未加密导出请勿外发，`.cms.partial` 不可用于恢复。

反部署仅操作原实例。若工作树引用的实例已缺失，只有交互式本地部署可选择[从零部署新的调试实例](../README.md#instance-location)。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">二、选择与确认 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

双击[反部署快捷入口](../【MacOS】双击反部署（快捷入口）.command)。首层默认仅停止并保留，进入清理后先显示撤回范围并独立回车确认，非空或 EOF 取消。随后按回车打开[共用归零菜单](../../README.md#database-reset)，输入任意字符再回车跳过。

在归零菜单选择备份时，归档在 state 及源码之外加密保存，逐域 dump 检查、解密验真通过后清空业务库。失败停在归零流程。归零或跳过后继续撤回已登记的运行资源。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">三、归属与保留 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

只清原点明确为本实例新建且身份与文件摘要仍匹配的资源。新快照核对卷 UUID 与 inode。链接、未知顶层、错用户、对象替换、目录新增或确认后内容变化都会阻断。按快照逐项 unlink/rmdir。中断按原断点和原范围续跑，旧快照保留原设备编号校验，部署入口会阻止已有清理断点的实例新建业务库。

新计划保留 `MainDatabase`、`JournalDatabase`、`Application`、`Secrets`、`TLS`、原点审计、外置备份及恢复钥。只有在共用流程中完成归零才会清空业务表，跳过时保留表数据。清理结果记为部分完成。复用／共享工具、源码、无归属依据的旧部署和系统信任由原边界保护。[平台说明](../README.md)

<a id="🔚" href="#前言">回到首页</a>
