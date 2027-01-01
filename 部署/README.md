# <span id="前言">JobsIM 部署入口</span>

<img src="../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、平台入口](#systems)
- [二、边界与要求](#jobs-toc-heading-3)
  - [2.1、可选的 iOS 一对一来电推送](#voip-configuration)
- [三、内嵌依赖版本](#tool-versions)
  - [构建与调用](#version-cli)
  - [官方来源与校验边界](#version-sources)
  - [退出码与版本比较](#version-exit)
  - [业务Go依赖的限时只读报告](#module-report)
- [四、内嵌地址二维码](#deploy-qr)
  - [输出与使用](#usage)
  - [来源与固定版本](#dependency)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：155（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<span id="standalone">**只带目标系统**</span>　例如在 Windows 上部署，保留本期工程的业务源码、依赖、官网与根 README，`部署/` 下只需 `Windows/`。将该文件夹复制到另一份同版本工程的 `部署/` 下，双击部署快捷入口即可。若脚本与源码分开放置，请把 `JOBS_DEPLOY_ROOT` 设为本期工程根目录的绝对路径。无需复制其他系统或手工准备部署工具清单。六个系统的部署、反部署和归零入口均在当前终端用 [**fzf**](https://github.com/junegunn/fzf) 单独全屏显示菜单，选项从顶部排列。退出菜单即恢复原日志，用户的 fzf 默认配置保持不变。

## 一、<span id="systems">平台入口</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

<span id="contact-verification">**邮箱验证与短信通道**</span>　六套部署入口共用[身份服务](../项目代码/服务端代码/Go/contact_jev.go)。可以使用 [**JobsEmailVerification**](https://github.com/JobsKits/JobsEmailVerification) 的托管实例，或将它部署到自己的服务器。使用自有地址、受信任的 HTTPS 证书及 JobsIM 独立的业务密钥。免费资源有投递配额，部署前需要单独确认发信渠道。

1. 在实例的私有目录准备仅服务账号可读的 JSON 配置文件，Unix 权限设为 `0600`。将 `JOBS_IM_CONTACT_BINDING_DELIVERY_FILE` 设为文件路径后启动或重启服务。下面是配置结构，尖括号内替换为该实例的实际值。已有的 `email`、`phone` 参数保留。
2. 在管理后台 → 功能开关，按需打开「邮箱绑定」「手机短信验证码绑定」或「注册图形验证码」。用 `GET /api/bootstrap` 检查 `features` 下的 `email_otp`、`sms_otp`、`registration_captcha`，新实例默认均关闭。图形码启用前先升级注册客户端。任一绑定开关开启才会在注册成功后询问，绑定可跳过，找回仅使用已验证且通道可用的联系方式。测试阶段使用独立沙箱和模拟邮箱。
3. 更换验证服务时更新 `jev.endpoint`、`appId` 和 `token`，重启身份服务。地址填写基地址，不带 `/v1/email`。凭据不得放到官网、安装包或代码仓库。

```json
{
  "jev": {
    "endpoint": "https://verification.example.com",
    "appId": "<JobsIM 业务标识>",
    "token": "<JobsIM 业务密钥>"
  }
}
```

`jev` 优先处理普通用户邮箱验证。已有的 `email` 直投协议仍用于首次创建生产管理员，未配置 `jev` 时也可用于普通邮箱。短信按同一[直投协议](../项目代码/服务端代码/Go/接口契约/README.md#verified-contact-bindings)预留 `phone`。短信通道的「尚未接入」只在管理后台展示。未接短信供应商时，开启短信绑定仍可在用户端体验，不向外投递。只有短信绑定开启且服务已配置短信通道时，`features.sms_recovery` 才为真。分进程部署时，控制服务与身份服务应读取一致的通道配置。输入任意非空测试码可保存未验证的号码，无法据此重置密码。邮件、短信按通道分别限频，同一账号或目标在 60 秒内不能重发。客服沿用当前 HTTPS 实例的访客会话，管理后台从访客咨询入口接收和回复。

部署中的模式、局域网地址、证书交付、穿透和数据库归零选项按当前路线出现。看到 `← 回到上一页配置` 时，可立即返回最近显示的页面。回车跳过部署前归零的约定继续适用。反部署阶段，清理配置、最终确认和可选归零按实际提示用 `←` 返回，重新选择后须再次确认。

系统目录中保留双击快捷入口。每个实施包与包内脚本同名，包内 README 说明该动作的步骤和退出条件。Linux 脚本包按发行版命名。下表可直接打开对应流程图。

| 系统 | 平台说明 | 成对入口 |
| --- | --- | --- |
| MacOS | [MacOS](./MacOS/README.md) | 本层双击部署／反部署 · [部署流程](./MacOS/【MacOS】部署.command/README.md#deployment-flow) · [反部署流程](./MacOS/【MacOS】反部署.command/README.md#undeployment-flow) |
| Windows | [Windows](./Windows/README.md) | 原生PowerShell与成对CMD快捷入口 · [部署流程](./Windows/【Windows】部署.ps1/README.md#deployment-flow) · [反部署流程](./Windows/【Windows】反部署.ps1/README.md#undeployment-flow) |
| Ubuntu | [Ubuntu](./Ubuntu/README.md) | 独立Bash包及成对desktop快捷入口 · [部署流程](./Ubuntu/【Ubuntu】部署.sh/README.md#deployment-flow) · [反部署流程](./Ubuntu/【Ubuntu】反部署.sh/README.md#undeployment-flow) |
| Debian | [Debian](./Debian/README.md) | 独立Bash包及成对desktop快捷入口 · [部署流程](./Debian/【Debian】部署.sh/README.md#deployment-flow) · [反部署流程](./Debian/【Debian】反部署.sh/README.md#undeployment-flow) |
| RockyLinux | [RockyLinux](./RockyLinux/README.md) | 独立Bash包及成对desktop快捷入口 · [部署流程](./RockyLinux/【RockyLinux】部署.sh/README.md#deployment-flow) · [反部署流程](./RockyLinux/【RockyLinux】反部署.sh/README.md#undeployment-flow) |
| AlibabaCloudLinux | [AlibabaCloudLinux](./AlibabaCloudLinux/README.md) | 独立Bash包及成对desktop快捷入口 · [部署流程](./AlibabaCloudLinux/【AlibabaCloudLinux】部署.sh/README.md#deployment-flow) · [反部署流程](./AlibabaCloudLinux/【AlibabaCloudLinux】反部署.sh/README.md#undeployment-flow) |

<span id="edition-state">**分期部署与目录搬迁**</span>　基础版和标准版各自从本期构建同一套后端、Web 和官网。六个系统在启动前核对 TypeScript、Vite 和本期 JobsMobileDB 的实际目录。两个工作树使用独立实例，默认端口相同。使用默认值时先停止另一期，再启动本期。复制源码时不要复制 `.jobsim-local/`、实例目录或带有旧链接的 `node_modules/`。

| 环境 | 目录调整后的处理 |
| --- | --- |
| MacOS 本地调试 | [部署入口](./MacOS/README.md#instance-location)先用 `status` 核对路径。重开基础版时选择保留数据，健康检查通过后再做归零等维护。标准版首次部署使用自己的目录。 |
| Ubuntu、Debian、RockyLinux、AlibabaCloudLinux | 默认引用按发行版和模式分开。切换本地与正式模式会重新计算实例、端口和 NATS 路径。显式 `--state` 不接管或清理默认引用。 |
| Windows | [运行与维护](./Windows/README.md)按仓库路径和用户身份隔离。路径改变后保留原实例，在新目录独立初始化。用 `-State` 定位已有的匹配实例。 |

MacOS 和 Linux 在原工作树已移走时核对私有引用、用户及部署身份。旧根 `JobsIM/` 仍在时，仅基础版 `JobsIM/JobsIM@1` 可按父仓子模块登记与 `main` 分支接续。旧根有工程痕迹、原点或资源身份不符、存在反部署断点，都会停止。只读操作保留旧收据，确认运行、停止或备份并取得实例锁后，才留存原归属文件并更新登记。旧目录仍是工程时，不要手改收据或删除锁。

<span id="web-entries"></span>部署通过 HTTPS 检查后，终端打印完整的前端 Web（`/`）、后端管理（`/admin/`）和项目官网（`/website/`）地址。同时打印 [JobsIMKits 与 JobsMobileDB 官网](../.官网/README.md#self-hosted-sites)地址。三站随 Web 一起构建，与业务页面同源，无需单独启动进程。改动三维场景源码后，先按[官网构建说明](../.官网/README.md#deployment)重新生成 `earth.js`。管理员登录沿用实例权限和多因子验证。[官网源码](../.官网/README.md)

部署从脚本所在目录定位工程。Web 优先使用 `项目代码/大前端代码/PC／Web端代码/Web/`，只有新版目录不存在时才兼容旧版项目结构。归零或启动服务前检查源码和锁文件。网关地址、连接描述和前端构建收据可先用于联调，五个页面和四个脚本均通过 HTTPS 检查后才公布页面地址。

各系统脚本流程见 [MacOS](./MacOS/README.md#deployment-flow)、[Windows](./Windows/README.md#deployment-flow)、[Ubuntu](./Ubuntu/README.md#deployment-flow)、[Debian](./Debian/README.md#deployment-flow)、[Rocky Linux](./RockyLinux/README.md#deployment-flow)和 [Alibaba Cloud Linux](./AlibabaCloudLinux/README.md#deployment-flow)。官网的「后端部署流程」随 Web 构建从这些 README 提取。

MacOS 和 Windows 宿主调试从同一套目录解析结果构建 Web，并核对网关实际提供的聊天组件。

官网资源检查覆盖三维场景、静态地球、图表数据和本地图表渲染器。HTTPS 探测要求 `/website/` 下的 `earth.js`、`JobsIMKits/site.js`、`JobsMobileDB/Dist/main.js` 和 `JobsMobileDB/Dist/layers.js` 均直接返回 200 和 JavaScript 内容类型。重定向或回退到 HTML 均视为失败。验证通过后，终端生成一份「部署结果」。结果包含设备、系统、内网 IP、公网出口 IP 与估算归属地、本机时区的时间、部署模式和穿透状态，以及网页、构建、证书和连接资料。脚本尝试通过 IPWho 查询网络出口及估算归属地。查询失败时显示实际状态。项目官网、后端管理和用户端各显示一个醒目的单行标题和一份完整 HTTPS 地址。默认局域网调试和穿透回退使用已校验的同网 HTTPS 地址，穿透成功时使用已校验的临时公网 HTTPS 地址。支持颜色且尺寸足够的交互终端在官网、后台、用户端各自当前网址下显示黑白二维码。按终端实际尺寸选择整方格或紧凑码。较矮而够宽时仍将整方格写入滚动记录。可扫码的运行均生成本地浏览器扫码页。可从运行菜单选「打开网页二维码」，也可手动打开终端打印的文件路径。调试启动自动准备受管管理员。在运行部署的交互终端，「后端管理」入口卡显示经核对的管理员账户和密码，包含局域网、成功穿透及回退。正式部署和重定向输出隐藏两项。部署日志和二维码备份省略管理员账密。MacOS 的「终端」中按住 Command 双击地址可打开。扫码页以名称区分三张黑白码，并在每张码中央嵌入正式 JobsIM 标志。MacOS 自带「终端」使用黑白字符方格，带标志的图片由扫码页提供。换地址时另建新页并使旧页失效。生成失败或没有图形会话时仍可复制网址。按回车用默认浏览器打开官网和后台，再进入 `fzf` 运行菜单。选首项「返回部署结果」或按 Esc，收起菜单并查看刚才打印的结果。再按回车打开菜单。进入「其他」可用左方向键返回，或停止并保留资料、查看穿透日志、补送 iPhone／Android／鸿蒙联调文件。无图形会话时可复制网址。MacOS 在系统信任检查未通过时仍打开已验真的 HTTPS 页面，由浏览器继续验证证书。

在运行菜单用 ↑／↓ 选中 [CLI 命令行用户端](../项目代码/大前端代码/CLI端代码/README.md#use)，按回车另开终端。[**Windows**](https://www.microsoft.com/windows/) 会打开独立的[**命令提示符（CMD）**](https://learn.microsoft.com/zh-cn/windows-server/administration/windows-commands/cmd)。核对新窗口中的实例后，在 `jobsim>` 输入 `help`，通过[中文菜单](../项目代码/大前端代码/CLI端代码/README.md#cli-help)选择登录、注册或忘记密码。客户端沿用本轮部署使用的 [**fzf**](https://formulae.brew.sh/formula/fzf) 菜单，按 ↑／↓ 选择，回车确认，← 或 Esc 返回。选择器不可用时按编号操作。登录后可管理好友、查看或修改个人资料，也可单聊或群聊。关闭客户端后，原部署窗口仍保留访问地址、二维码和运行菜单，服务继续运行。未能开窗时按原窗口的提示处理，账号和密码只在客户端窗口输入。

部署前列出 Go 后端可更新的依赖。直接回车确认更新，输入任意字符再回车跳过。版本核对和测试通过后，更新项目源码的 `go.mod` 和 `go.sum`，并使用新锁构建。跳过、查询失败或未通过回归时使用现有锁。

<span id="deployment-admin"></span>调试模式通过本机运维入口管理六字符初始管理员凭据，包含使用临时 Tunnel 的调试实例。已核对的凭据通过实例私有运维入口用于预填，明文显示条件与上文部署结果相同。后端确认受管旧版初始凭据后可迁移为六字符密码并撤销旧会话。若旧的实例专属凭据与固定调试密码正好相同，下一次调试部署会更新该受管凭据，供临时公网等普通入口使用。已手动管理的账号继续使用当前密码。部署机浏览器信任当前实例证书后，直连本机局域网或回环 HTTPS 后台，即使地址没有票据，打开登录弹窗也可预填固定调试账号和密码。同一部署机从终端进入受信任的后台可使用五分钟有效的单次凭证。临时 Tunnel 保留实例专属凭据，其他设备使用当前实例的登录凭据。同一后台页面在登录前关闭弹窗，再从目录或入口卡打开时会重新填好账密。页面在内存中保留这份预填数据，刷新、关闭页面和成功登录后释放。密码框内使用无底色和无圆角的显隐、清空图标。当前打开时保留手动输入，点「登录」提交。

正式环境首次从部署终端打开后台时，通过短时初始化入口创建第一位管理员。先用 Google 身份验证器或其他 TOTP 验证器扫描本机终端中的绑定二维码。然后填写账号、至少 15 字符的密码和确认密码、可选助记提示、邮箱及其验证码、验证器当前的六位数字。验证通过后自动登录。助记提示保存在当前浏览器。邮箱用于受验证的联系信息，找回密码页沿用实例恢复码流程。正式环境需配置 `JOBS_IM_CONTACT_BINDING_DELIVERY_FILE` 的实际邮件投递来验证邮箱。可从「其他」重新显示绑定二维码。后续登录使用已创建的账号、密码及验证器动态验证码。

从对应平台的双击部署快捷入口进入，阅读自述并确认后，选择「本地调试」或「正式上线」。本地调试要求有可用的私有局域网 IPv4，回环给内部服务和探针使用。正式域名需要匹配的公有 CA 证书与明确端口，并保留原有目标确认。

<span id="debug-access"></span>「本地调试访问方式」默认「局域网 IP（同网真机，默认）」，另可选「局域网 IP ＋ 临时 HTTPS 域名（Cloudflare Tunnel）」。选中后按回车确认。两项都先验证局域网 HTTPS、生成本轮设备连接资料及构建收据。第二项在本机与页面构建就绪后再独立确认公开。通过可信探测的 Tunnel 网页使用公信证书，回源仍校验证书及主机名。手机同网连接及 Debug 打包继续使用本轮 LAN 地址和项目公开 CA。交互部署的临时公网探测超时后，可继续等待当前域名、重建穿透以取得新域名，或回退到局域网。按 Esc 回退。非交互运行会明确记录回退。选择 Tunnel 的本轮部署若最终没有通过公网校验，明确记录回退。回退后用已验证的局域网地址生成三张终端二维码并更新本地扫码页。按回车打开当前网页。运行菜单也可查看穿透诊断或再次尝试，无需重部署。同网设备扫码使用该局域网 HTTPS 地址，并按现有流程验证证书。保持运行终端开启。普通用户注册、密码登录、找回密码和修改密码共用实例下限。本地调试至少 4 个字符，正式生产至少 15 个字符。临时域名沿用原调试实例的规则。[MacOS 真机操作](./MacOS/README.md#wifi-device-debug) · [Windows 操作](./Windows/README.md#modes)

<span id="mobile-build-handoff">**手动运行移动端**</span>　六系统在健康检查通过后，将本期的 `部署地址.json` 和 `信任证书.crt` 写入工程根目录下的 `.jobsim-local/mobile/`。核对实例、同网 HTTPS 地址和证书指纹后，终端提示「移动端构建资料已就绪，可手动运行 iOS、Android 或鸿蒙任一端。」保持调试服务运行，任选本期的 [iOS](../项目代码/大前端代码/移动端代码/iOS/README.md)、[Android](../项目代码/大前端代码/移动端代码/Android/README.md) 或[鸿蒙](../项目代码/大前端代码/移动端代码/HarmonyOS/README.md)工程手动构建。鸿蒙工具链限制中文路径时，使用该端的临时目录构建入口。部署、重连和补送均不安装、启动或激活移动端，也不打开模拟器和通话助手。

没有连接设备也可以构建。已安装的应用也可使用两份文件手动配置。调试部署还会分别尝试向唯一可用的授权 Android 和鸿蒙设备直传并回读，目录见终端。MacOS 可向已配对的 iPhone 交付，其他系统提供手动传输路径。单端未送达时可在「其他」补送。文件送达和应用内验证连接分别确认。已保存的连接按各端原有规则处理。

[构建资料](#standalone)随本期工作树隔离，不进入 Git。临时穿透仍使用局域网地址。正式部署只写正式地址和实例身份，撤下调试 CA。停止服务或归零保留资料。反部署清理时只撤回与本次收据和文件摘要匹配的资料，已改动或归属不明的文件保留并提示。

部署通过健康检查后，终端显示本轮公开连接描述和局域网连接文件路径。六系统自动提供局域网连接描述 `connection.json` 和公开 `ca.crt` 的下载，两个文件由现有 HTTPS 网关的 `/api/deployment/connection.json` 和 `/api/deployment/ca.crt` 提供。终端显示完整下载 URL、两份文件路径及 CA SHA256 指纹。浏览器已经信任签发 CA 时可用 HTTPS 下载。手机首次尚无信任时，从部署机按终端所列路径取得两份文件，经设备文件传输保存到手机。MacOS 在唯一已配对 iPhone 和 JobsIM 文件容器均可用时还会尝试将两份公开文件直接写到手机，名称为 `部署地址.json` 与 `信任证书.crt`，结果与目录见终端。两份新文件读回核对后，脚本可用已安装的 `ios-deploy` 逐个清理经验证的同实例旧件。MacOS 同网会话保持运行时，iPhone 重连或 App 安装／重装后会补送缺失资料，也可从终端菜单选择「其他 → 重新发送移动端联调文件 · iPhone」，或通过新版入口的 `sync-iphone` 补送既有同网实例。配对 iPhone 安装支持自动联调的 Debug 构建后，可在应用验证通过时同步更新生效地址与实例 CA。需要手动导入时，取得文件后打开 JobsIM「登录设置 → 服务器连接」，用「导入部署地址」选择得到的地址 JSON，再核对终端提供的 CA 指纹。iOS 在「更多设置 → 实例专用证书信任」导入公开证书。Android 核对指纹并勾选信任。鸿蒙核对预填的实例 ID 和证书 PEM，输入完整 SHA256 指纹。缺少预填内容时从地址文件复制 `deploymentId`，并粘贴公开证书的 PEM 全文。最后在应用内验证连接。该步骤建立当前 JobsIM 实例的应用内信任。地址变化时取新一轮文件。手机及模拟器以本轮已就绪的局域网或上线地址接入。 [原生连接合同](../.需求/IM需求明细表.md/IM需求明细表.md#instance-connection-contract)

先完成后端部署，通过健康检查后取得终端打印的本轮公开 `frontend-build.json`。三端移动工程默认读取上述本期资料。需要显式指定时通过 `JOBS_IM_FRONTEND_BUILD_RECEIPT` 读取收据，收据缺失或无效时在编译前停止。同网 Debug 包可按客户端构建说明同时带入本轮公开 CA。已安装的原生应用可导入终端标出的局域网连接文件。独立开发与隔离测试可显式以 `JOBS_IM_ALLOW_UNCONFIGURED_BUILD=1` 放行无收据构建，遵循各工具链的测试范围。使用终端和日志打印的、带明确端口的 HTTPS origin。支持终端样式时地址显示为绿色下划线。MacOS 主终端和日志保留可复制的普通行。支持双倍字高且宽度足够的 MacOS 终端在原日志内突出显示部署结果标题。收据仅含 `mode`、带明确端口的 HTTPS `url` 和 `deploymentId`。平台原生部署同步构建 Web，实例目录保存收据，终端打印本轮 Web 公开包 `frontend-web.tar.gz` 的实际路径。同网运行菜单的「临时分享公开 CA（ngrok）」在本机已准备工具和令牌时可用，需独立确认，最多开放十分钟。指纹以可信终端为准。业务 Cloudflare 临时入口须本轮健康、网络预检及公开目标校验通过。

构建收据记录编译时验真的部署来源。开启 Tunnel 前核对本机 HTTPS、工具版本与能力、Cloudflare 节点 TCP 和 API TLS。Quick Tunnel 分配 `*.trycloudflare.com` 域名后，脚本等待 `cloudflared` 注册连接，再用系统信任验证公网 HTTPS。在最多 60 秒内重试暂时性的 DNS、连接或边缘网关错误。MacOS 的临时穿透进程仍在运行时，可通过 fzf 继续等待或重建。进程退出后提供重建或回退选项，并明确显示域名申请阶段的 HTTP 429。公网 API、部署身份、五个页面和四个脚本均通过校验后，公网网页地址、二维码、运行菜单和实例目录内的 `connection.json` 使用同一个公网域名。会话内的 `phone-connection.json` 和局域网下载接口继续交付内网地址和公开 CA。浏览器访问调试站点请使用这组运行时入口。工具缺失则从官方发行包校验安装，已有旧版时尝试更新到受管版本。更新未完成时，只复用已通过回源能力复检的候选，并在终端说明实际版本。

<span id="local-browser-trust"></span>通过 Tunnel 打开调试网页时，浏览器自动使用域名的公有证书链。直接用浏览器打开本机或局域网调试地址时，先核对终端显示的 SHA-256，再将实例目录中 `TLS/ca.crt` 的公开 CA 手动导入当前用户的信任存储。MacOS 可从部署菜单打开「钥匙串访问」，将证书导入「登录」，核对指纹后在证书的「信任」中设置「安全套接字层（SSL）」。Windows 使用当前用户的「受信任的根证书颁发机构」。Linux 浏览器若使用独立证书库，导入该库后可直接打开终端的 HTTPS 地址，脚本的系统信任检查可能仍未通过。证书受信后访问终端当前地址，地址变化时使用包含新地址的服务器证书。Web 开发与本机构建预览也使用可校验的回环 HTTPS。[Web 开发与预览](../项目代码/大前端代码/PC／Web端代码/Web/README.md#local-https)

**部署与反部署成对使用。** 停止当前会话属于运维。反部署先选仅停止保留或进入清理，只有进入清理才处理归零及独立范围确认。新清理计划撤回原点登记的运行资源，保留业务数据库、业务文件、独立日志库和恢复资料。旧检查点沿既有数据策略及备份校验继续。

<span id="terminal-preflight"></span>**部署终端预检**。磁盘门禁按十进制 GB 显示实际可用容量、保留容量和本步预算，内部按字节判断。工具版本表带完整边框，路径列最多 32 个显示格。较长路径从左侧省略整个目录，表内保留能放下的完整目录与文件名，表格下方另列完整路径。表格布局独立于终端宽度。交互菜单依赖 `fzf`，其版本由部署入口核验。支持颜色的终端整表为蓝色，重定向输出使用纯文本。

Windows 已有实例的数据库路线与工具选择在停机交接前完成，选择取消会保留旧实例。Linux 显式部署或反部署缺少 fzf 时，先确认再下载，使用 `--yes` 的流程沿用已取得的授权。

新实例默认使用 PostgreSQL 19.x，业务库和独立恢复日志库各用一个物理集群。现有 PostgreSQL 18 实例完成升级前仍用匹配的 18.x 工具管理。通过 `JOBS_IM_PG_BIN` 可指定相应版本的已安装 bin 目录。MacOS 可用 `upgrade-postgresql` 在停机后同时迁移两套库，保留原 PostgreSQL 18 双库。其他平台上已有的 18.x 数据仍需按其运维方式备份、迁移两套库并验证。部署脚本在两套库的主版本不一致时停止。[MacOS 双库升级](./MacOS/【MacOS】部署.command/README.md#postgresql-upgrade) · [官方版本政策](https://www.postgresql.org/support/versioning/) · [PostgreSQL 19 迁移说明](https://www.postgresql.org/docs/19/release-19.html#RELEASE-19-MIGRATION)

<span id="database-reset"></span>**数据库数据归零**适用于已部署的本机受管调试实例。归零菜单第一项是「返回」，光标默认停在第二项「备份后归零（默认）」。归零方式和备份目录使用 `fzf`，按 ↑／↓ 选择、回车确认，Esc 或 Ctrl+C 取消。备份目录默认选系统桌面，按 ← 返回归零方式。选择「指定其他目录」后可输入或拖入已有可写的绝对目录，空行返回目录菜单。加密备份验证通过后才清空业务库。

部署、反部署与独立入口调用同一归零流程。已有本机受管调试实例会提示「是否保留PostgreSQL里的生产数据？（回车 = 保留；任意字符 + 回车 = 归零）」。这里的「归零」会打开归零方式菜单。选「返回」或按 ← 可回到该提示并重新选择。独立入口从归零菜单返回时结束本轮。部署时，直接回车保留现有业务数据并继续部署，输入任意字符再回车打开归零菜单。反部署清理时，直接回车打开归零菜单，输入任意字符再回车保留现有业务数据并继续反部署。打开菜单后再选择归零方式。上一页排队的按键不会替代这里的选择。跳过或取消归零菜单后继续主流程，成功归零后持原实例锁继续。输入流关闭取消当前确认，归零失败停止主流程。首次部署、正式上线、外部数据库与显式 `--yes`／`-Yes` 的主流程跳过可选归零，独立入口仍要求交互确认。

选择「不备份直接归零」后，输入准确的大写 `YES` 再按回车。提示图标和相邻文字之间留出两个空格。支持颜色的终端用黄色标出「高危操作」、红色标出 `YES`，其余提示文字为白色。空回车、小写和其他输入会留在直接确认步骤，← 返回归零方式，Ctrl+C 取消。确认后显示停服、数据库和 CLI 预检、适用的备份、分域清理、JetStream 隔离及 CLI 清理结果。清理进度按业务域计数，失败时显示停止位置。缺少可用的 `fzf` 时，可用 `JOBS_IM_FZF_BIN` 指向已安装的可执行文件。

归零停止本实例，清空账号、会话、消息、治理业务记录等数据库内容，保留表结构、实例标识、配置、同步序号与恢复所需安全记录。独立日志库、磁盘上的附件、旧备份与恢复密钥保留。旧 JetStream 移到隔离目录，重新启动后的消息服务使用空的 JetStream。中途失败后可用同一入口重试，人为修复完成前普通部署入口会拦截带归零断点的实例。正式上线实例与外部数据库不能使用本入口。[现行需求](../.需求/IM需求明细表.md/IM需求明细表.md#deployment-database-reset)

**请先退出本实例的 [命令行用户端](../项目代码/大前端代码/CLI端代码/README.md#cli-local-state)。** 两种归零方式都会删除当前系统用户默认目录中该实例所有账号的 [**SQLite**](https://sqlite.org/) 认证库、消息库和附属文件。未确认的登录与注册、草稿和未发送的消息也会清空。**业务库备份不包含这些本地数据。** 选择保留、取消或备份失败均不会清理本地库。

脚本复用本机 [**Go**](https://go.dev/) 工具和模块缓存，离线运行[归零助手](../项目代码/大前端代码/CLI端代码/cmd/jobsim-reset/main.go)。账号仍在使用或路径异常时，预检停止本轮清理。业务库已清理但本地清理失败时，保留归零断点，处理提示的问题后用同一入口重试。其他实例、手动指定的 `--data-dir`、系统凭据库和其他设备的数据保持原样。

独立归零执行成功后需重新运行同一实例的部署入口。原终端窗口仍打开时，JobsIM 服务也已停止，App 暂时无法注册。服务健康检查通过后继续按原注册开关运行。

<span id="app-debug-data-reset"></span>iOS Debug「设置 → 调试 → 数据归零」适用于启用该能力的私有 HTTPS 调试实例，由部署所有者提供单独的归零授权码。用环境变量 `JOBS_IM_DEBUG_DATA_RESET_CODE_FILE` 指向仅所有者可读的普通文件（MacOS／Linux 权限 `0600`），文件内为 `openssl rand -hex 32` 生成的 64 位十六进制授权码。让局域网或本机部署入口继承该环境变量。此操作立即清理调试业务数据并使旧会话失效，服务继续运行。App 收到归零回执后清理本机该实例的登录后数据并退出登录。需要备份时使用上面的终端入口。

MacOS 已在隔离环境以真实方向键选择自定义备份目录，验证双 PostgreSQL 18 和双 19.0、现行 Go 九角色迁移、TLS 与 JetStream 重启。测试确认归零后旧账号及消息消失，归档验真，保留的附件文件、恢复日志、删除地板和同步时钟仍在，旧 JetStream 引用未重新入库。MacOS 两套实现的隔离夹具验证备份失败停止、跳过归零仍撤回运行资源并保留业务数据。Linux 的隔离夹具覆盖同锁继续、业务数据保护和反部署重试。Windows PowerShell 在 MacOS 伪终端验证菜单及部署门禁，各目标系统的原生部署仍待验。[MacOS 隔离测试入口](../.测试/部署/MacOS/README.md#数据库数据归零专项)

部署和反部署的回车确认及路径输入提示，在支持样式的交互终端整段红色加粗并在输入前复位，重定向时使用纯文本。

确认部署模式后、启动服务前，每轮只提示一次「关闭此运行终端，服务将结束」。部署准备与编译期间显示当前阶段。交互终端在同一行逐秒更新耗时和可用进度，行尾轮换 `| / - \`，等待数据时也会转动。实际业务输出各自换行，随后继续显示进度。重定向、纯文本终端和日志保留阶段开始及结果，业务输出沿用原有记录路径。阶段成功或失败时报告用时与实际结果。收到取消信号后清除进度行并沿用原退出流程。部署和反部署终端仅给 URL 加绿色下划线，文件日志和重定向输出保留纯文本。

<span id="tool-download-progress"></span>工具归档下载时，在交互终端的同一行更新真实进度。MacOS 依据响应总长度和当前 `.part` 的累计字节刷新百分比，续传包含已下载的部分。未取得总长度时显示连接状态或累计字节。Windows 按写入字节刷新百分比，总长度未知显示 `--%`。Ubuntu、Debian、RockyLinux 和 AlibabaCloudLinux 按响应总长度和本次下载的字节数显示百分比。本地日志和重定向输出保留下载结果与错误。

MacOS 和四个 Linux 入口用 curl 下载时，连接等待上限为 10 秒。持续 45 秒低于 1 KiB/s 的尝试进入可取消的重试，仍在传输的文件可以继续完成。Windows 为单次响应读取设置 45 秒停滞上限。MacOS 的 Node.js 官方归档优先使用同版本、同架构的 `tar.xz`，官方摘要清单缺少该格式时使用 `tar.gz`。归档通过 SHA-256 校验后才安装。[官方版本解析](#tool-versions) · [平台入口](#systems)

每套原生部署和反部署脚本均含[版本解析与下载校验](#tool-versions)、[离线二维码](#deploy-qr)、移动端联调程序和数据库归零 SQL。编译器与工具需要的文件仅在本轮临时目录展开，正常退出时清理。部署和反部署的状态、锁与备份仍按本期工程定位。Go 后端编译为原生产物。Node.js 用于 Web 构建和移动联调。无需 Docker、Lima 或 WSL。

具体入口按平台说明检查既有Go、PostgreSQL、Node、NATS与证书，健康工具优先复用；具备可验证原生包时在工程外受管理位置准备，不升级系统全局环境。[**MacOS**](https://www.apple.com/macos/) 将验证通过的工具按版本与架构放在[用户工具目录](./MacOS/README.md#tool-cache)。下次部署仍核对官方版本，健康工具直接复用。Windows 缺少与实例主版本匹配的 PostgreSQL 工具时明确提示先决条件，不下载来源未核验的数据库包。NATS JetStream是第一阶段自托管依赖，不是推迟到后续标段的外部服务SDK；准备失败明确停止相关步骤，不降级关闭同步。运维数据、密钥、业务库、独立恢复日志库和 JetStream 均在工程外，不固定开发机目录；日志与停止操作只针对当前项目创建的进程。MacOS 和 Linux 在确认本轮已持锁、旧实例已停止后先启动守护，再启动新运行依赖。正常启动后将运行期监测交给已有会话守护。

MacOS 的[新实例与桌面应用分开存放](./MacOS/README.md#instance-location)。实例使用 `~/Library/Application Support/JobsSoftwareProjects/IMServer/Instances/`，新工具缓存使用 `~/Library/Developer/JobsServices/IMServer/Toolchains/`，加密备份使用 `~/Documents/JobsIMBackups/`。已有实例继续使用原地址。平台入口可通过 `JOBS_IM_BACKUP_DIR`／`JOBS_IM_RECOVERY_DIR` 指定独立持久目录；既有部署的归档与恢复密钥不自动搬移。`~/Library/Caches` 只放可重建的编译缓存、临时下载；不得存放运行数据库、实例身份、CA／私钥或唯一备份。业务与独立日志库仍须物理隔离；同机分目录备份不等于异地灾备。 [MacOS 备份中断处理](./MacOS/README.md#backup)说明了暂存导出、未完成归档和恢复私钥的位置。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、边界与要求 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

macOS 和 Linux 在未指定 `GOPROXY` 时按公网出口地区对公共模块源测速。大陆优先使用 [Goproxy.cn](https://goproxy.cn/)，境外和地区未知时只测 [Go 官方模块代理](https://proxy.golang.org/)，失败时可直接获取源码。下载 Go 归档时，大陆优先使用[阿里云镜像](https://mirrors.aliyun.com/golang/)，境外和地区未知时仅使用官方地址。连续 20 秒低于 32 KiB/s 或网络中断时，切换到地区允许的地址并校验官方 SHA-256。Node.js 归档也仅在中国大陆使用 [npmmirror](https://npmmirror.com/)，其他出口可切换到官方发布目录。既有工具通过复检时复用。

本地开发先采用同机拆进程／域的自托管结构；业务数据库与恢复日志数据库使用独立实例，备份恢复不得把独立日志一起回滚。备份应覆盖业务库、媒体及部署标识，恢复只在隔离实例演练并验证旧会话／旧游标被拒绝。

当前脚本从 Go 源码发现九个内部角色，另有同源网关；governance 复用 identity 数据库，含 sync 的域库共八个，不表示启动八套 PostgreSQL 集群。NATS 只监听本机 loopback，使用本实例私有 token／配置及持久 JetStream 目录；秘密不放进进程参数或日志。启停同时核对 PID、启动身份、工具和配置摘要，陌生进程不会被接管。脚本停止顺序为应用、本人 broker、本人数据库，保留全部运行数据。

平台脚本的加密备份包含已停止 broker 的数据及清单；它与 `jobsimops` 的业务快照／独立 journal 取证归档分别描述，不能把一份 PG dump 当成包含 broker 的完整恢复。当前脚本、Mac受控真实实例、Linux隔离夹具、Windows主机函数与待目标机项见[部署符合性与验证](../.项目相关报告/测试/部署/20261118-成对部署反部署/README.md)，按实际输入与环境分别列证。Linux／Windows原生完整流程、六系统聚合恢复与真实手机扫码不得由语法或其他平台结果外推；[既有NATS限定证据](../.项目相关报告/测试/部署/NATS/README.md)仍只证明自身冻结输入。后端独立同步恢复证据只证明其报告列明的单业务库测试环境。

Web 同时提供桌面和手机 H5，由 HTTPS 网关同源提供。未连接时可重新验证实例或使用已登录账号受权的本机缓存。[Web 说明](../项目代码/大前端代码/PC／Web端代码/Web/README.md)

反部署依据created／reused原点、设备／inode或等价平台身份及当前快照逐项撤回，仅清理有证明的本实例新建资源。缺原点、未知对象、链接／junction、并发改变或验证失败时保留并报告未完成。独立journal、匹配实例身份／凭据与TLS材料、既有备份及恢复钥受保护，部分完成明确报告，不能宣称整机恢复；旧无清单实例也不追认删除资格。

### 2.1、<span id="voip-configuration">可选的 iOS 一对一来电推送</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

未配置时保留[前台语音与视频通话](../项目代码/服务端代码/Go/README.md#ios-voip)。后台唤醒使用[支持 VoIP 的 APNs 提供方证书](https://developer.apple.com/documentation/usernotifications/establishing-a-certificate-based-connection-to-apns)。为每个实例分别设置进程环境，证书链和配套密钥分别存放在仓库外的私有常规文件中，使用明确的绝对路径，不使用符号链接。限制为服务账号可读，Unix 建议 `0600`。不要把密钥正文写入环境或日志。

| 变量 | 取值 |
| --- | --- |
| `JOBS_IM_APNS_VOIP_ENVIRONMENT` | `sandbox` 对应开发签名，`production` 对应生产签名。单实例只选一档 |
| `JOBS_IM_APNS_VOIP_BUNDLE_ID` | 与签名一致的应用标识，如 `com.jobs.im`。服务端自动追加 `.voip` 形成主题 |
| `JOBS_IM_APNS_VOIP_CERT_FILE` | 有效期内、包含 VoIP 服务扩展的 PEM 客户端证书链。与网关 HTTPS 证书分开 |
| `JOBS_IM_APNS_VOIP_KEY_FILE` | 与客户端证书配对、可由服务直接读取的 PEM 私钥。此入口采用证书认证，不接收 `.p8` 令牌签名配置 |

六个系统的部署入口均启动 `jobsimd --service=all`，在启动前传入四项。MacOS 与四种 Linux 继承导出的环境变量，[Windows](./Windows/README.md#voip-process) 在后端进程单独传入。若在同一主机分角色启动，`identity` 需要四项，`conversation` 只需相同的环境名。其余角色无需提供推送密钥。更换证书或环境后重启对应服务，再按[设备接口](../项目代码/服务端代码/Go/接口契约/README.md#voip-wire)重新核验及登记。

仅放行所选环境的出站 HTTPS。服务通过 [**HTTP/2** 与 TLS](https://developer.apple.com/documentation/usernotifications/sending-notification-requests-to-apns) 访问 `api.sandbox.push.apple.com:443` 或 `api.push.apple.com:443`，设置 `apns-push-type=voip`、`apns-priority=10` 和 `apns-expiration=0`。配置缺失或无效时停用此通道。移除四项并重启可关闭推送，已有设备可主动撤销登记。[本地验证](../.测试/后端/README.md#voip-tests)未覆盖真实证书投递及锁屏来电。

普通聊天的外部推送、地图、支付及强保护能力仍按[分期需求](../.需求/README.md)推进。当前测试结果及已知缺口见[实现进度](../.项目相关报告/实现进度/README.md)。

## 三、<span id="tool-versions">内嵌依赖版本</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

复用部署已准备的健康 [**Go**](https://go.dev/) 工具链编译，仅使用标准库，最低 Go 1.24.0。组件查询版本元数据并输出受校验的目标资产，也可对临时模块副本生成只读更新报告；下载、摘要复核、安装切换、归属清单及服务生命周期仍由各系统原生部署入口负责。测试源码独立放在[外置测试目录](../.测试/部署/依赖版本/README.md)，部署不依赖该目录。

### <span id="version-cli">构建与调用</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

MacOS 和 Linux 入口使用 工具版本表渲染器。路径列最多 32 个显示格，较长路径以完整目录为单位省略，超长文件名单独显示省略号，完整路径另列在表格下方。交互菜单的 `fzf` 仍由版本解析器核验，工具版本表省略该行。

[**MacOS**](https://www.apple.com/macos/) 成对入口将解析结果交给工具缓存和 **Go** 专用缓存。前者用官方安装包摘要核对本机归档，按版本和架构加锁，复查已安装的程序后再决定是否下载。完整安装目录和校验文件一起发布。详见[复用条件](./MacOS/README.md#tool-cache)和[隔离测试](../.测试/部署/MacOS/反部署安全.mjs/README.md)。

以下为维护人员在本轮展开的 `依赖版本/` 目录中执行的内部调用示例。目标系统与架构由入口传入。

```shell
go build -mod=readonly -trimpath -o "$RUN_DIR/deploy-versions" .
"$RUN_DIR/deploy-versions" --tool go --os darwin --arch arm64 --minimum-go 1.24.0
"$RUN_DIR/deploy-versions" --tool fzf --os linux --arch amd64 \
  --locked-manifest "$JOBSIM_ASSETS/deploy-tools.lock.tsv"
```

`RUN_DIR` 由原生入口解析并准备；独立调用时先设置为自己的已有临时目录。首次机器没有 Go 时，入口先依照现有受控锁清单校验引导 SDK，再编译本组件检查当前官方稳定版本。

| 参数 | 合同 |
| --- | --- |
| `--tool` | 必填，`go`、`fzf`、`cloudflared`、`node`、`nats-server` 或 `postgres` |
| `--os` | 必填，`darwin`、`linux`、`windows` 或 `freebsd` |
| `--arch` | 必填，`amd64` 或 `arm64`，不以另一架构资源替代 |
| `--minimum-go` | 仅 Go 查询可选，官方最新版本低于项目最低版本时拒绝 |
| `--locked-manifest` | 可选，仅为官方最新资产补缺失的摘要；不回退到锁内旧版本，不改清单 |

Node.js查询官方LTS正式发布，按数值选择最高版本并验证目标系统资产与SHASUMS256；不是将Alpha／预发布或当前安装版本当稳定目标。NATS查询官方最新正式release并校验精确资产名、平台与GitHub SHA256 digest。PostgreSQL查询官方当前受支持版本，返回`unsupported`资产，交由平台入口检查受支持主版本和健康原生工具／包源；不把源码包当原生SDK、不自动升级用户数据库主版本。

MacOS 优先选择同版本、同架构的官方 Node.js `.tar.xz`。官方摘要清单缺少该归档时使用同版本的 `.tar.gz`。首选归档摘要重复或格式错误时停止解析。

成功时 stdout 只输出一行无表头、恰好8列的 TSV，顺序与内嵌工具锁清单相同：

```text
tool<TAB>os<TAB>arch<TAB>version<TAB>filename<TAB>sha256<TAB>url<TAB>kind
```

版本不带 `go`／`v` 前缀；`kind` 为 `tar.gz`、`tar.xz`、`zip` 或 `binary`。当前最新正式版本没有目标平台资产时仍退出0，返回 `tool/os/arch/version/-/-/-/unsupported` 八列，原生入口据此检查已安装工具是否达到该正式版本，不下载其他架构，不把旧锁资产冒充最新。

### <span id="version-sources">官方来源与校验边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- Node.js：[官方发行目录](https://nodejs.org/dist/index.json)与目标版本SHASUMS256；NATS：[官方发行](https://github.com/nats-io/nats-server/releases)；PostgreSQL：[官方版本元数据](https://www.postgresql.org/versions.json)。没有有效目标、重复资产／摘要或来源异常即失败，不能伪造下载依据。

MacOS 与 Linux 通过 PostgreSQL 工具发现读取业务库和独立日志库的 `PG_VERSION`。新实例要求 19.x，既有 18 集群沿用同主版本工具。发现阶段只检查已安装候选，存量迁移由单独维护流程处理。 MacOS 也查找 `~/Library/Developer/JobsServices/IMServer/Toolchains/PostgreSQL/<主版本>/bin/`，与桌面应用的支持目录分开。
- Go 只查询[官方发行元数据](https://go.dev/dl/?mode=json)，在 `stable=true` 条目中数值选择最高正式版本，核对归档版本、目标系统／架构、完整文件名及官方 SHA256；资源地址固定构造为 `https://go.dev/dl/` 下对应文件。
- [**fzf**](https://github.com/junegunn/fzf) 和 [**cloudflared**](https://github.com/cloudflare/cloudflared)分别查询各自 GitHub `releases/latest`；拒绝 draft／prerelease，正式标签、目标文件名和完整官方下载 URL 必须精确匹配。提供的 `digest` 须为 `sha256:` 加64位十六进制。
- 仅在目标资产未提供 digest 时，才从显式锁清单匹配相同工具、系统、架构、版本、文件名、URL及归档类型的既有 SHA256；缺少精确记录、重复记录或非法摘要均拒绝。官方已给出但非法的 digest 不能借旧锁绕过。
- 每次查询有15秒总期限、连接／响应期限和8 MiB响应限制；拒绝来源重定向、非法 JSON、额外响应内容及不合合同的元数据。没有运行态任意 URL、忽略证书、跳过摘要或假称缓存为最新的开关；代理仅沿用调用进程现有环境。

### <span id="version-exit">退出码与版本比较</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 查询退出码 | 含义与调用方处理 |
| --- | --- |
| `0` | 已得到校验成功的8列行；仍须单独处理 `unsupported` |
| `75` | 临时网络／读取失败、HTTP 429／5xx，或 GitHub 403 且限流剩余额度为0；由原生入口按既有等待／取消规则仅重试元数据获取 |
| `2` | 参数、来源／证书、结构、正式标签、资产或摘要校验失败；stderr说明原因，stdout不输出成功行，不能作为下载地址或无限网络重试 |

比较模式不联网，仅接受两个参数：

```shell
"$RUN_DIR/deploy-versions" --compare go1.27.4 --at-least 1.27.3
```

安装版达到目标时输出 `1`、退出0；较旧时输出 `0`、退出1；非法版本退出2且 stdout 为空。仅接受两／三段非负数字版本，可带一个 `go` 或 `v` 前缀；按数值比较，拒绝预发布、后缀和整段命令输出。原生入口先提取真实工具版本，使用条件语句捕获结果，避免严格错误模式把“较旧”误当整次部署失败。

业务库版本与 SDK／工具版本分层管理。报告模式只检查临时 modfile／sum 副本。经部署者确认的后端更新走独立回归与源码锁发布流程。

### <span id="module-report">业务Go依赖的限时只读报告</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

原生入口先将当前源码的 `go.mod`／`go.sum` 复制到模块外本轮运行目录，使用 `.mod` 及配对 `.sum` 文件名，再调用：

```shell
"$RUN_DIR/deploy-versions" --module-report \
  --go-bin "$GO_BIN" --module-dir "$SERVER_ROOT" \
  --modfile "$RUN_DIR/DependencyCheck/backend.mod" --timeout-seconds 30
```

`GO_BIN` 必须是调用方已验证的 SDK 绝对可执行路径。组件默认时限 30 秒，可配置为 1—300 秒。部署入口为后端提供 45 秒，为启用的二维码模块提供 30 秒。`go list -m -u -json -mod=readonly -modfile=<临时副本> all` 检查当前模块路径，子进程固定 `GOWORK=off`、`GOTOOLCHAIN=local`。

组件通过 `go env GOPROXY` 读取生效的模块来源。默认的 `https://proxy.golang.org,direct` 链路最初最多等待 8 秒。超过这段时限后清理代理查询，并在本次总时限内用 `GOPROXY=direct` 查询上游。短于 5 秒的检查和自定义来源沿用原查询。私库、校验和与缓存配置由当前进程继承，直连回退仅作用于这次查询的子进程。

临时mod／sum须是当前源码的完整普通文件副本；拒绝原 `go.mod`、模块内路径、符号链接、与源码共用的硬链接及不匹配副本。查询前后核对源mod／sum的内容与文件身份；发生独立变化时只报错，不用旧副本覆盖用户更新。stdout只在全部检查成功后输出有更新的模块，每行 `path<TAB>current<TAB>available`，按模块路径排序、无表头；查询成功且无更新时stdout为空。

- 退出0：报告完成；有更新也只是提示，未执行 `go get`、`tidy` 或源码版本变更。
- 退出3：查询失败、报告异常、超时或取消。stderr 给出脱敏的失败原因，部署可继续使用现有依赖锁。
- 退出2：参数／路径／副本或源码不变性校验失败，原生入口停止核对，不能当成一般网络失败略过。该子模式不返回75。

SDK及其子树只属于本次检查：Unix使用独占进程组；Windows先挂起创建、绑定独占Job后恢复线程，并设置关Job时回收。超时、SIGINT／TERM取消及正常结束均清理本次检查子树，避免后台查询残留；不按名称或端口停止其他Go进程。

## 四、<span id="deploy-qr">内嵌地址二维码</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

由部署入口调用的独立 [**Go**](https://go.dev/) 工具，使用本地已准备的 Go 构建，不依赖 Python、Node.js 或在线二维码网站，不修改业务后端模块。

### <span id="usage">输出与使用</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```shell
go build -mod=readonly -trimpath -o ./deployqr .
./deployqr --output-dir ./本轮二维码 --title '部署入口' \
  --entry '用户端|https://example.com/' \
  --terminal-width 100 --terminal-height 50 --ansi
```

- 完整 URL 原样编码；可重复传入多个有明确用途的入口，第一项为主入口。输出目录必须为本次运行独占且非符号链接的目录，不编造不存在的管理网页。
- 每个入口生成保留四模块白色静区的 SVG 和 PNG。黑白码中央保留一圈白边并嵌入 JobsIM 品牌图，其余区域为黑白模块。极长的手工输入若超出最高纠错等级的容量，继续生成完整的黑白码。`index.html` 内嵌 SVG，无外部资源，浏览器直接打开即可扫码、选择复制文本或点击访问。
- 终端在二维码组前显示「━━━━━━━━━━ 部署结果 ━━━━━━━━━━」。每个入口的标题下方紧邻二维码印出完整 URL，与扫码结果逐字一致。调用方传入当前的 `--terminal-width 列数 --terminal-height 行数`，终端支持色彩时传入 `--ansi`，入口名以红色加粗显示，网址为绿色下划线。设含四模块静区的边长为 N。有至少 `2N+2` 列、`N+6` 行时，用黑白背景色和双空格绘制整模块。更小的终端用黑白半块紧凑绘制，至少需要 `N+2` 列、`⌈N/2⌉+5` 行。第一项主入口最后绘制，多个入口滚屏后仍能看到当前主码。离线文件仍按入口顺序保存。
- 未传 `--ansi`、设置 `TERM=dumb` 或设置 `NO_COLOR`（包括空值）时，尺寸足够便使用无色半块字符，显示对比由终端主题与字体决定。空间不足会报告所需列数与行数，并列出完整 URL 和备份路径。缩放后可从运行菜单按新尺寸重新绘制。离线文件由用户手动打开。调用方为非交互输出传入 `--terminal-width 0`，此时只输出标题、完整地址和备份路径。高度 0 表示调用方未限制高度。
- 六系统部署结果自行显示标题和完整 URL，生成器在默认宽度为零时传入 `--matrix-only`，只生成浏览器扫码页和图片。部署入口列出本轮扫码页路径，用户按需从运行菜单「打开网页二维码」。
- `--terminal-entry <完整 HTTPS URL> --terminal-width <列数> --terminal-height <行数> --ansi` 只向标准输出绘制一个黑白二维码，部署入口将其显示在当前已校验的调试网址下，涵盖默认局域网、穿透回退及穿透成功。设含白色静区的边长为 N。有 `2N+2` 列及 `N+6` 行时显示整方格。有 `N+2` 列及 `⌈N/2⌉+4` 行时可用紧凑码。窗口高度更小时，只要宽度可容纳整方格，就写入普通滚动区。关闭颜色、实际宽度不足或地址无效时返回诊断，部署终端提供本地图片页。
- `--terminal-card-files` 保留给独立编码调用者或既有夹具。按 `--entry` 的顺序写出 `01-terminal.txt` 等文件，每个文件只保存该地址的终端二维码或尺寸提示，宽度为 0 时写空文件。完整的 HTML、SVG、PNG 继续生成，标准输出只给离线备份路径。卡片标题、网址及本地后台凭据由部署入口分别处理。
- `--expire --output-dir ./本轮二维码` 将页面标记为失效，不再显示可扫码入口。已另存的图片无法撤销；图片只记录地址，服务和临时隧道结束后不再代表可用入口，重新部署必须使用新码。
- 使用最终对外地址。`0.0.0.0`、`[::]` 是监听地址，拒绝生成；回环地址明确标记“仅本机，手机不可用”。公网扫码只使用本轮实际隧道地址或明确配置并另验可达性的正式HTTPS地址，不推测域名或自动公开实例。
- 不在入口中放账号、密码、令牌或签名。本工具拒绝 URL userinfo 以及常见认证查询参数；普通查询参数、URL 转义与片段保持原文。该检查不替代调用方确认地址不含秘密。
- 二维码构建或生成失败仅告警；部署仍保留可复制 URL。辅助二进制和本轮二维码均放本项目 Runtime 的本次独占会话目录，归原部署与反部署清单统一管理。

管理员验证器使用独立的 `--authenticator` 模式。从标准输入读取已核对的私有绑定 JSON，在当前交互终端绘制 TOTP 绑定二维码。参数为 `--terminal-width`、`--terminal-height` 和可选的 `--ansi`。紧凑模式按实际图案行数判断可用空间，默认 `admin` 的二维码可在 80 列 × 24 行的终端显示。该模式只输出二维码图案，绑定资料不会进入访问二维码、图片、网页或部署日志中的二维码备份。终端空间不足时可放大后从运行菜单重试，也可用现有的手动密钥。 [Google Authenticator 的绑定格式](https://github.com/google/google-authenticator/wiki/Key-Uri-Format)

### <span id="dependency">来源与固定版本</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

内嵌品牌图由 [Web 品牌原图](../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg)导出为 128 × 128 PNG。部署工具将同一品牌图内嵌到 SVG 和 PNG，构建与运行沿用现有 Go 依赖。

二维码编码依赖 [**go-qrcode**](https://github.com/skip2/go-qrcode)，固定版本 `v0.0.0-20200617195104-da1b6568686e`，完整校验值在 `go.sum`，MIT 许可原文保留在 `LICENSE-go-qrcode.txt`。未复制或修改第三方源码；依赖准备沿用部署当前进程的 Go 镜像、官方回退及缓存配置，模块下载后依照 Go 校验机制核对内容。地址仅在本机内存参与编码，HTML/SVG/PNG 生成过程不联网。

<a id="🔚" href="#前言">回到首页</a>
