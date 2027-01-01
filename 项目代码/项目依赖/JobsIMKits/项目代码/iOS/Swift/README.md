# JobsIMKitsSwift

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、安装](#install)
- [二、挂载与退出](#mount)
- [三、宿主传输](#transport)
- [四、隔离宿主回归](#verify)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：53（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

独立的 [**Swift**](https://www.swift.org/) [**UIKit**](https://developer.apple.com/documentation/uikit) 本地 Pod，提供一对一单聊和群聊聊天室面板。需要 iOS 16 或更新版本，使用 Swift 6 编译。宿主负责确认业务账号与真实会话权限，并将本次会话的传输交给组件。JobsIM 服务独立运行。

## 一、<span id="install">安装</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

将本目录复制到宿主的 `Packages/JobsIMKitsSwift/`。可以改名，`Podfile` 中的 `:path` 指向含 podspec 的实际目录。

```ruby
platform :ios, '16.0'
use_frameworks! :linkage => :static

target 'YourApp' do
  pod 'JobsIMKitsSwift', :path => 'Packages/JobsIMKitsSwift'
end
```

在宿主目录运行 `pod install --no-repo-update`，用生成的 `.xcworkspace` 构建。[**CocoaPods 本地路径安装说明**](https://guides.cocoapods.org/syntax/podfile.html#pod)

## 二、<span id="mount">挂载与退出</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```swift
import JobsIMKitsSwift
import UIKit

@MainActor
func mountDirect(
    in host: UIViewController,
    conversationID: String,
    currentUserID: String,
    transport: any JobsIMSwiftChatTransport
) -> JobsIMSwiftChatPanel? {
    let target = JobsIMSwiftConversation(id: conversationID, title: "联系协调员", kind: .direct, currentUserID: currentUserID)
    guard let panel = JobsIMSwiftChatPanel.direct(target, transport: transport) else {
        return nil
    }
    host.addChild(panel)
    panel.view.translatesAutoresizingMaskIntoConstraints = false
    host.view.addSubview(panel.view)
    let safe = host.view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
        panel.view.topAnchor.constraint(equalTo: safe.topAnchor),
        panel.view.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
        panel.view.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
        panel.view.bottomAnchor.constraint(equalTo: safe.bottomAnchor)
    ])
    panel.didMove(toParent: host)
    return panel
}

@MainActor
func removeChat(_ panel: JobsIMSwiftChatPanel) {
    panel.invalidate()
    panel.willMove(toParent: nil)
    panel.view.removeFromSuperview()
    panel.removeFromParent()
}
```

聊天室把目标类型设为 `.group`，使用 `JobsIMSwiftChatPanel.room(_:transport:text:)`。宿主可直接嵌入，也可将返回的控制器 `push` 或 `present`。入口拒绝类型不匹配或空会话 ID。`currentUserID` 使用宿主授权会话映射出的 JobsIM 本人 ID。系统键盘与主题随宿主，`text` 参数可按 `JobsIMSwiftChatLabel` 提供译文。宿主切换账号、会话或收到撤权时调用 `invalidate()`，之后为获权会话新建面板。

## 三、<span id="transport">宿主传输</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 实现 `JobsIMSwiftChatTransport`。首次挂载和「刷新」调用 `loadMessages(conversationID:)`，返回当前授权、已按显示顺序排列的历史。消息以正式 ID 去重，聊天面板只接收与目标会话匹配的结果。聊天室使用 `senderName` 展示成员名。
- `sendText(_:conversationID:clientMessageID:)` 返回服务端接受后的正式消息，保留原客户端 ID 和会话 ID。组件保留当前失败的原请求，用户点「重试原消息」时传出同一 ID 和内容。宿主用它核对服务端结果并遵守原请求重试合同。宿主只为本人原操作回填客户端 ID，并提供服务器核实的发送者 ID。刷新时，同一会话、本人发送者 ID 与本次客户端 ID 同时匹配才确认原单，迟到的失败回包不会恢复待发。跨重启待发和服务端幂等由宿主传输维护。
- 实现可选的 `JobsIMSwiftMediaTransport` 后显示图片入口。宿主提供选择和获权的图片上传／发送适配器，取消选择返回 `nil`。历史展示可以随获权消息提供 `imageData` 缩略图。重试沿原图片字节和客户端 ID。
- 所有传输方法从主执行器发起。卸载后取消当前任务并屏蔽迟到结果。宿主的传输仍须在读写和重试时校验业务身份与会话权限。

## 四、<span id="verify">隔离宿主回归</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

复制 [SmokeHost](../../../.测试/接入验证/iOS/Swift/SmokeHost/) 的入口源到一个可丢弃的原生 UIKit App 目标，使用其 `Scene.plist` 作为 Info.plist 输入，启用自动生成其余 Info.plist 字段。按上面的 Podfile 连接库副本，安装并启动模拟器 App。断言结果写入 App 数据容器的 `tmp/jobsim-kits-smoke.json`。用 `xcrun simctl get_app_container <设备ID> <Bundle ID> data` 可定位对应容器。

2026-12-04 在改名并含空格的实物目录执行 CocoaPods 安装、宿主构建及 iPhone 17 模拟器运行。9 项断言涵盖入口类型隔离、历史范围及去重、成员名、原 ID 重试、本人历史确认、迟到失败、卸载及宿主图片夹具。测试使用注入的合成数据与图片。[实测结果](../../../.测试/接入验证/iOS/Swift/SmokeHost/Result.json)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
