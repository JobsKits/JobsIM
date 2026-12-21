# JobsIM · 接入示例

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、本机联调](#run)
- [二、客户端调用](#platforms)
- [三、组件示例](#modules)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

在登录前核对服务。七个客户端通过 [GET /api/bootstrap](../项目代码/后端/Go/control.go) 读取服务名，只接受协议版本 `1` 和预期的部署标识。实际服务请填受信任的 HTTPS 源地址及部署方提供的标识。示例不读取账号、密码或会话令牌。

## 一、<span id="run">本机联调</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

使用 [Go 后端](../项目代码/后端/Go/go.mod) 指定的工具链。先从 JobsIM 根目录运行以下命令。[示例宿主](./后端/Go/main.go) 调用实际的 [JobsIM 网关](../项目代码/后端/Go/server.go)，把请求转给进程内的测试服务。仅开放本机启动接口，不连接数据库。省略 `-serve 3m` 会在自检后直接退出。

```sh
cd 代码/项目代码/后端/Go
go run -mod=readonly ../../../接入示例/后端/Go/main.go -serve 3m
```

在第二个终端从 JobsIM 根目录进入示例目录。将上一条命令输出的地址和标识整行粘贴给 `read`，例如 `http://127.0.0.1:56722 jobsim-example`。端口由系统分配。第一条调用应输出 `JobsIM Demo`，第二条应拒绝错误标识并返回非零退出码。

```sh
cd 代码/接入示例
read -r origin deployment
go run CLI/main.go "$origin" "$deployment"
go run CLI/main.go "$origin" wrong
```

## 二、<span id="platforms">客户端调用</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

以下命令沿用第二个终端的目录和变量。移动应用请使用设备信任的 HTTPS 服务，设备的回环地址仅指向设备自身。

| 平台 | 实际入口 | 运行与接入 |
| --- | --- | --- |
| Flutter 宿主 | [Dart](./Flutter/jobs_im_bootstrap.dart) | 移动与桌面宿主调用 `jobsIMServerName`，本机用 `dart Flutter/jobs_im_bootstrap.dart "$origin" "$deployment"`。这是第三方宿主接入，未增加独立客户端。浏览器使用 Web 入口 |
| CLI | [Go](./CLI/main.go) | `go run CLI/main.go "$origin" "$deployment"` |
| Web | [浏览器模块](./Web/JobsIMBootstrap.mjs) | 在同源页面导入后调用 `await jobsIMServerName(expectedID)`。用下方 Node 命令可独立验证 |
| iOS | [Swift](./iOS/JobsIMBootstrap.swift) | 将文件加入应用目标，异步调用 `try await JobsIMBootstrap.load(from: originURL, expectedID: expectedID)`，读取 `name` |
| MacOS | [命令行宿主](./MacOS/JobsIMProbe.swift) | 与 iOS 复用网络实现，编译命令见下方 |
| WindowsOS | [C#](./WindowsOS/JobsIMProbe.cs) | .NET 11 运行 `dotnet run --file WindowsOS/JobsIMProbe.cs -- "$origin" "$deployment"`。PowerShell 把两个变量替换为实际值 |
| Android | [Kotlin](./Android/JobsIMBootstrap.kt) | 应用声明 INTERNET 权限并引入 Kotlin 协程。协程内调用 `jobsIMServerName(URL(origin), expectedID)`，后台线程执行请求 |
| HarmonyOS | [ArkTS](./HarmonyOS/JobsIMBootstrap.ets) | 声明 `ohos.permission.INTERNET`，导入并调用 `await jobsIMServerName(origin, expectedID)`。地址不带末尾斜杠 |

```sh
node --input-type=module -e 'import {jobsIMServerName} from "./Web/JobsIMBootstrap.mjs"; console.log(await jobsIMServerName(process.argv[2],process.argv[1]))' "$origin" "$deployment"
swiftc iOS/JobsIMBootstrap.swift MacOS/JobsIMProbe.swift -o "$TMPDIR/JobsIMProbe"
"$TMPDIR/JobsIMProbe" "$origin" "$deployment"
```

## 三、<span id="modules">组件示例</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[聊天组件](../项目依赖/JobsIMKits/代码/接入示例/)与[移动数据库](../项目依赖/JobsMobileDB/代码/接入示例/)由各自组件提供独立示例。[远控](../项目依赖/JobsRemoteKits/代码/接入示例/)和[中继](../项目依赖/JobsRelayKits/代码/接入示例/)为标准版预留。基础版不加载这两个模块。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
