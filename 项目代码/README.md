# <span id="前言">JobsIM 代码</span>

![JobsIM](./大前端代码/PC／Web端代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、独立实现](#jobs-toc-heading-2)
- [二、AI 检索](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：18（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**消息安全**　单聊和群聊由发送设备加密、接收设备验签解密。HTTPS 与 WSS 同时保护连接。详见[接口与密钥生命周期](./服务端代码/Go/接口契约/README.md#e2ee-v1)和[各端实测范围](../.项目相关报告/资产盘点/README.md#e2ee-current)。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、独立实现 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

- [Go后端](./服务端代码/Go/README.md)：真实PostgreSQL、按域HTTP角色、统一[接口契约](./服务端代码/Go/接口契约/README.md)。
- [Web](./大前端代码/PC／Web端代码/Web/README.md)：React/TypeScript、同源会话、IndexedDB。
- [官网产品线](../.官网/README.md#products)说明各端用途和使用入口。[管理工作台](./大前端代码/PC／Web端代码/Web/README.md#admin-workbench)可从注册人数查看并搜索账号。
- [iOS](./大前端代码/移动端代码/iOS/README.md)：Swift/UIKit、JobsByPods与原生存储。
- [Android](./大前端代码/移动端代码/Android/README.md)：Kotlin/Compose、Room。
- [HarmonyOS](./大前端代码/移动端代码/HarmonyOS/README.md)：ArkTS/ArkUI、RDB。
- [CLI](./大前端代码/CLI端代码/README.md)：Go命令行与稳定待发身份。
- [MacOS](./大前端代码/PC／Web端代码/MacOS/README.md) 使用 Swift、SwiftUI 和 AppKit，提供独立的 Mac 聊天窗口。
- [WindowsOS](./大前端代码/PC／Web端代码/WindowsOS/README.md) 使用 C# 和 Windows 专用 WPF，随包提供桌面运行时。

命令行是独立的极简聊天前端，和移动端、PC／Web 端平级。各端共用服务协议，依赖见[项目依赖](./项目依赖/README.md)。[接入示例](../.接入示例/README.md)列出各端入口和运行方法。需求以[需求目录](../.需求/README.md)为唯一产品目标，代码状态见[实现状态](../.项目相关报告/实现进度/README.md)。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、AI 检索 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

工程根目录的 `.codegraph/` 用于跨端查询，排除范围见[索引配置](../codegraph.json)。七个客户端、Go 后端与[部署测试](../.测试/部署/README.md)各自保留本机索引。进入对应目录后运行 `codegraph sync .` 更新，用 `codegraph status --json .` 核对状态。新副本需先运行 `codegraph init --local-only .`。索引由工具生成，Git 忽略。

例如在 [Go 后端](./服务端代码/Go/)执行 `codegraph explore "Handler"` 可以核对 HTTP 路由。Shell、PowerShell 和批处理脚本未纳入本机工具支持范围，请从[六系统部署入口](../部署/README.md#systems)直接查阅。

<a id="🔚" href="#前言">回到首页</a>
