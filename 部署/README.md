# <span id="前言">JobsIM 部署入口</span>

![JobsIM](../代码/前端/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、平台入口](#systems)
- [二、边界与要求](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## 一、<span id="systems">平台入口</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

| 系统 | 平台说明 | 成对入口 |
| --- | --- | --- |
| MacOS | [MacOS](./MacOS/README.md) | 本层双击部署／反部署，唯一实现分置Deployment／Undeployment |
| Windows | [Windows](./Windows/README.md) | 原生PowerShell与成对CMD快捷入口 |
| Ubuntu | [Ubuntu](./Ubuntu/README.md) | 独立Bash包及成对desktop快捷入口 |
| Debian | [Debian](./Debian/README.md) | 独立Bash包及成对desktop快捷入口 |
| RockyLinux | [RockyLinux](./RockyLinux/README.md) | 独立Bash包及成对desktop快捷入口 |
| AlibabaCloudLinux | [AlibabaCloudLinux](./AlibabaCloudLinux/README.md) | 独立Bash包及成对desktop快捷入口 |

从对应平台的双击部署快捷入口进入，阅读自述并确认后，选择「本地调试」或「正式上线」。本地调试要求有可用的私有局域网 IPv4，回环给内部服务和探针使用。正式域名需要匹配的公有 CA 证书与明确端口，并保留原有目标确认。业务临时穿透另行确认，服务端严格 HTTPS 健康后才启用。局域网与有效公网入口提供实际地址，并在当前终端内显示二维码。离线扫码文件可按需手动打开。保持运行终端开启。受控局域网调试和专用演示允许注册和密码登录使用至少 4 个字符，正式上线及应用内业务临时穿透保持至少 15 个。 [MacOS 真机操作](./MacOS/README.md#wifi-device-debug) · [Windows 操作](./Windows/README.md#modes)

部署通过健康检查后，终端显示实例目录内本轮的 `connection.json` 路径。六系统的同 Wi-Fi 模式自动提供本轮 `connection.json` 和公开 `ca.crt` 的下载，两个文件由现有 HTTPS 网关的 `/api/deployment/connection.json` 和 `/api/deployment/ca.crt` 提供。终端显示完整下载 URL、两份文件路径及 CA SHA256 指纹。浏览器已经信任签发 CA 时可用 HTTPS 下载。手机首次尚无信任时，从部署机按终端所列路径取得两份文件，经设备文件传输保存到手机。MacOS 在唯一已配对 iPhone 和 JobsIM 文件容器均可用时还会尝试将两份公开文件直接写到手机，名称为 `部署地址.json` 与 `信任证书.crt`，结果与目录见终端。两份新文件读回核对后，脚本可用已安装的 `ios-deploy` 逐个清理经验证的同实例旧件。MacOS 同网会话保持运行时，iPhone 重连或 App 安装／重装后会补送缺失资料，也可从终端菜单选择「重新发送 iPhone 联调文件」，或通过新版入口的 `sync-iphone` 补送既有同网实例。取得文件后打开 JobsIM「登录设置 → 服务器连接」，用「导入部署地址」选择得到的地址 JSON，再用「实例专用证书信任」导入得到的公开证书，iOS 在「更多设置」中展开该操作。核对终端指纹后点击「验证并连接」。该步骤建立当前 JobsIM 实例的应用内信任。地址变化时取新一轮文件。手机及模拟器以本轮已就绪的局域网或上线地址接入。 [原生连接合同](../需求/IM需求明细表.md/IM需求明细表.md#instance-connection-contract)

先完成后端部署，通过健康检查后取得终端打印的本轮公开 `frontend-build.json`。正常前端构建通过 `JOBS_IM_FRONTEND_BUILD_RECEIPT` 读取收据，收据缺失或无效时在编译前停止。向已安装的原生应用手动导入地址时，仍选择本轮 `connection.json`。独立开发与隔离测试可显式以 `JOBS_IM_ALLOW_UNCONFIGURED_BUILD=1` 放行无收据构建，遵循各工具链的测试范围。使用终端和日志打印的、带明确端口的 HTTPS origin。支持终端样式时地址红色加粗。调试模式在支持双倍字高且宽度足够的终端另显示大字，普通地址仍可复制。收据仅含 `mode`、带明确端口的 HTTPS `url` 和 `deploymentId`。平台原生部署同步构建 Web，实例目录保存收据，终端打印本轮 Web 公开包 `frontend-web.tar.gz` 的实际路径。可选 ngrok 辅助入口需独立确认，最多开放十分钟，仅用于下载本轮公开 CA，文件传输可继续使用终端路径。指纹以可信终端为准。业务 Cloudflare 临时入口须本轮健康、网络预检及公开目标校验通过。

<span id="local-browser-trust"></span>首次用浏览器打开本地调试地址，先核对终端显示的 SHA256，将实例目录中 `TLS/ca.crt` 的公开 CA 手动导入当前用户使用的信任存储。MacOS 使用「钥匙串访问」的登录钥匙串，Windows 使用当前用户的「受信任的根证书颁发机构」，Linux 按所用浏览器的证书管理器或当前用户信任存储导入。之后访问终端显示的 HTTPS 地址。实例保留原 CA，地址变化时使用当前 IP 对应的证书和 URL。Web 开发与本机构建预览也使用可校验的回环 HTTPS。 [Web 开发与预览](../代码/前端/Web/README.md#local-https)

**部署与反部署成对使用。** 停止当前会话属于运维；反部署打开[Mac反部署快捷入口](./MacOS/【MacOS】双击反部署（快捷入口）.command)或对应平台入口，先选仅停保留／进入清理，再选默认备份后清理或明确清零，并独立复核范围。`--yes`／`-Yes`不授权跳过清理确认，空选／取消／EOF保持原件。停止、备份仍是原生脚本子动作，不能代替反部署。

部署和反部署的回车确认及路径输入提示，在支持样式的交互终端整段红色加粗并在输入前复位，重定向时使用纯文本。

部署准备与编译期间显示当前阶段，支持原地刷新的终端约每秒在同一行更新已耗时。实际业务输出各自换行，随后继续显示进度。重定向、纯文本终端和日志保留阶段开始及结果，业务输出沿用原有记录路径。阶段成功或失败时报告用时与实际结果。收到取消信号后清除进度行并沿用原退出流程。

各平台的核心生命周期自包含，公共[官方版本解析](./公共组件/依赖版本/README.md)和[离线二维码](./公共组件/地址二维码/README.md)按独立辅助职责共享，工具引导锁为[deploy-tools.lock.tsv](./deploy-tools.lock.tsv)。Go后端源码编译为各系统原生产物；Node只用于Web构建，不作为网关静态页的常驻服务，不额外要求Docker／Lima／WSL。

具体入口按平台说明检查既有Go、PostgreSQL、Node、NATS与证书，健康工具优先复用；具备可验证原生包时在工程外受管理位置准备，不升级系统全局环境。Windows缺少健康PostgreSQL 18工具时明确提示先决条件，不下载来源未核验的数据库包。NATS JetStream是第一阶段自托管依赖，不是推迟到后续标段的外部服务SDK；准备失败明确停止相关步骤，不降级关闭同步。运维数据、密钥、业务库、独立恢复日志库和 JetStream 均在工程外，不固定开发机目录；日志与停止操作只针对当前项目创建的进程。

MacOS 持久状态与已安装工具使用 `~/Library/Application Support/JobsIM`；本轮联调备份另置 `~/Documents/JobsIMBackups`。平台入口可通过 `JOBS_IM_BACKUP_DIR`／`JOBS_IM_RECOVERY_DIR` 指定独立持久目录；既有部署的归档与恢复密钥不自动搬移。`~/Library/Caches` 只放可重建的编译缓存、临时下载；不得存放运行数据库、实例身份、CA／私钥或唯一备份。业务与独立日志库仍须物理隔离；同机分目录备份不等于异地灾备。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、边界与要求 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

本地开发先采用同机拆进程／域的自托管结构；业务数据库与恢复日志数据库使用独立实例，备份恢复不得把独立日志一起回滚。备份应覆盖业务库、媒体及部署标识，恢复只在隔离实例演练并验证旧会话／旧游标被拒绝。

当前脚本从 Go 源码发现九个内部角色，另有同源网关；governance 复用 identity 数据库，含 sync 的域库共八个，不表示启动八套 PostgreSQL 集群。NATS 只监听本机 loopback，使用本实例私有 token／配置及持久 JetStream 目录；秘密不放进进程参数或日志。启停同时核对 PID、启动身份、工具和配置摘要，陌生进程不会被接管。脚本停止顺序为应用、本人 broker、本人数据库，保留全部运行数据。

平台脚本的加密备份包含已停止 broker 的数据及清单；它与 `jobsimops` 的业务快照／独立 journal 取证归档分别描述，不能把一份 PG dump 当成包含 broker 的完整恢复。当前脚本、Mac受控真实实例、Linux隔离夹具、Windows主机函数与待目标机项见[部署符合性与验证](../项目相关报告/测试/部署/20261118-成对部署反部署/README.md)，按实际输入与环境分别列证。Linux／Windows原生完整流程、六系统聚合恢复与真实手机扫码不得由语法或其他平台结果外推；[既有NATS限定证据](../项目相关报告/测试/部署/NATS/README.md)仍只证明自身冻结输入。后端独立同步恢复证据只证明其报告列明的单业务库测试环境。

Web同时提供桌面与手机H5，由网关同源提供，普通 API 请求优先；未部署后端时可立即进入明确标识的本地演示。演示操作不补发，素材随包提供，离线预览见[Web 说明](../代码/前端/Web/README.md)。

反部署依据created／reused原点、设备／inode或等价平台身份及当前快照逐项撤回，仅清理有证明的本实例新建资源。缺原点、未知对象、链接／junction、并发改变或验证失败时保留并报告未完成。独立journal、匹配实例身份／凭据与TLS材料、既有备份及恢复钥受保护，部分完成明确报告，不能宣称整机恢复；旧无清单实例也不追认删除资格。

本期外部推送、RTC、地图、支付及强保护能力保持关闭。后续标段按[需求](../需求/README.md)接入；当前测试结果及已知缺口见[实现进度](../项目相关报告/实现进度/README.md)。

<a id="🔚" href="#前言">回到首页</a>
