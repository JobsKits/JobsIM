# JobsIMKits · 接入指南

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、Web 浏览器](#web)
- [二、Android · Java](#android-java)
- [三、Android · Kotlin](#android-kotlin)
- [四、iOS · Swift](#ios-swift)
- [五、iOS · Objective-C](#ios-objc)
- [六、Flutter](#flutter)
- [七、React Native](#rn)
- [八、HarmonyOS · ArkTS](#arkts)
- [九、HarmonyOS · 仓颉](#cangjie)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：150（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

在宿主登录后，由业务服务核验成员资格，再把已授权的目标和传输适配器交给相应组件。单聊与群聊使用不同入口，每次切换账号先卸载旧面板。以下验证宿主使用本地合成消息。把示例中的目标、传输和容器替换成宿主对象，分别发一条消息，再切换会话核对历史互不串用。

[离线网页](./index.html) · [接口参考](./api.html) · [项目代码](../项目代码/README.md) · [测试说明](../.测试/README.md)

## 一、<span id="web">Web 浏览器</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

将 [Web 模块](../项目代码/Web/DirectChat.js) 所在目录整体放入同源站点。宿主实现两个异步目标解析器，返回会话标识、标题、类型和消息收发方法。传输须支持取消，重试复用客户端标识。图片和单聊语音见[宿主约定](../README.md#host-voice)。

<details><summary>Web 浏览器接入示例</summary>

```javascript
import { mount } from "./Web/DirectChat.js";
import { mountPanel as mountRoom } from "./Web/ChatRoom.js";

const direct = mount(directRoot, {
  label: "发起单聊",
  resolveTarget: resolveDirectConversation,
});
const room = mountRoom(roomRoot, {
  resolveTarget: resolveGroupConversation,
});

function disposeChats() {
  direct.dispose();
  room.dispose();
}
```

</details>

打开[本地演练](../.测试/接入验证/Web/index.html)，核对浮钮、内嵌面板及关闭后的资源回收。

## 二、<span id="android-java">Android · Java</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[模块说明](../项目代码/Android/Java/README.md)将 Java 库加入 Gradle，应用依赖该模块。让 direct 实现 ChatTarget.Transport，按会话查询历史并回传发送回执。这里的 activity 是当前页面。

<details><summary>Android · Java接入示例</summary>

```java
import com.jobs.im.kits.java.ChatTarget;
import com.jobs.im.kits.java.JobsIMDirectChatView;

var panel = new JobsIMDirectChatView(activity);
panel.bind(new ChatTarget(ChatTarget.Kind.DIRECT, "direct", "me", "顾问", direct));
activity.setContentView(panel);
```

</details>

用 [Java 宿主](../.测试/接入验证/Android/Java/JavaChat.java) 检查重新打开历史及重发去重。

## 三、<span id="android-kotlin">Android · Kotlin</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[模块说明](../项目代码/Android/Kotlin/README.md)加入 Kotlin 库。group 是宿主实现的群会话传输，Activity 提供视图上下文。

<details><summary>Android · Kotlin接入示例</summary>

```kotlin
import com.jobs.im.kits.kotlin.ChatTarget
import com.jobs.im.kits.kotlin.JobsIMChatRoomView

val panel = JobsIMChatRoomView(this)
panel.bind(ChatTarget(ChatTarget.Kind.GROUP, "group", "me", "项目组", group))
setContentView(panel)
```

</details>

在[双语言宿主](../.测试/接入验证/Android/Kotlin/KotlinChat.kt)目录上一级的上一级执行 `gradle :app:assembleDebug`，安装后切换群聊和单聊。

## 四、<span id="ios-swift">iOS · Swift</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在宿主 Podfile 中用本地路径引入 [JobsIMKitsSwift](../项目代码/iOS/Swift/README.md)，安装后打开工作空间。给面板传入实现消息传输协议的 transport。

<details><summary>iOS · Swift接入示例</summary>

```swift
import JobsIMKitsSwift

let room = JobsIMSwiftConversation(id: "group",
                                    title: "项目组",
                                    kind: .group,
                                    currentUserID: "me")
if let panel = JobsIMSwiftChatPanel.room(room, transport: transport) {
    present(panel, animated: true)
}
```

</details>

用 [Swift 验证宿主](../.测试/接入验证/iOS/Swift/SmokeHost/main.swift) 和同目录的场景配置核对类型不匹配时拒绝挂载。

## 五、<span id="ios-objc">iOS · Objective-C</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

通过本地 Pod 接入 [JobsIMKitsObjC](../项目代码/iOS/ObjectiveC/README.md)，最低 iOS 16。当前控制器持有 transport，准备群聊对象后在主线程展示。

<details><summary>iOS · Objective-C接入示例</summary>

```objective-c
#import <JobsIMKitsObjC/JobsIMKitsObjC.h>

JobsIMObjCConversation *group = [[JobsIMObjCConversation alloc]
    initWithIdentifier:@"group" title:@"项目组"
    kind:JobsIMObjCConversationKindGroup currentUserID:@"me"];
JobsIMObjCChatPanel *panel =
    [JobsIMObjCChatPanel chatRoomWithConversation:group transport:transport text:nil];
if (panel) {
    [self presentViewController:panel animated:YES completion:nil];
}
```

</details>

参考 [Objective-C 验证宿主](../.测试/接入验证/iOS/ObjectiveC/SmokeHost/main.m)，检查切换会话时丢弃迟到的回调。

## 六、<span id="flutter">Flutter</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用本地路径依赖 `项目代码/Flutter/JobsIMHostChat`，执行 `flutter pub get`。宿主按[传输约定](../README.md#flutter)构造 JobsIMChatTarget，群聊用 room 构造器。

<details><summary>Flutter接入示例</summary>

```dart
import 'package:jobsim_host_chat/jobsim_direct_chat.dart';
import 'package:jobsim_host_chat/jobsim_chat_room.dart';

final directPanel = JobsIMDirectChatPanel(target: direct);
final roomPanel = JobsIMChatRoom(target: room);
```

</details>

将控件放入具有明确高度的容器，在 [Flutter 验证宿主](../.测试/接入验证/Flutter/lib/main.dart)中执行 `flutter test`，检查切换会话后的消息列表。

## 七、<span id="rn">React Native</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在宿主通过本地 path 安装 [@jobs/im-kits](../项目代码/RN/README.md)，提供 React 18+ 与 React Native 0.73+。该端仅处理文本，传入稳定的 ChatTarget，按会话切换组件。

<details><summary>React Native接入示例</summary>

```tsx
import { JobsIMChatRoomView, type ChatTarget } from '@jobs/im-kits'

export function Room({ target }: { target: ChatTarget }) {
  return <JobsIMChatRoomView key={target.conversationId} target={target} />
}
```

</details>

在 [Expo 验证宿主](../.测试/接入验证/RN/App.tsx)执行 `npm install`、`npm run check` 和 `npm start`，用两个会话核对切换行为。

## 八、<span id="arkts">HarmonyOS · ArkTS</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按 [ArkTS 模块说明](../项目代码/HarmonyOS/ArkTS/README.md)引入 jobsim_kits。把以下组件放入页面，分别注入已授权的 direct 和 room。

<details><summary>HarmonyOS · ArkTS接入示例</summary>

```typescript
import { ChatTarget, JobsIMChatRoom, JobsIMDirectChat } from 'jobsim_kits';

@ComponentV2
export struct PortableChat {
  @Param @Require direct: ChatTarget;
  @Param @Require room: ChatTarget;
  @Local private view: string = '';

  build() {
    Column() {
      if (this.view === 'direct') {
        JobsIMDirectChat({ target: this.direct, onClose: () => { this.view = ''; } })
      } else if (this.view === 'room') {
        JobsIMChatRoom({ target: this.room, onClose: () => { this.view = ''; } })
      } else {
        Button('打开单聊').onClick(() => { this.view = 'direct'; })
        Button('打开聊天室').onClick(() => { this.view = 'room'; })
      }
    }
    .width('100%')
    .height('100%')
  }
}
```

</details>

在[验证组件](../.测试/接入验证/HarmonyOS/ArkTS/PortableChat.ets)中检查返回菜单、重新进入和历史加载。

## 九、<span id="cangjie">HarmonyOS · 仓颉</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[仓颉模块说明](../项目代码/HarmonyOS/Cangjie/README.md)接入 jobsimkitschats 和 ArkUI 适配，宿主提供目标、生成幂等消息标识的闭包和退出动作。

<details><summary>HarmonyOS · 仓颉接入示例</summary>

```cangjie
// Keep the package declaration used by the host application's entry module.
package ohos_app_cangjie_entry

import jobsimkitschats.*
import jobsimkitschats.arkui.*
import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

class ChatMount {
    let id: String
    let target: ChatTarget

    init(id: String, target: ChatTarget) {
        this.id = id
        this.target = target
    }
}

@Component
public class PortableChat {
    let direct: ChatTarget
    let room: ChatTarget
    let makeClientId: () -> String
    @State var visible: Array<ChatMount> = []

    func build() {
        Column() {
            if (this.visible.isEmpty()) {
                Button("打开单聊").onClick({ _ => this.visible = [ChatMount("direct", this.direct)] })
                Button("打开聊天室").onClick({ _ => this.visible = [ChatMount("room", this.room)] })
            } else {
                ForEach(this.visible, itemGeneratorFunc: { item: ChatMount, _: Int64 =>
                    if (item.target.kind.isGroup()) {
                        JobsIMChatRoom(config: ChatConfig(item.target, this.makeClientId, { => this.visible = [] }))
                    } else {
                        JobsIMDirectChat(config: ChatConfig(item.target, this.makeClientId, { => this.visible = [] }))
                    }
                }, keyGeneratorFunc: { item: ChatMount, _: Int64 => item.id })
            }
        }
        .width(100.percent)
        .height(100.percent)
    }
}
```

</details>

将[验证组件](../.测试/接入验证/HarmonyOS/Cangjie/portable_chat.cj)包名改为宿主入口包，构建并核对两类面板能返回菜单。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
