# <span id="前言">JobsMobileDB · [**iOS**](https://developer.apple.com/ios/) 离线消息示例</span>

![Platform iOS](https://img.shields.io/badge/platform-iOS-2563eb) ![Demo JobsMobileDB](https://img.shields.io/badge/demo-JobsMobileDB-0369a1)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、运行示例](#jobs-toc-heading-2)
- [二、写入与确认](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：20（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行示例 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

本目录自带[本地组件](./JobsByPods/JobsMobileDB@Pods/README.md)，可单独复制。使用 [**CocoaPods**](https://cocoapods.org/) 1.17.0 在本目录安装，再用 [**Xcode**](https://developer.apple.com/xcode) 打开工作区，选择 `JobsMobileDBExample` 和模拟器运行。应用最低要求 [**iOS**](https://developer.apple.com/ios/) 16，自动化测试需要 17 或以上。

```sh
pod install --deployment --no-repo-update
open JobsMobileDBExample.xcworkspace
```

[前端工作流](https://github.com/JobsKits/JobsIM/blob/main/.github/workflows/jobsim-frontend.yml)使用 Ruby 3.3、CocoaPods 1.17.0 和 [`json` 3.3.1](https://rubygems.org/gems/json/versions/3.3.1)。按锁安装时，CocoaPods 会校验本地组件生成的 JSON 文件，空数组的换行也会影响结果。如果仅 `SPEC CHECKSUMS` 不一致，先用相同工具版本在干净目录复验，保留 `--deployment` 和原锁文件。

**项目配置支持**　[Podfile](./Podfile) 在应用目标中读取[依赖清单](./Podfile.deps)。安装时将清单作为文件引用放在依赖工程根组，与 `Podfile` 相邻。组件和测试都来自 `JobsByPods`，版本由[锁文件](./Podfile.lock)记录。

```ruby
pod 'JobsMobileDB', :path => 'JobsByPods/JobsMobileDB@Pods', :testspecs => ['Stability']
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、写入与确认 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 点「离线写入一条」。<u>[**Swift**](https://www.swift.org/)</u> [写入代码](./Example/Outbox.swift)用唯一操作 ID 写入一条待发记录并关库，页面显示消息编号。
- 退出应用重新打开。点「重开数据库」，核对编号和待发状态。读取走 [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) 的[连接示例](./Example/ReceiptReader/ReceiptReader.m)，每次读取后显式关库。
- 点「重复确认两次」。两次确认复用同一操作 ID。第二次应命中回执，页面显示「已发送」且编号不变。再次写入将替换上一条样例。

**自动验证**　在当前目录执行。先从已启动的模拟器中选取一台，设置环境变量 `SIMULATOR_ID` 为其标识。[界面测试](./ExampleUITests/ExampleUITests.swift)会终止并重新启动示例应用。

```sh
xcodebuild -workspace JobsMobileDBExample.xcworkspace \
  -scheme JobsMobileDBExample -destination "platform=iOS Simulator,id=$SIMULATOR_ID" \
  -parallel-testing-enabled NO test
```

按页面组件统计共 1 页，无弹窗和子路由。[单页界面](./Example/OutboxView.swift)跟随系统语言和外观。首次启动没有消息，数据保存在示例应用沙盒的 `Application Support/example.db`。确认仅模拟本地回执，不联网。数据库未加密，只写本例生成的随机编号和状态。

在只复制本示例的独立目录中，按锁安装、[两项组件测试](./JobsByPods/JobsMobileDB@Pods/Tests/JobsMobileDBStabilityTests/JobsMobileDBStabilityTests.swift)和[界面测试](./ExampleUITests/ExampleUITests.swift)已通过。设备版本仅验证了未签名编译和链接，真机运行待验。详见[本地验证记录](./.项目相关报告/Apple.json)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
