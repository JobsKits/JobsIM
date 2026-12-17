# <span id="前言">JobsMobileDB 独立示例与客户端验证</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

**2026-12-15**　候选版本 `0.1.0-dev`。从[独立示例](../../Examples/README.md)选择一个工程，按该工程的说明载入[本地包](../../Packages/README.md)。首次运行使用空的样例目录。关闭应用后保留明文测试数据，卸载应用或清理站点数据会移除对应样例。全程无需聊天服务。

**独立示例资产盘点**

| 入口与接入方式 | 页面行为与持久化 | 本地验证 |
| --- | --- | --- |
| [**iOS**](https://developer.apple.com/ios/) · [本地组件](../../Examples/iOS/README.md) | <u>[**Swift**](https://www.swift.org/)</u> 写入一条待发消息，[**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) 读取。重启后核对编号，确认后禁用按钮 | 按锁安装、2 项组件测试和[模拟器界面测试通过](../../Examples/iOS/项目相关报告/Apple.json)，另完成未签名设备构建 |
| [**Android**](https://developer.android.com/) · [库模块](../../Examples/Android/README.md) | [离线写入](../../Examples/Android/项目相关报告/资产盘点.md)后强停重启，待发 1 条，重复确认后已发 1 条 | [三架构构建和静态检查](../../Examples/Android/项目相关报告/verification.json)、[模拟器操作](../../Examples/Android/项目相关报告/ui.json)通过 |
| [**Flutter**](https://flutter.dev/) · [路径依赖](../../Examples/Flutter/README.md) | [生成 1,000 条样例](../../Examples/Flutter/项目相关报告/资产盘点.md)，离线加一条，重开并重复确认。总数 1,001，待发 0，已发 1 | 分析与 3 项测试通过。[苹果模拟器](../../Examples/Flutter/项目相关报告/iOS.tsv)、[安卓模拟器](../../Examples/Flutter/项目相关报告/Android.json)、[浏览器](../../Examples/Flutter/项目相关报告/Browser.json)通过 |
| [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) · [本地模块](../../Examples/HarmonyOS/README.md) | [独立目录](../../Examples/HarmonyOS/项目相关报告/资产盘点.md)内生成、发送、重开、二次确认 | [两套工具链的双架构未签名构建通过](../../Examples/HarmonyOS/项目相关报告/verification.json)，未运行 |
| [浏览器](../../Examples/Web/README.md) · [本地依赖](../../Examples/Web/package.json) | 从[空白输入页](../../Examples/Web/index.html)写入一条笔记。[存储逻辑](../../Examples/Web/Store.mjs)操作同源 `first-note.db`，每次关闭连接。可展开查看源码 | [刷新、重开、重投及语言切换通过](./Web.txt)，重复提交后仍为 1 行。[实测截图](./Web.png) |

**JobsIM 客户端**　四端都只用隔离测试库。现有登录、聊天记录、账号目录与同步流程保持原状。

| 验证入口 | 已验范围 |
| --- | --- |
| [苹果端测试](../../../测试/前端/iOS/IMMobileDBProbeTests.swift) | [临时库](../../Examples/iOS/项目相关报告/Apple.json)关闭重开、重投取回执，结果为一条。隔离测试 1 项、原存储回归 11 项通过，组件 Debug 与 Release 各 2 项通过 |
| [安卓端测试](../../../测试/前端/Android/Instrumentation/JobsMobileDBIsolationTest.kt) | 55 项单测与 1 项模拟器隔离测试通过 |
| [鸿蒙端测试](../../../测试/前端/HarmonyOS/OhosTest/ets/test/JobsMobileDB.test.ets) | 应用包和测试包编译通过，未运行 |
| [浏览器测试](../../../测试/前端/Web/mobile-db.cjs) | 单独构建验证入口。[两次加载](./JobsIM-Web.txt)均返回相同回执且只有一行。常规构建不含该入口 |

**综合靶场**　[逐仓验收表](../../../TODO/01-跨端移动数据库/03-JobsBaseConfig演示与验证/README.md#subrepo-checks)覆盖 12 个子仓和独立 OC 新工程。旧 OC 在主目标编译桥接，新工程使用 [**CocoaPods**](https://cocoapods.org/)。仓颉已核对目录和双架构原生链接，整包仍需专用编译器与构建插件。

**本地工作流复测**　[前端工作流](../../../.github/workflows/jobsim-frontend.yml)包含五个示例。苹果端使用 [**CocoaPods**](https://cocoapods.org/) 1.17.0 按锁安装 [JobsByPods 本地组件](../../Examples/iOS/JobsByPods/JobsMobileDB@Pods/JobsMobileDB.podspec)，从工作区编译应用和界面测试，安卓端生成调试包，鸿蒙端核对字节码与两份原生库，跨端应用执行分析和单测，网页在浏览器内实测。鸿蒙命令行套件缺少 `llvm-strip`，未剥离符号。已确认两份库与分发包逐字节相同。另一套开发工具剥离后代码段一致。预发布版本号有格式警告。

**更新与复验**　[同步工具](../../Tools/README.md)核对七个本地包和三处接入。[隔离副本回归](./同步回归.txt)共八项，覆盖独立检出、编译后生成文件、模块校验和更新、识别并保护宿主改动、分发更新、重复检查和拦截未重建核心。另用[八个反例](./苹果端依赖回归.txt)检查组件清单、依赖声明、锁文件、宿主修改和重复链接。23 份工作流通过本地 [**actionlint**](https://github.com/rhysd/actionlint) 静态检查。真机与同一提交的远端 [**GitHub Actions**](https://docs.github.com/en/actions) 尚未验证。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
