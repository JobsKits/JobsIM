# JobsRemoteKits · 本地 Pod 接入

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、直接运行](#run)
- [二、在已有应用里接入](#host)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：15（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[**CocoaPods**](https://cocoapods.org/) 和 <u>[**Swift**](https://www.swift.org/)</u> Package 共用一份[会话实现](../../../../项目代码/Packages/Apple/Sources/JobsRemoteKits/RemoteSession.swift)和原生库。示例验证共享端拒绝、允许、重复输入、撤销及画面坐标，不访问屏幕或发送系统事件。

## 一、<span id="run">直接运行</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在有 [**Xcode**](https://developer.apple.com/xcode)、[**Node.js**](https://nodejs.org/) 和 [**CocoaPods**](https://cocoapods.org/) 的 Mac 上，从本目录运行下列命令。

```sh
node ../../../../.测试/CocoaPods.mjs
```

[验证脚本](../../../../.测试/CocoaPods.mjs)在临时目录按[锁文件](./Podfile.lock)安装两个本地 Pod，构建并链接[命令行宿主](./main.swift)。Mac 上调用[授权示例](../iOS/Consent.swift)和[坐标换算](./CoordinateExample.swift)，输出 `JobsRemoteKits CocoaPods consent + mapping OK`。随后分别链接模拟器与设备目标，退出时清理临时目录。任一阶段失败时命令返回非零状态。

如需查看工程，在此执行 `pod install --no-repo-update`，打开 `Pods/Pods.xcodeproj` 查看两端的开发 Pod。[Podfile](./Podfile) 只生成依赖工程，无须预建应用。

## 二、<span id="host">在已有应用里接入</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

把路径调整为相对宿主 `Podfile` 的位置，在应用目标内添加下列依赖，执行 `pod install`。最低系统为 [**iOS**](https://developer.apple.com/ios/) 15 和 [**MacOS**](https://www.apple.com/macos/) 12。

```ruby
pod 'JobsRemoteKits', :path => '../../../../项目代码/Packages/Apple'
```

- [组件规格](../../../../项目代码/Packages/Apple/JobsRemoteKits.podspec)声明 `RemoteSession.swift` 与 `CJobsRemoteKits.xcframework`。在宿主中 `import JobsRemoteKits`，按[原生接入](../../../../项目代码/Packages/Apple/README.md#native)创建和释放会话。同一目标只选一种包管理器。
- [示例规格](./JobsRemoteKitsExample.podspec)声明 `JobsRemoteKitsExample` 对组件的依赖。生产宿主可省略这个示例 Pod，保留自己的应用集成设置。
- 本机使用 [**CocoaPods**](https://cocoapods.org/) 1.17.0、[**Xcode**](https://developer.apple.com/xcode) 27.3 和 [**Node.js**](https://nodejs.org/) 24.24.0 验证。Mac arm64 运行通过，移动端 arm64 两种目标链接通过，未在设备或模拟器上运行此命令行宿主。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
