# JobsRemoteKits · Apple 原生接入

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、接入原生项目](#native)
- [二、验证与更新](#checks)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：37（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[本地包](./Package.swift)用于管理一位观看者的权限，判断输入是否仍有效，并把触点换算到共享画面的像素。包内附[静态库](./CJobsRemoteKits.xcframework/Info.plist)，只复制本目录即可接入。需要看交互时打开[离线练习](../../../.测试/接入验证/Web/Embedded/index.html)，该页面在浏览器里运行同源核心的另一份构建。

## 一、<span id="native">接入原生项目</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在 [**Xcode**](https://developer.apple.com/xcode/) 添加此目录为本地包，应用目标选择 `JobsRemoteKits`。支持 [**iOS**](https://developer.apple.com/ios/) 15 起的真机 arm64、模拟器 arm64 和 x86_64，以及 [**MacOS**](https://www.apple.com/macos/) 12 起的 arm64 和 x86_64。使用 [**Objective-C**](https://developer.apple.com/documentation/objectivec) 的宿主也可以只链接 `CJobsRemoteKits.xcframework`，按[头文件](./CJobsRemoteKits.xcframework/ios-arm64/Headers/JobsRemoteKits.h)调用。也可用 [**CocoaPods**](https://cocoapods.org/) 引入此目录的[组件规格](./JobsRemoteKits.podspec)，见[本地 Pod 示例](../../../.测试/接入验证/Apple/CocoaPods/README.md)。同一目标只选一种方式。

<u>[**Swift**](https://www.swift.org/)</u> **接入示例**　[会话对象](./Sources/JobsRemoteKits/RemoteSession.swift)只保留当前句柄。宿主先核实成员、设备和选定的共享窗口，在共享者本机允许观看后创建对象。

```swift
import JobsRemoteKits

guard let session = RemoteSession(),
      session.startViewing() else {
    return
}
// 会话期间由宿主持有 session。收到同一观看者的请求后再决定是否允许操作。
```

| 触发条件 | 调用与可见结果 |
| --- | --- |
| 观看者请求控制 | `requestControl()` 成功进入 `requested`。此时没有输入权。 |
| 共享者本机作决定 | 拒绝调用 `denyControl()`。只有点按允许后才调用 `grantControl(milliseconds: 30_000)`。返回空值时不得处理输入。 |
| 收到坐标 | 扣除留黑后，对两轴分别调用 `RemoteSession.pixel(offset:extent:pixels:)`。任一轴无效则丢弃整条事件。 |
| 即将处理输入 | 按设备和画面范围核对来源，再将事件携带的许可版本和递增序号传入 `accept(revision:sequence:)`。只有返回 `true` 才能继续。 |
| 撤权或退出 | `revokeControl()` 后仍可观看。失去共享资格时立即 `stop()` 并清除宿主画面及输入。释放对象后归还句柄。 |

许可版本不能代替身份验证。宿主须按同一串行顺序处理本机撤权和输入派发，退出或锁屏时清理已按下的键。系统授权、采集、传输和输入执行仍由宿主提供。详见[核心约定](../../Core/README.md#contract)。

## 二、<span id="checks">验证与更新</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录运行 `swift test`，或选择 `JobsRemoteKits` 方案与目标模拟器后运行测试。[三项用例](./Tests/JobsRemoteKitsTests/RemoteSessionTests.swift)检查授权隔离、拒绝与过期、坐标边界和 1,024 次释放重建。已在 MacOS arm64 与 iOS 27.3 模拟器 arm64 上通过。这三项用例尚未在真机及 Intel 设备上运行。2026-12-22，独立探针在 iPhone 13（iOS 27.4）上两次启动，每轮通过 13 项原生会话、3 项坐标映射与 8 项离线网页检查。结果见 JobsRemote 仓库 `.测试/iOS真机/DeviceResult.json`，未覆盖跨设备会话。

[核心更新](../../Core/README.md)后，重新打包同一批次的五份静态库。以下命令在本目录执行，生成临时副本。比对头文件、各架构和测试结果后再替换仓库内的同名目录。

```sh
stage=$(mktemp -d)
mkdir -p "$stage/include" "$stage/device" "$stage/sim" "$stage/mac"
cp ../../Core/Include/JobsRemoteKits.h "$stage/include/"
printf '%s\n' 'module CJobsRemoteKits { header "JobsRemoteKits.h" export * }' > "$stage/include/module.modulemap"
dist=../../Core/Dist
cp "$dist/aarch64-apple-ios/libJobsRemoteKits.a" "$stage/device/libCJobsRemoteKits.a"
xcrun lipo -create "$dist/aarch64-apple-ios-sim/libJobsRemoteKits.a" "$dist/x86_64-apple-ios/libJobsRemoteKits.a" -output "$stage/sim/libCJobsRemoteKits.a"
xcrun lipo -create "$dist/aarch64-apple-darwin/libJobsRemoteKits.a" "$dist/x86_64-apple-darwin/libJobsRemoteKits.a" -output "$stage/mac/libCJobsRemoteKits.a"
xcodebuild -create-xcframework \
    -library "$stage/device/libCJobsRemoteKits.a" -headers "$stage/include" \
    -library "$stage/sim/libCJobsRemoteKits.a" -headers "$stage/include" \
    -library "$stage/mac/libCJobsRemoteKits.a" -headers "$stage/include" \
    -output "$stage/CJobsRemoteKits.xcframework"
```

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
