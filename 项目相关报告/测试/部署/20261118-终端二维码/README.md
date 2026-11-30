# <span id="前言">JobsIM 终端二维码验证</span>

![JobsIM](../../../../代码/项目代码/前端/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、2026-11-26 终端内显示](#terminal-qr-20261126)
- [二、2026-11-18 显示与入口](#jobs-toc-heading-2)
- [三、2026-11-18 实际验证](#jobs-toc-heading-3)
- [四、2026-11-18 根因、失败与收尾](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

---

## 一、<span id="terminal-qr-20261126">2026-11-26 终端内显示</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

各平台将可扫码的部署地址绘制在当前终端。终端宽高足够时使用黑白整模块，较小的窗口使用紧凑半块，关闭 ANSI 时使用颜色受主题控制的字符图。空间不足时给出所需尺寸、完整 URL 和本轮离线备份路径。放大终端后可从运行菜单按新尺寸重绘。系统图片查看器与离线扫码页由用户手动打开。非交互模式输出地址及备份路径，回环模式只提供本机地址。

| 检查 | 2026-11-26 结果与范围 |
| --- | --- |
| 公共 Go 编码器 | 离线构建及 HTML、SVG、PNG 生成通过。2 张 PNG 精确解码，2 个带凭据 URL 均被拒绝。[基础二维码验证](../../../../测试/部署/二维码/README.md) |
| macOS | 两份实际入口函数共 24/24 通过。真实 PTY 覆盖黑白整模块与紧凑半块、NO_COLOR、TERM=dumb、窗口过窄／过矮、放大后经 fzf 重绘、局域网与合成公网地址、回环和重定向。使用 Menlo 在深浅背景成像黑白整模块与紧凑半块，由 CoreImage 精确解码，扫码期间图形查看器调用次数为 0。 |
| 四个 Linux 发行版 | 八份脚本语法及配对对照通过。隔离 PTY 覆盖有 ANSI、NO_COLOR、菜单重绘和重定向。46×24 的 PTY 用实际菜单函数核对首次显示和重绘后均等回车、回环直接进菜单，以及等待时 Ctrl+C 清理子进程并以 130 退出。定向夹具 13/13。全套主机夹具 103 通过、6 跳过，1 项在 macOS 自带 Bash 3 下因既有空数组 `registration_flags[@]` 与 `nounset` 组合失败。移除二维码相关执行路径后仍可复现该项。 |
| Windows | 两份脚本语法及配对对照通过。macOS 上的 PowerShell 隔离夹具通过 48/48，涵盖当前地址重绘、图形查看器调用监测与 TERM=dumb 回退。使用真实 Go 编码器的 PowerShell PTY 通过 6 种输出模式，涵盖整模块、紧凑半块、NO_COLOR、TERM=dumb、过窄提示和重定向，同时核对保留扫码画面与纯文本日志。 |

复跑入口见[终端二维码定向验证](../../../../测试/部署/二维码/终端二维码.py/README.md)、[Linux 部署验证](../../../../测试/部署/Linux/验证入口.mjs/README.md)和[Windows 生命周期验证](../../../../测试/部署/Windows/生命周期.ps1/README.md)。Linux／Windows 原生终端、实体手机相机扫码和公网可达性待实测。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、2026-11-18 显示与入口 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

足尺寸可交互终端直接显示黑白二维码，Mac扫码停留后回车进入网页菜单，避免fzf立即盖住码。公共编码器采用背景色40／47与双空格绘制整模块，不依赖块字符填满字体单元。按当前TTY列／行实测空间，四模块静区保留；宽度需2N+2列、高度需N+6行，N为含静区的模块边长。

宽窄或颜色条件无法可靠绘码时，Mac自动打开本轮本地PNG；Linux在图形会话中使用xdg-open，Windows仅在本地交互桌面请求图片。NO_COLOR即使为空也不输出ANSI，同时本地黑白PNG提供可靠展示；无ANSI字符图本身不冒称通用手机扫码通过。无法打开图片时明确未完成并保留URL、PNG和HTML，不假报已显示。

仅本机URL仍标明“手机不可用”，扫码不会改变地址的网络可达性，也不自动建立公网穿透。非TTY不等待输入、不在Mac弹原生窗口。既有运行终端不会热替换已加载脚本，新逻辑在重新运行[部署快捷入口](../../../../部署/MacOS/【MacOS】双击部署（快捷入口）.command)时生效，不为展示二维码擅自重启用户实例。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">三、2026-11-18 实际验证 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

| 检查 | 结果与原件 |
| --- | --- |
| Mac真实PTY | [18通过／0失败](./最终背景方格PTY/summary.json)，含80×50、80×30、32列、12行、NO_COLOR空值、TERM=dumb、双地址、实际fzf回车停留和非TTY |
| 终端成像 | 12张使用真实Menlo的深浅背景成像经CoreImage逐字解码；[深色样本](./最终背景方格PTY/0-80列50行/终端字体-dark.png)已查看。此为PTY字节与原生字体／ANSI单元成像，不是用户现有Terminal窗口截图 |
| Linux调用与语法 | [8个QR函数在Mac Bash隔离实际调用、10份Mac／Linux语法](./跨平台调用与语法.json)通过；未运行Linux原生终端／桌面 |
| Windows调用与解析 | [2个正式函数在Mac PowerShell隔离实调用、2份解析](./Windows二维码合同.json)通过；不等于Windows原生显示 |
| 基础离线码 | [2个PNG精确解码、2类凭据URL拒绝](./基本二维码.json)；未改地址保护合同 |

2026-11-18 的源码与证据 SHA 见[摘要](./summary.json)及[输入](./当前源码SHA256.json)。实际测试入口和复跑说明在[独立二维码测试](../../../../测试/部署/二维码/终端二维码.py/README.md)。物理手机相机扫码、真实公网连通、Linux／Windows原生窗口显示尚未验收。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">四、2026-11-18 根因、失败与收尾 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

原Mac／Linux调用没有开启终端绘制，Windows固定宽度0；COLUMNS也不足以代表当前TTY尺寸。首次块字符方案在真实字体成像中出现finder裂缝和长URL解码失败，原红／中间绿色原件均保留；最终改用可靠背景格，不降低解码阈值。扫码停留路径另触发原zsh超时`.1`错误，已修为`0.1`并实测回车菜单。

[收尾](./收尾.json)与[原生预览收尾](./原生预览收尾.json)记录 2026-11-18 当轮 PTY／fzf／sleep 退出，只精确关闭本轮PNG文档，不退出共享Preview。未启动／停止用户9443、PG、NATS或隧道，未修改全局终端Profile、缓存配置或用户实例数据。前轮Linux96／Windows38／Mac50和旧SHA保持原冻结输入，不追认本轮二维码增量。

<a id="🔚" href="#前言">回到首页</a>
