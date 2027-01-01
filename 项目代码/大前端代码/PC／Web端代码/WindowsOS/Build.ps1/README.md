# JobsIM WindowsOS 构建入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、构建与检查](#commands)
- [二、调试版部署资料](#debug)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：19（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[Build.ps1](./Build.ps1) 供开发者构建 [WindowsOS 桌面试用版](../README.md)。已取得成品的使用者只需完整解压并运行 `JobsIM.exe`。

## 一、<span id="commands">构建与检查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

需要 [**PowerShell**](https://learn.microsoft.com/powershell/) 5.1 或更新版本、可执行的 [**.NET 11 SDK**](https://dotnet.microsoft.com/download)。以下命令在脚本目录执行。脚本依据自身路径定位工程，在其他工作目录可用脚本完整路径调用。

```powershell
& .\Build.ps1 -Check
& .\Build.ps1 -Publish -Configuration Debug
& .\Build.ps1 -Publish
```

- 默认或 `-Check` 只检查工程、SDK 可执行文件及版本。脚本不更改执行策略或安装依赖。策略阻止时请走管理员批准的脚本分发路径。
- `-Publish` 允许还原运行时依赖并写入工程的 `obj`、`bin` 和 `Dist`。首次还原需能访问对应的 NuGet 源。若已为 `win-x64` 完成还原，可追加 `-NoRestore`。
- 先在临时目录检查 EXE、运行时、WPF 和归档入口，再生成 `Dist/JobsIM-win-x64` 与同名 ZIP。已有同名成品移入 `Dist/Previous-日期时间`，失败时保留暂存文件供排查。成功返回 0，发布失败保留 `dotnet` 退出码，其他异常返回 1。
- 默认打包 Release。传入 `-Configuration Debug` 时输出 `Dist/JobsIM-win-x64-Debug` 与同名 ZIP。两个版本已在 MacOS 调用 PowerShell 验证，Windows PowerShell 5.1、冷机首次还原与实机运行待验。

## 二、<span id="debug">调试版部署资料</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

先按[桌面调试需求](../../../../../.需求/IM需求明细表.md/IM需求明细表.md#desktop-debug-deployment)部署服务，再使用上面的调试打包命令。直接运行 `dotnet build -c Debug` 也会校验资料。常规 Release 构建跳过调试资料读取。

- 自动查找时，[Windows 部署](../../../../../部署/Windows/README.md)取 `%LOCALAPPDATA%\JobsIM\Instances\<项目路径摘要>\local\frontend-build.json`。当前用户的默认部署地址变更后，重启 Debug 客户端可读取同一部署 ID、同一模式的新资料。MacOS 交叉构建按 [iOS 的仓库引用和实例目录规则](../../../移动端代码/iOS/Scripts/README.md#examples)读取收据。新旧目录同时存在同一 ID 时停止，另建实例后请重新构建调试包。复制到另一台电脑只需完整的 Debug 压缩包。
- 自定义输入按优先级取 `JOBS_IM_FRONTEND_BUILD_RECEIPT` 指定的公开收据、`JOBS_IM_DEPLOY_STATE` 所指目录下的收据、平台默认目录。CA 默认取收据旁的 `TLS/ca.crt`，可通过 `JOBS_IM_FRONTEND_PUBLIC_CA_FILE` 精确指定公开证书。请提供绝对路径。运行时若设置收据或实例目录，同样只接受当前绑定的部署和模式。连接信息异常时保留手动入口。
- 收据须提供模式、带端口的 HTTPS 地址和部署 UUID。`debug` 仅允许规范的私有局域网 IPv4 与配套单份 PEM 根 CA。公网域名使用 `online` 模式与系统信任。未提供有效输入时，普通调试构建失败。仅在隔离测试时显式设置 `JOBS_IM_ALLOW_UNCONFIGURED_BUILD=1` 且不指定收据文件，生成手动连接的 Debug 包。
- 包内不保留源目录路径、账号、密码或私钥。调试包会携带本次连接地址、部署 ID 及适用的公开 CA，只交给对应实例的调试人员。验证步骤见[成品检查](../../../../../.测试/前端/WindowsOS/README.md#debug-bundle)。

<a id="🔚" href="#前言" style="font-size:17px; color:green;"><b>我是有底线的➤点我回到首页</b></a>
