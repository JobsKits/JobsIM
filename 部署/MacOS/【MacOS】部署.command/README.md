# <span id="前言">【MacOS】部署.command</span>

<img src="../../../%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [部署流程图](#deployment-flow)
- [一、职责与边界](#jobs-toc-heading-3)
- [二、部署](#jobs-toc-heading-4)
- [三、检查与配对入口](#jobs-toc-heading-5)
- [四、PostgreSQL 18 双库升级至 19](#postgresql-upgrade)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：66（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[实施脚本](./【MacOS】部署.command) · [平台说明](../README.md) · [终端配色与无色排查](../README.md#terminal-colors)

## <span id="deployment-flow">部署流程图</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

```mermaid
flowchart TD
  A["双击 MacOS 部署快捷入口"] --> M{"选择部署模式"}
  M -->|调试| D["选择局域网或临时公网，确认是否归零"]
  M -->|正式上线| R["配置正式 HTTPS 域名和证书"]
  M -->|取消| X["结束本次操作"]
  D --> T["准备 Go、Node.js、PostgreSQL 等工具"]
  R --> T
  T --> P["核对端口、实例归属和备份策略"]
  P --> B["初始化业务库和独立恢复日志库"]
  B --> S["构建并启动服务，准备前端产物"]
  S --> H{"实例及 HTTPS 健康检查通过？"}
  H -->|失败| F["检查部署日志"]
  H -->|通过| Q{"已选择且确认公开临时地址？"}
  Q -->|否| O["打印一次部署结果"]
  Q -->|是| C["启动 Cloudflare Tunnel 并验证公网 HTTPS"]
  C -->|健康| O
  C -->|尚未就绪| U{"继续等待、重新建立或回退？"}
  U -->|等待或重试| C
  U -->|回退局域网| O
  O --> J{"三端构建资料核验通过？"}
  J -->|是| Y["提示用户手动运行 iOS、Android 或鸿蒙"]
  J -->|否| G["提示未就绪，保留公开文件导入方式"]
  Y --> I["交互终端按回车打开官网和后台"]
  G --> I
  I --> K["运行菜单"]
  K -->|返回部署结果| V["查看已打印的结果，服务继续运行"]
  V -->|回车| K
  K -->|CLI| W{"能打开独立终端？"}
  W -->|是| L["在新窗口编译、核对实例并登录"]
  W -->|否| N["提示处理办法，保留部署结果"]
  L --> E["退出客户端，服务继续运行"]
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">一、职责与边界 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

同名[原生入口](./【MacOS】部署.command)内嵌生命周期及资源原点，按[平台说明](../README.md)操作。默认进入fzf双模式部署；服务器模式须明确URL及SAN证书，本地模式有独立公开确认。普通stop/backup为运维子动作，不代替反部署。

学术服务平台的已确认 Debug 流程可调用 `host-run --yes --state <独立绝对目录>`。入口复用本机受管工具，单独启动回环 HTTPS、双 PostgreSQL 与 NATS，配对专用调试账号并发布仅宿主后端可读的本轮接入收据。 [调用合同](../README.md#host-chat-debug-deployment)

宿主调试构建 Web 并从同一源码目录核验网关提供的聊天组件。[Web 源码路径](../../README.md#web-entries)

「本地调试（同一 Wi-Fi 真机）」默认使用局域网 IP，也可同时开启临时 HTTPS 域名。两项均按实际 Wi-Fi 私有 IPv4 绑定网关并核验证书。开启穿透后等待连接注册，再限时重试公网探测中的暂时性错误。交互终端逐秒显示已等待时间，探测结束后记录总用时。只有公网 API、部署身份和网页均通过校验才显示公网地址。部署结果用同字号表格分组，网址以绿色粗体下划线标出，管理员凭据及联调码以红色粗体标出。终端提示[三端资料](../../README.md#mobile-build-handoff)就绪后，手动运行 iOS、Android 或鸿蒙。符合条件的设备另可接收两份公开文件。支持自动联调的 iPhone Debug 可在严格验真后同时更新局域网地址和实例信任。公开 CA 临时分享由局域网运行菜单单独确认。正式上线采用公信链和明确端口。 [平台真机说明](../README.md#wifi-device-debug)

选择和网页菜单使用备用屏全屏重绘，退出归还原屏；Esc收起、回车重开、Ctrl+C中断本轮的行为及旧运行会话的生效边界见[平台菜单说明](../README.md)。

确认更新后，交互终端会显示目标 Go 模块 ZIP 缓存数量、当前写入字节数和已用时间。

网关、同网下载、适用的六位证书联调码及已验真的三条网页地址集中显示。主终端和日志只保留一份部署结果，包含设备、网络和模式信息。按回车打开官网和后台，再进入运行菜单。[联调码入口与终端说明](../README.md#wifi-device-debug)

在运行菜单选择「CLI 命令行用户端」并按回车。在[独立终端窗口](../README.md#cli-window)核对实例，选择登录、注册或忘记密码。输入 `help` 可重开中文菜单。关闭该窗口不停止服务。

**iOS 模拟器通话**　仅在手动执行带部署资料的 [iOS 模拟器构建](../../../代码/项目代码/项目代码/iOS/Scripts/README.md)时准备 JobsIMCapture。部署脚本不会打开助手。助手与实例独立，关闭部署终端后仍可待命。仅当模拟器拨号或接听时打开设备，挂断后停止采集。

无参数双击快捷入口默认使用彩色提示。部署时主站和[两个组件官网](../../../官网/README.md#self-hosted-sites)共同发布，终端在原有三个入口后列出子站直达地址。

可扫码的运行生成本轮本地网页二维码。在运行菜单选择「打开网页二维码」后，默认浏览器打开包含官网、后台与用户端图片的页面。终端保留单行标题、完整 HTTPS 网址和一处扫码页路径。调试穿透通过公网 HTTPS 校验后，彩色交互终端在各网址下选择整方格或紧凑码。较矮而够宽的终端仍可在滚动记录中查看整方格码。无法绘制时提示原因，可使用浏览器扫码页。交互调试在后台卡片内显示已核对的账号和密码，包含成功穿透。地址变化或会话结束后原页面标为失效。回环地址仅供本机使用。
[工具缓存](../README.md#tool-cache)跨部署会话保留。入口核验版本和可用性，复用已安装的 [**NATS**](https://nats.io/) 等工具，不随实例数据一起清理。

本入口同样自包含自托管NATS生命周期：只读check不运行工具探针；正常部署执行官方目标与能力核验；仅loopback、私有token／配置、Application/JetStream持久化，先应用后broker停止，备份范围明确含broker。角色／端口按当前Go源码发现，当前9内部角色。参数、私密路径及原生未验边界见[平台完整说明](../README.md#nats)。

业务与独立 journal 集群均使用回环 TCP，禁用 Unix socket；长实例路径不会触发 socket 路径上限。数据库目录、集群标识和密钥继续保留。

TLS 先私有暂存并严格验真，再提交到实例；旧材料不合格或残缺时保留并停止，不自动重置 CA。完整处理与受控修复边界见[平台说明](../README.md#connection)。

本机默认调试实例通过 Git 忽略的 `.jobsim-local/instance.ref` 识别。按[分期目录搬迁](../../README.md#edition-state)核对旧根、用户和原部署身份。只读不写收据，确认操作并持锁后才接续，显式路径与克隆工作树不借用本机引用接管。见[搬迁测试](../../../测试/部署/MacOS/工作树搬迁.py/README.md)。

清理默认保留独立journal、Application/instance.json、Secrets、TLS、外置备份/恢复钥及原点审计，结果为partial；链接、未知归属、备份失败或确认后变化均保留并停止。已有反部署断点不能用run重新初始化。

归档中断时，请按[备份与恢复说明](../README.md#backup)保留原实例、恢复密钥和隐藏的 `.staging-*` 目录。未加密导出请勿外发，`.cms.partial` 不可用于恢复。

[本地调试实例与桌面应用分开存放](../README.md#instance-location)。仅当原实例整个目录已缺失时，可明确选择从零部署。新连接就绪后切换本机引用，旧备份单独保留。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">二、部署 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

日常双击[部署快捷入口](../【MacOS】双击部署（快捷入口）.command)，它原样转交本目录的[原生实现](./【MacOS】部署.command)，不依赖启动工作目录。先确认自述，再用fzf选择本地部署或服务器部署；取消模式或公开确认不会停止既有业务。

本地调试要求同一 Wi-Fi 可达的私有 IPv4。正式上线须验证带明示端口的 HTTPS origin、匹配 SAN 的证书、私钥及公有信任链。健康后显示实际 HTTPS 地址和前端构建收据。仅有显式确认时，在网络预检及严格 HTTPS 健康通过后尝试 Cloudflare 临时公开。公网校验成功后，尺寸足够的彩色交互终端直接给出三张访问二维码，并保留网页扫码页。失效后撤销旧公开地址与网页二维码，回到已验真的局域网服务。

局域网网关绑定实际 Wi-Fi 私有 IPv4，后端依赖保持回环。三端手动导入时使用终端显示的实际地址、公开 CA 与指纹。完整步骤见 [同一 Wi-Fi 真机调试](../README.md#wifi-device-debug)。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">三、检查与配对入口 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

`--check`、`--plan --mode local`只读，不联网、不探测工具或创建状态。正常运行执行官方版本及功能检查，来源/完整性不明时停止；不修改全局工具、系统信任或源码锁文件。资源原点及退出控制直接内嵌，实现和参数见[平台说明](../README.md)。

停止保留、备份和真实清理由[配对反部署](../【MacOS】反部署.command/README.md)处理，不能用停止代替反部署；独立journal和匹配实例钥默认保留。

## 四、<span id="postgresql-upgrade">PostgreSQL 18 双库升级至 19</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 准备同机 PostgreSQL 18.x 和 19.x 工具。用对应入口完成备份，停止实例，确认应用、NATS 和两套 PostgreSQL 都已退出。
- 在 JobsIM 仓库根目录运行下列维护命令。使用自定义工具位置时，可设置 `JOBS_IM_PG_OLD_BIN` 和 `JOBS_IM_PG_NEW_BIN`。默认定位 Homebrew、Postgres.app 和 JobsIM 用户工具目录。使用显式实例目录时，传入同一个 `--state`。部署和反部署实现都接受此维护动作。

  ```shell
  ./部署/MacOS/【MacOS】部署.command/【MacOS】部署.command upgrade-postgresql
  ```

- 命令在私有 Unix socket 上检查并复制两套集群，核验 PostgreSQL 19 与应用域数据库后，依次切换数据目录和更新实例收据。原 PostgreSQL 18 双库保留在实例的 `.Deployment/postgresql-19.*/{Main,Journal}/old`。确认两套 19.x 和应用健康后，再按备份保留策略处理旧版目录。[PostgreSQL 官方迁移工具](https://www.postgresql.org/docs/19/pgupgrade.html)
- 已存在恢复交接封印的实例使用对应的恢复交接流程。双库切换中断时，再次使用同一个维护命令接续。若切换后新库已接收写入，直接切回旧目录会丢失新写入，需通过备份和恢复流程处理。

<a id="🔚" href="#前言">回到首页</a>
