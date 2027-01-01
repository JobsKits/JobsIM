# JobsMobileDB · 接入指南

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、Web 浏览器](#web)
- [二、iOS · Swift](#ios)
- [三、iOS · Objective-C 与 CocoaPods](#pods)
- [四、MacOS · Objective-C](#macos)
- [五、Android · Java / Kotlin](#android)
- [六、Flutter · Dart](#flutter)
- [七、HarmonyOS · ArkTS](#harmony)
- [八、React Native · Expo](#rn)
- [九、原生端 · C ABI](#c)
- [十、原生端 · C++](#cpp)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：183（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本地数据库无需聊天服务。首次接入请使用独立的应用私有测试目录，避免写入真实资料。需要自定义表结构时选原生接口或 Web 包。移动端演示包采用内置的离线消息模型。以下构建命令从组件根执行，具体安装与环境见[各端依赖](../项目代码/Packages/README.md)。

[离线网页](./index.html) · [接口参考](./api.html) · [项目代码](../项目代码/README.md) · [测试说明](../.测试/README.md)

## 一、<span id="web">Web 浏览器</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用 npm 安装[本地包](../项目代码/Packages/Web/package.json)，沿用 [Vite 插件配置](../.测试/接入验证/Web/vite.config.mjs)以便发布 Worker 和 WASM。以下逻辑先迁移建表，再通过有幂等标识的事务写入。可在宿主中调用 note("write", "你好")，再用 note("replay") 验证总数不增长。

<details><summary>Web 浏览器接入示例</summary>

```javascript
import { openDatabase } from '@jobs/mobile-db'

const schema = {
  path: 'first-note.db',
  scope: 'FirstNote',
  migrations: [['CREATE TABLE note(id TEXT PRIMARY KEY, body TEXT NOT NULL)']],
  statements: {
    add: { sql: 'INSERT INTO note VALUES(?,?)', args: 'tt', cols: '' },
    latest: { sql: 'SELECT id,body FROM note ORDER BY rowid DESC LIMIT 1', args: '', cols: 'tt' },
    count: { sql: 'SELECT count(*) FROM note', args: '', cols: 'i' }
  }
}

// Each click uses a new connection. Replaying keeps both the operation ID and body.
export async function note(action, text) {
  const db = await openDatabase(schema)
  try {
    let replay = false
    if (action !== 'read') {
      const [id, body] = action === 'write'
        ? [crypto.randomUUID(), text]
        : (await db.read('latest')).rows[0]
      const steps = [{ stmt: 'add', values: [id, body], changes: 1 }]
      const receipt = await db.write(id, steps)
      replay = receipt.replay
      if (action === 'replay' && !replay) throw new Error('receipt')
    }
    const [[, body] = []] = (await db.read('latest')).rows
    const [[count]] = (await db.read('count')).rows
    return { body, count: count.i, replay, engine: db.engine, version: db.version }
  } finally {
    await db.close()
  }
}
```

</details>

在[隔离宿主](../.测试/接入验证/Web/README.md)目录执行 npm ci 和 npm run dev。刷新页面检查文字仍可读取。

## 二、<span id="ios">iOS · Swift</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用 [Podfile.deps](../.测试/接入验证/Apple/iOS/Podfile.deps) 引入本地 JobsMobileDB，打开工作空间并导入 JobsMobileDBKit。下列方法放入[消息队列](../.测试/接入验证/Apple/iOS/Example/Outbox.swift)，沿用该文件的私有文件路径与建表配置。

<details><summary>iOS · Swift接入示例</summary>

```swift
static func write(
    _ statement: String,
    token: String
) async throws {
    let connection = try await JobsMobileDB.open(file: file(),
                                                 configuration: configuration)
    let request: [String: Any] = [
        "op": "write", "id": statement + token,
        "steps": [["stmt": statement, "values": [token], "changes": 1]]
    ]
    do {
        _ = try await connection.call(request)
        if statement == "ack" {
            let duplicate = try await connection.call(request)
            guard duplicate["replay"] as? Bool == true else {
                throw CocoaError(.fileWriteUnknown)
            }
        }
    } catch {
        await connection.close()
        throw error
    }
    await connection.close()
}
```

</details>

按 [iOS 测试说明](../.测试/接入验证/Apple/iOS/README.md)运行宿主，确认重开文件后 Objective-C 能读回同一编号，重复确认返回 replay。

## 三、<span id="pods">iOS · Objective-C 与 CocoaPods</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[组件依赖](../.测试/接入验证/Apple/CocoaPods/Podfile.deps)引入演示包，在串行工作队列执行。示例先写入，再重开数据库确认，最后核对 1001 条中没有待发记录。

<details><summary>iOS · Objective-C 与 CocoaPods接入示例</summary>

```objective-c
#import <JobsMobileDB/JobsMobileDB.h>

// 在串行工作队列调用。交给演示账号 A 的明文目录由宿主创建。
BOOL JobsVerifyOfflineReceipt(NSURL *directory) {
    if (!directory.isFileURL || directory.path.length == 0) {
        return NO;
    }
    NSDictionary *result = nil;
    for (NSString *action in @[@"seed", @"send", @"reopen", @"ack", @"reopen"]) {
        result = JMDBDemoExecute(@{
            @"dir": directory.path,
            @"account": @"A",
            @"action": action,
            @"page": @0
        });
        if (![result[@"ok"] boolValue] || ![result[@"verified"] boolValue]) {
            return NO;
        }
    }
    return [result[@"count"] isEqual:@1001]
        && [result[@"sent"] isEqual:@1]
        && [result[@"pending"] isEqual:@0];
}
```

</details>

## 四、<span id="macos">MacOS · Objective-C</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用 [CMake 入口](../.测试/接入验证/Apple/MacOS/CMakeLists.txt) 链接 jmdb_apple，导入 JMDBConnection.h。先用 save 写入，再用 load 重开读取。

<details><summary>MacOS · Objective-C接入示例</summary>

```objective-c
static void perform(NSURL *file, NSDictionary *request, JMDBReply completion) {
    NSDictionary *configuration = @{
        @"scope": @"example",
        @"migrations": @[@[@"CREATE TABLE note(body TEXT NOT NULL)"]],
        @"statements": @{
            @"save": @{@"sql": @"INSERT INTO note VALUES(?)", @"args": @"t", @"cols": @""},
            @"load": @{@"sql": @"SELECT body FROM note", @"args": @"", @"cols": @"t"}
        }
    };
    [JMDBConnection openURL:file configuration:configuration completion:^(JMDBConnection *db, NSDictionary *info) {
        if (!db) {
            completion(info);
            return;
        }
        [db submit:request completion:^(NSDictionary *reply) {
            [db closeWithCompletion:^{
                completion(reply);
            }];
        }];
    }];
```

</details>

执行 cmake -S .测试/接入验证/Apple/MacOS -B Build/OfflineNote、cmake --build Build/OfflineNote、ctest --test-dir Build/OfflineNote，核对 OfflineNote 通过。

## 五、<span id="android">Android · Java / Kotlin</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[模块映射](../.测试/接入验证/Android/settings.gradle)接入 jobsmobiledb，应用依赖该模块。Java 和 Kotlin 均可使用 Demo.execute，在串行后台任务中调用，完成后把结果切回主线程。

<details><summary>Android · Java / Kotlin接入示例</summary>

```java
import com.jobs.mobiledb.Demo;

File dir = getNoBackupFilesDir();
for (String action : new String[]{"seed", "send", "reopen", "ack", "reopen"}) {
    JSONObject result = Demo.execute(dir, "A", action, 0);
    if (!result.getBoolean("ok")) throw new IllegalStateException(action);
}
```

</details>

打开 [Android 验证工程](../.测试/接入验证/Android/README.md)，检查重开后待发数为 1、确认后降至 0。

## 六、<span id="flutter">Flutter · Dart</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在 [pubspec.yaml](../.测试/接入验证/Flutter/pubspec.yaml) 中引用 jobs_mobile_db，本地执行 flutter pub get。以下操作放入异步方法，按顺序等待每次返回。

<details><summary>Flutter · Dart接入示例</summary>

```dart
import 'package:jobs_mobile_db/jobs_mobile_db.dart';

Future<void> verify() async {
  const db = JobsMobileDB();
  for (final step in [SampleAction.seed, SampleAction.send,
      SampleAction.reopen, SampleAction.ack, SampleAction.reopen]) {
    final reply = await db.run(step);
    if (reply['ok'] != true) throw StateError(step.name);
  }
}
```

</details>

从[测试应用](../.测试/接入验证/Flutter/README.md)执行 flutter run，确认已发数为 1，重复确认不增行。

## 七、<span id="harmony">HarmonyOS · ArkTS</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[本地模块声明](../.测试/接入验证/HarmonyOS/entry/oh-package.json5)引入 jobs_mobile_db。宿主传入应用私有 filesDir，在异步事件中等待执行结果。

<details><summary>HarmonyOS · ArkTS接入示例</summary>

```typescript
import { Demo, DemoResponse } from 'jobs_mobile_db';

async function verify(directory: string): Promise<DemoResponse> {
  await Demo.execute(directory, 'A', 'seed');
  await Demo.execute(directory, 'A', 'send');
  return await Demo.execute(directory, 'A', 'reopen');
}
```

</details>

执行 node .测试/接入验证/HarmonyOS/prepare.mjs，在 DevEco Studio 打开输出路径，按[页面入口](../.测试/接入验证/HarmonyOS/entry/src/main/ets/pages/Index.ets)核对待发、确认和重开。

## 八、<span id="rn">React Native · Expo</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[本地链接脚本](../.测试/接入验证/ReactNative/link.mjs)接入 Expo 原生包。安装依赖并重新编译 iOS 或 Android 原生客户端，Expo Go 不含此模块。

<details><summary>React Native · Expo接入示例</summary>

```tsx
import { requireNativeModule } from 'expo'

const database = requireNativeModule<{ run(input: string): Promise<string> }>('JobsMobileDBDemo')
const steps = ['seed', 'send', 'reopen', 'ack', 'reopen'] as const
async function verify() {
  for (const action of steps) {
    const raw = await database.run(JSON.stringify({ action, account: 'A', page: 0 }))
    if (!JSON.parse(raw).ok) throw Error(action)
  }
}
```

</details>

在[测试宿主](../.测试/接入验证/ReactNative/README.md)执行 npm install、npm run check，再按系统执行 npm run ios 或 npm run android，核对 1001 条记录。

## 九、<span id="c">原生端 · C ABI</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

链接[原生核心](../项目代码/CMakeLists.txt)，按[接口参考](./api.html)的 open 请求创建句柄。每次调用传 JSON 字节和长度，按返回长度复制数据后释放一次。下面的调用函数由宿主传入请求与解析回调。

<details><summary>原生端 · C ABI接入示例</summary>

```c
#include "jmdb.h"
#include <string.h>

int submit(const char *json, void (*consume)(const char *, size_t)) {
    jmdb_result reply = jmdb_call(JMDB_ABI, json, strlen(json));
    if (!reply.data) return 0;
    consume(reply.data, reply.size);
    jmdb_free(reply);
    return 1;
}
```

</details>

核对 ok 后再取 handle，执行写入、读取和 close。内存分配失败时按原写入标识查询回执。

## 十、<span id="cpp">原生端 · C++</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用 CMake 3.21+ 引入[独立验证工程](../.测试/接入验证/Cpp/README.md)。沿用 Demo.cpp 的离线消息封装，核对账号隔离、事务回滚与重复确认。

<details><summary>原生端 · C++接入示例</summary>

```shell
out="$(mktemp -d)"
cmake -S .测试/接入验证/Cpp -B "$out/host" -DCMAKE_BUILD_TYPE=MinSizeRel
cmake --build "$out/host" --parallel 3
ctest --test-dir "$out/host" --output-on-failure
```

</details>

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
