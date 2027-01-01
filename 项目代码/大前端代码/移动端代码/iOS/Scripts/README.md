# <span id="前言">JobsIM iOS 工程脚本</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、入口与影响范围](#entries)
- [二、使用方式](#examples)
- [三、同步目录与签名](#project-model)
- [四、实际验证与边界](#validation)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：31（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本目录提供 [**Ruby**](https://www.ruby-lang.org) 原生工程准备、配置维护与模拟器构建入口。脚本从自身位置解析工程根目录，固定路径保持不变；客户端运行说明见[上级 README](../README.md)。[**Xcode**](https://developer.apple.com/xcode) 的手动 Pod Install 和 Pod Update 入口见 [ScriptsByPods](./ScriptsByPods/README.md)。

## 一、<span id="entries">入口与影响范围</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

> 三个入口分别处理依赖、工程配置和模拟器构建；按实际需要选择，不将依赖准备作为每次签名排障的前置动作。

| 源码 | 行为 | 写入与失败边界 |
| --- | --- | --- |
| [PrepareDependencies.rb](./PrepareDependencies.rb) | 优先定位模板的 `JobsModules`，旧模板回退到 `JobsByPods`，仅在工程缺失时运行生成器。执行 `pod install`，按[依赖清单](../Podfile.deps)接入本地组件与独立测试，外部依赖由 CocoaPods 安装。[**GRDB**](https://github.com/groue/GRDB.swift) 使用[带 SHA-256 的官方归档](../Dependencies/GRDB.source.json) | 更新 `Pods/`、锁文件和工作区。模板缺失、生成或安装失败即退出，错误写到终端。无需预装模板第三方库 |
| [GenerateProject.rb](./GenerateProject.rb) | 首次建立工程及共享 Scheme；已有工程时原位维护主 App 同步目录、测试引用与签名配置 | 不运行 `pod install`，不重装依赖；保留现有 target UUID、Pods 集成、测试资源、基础 xcconfig 和已有共享 Scheme |
| [EmbedDeployment.rb](./EmbedDeployment.rb) | 主 App 的编译前阶段读取本期 `部署地址.json` 或指定的 `frontend-build.json`。打包白名单内的地址描述，Debug 局域网包另打包公开 CA | 缺收据或端口、格式或签发属性不匹配时阻断。显式隔离模拟器测试可以无地址构建 |
| [SimulatorCapture/Build.rb](./SimulatorCapture/Build.rb) | 带有效部署收据的模拟器构建编译、签名并打开 [Mac 助手](./SimulatorCapture/JobsIMCapture.swift)，可单独执行。使用 macOS 14 及以上的系统框架 | 安装在当前用户 `~/Library/Application Support/JobsIM/SimulatorCapture/`，未配置的隔离构建和 iPhone 包不包含助手。仅[本机进程间通信](./SimulatorCapture/SimulatorBroker.swift)，不注册开机启动项 |
| [Build.rb](./Build.rb) | 对指定模拟器执行 build 或 test，可用重复 `--only=` 定向测试 | 写入工程 `build/DerivedData`、日志及唯一命名的测试结果；返回真实构建退出码，不清理历史结果或其它工程 |

## 二、<span id="examples">使用方式</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

以下示例从 `项目代码/大前端代码/移动端代码/iOS/` 执行，需要现有 [**Xcode**](https://developer.apple.com/xcode/)、Ruby／[**xcodeproj**](https://github.com/CocoaPods/Xcodeproj) 和 [**CocoaPods**](https://cocoapods.org/) 环境；脚本不会安装全局工具。

```sh
# 仅在明确需要准备依赖时执行；会运行 pod install。
JOBS_SWIFT_TEMPLATE="<Swift 基础工程源码目录>" ruby Scripts/PrepareDependencies.rb

# 新建或维护工程配置；不会运行 pod install。
ruby Scripts/GenerateProject.rb

# 部署就绪后，手动选择本期工程构建。
ruby Scripts/Build.rb <模拟器UUID>
# 如需指定其他部署收据，可改用下行。
JOBS_IM_FRONTEND_BUILD_RECEIPT="<部署终端列出的 frontend-build.json>" ruby Scripts/Build.rb <模拟器UUID>
# 隔离测试可以使用无预填地址的模拟器包。
ruby Scripts/Build.rb --test <模拟器UUID>
ruby Scripts/Build.rb --test <模拟器UUID> --only=JobsIMTests/IMSessionTests
ruby Scripts/Build.rb --test <模拟器UUID> --only=JobsIMTests/IMMobileDBProbeTests
```

依赖准备与 Podfile 从当前 iOS 工程的祖先目录查找同族 <u>[**Swift**](https://www.swift.org/)</u> 基础工程。安装或更新时，Podfile 还可从同一模板加载[官方 CDN 下载重试模块](./ScriptsByPods/README.md#trunk-retry)。当找到多份或工程放在其他位置时，用 `JOBS_SWIFT_TEMPLATE` 指定模板源码目录。首次安装或本机缺少缓存时需要访问上游仓库。增删或移动本地 Pod 源文件后，可沿用此入口刷新当前工作区的编译清单。

构建不传 UUID 时，build 查找名为 `JobsIM Native` 的可用模拟器，test 查找 `JobsIM Instance Trust`；找不到即退出，不创建或重置用户模拟器。日志位于 `build/build.log` 或 `build/test.log`，测试结果位于 `build/Results/`。本入口固定使用 `platform=iOS Simulator`，不接受真机 UDID 作为真机构建捷径。

[**Xcode**](https://developer.apple.com/xcode) 手动运行同样经过编译前阶段。无显式收据或实例目录时，iOS 优先读取本期 `../../../../../.jobsim-local/mobile/部署地址.json`。局域网 Debug 同时读取同目录的 `信任证书.crt`，核对私有 IPv4、证书有效期和 SHA256 指纹。目录存在但资料不完整时停止构建。正式部署只打包地址和实例身份。显式收据的 Debug 证书默认取相邻的 `TLS/ca.crt`，也可传入 `JOBS_IM_FRONTEND_PUBLIC_CA_FILE`。隔离模拟器使用 `JOBS_IM_ALLOW_UNCONFIGURED_BUILD=1` 可跳过自动查找。

自动查找本期局域网资料时，如有 `.jobsim-local/instance.ref`，须核对调试实例身份。正式部署使用独立的服务器实例。没有移动端资料目录时，沿用原实例 ID 查找规则，无引用时取仓库路径摘要。`~/Library/Application Support/` 下新目录为 `JobsSoftwareProjects/IMServer/Instances/<实例 ID>`，旧目录为 `JobsIM/Instances/<实例 ID>`。两处同时存在时停止自动选择。可通过 `JOBS_IM_DEPLOY_STATE` 指定实例目录，或用优先级更高的 `JOBS_IM_FRONTEND_BUILD_RECEIPT` 指定收据。更换部署身份后需重新构建调试包。

## 三、<span id="project-model">同步目录与签名</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

生成或迁移工程时，会清理旧演示主机配置的同步目录引用。Debug 和 Release 均按文件名排除 `demo-host.json`，旧工作副本中残留的文件不会进入 App。

生成器使用 `PBXFileSystemSynchronizedRootGroup` 对应物理 `JobsIM/`，由 <u>[**Swift**](https://www.swift.org/)</u> 源码、Assets 和十语 `.lproj` 自动形成 App 成员。`App`、`Resource`、`Services`、`UI` 及下级目录随磁盘变化；`Resource/Info.plist`、`Resource/Simulator.entitlements` 保持可见，但排除自动资源成员资格，继续由构建设置引用。现有工程迁移会移除这些物理文件的旧显式引用，避免重复编译或复制；测试源码和夹具仍归原测试 target。

新工程默认使用团队 `K5692KLW75`、Automatic 签名及原 Bundle ID。原位生成保留已选团队和推送开关覆盖值。[主应用的签名与注册](../README.md#system-calls)按团队共用 `JOBS_APNS_ENABLED`，当前个人团队和模拟器默认关闭，其他团队默认开启。真机允许正常代码签名；只有模拟器使用 `-` 临时签名及模拟器 entitlements。真机从 `JobsIM.xcworkspace` 的 JobsIM Scheme 选择已连接设备运行，需匹配的有效开发身份、描述文件及手机开发者信任，不修改 Bundle ID 或创建新账号来绕过签名问题。

## 四、<span id="validation">实际验证与边界</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[2026-11-18 证据](../../../../../.项目相关报告/测试/前端/iOS/20261118-目录与真机签名/README.md)记录已有工程原位维护与隔离新工程各自连续两次生成幂等，target／Pods／测试配置保留；同一源码随后完成真机编译、签名验证、安装与信任后的启动。该次验证未执行依赖准备，也未重跑 [**XCTest**](https://developer.apple.com/documentation/xctest)。目录界面目视及完整真机业务流程仍未验。

本 README 在原有 118 项输入封存后补齐说明，不追加进旧输入记录，也不作为新一轮构建或测试证据。

<a id="🔚" href="#前言">返回前言</a>
