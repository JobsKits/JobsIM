# <span id="前言">生命周期.ps1</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、范围](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、范围 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[测试源码](./生命周期.ps1)验证 Windows 自包含部署内核的宿主隔离行为。参数、夹具、工具和原生未验范围见[测试说明](../README.md)。

静态核对三个快捷入口查找 PowerShell 的位置、动作标记、参数传递和失败暂停条件。部署和数据库归零通过 `deployment.entry` 定位部署脚本，反部署通过 `undeployment.entry` 定位反部署脚本。每个入口只能匹配一个同名脚本包。

在隔离实例中切换项目根路径和用户 SID，验证 `owner.json`、`origin.json` 的归属校验与原件保留。检查运维命令误用 `-Mode` 时在读取实例前退出。长路径下用 OpenSSL 首次签发本地证书并校验局域网证书，确认首签无需创建 `ca.srl`。

源码预检覆盖缺少 TypeScript、Vite、JobsMobileDB 包文件和空文件。使用临时符号链接验证本期包可用，拒绝另一目录里的同内容包，并确认预检失败时不会进入部署前的数据归零菜单。Windows 原生目录联接与文件对象身份另须目标机核对。

[组件官网](../../../../部署/Windows/README.md#component-sites)用例模拟双站源码缺失、Web 或数据库官网缓存提供依赖、构建产物为空、入口 404 和脚本收到 HTML。构建及归档工具使用替身，核对无效产物不会发布。检查九个 HTTPS 路径的顺序、两个直达链接、原三个二维码与浏览器打开顺序。

[数据库归零](../../../../部署/README.md#database-reset)用例检查默认目录缺失时跳过 CLI [**SQLite**](https://sqlite.org/) 清理，普通文件或链接占位、缺少 [**Go**](https://go.dev/) 时停止。工具替身核对实例参数与离线配置，并验证取消、预检或备份失败均不清理，业务库失败不删本地数据，CLI 清理失败保留断点，重试成功才撤销断点。

独立窗口用例检查[**命令提示符（CMD）**](https://learn.microsoft.com/zh-cn/windows-server/administration/windows-commands/cmd) 的启动参数和独立控制台标志。用窗口替身核对连续启动、公开 CA 的使用范围、`interactive` 参数、[**fzf**](https://formulae.brew.sh/formula/fzf) 路径的传递与缺省、异常参数和失败提示。客户端交互不占用部署控制台。目标系统的窗口显示和关闭行为另验。

本地访问专项核对回环未调用编码器且无扫码菜单。合成私有 IPv4 验证两项访问菜单、默认局域网、可选 Quick 以及公网切换后依旧独立交付局域网描述。ngrok 夹具核对取消、运行菜单独立确认、请求格式及仅清理临时分享资料。使用实际 OpenSSL 签发并严格验真会话证书，核对原 TLS 文件。证书夹具提供固定磁盘预算，真实磁盘门禁另有专项检查。可用 `JOBS_IM_OPENSSL` 指定已安装的 OpenSSL。

[移动端交付](../../../../部署/Windows/README.md#modes)用 PowerShell 子进程替身验证本地调试、Quick 局域网地址、正式上线、宿主隔离、设备补送和移动构建就绪提示。临时目录验证反部署检查收据后才调用撤回工具，收据变更时保留现场。未启动移动应用，也未向真机发送文件。

部署计时专项在宿主 PowerShell 核对实际子命令等待、连续 HTTPS 试探、失败状态及纯文本阶段起止。控制台缓冲区替身验证同一秒内计时行的行尾依次旋转，后台日志照常保留，行位置失效或终端缩放时降级为纯文本。Windows 原生终端的呈现待验。

网页二维码夹具核对唯一结果和文件路径、按需打开、地址变化换页及旧页失效与图片撤下。管理员交付夹具核对已验证的局域网和 Quick Tunnel 入口。账号密码紧跟后台二维码，仅写部署机调试交互控制台，连续展示同一入口时不会重复。模拟 HTTPS 信任和后台打开，核对预填令牌只在可信后台的打开动作中使用。

<a id="🔚" href="#前言">返回前言</a>
