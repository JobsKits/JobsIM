# 部署地址二维码

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、输出与使用](#usage)
- [二、来源与固定版本](#dependency)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：24（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

由部署入口调用的独立 [**Go**](https://go.dev/) 工具，使用本地已准备的 Go 构建，不依赖 Python、Node.js 或在线二维码网站，不修改业务后端模块。

## 一、<span id="usage">输出与使用</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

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

## 二、<span id="dependency">来源与固定版本</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[内嵌品牌图](./Logo.png)由 [Web 品牌原图](../../../代码/项目代码/项目代码/Web/Public/Logo.svg)导出为 128 × 128 PNG。部署工具将同一品牌图内嵌到 SVG 和 PNG，构建与运行沿用现有 Go 依赖。

二维码编码依赖 [**go-qrcode**](https://github.com/skip2/go-qrcode)，固定版本 `v0.0.0-20200617195104-da1b6568686e`，完整校验值在 `go.sum`，MIT 许可原文保留在 `LICENSE-go-qrcode.txt`。未复制或修改第三方源码；依赖准备沿用部署当前进程的 Go 镜像、官方回退及缓存配置，模块下载后依照 Go 校验机制核对内容。地址仅在本机内存参与编码，HTML/SVG/PNG 生成过程不联网。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
