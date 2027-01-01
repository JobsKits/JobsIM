# JobsRemoteKits · 接入指南

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、Web 浏览器](#web)
- [二、iOS · Swift](#ios)
- [三、Apple · CocoaPods](#pods)
- [四、Android · Java](#android-java)
- [五、Android · Kotlin](#android-kotlin)
- [六、HarmonyOS · ArkTS](#harmony)
- [七、原生端 · C11](#c)
- [八、MacOS · C++17](#desktop)
- [九、WindowsOS · C++17](#windowsos)
- [十、Debian · C++17](#debian)
- [十一、Ubuntu · C++17](#ubuntu)
- [十二、Rocky Linux · C++17](#rockylinux)
- [十三、Alibaba Cloud Linux · C++17](#alibabacloudlinux)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：186（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从组件根开始，按[核心构建说明](../项目代码/Core/README.md#build)准备目标架构的静态库或 WebAssembly。每位已认证的观看者单独创建会话，授权决定只来自共享者的本机确认。以下演练只检查会话、坐标和撤销，不向系统发送键鼠输入。先拒绝再同意，核对重复序号和撤销后的输入均被拒绝。

[离线网页](./index.html) · [接口参考](./api.html) · [项目代码](../项目代码/README.md) · [测试说明](../.测试/README.md)

## 一、<span id="web">Web 浏览器</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

把 [Web 模块](../项目代码/Packages/Web/README.md) 和同版 remote.wasm 放入同源资源目录。下面的路径以[浏览器验证模块](../.测试/接入验证/Web/Consent.mjs)为基准，传入加载好的 WASM 字节和本机授权结果。

<details><summary>Web 浏览器接入示例</summary>

```javascript
import { ScreenSession } from '../../../项目代码/Packages/Web/Session.mjs';

// 只接受共享方本机的决定。这里验证授权和拒绝，不向操作系统发送事件。
export async function checkConsent(wasm, approved) {
  const session = await ScreenSession.open(wasm);
  try {
    if (!session.start() || !session.request()) return false;
    if (approved !== true) return session.deny() && session.state === 1;
    const grant = session.grant(30_000);
    if (!grant) return false;
    const click = { grant, sequence: 1, x: 0.5, y: 0.5 };
    return !!session.accept(click, 800, 600) &&
      !session.accept(click, 800, 600) &&
      session.revoke() &&
      !session.accept({ ...click, sequence: 2 }, 800, 600);
  } finally {
    session.dispose();
  }
}
```

</details>

用 node .测试/接入验证/Web/Preview.mjs 启动本机预览，打开输出地址下的 /demo/ 检查双端交互。

## 二、<span id="ios">iOS · Swift</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

将[本地包](../项目代码/Packages/Apple/Package.swift)的 JobsRemoteKits 产品加入 iOS 15+ 目标。以下[原生调用](../.测试/接入验证/Apple/iOS/Consent.swift)用 defer 保证退出时停止共享。

<details><summary>iOS · Swift接入示例</summary>

```swift
import JobsRemoteKits  // 共享端本机会话

/// 检查本地授权流程。返回 true 表示本次决定得到执行。
public func checkConsent(approved: Bool) -> Bool {
    guard let session = RemoteSession() else {
        return false
    }
    defer {
        _ = session.stop()
    }
    guard session.startViewing(),
          session.requestControl() else {
        return false
    }
    guard approved else {
        return session.denyControl() && session.state == .viewing
    }
    guard let grant = session.grantControl(milliseconds: 30_000) else {
        return false
    }
    return session.accept(revision: grant,
                          sequence: 1)
        && !session.accept(revision: grant,
                           sequence: 1)
        && session.revokeControl()
        && !session.accept(revision: grant,
                           sequence: 2)
}
```

</details>

## 三、<span id="pods">Apple · CocoaPods</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从宿主 Podfile 采用本地组件路径，以下路径以[回归工作区](../.测试/接入验证/Apple/CocoaPods/Podfile)为准。同一目标只选一种接入方式。完成安装后用工作空间打开，调用上节相同的授权流程。

<details><summary>Apple · CocoaPods接入示例</summary>

```ruby
pod 'JobsRemoteKits', :path => '../../../../项目代码/Packages/Apple'
```

</details>

在有 Xcode、CocoaPods 和已构建原生库的 Mac 上可用 node .测试/CocoaPods.mjs 验证链接。

## 四、<span id="android-java">Android · Java</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按 [Android AAR 构建说明](../项目代码/Packages/Android/README.md)生成并引入目标包，确认本机 ABI 与原生库一致。使用 try-with-resources 关闭 Session。

<details><summary>Android · Java接入示例</summary>

```java
package com.jobs.example;

import com.jobskits.remote.Session;

public final class Consent {
    private Consent() {}

    // 返回本地演练是否符合预期。approved 只来自共享端的本机决定。
    public static boolean check(boolean approved) {
        try (Session session = new Session()) {
            if (!session.start() || !session.request()) return false;
            if (!approved) return session.deny() && session.state() == Session.VIEWING;
            long grant = session.grant(30_000);
            return grant != 0 && session.accept(grant, 1)
                    && !session.accept(grant, 1)
                    && session.revoke() && !session.accept(grant, 2);
        }
    }
}
```

</details>

## 五、<span id="android-kotlin">Android · Kotlin</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在 Android 工程中引用同一 AAR。把[授权逻辑](../.测试/接入验证/Android/ConsentExample.kt)中的 approved 关联到本机确认操作，离开 use 块时释放会话。

<details><summary>Android · Kotlin接入示例</summary>

```kotlin
package com.jobs.example

import com.jobskits.remote.Session

// Kotlin 宿主演示到期前收回授权。仅处理本机演练事件。
fun checkConsent(approved: Boolean): Boolean = Session().use { session ->
    if (!session.start() || !session.request()) return@use false
    if (!approved) return@use session.deny() && session.state() == Session.VIEWING
    val revision = session.grant(30_000)
    revision > 0 && session.accept(revision, 1) &&
        !session.accept(revision, 1) &&
        session.revoke() && !session.accept(revision, 2)
}
```

</details>

## 六、<span id="harmony">HarmonyOS · ArkTS</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[原生模块说明](../项目代码/Packages/HarmonyOS/README.md)构建并打包 libjobs_remote_kits.so 和声明。使用本机开机时间计算授权时间，禁止以远端时钟为准。

<details><summary>HarmonyOS · ArkTS接入示例</summary>

```typescript
import { systemDateTime } from '@kit.BasicServicesKit';
import * as core from 'libjobs_remote_kits.so';

function nowMs(): number {
  return systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
}

// approved 仅由共享方在本机选择。返回值表示演练结果，不代表授予了控制权。
export function checkConsent(approved: boolean): boolean {
  const id = core.jr_new();
  if (id === 0) {
    return false;
  }
  try {
    if (core.jr_start(id) !== 1 || core.jr_request(id) !== 1) {
      return false;
    }
    if (!approved) {
      return core.jr_deny(id) === 1 && core.jr_state(id, nowMs()) === 1;
    }
    const grant = core.jr_grant(id, nowMs(), 30000);
    return grant !== 0 && core.jr_accept(id, grant, 1, nowMs()) === 1 &&
      core.jr_accept(id, grant, 1, nowMs()) === 0 &&
      core.jr_revoke(id) === 1 && core.jr_accept(id, grant, 2, nowMs()) === 0;
  } finally {
    core.jr_stop(id);
    core.jr_free(id);
  }
}
```

</details>

## 七、<span id="c">原生端 · C11</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

编译时将[头文件所在目录](../项目代码/Core/Include/JobsRemoteKits.h)加入搜索路径，链接对应架构的 libJobsRemoteKits.a。运行[测试程序](../.测试/接入验证/C/Consent.c)应显示 consent OK。测试里使用固定时间值，接入时换成单调毫秒值。

<details><summary>原生端 · C11接入示例</summary>

```c
// 仅验证本地会话，不读取屏幕或注入系统事件。时间为单调毫秒测试值。
#include "JobsRemoteKits.h"
#include <stdio.h>

int main(void) {
    const uint32_t id = jr_new();
    if (id == 0) return 1;
    int ok = jr_start(id) && jr_request(id) && jr_deny(id) && jr_request(id);
    const uint32_t grant = ok ? jr_grant(id, 100, 500) : 0;
    ok = grant && jr_accept(id, grant, 1, 101)
        && !jr_accept(id, grant, 1, 102)
        && jr_revoke(id) && !jr_accept(id, grant, 2, 103);
    jr_stop(id);
    jr_free(id);
    puts(ok ? "JobsRemoteKits consent OK" : "JobsRemoteKits consent failed");
    return ok ? 0 : 1;
}
```

</details>

## 八、<span id="desktop">MacOS · C++17</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用 [CMake 入口](../.测试/接入验证/Apple/MacOS/CMakeLists.txt) 接入[桌面组件](../项目代码/Packages/Desktop/README.md)，需要 CMake 3.21+、C++17 和本系统静态库。MacOS 12+ 的 Swift 宿主也可运行 swift run --package-path .测试/接入验证/Apple/MacOS ConsentDemo。

<details><summary>MacOS · C++17接入示例</summary>

```shell
cmake -S .测试/接入验证/Apple/MacOS -B Build/Apple/MacOS -DCMAKE_BUILD_TYPE=Release
cmake --build Build/Apple/MacOS --config Release
ctest --test-dir Build/Apple/MacOS -C Release --output-on-failure
```

</details>

检查 DesktopConsent 通过。也可在[终端演练](../.测试/接入验证/Cpp/Demo.cpp)依次输入 share、request、allow、click 300 120、revoke，再次点击应被拒绝。

## 九、<span id="windowsos">WindowsOS · C++17</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用 [CMake 入口](../.测试/接入验证/WindowsOS/CMakeLists.txt) 接入[桌面组件](../项目代码/Packages/Desktop/README.md)，需要 CMake 3.21+、C++17 和本系统静态库。在与库匹配的工具链环境中执行，按实际生成器选择 Release 配置。

<details><summary>WindowsOS · C++17接入示例</summary>

```powershell
cmake -S .测试/接入验证/WindowsOS -B Build/WindowsOS -DCMAKE_BUILD_TYPE=Release
cmake --build Build/WindowsOS --config Release
ctest --test-dir Build/WindowsOS -C Release --output-on-failure
```

</details>

检查 DesktopConsent 通过。也可在[终端演练](../.测试/接入验证/Cpp/Demo.cpp)依次输入 share、request、allow、click 300 120、revoke，再次点击应被拒绝。

## 十、<span id="debian">Debian · C++17</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用 [CMake 入口](../.测试/接入验证/Debian/CMakeLists.txt) 接入[桌面组件](../项目代码/Packages/Desktop/README.md)，需要 CMake 3.21+、C++17 和本系统静态库。按实际架构配置工具链。入口名称不改变链接目标。

<details><summary>Debian · C++17接入示例</summary>

```shell
cmake -S .测试/接入验证/Debian -B Build/Debian -DCMAKE_BUILD_TYPE=Release
cmake --build Build/Debian --config Release
ctest --test-dir Build/Debian -C Release --output-on-failure
```

</details>

检查 DesktopConsent 通过。也可在[终端演练](../.测试/接入验证/Cpp/Demo.cpp)依次输入 share、request、allow、click 300 120、revoke，再次点击应被拒绝。

## 十一、<span id="ubuntu">Ubuntu · C++17</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用 [CMake 入口](../.测试/接入验证/Ubuntu/CMakeLists.txt) 接入[桌面组件](../项目代码/Packages/Desktop/README.md)，需要 CMake 3.21+、C++17 和本系统静态库。按实际架构配置工具链。入口名称不改变链接目标。

<details><summary>Ubuntu · C++17接入示例</summary>

```shell
cmake -S .测试/接入验证/Ubuntu -B Build/Ubuntu -DCMAKE_BUILD_TYPE=Release
cmake --build Build/Ubuntu --config Release
ctest --test-dir Build/Ubuntu -C Release --output-on-failure
```

</details>

检查 DesktopConsent 通过。也可在[终端演练](../.测试/接入验证/Cpp/Demo.cpp)依次输入 share、request、allow、click 300 120、revoke，再次点击应被拒绝。

## 十二、<span id="rockylinux">Rocky Linux · C++17</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用 [CMake 入口](../.测试/接入验证/RockyLinux/CMakeLists.txt) 接入[桌面组件](../项目代码/Packages/Desktop/README.md)，需要 CMake 3.21+、C++17 和本系统静态库。按实际架构配置工具链。入口名称不改变链接目标。

<details><summary>Rocky Linux · C++17接入示例</summary>

```shell
cmake -S .测试/接入验证/RockyLinux -B Build/RockyLinux -DCMAKE_BUILD_TYPE=Release
cmake --build Build/RockyLinux --config Release
ctest --test-dir Build/RockyLinux -C Release --output-on-failure
```

</details>

检查 DesktopConsent 通过。也可在[终端演练](../.测试/接入验证/Cpp/Demo.cpp)依次输入 share、request、allow、click 300 120、revoke，再次点击应被拒绝。

## 十三、<span id="alibabacloudlinux">Alibaba Cloud Linux · C++17</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用 [CMake 入口](../.测试/接入验证/AlibabaCloudLinux/CMakeLists.txt) 接入[桌面组件](../项目代码/Packages/Desktop/README.md)，需要 CMake 3.21+、C++17 和本系统静态库。按实际架构配置工具链。入口名称不改变链接目标。

<details><summary>Alibaba Cloud Linux · C++17接入示例</summary>

```shell
cmake -S .测试/接入验证/AlibabaCloudLinux -B Build/AlibabaCloudLinux -DCMAKE_BUILD_TYPE=Release
cmake --build Build/AlibabaCloudLinux --config Release
ctest --test-dir Build/AlibabaCloudLinux -C Release --output-on-failure
```

</details>

检查 DesktopConsent 通过。也可在[终端演练](../.测试/接入验证/Cpp/Demo.cpp)依次输入 share、request、allow、click 300 120、revoke，再次点击应被拒绝。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
