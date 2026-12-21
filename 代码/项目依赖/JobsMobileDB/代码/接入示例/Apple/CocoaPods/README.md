# JobsMobileDB · [**CocoaPods**](https://cocoapods.org/) 离线回执示例

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

用 [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) 验证本地库接入。示例提供可编译组件，带界面的应用见 [iOS 工程](../iOS/README.md)。

[依赖清单](./Podfile.deps)同时声明两个本地组件。[JobsMobileDBExample.podspec](./JobsMobileDBExample.podspec)编译[离线回执](./OfflineReceipt.m)，数据库由[原有演示桥](../../../项目代码/Packages/CocoaPods/JobsMobileDB.podspec)提供。一个宿主只链接一套数据库核心。保留本目录与 `代码/项目代码/` 的相对位置。

**独立编译**　在本目录使用 [**CocoaPods**](https://cocoapods.org/) 1.17.0 与 [**Xcode**](https://developer.apple.com/xcode/) 执行以下命令。[Podfile](./Podfile)只生成依赖工程，安装时在根组展示清单，将低于 15.0 的演示桥部署目标调至 15.0。原组件声明不变。

```sh
pod install --deployment --no-repo-update
xcodebuild -project Pods/Pods.xcodeproj -scheme JobsMobileDBExample \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

**接入现有宿主**　将[两条本地依赖](./Podfile.deps)加入应用目标，按宿主所在位置调整相对路径。使用静态框架，部署目标至少为 [**iOS**](https://developer.apple.com/ios/) 15。若工具链不支持演示桥声明的旧目标，同步采用本例的部署目标调整。执行 `pod install` 后打开宿主工作区。

```objective-c
#import <JobsMobileDBExample/OfflineReceipt.h>

// directory 是宿主已创建的独立测试目录，在串行工作队列中调用。
BOOL verified = JobsVerifyOfflineReceipt(directory);
```

返回 `YES` 表示重开后共 1,001 条记录，仅一条已发送且没有待发送项。重复调用复用账号 A 的明文样例，演示结束由宿主清理该目录。只使用底层演示桥时也可选择[单独的包清单](../../../项目代码/Packages/CocoaPods/Package.swift)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
