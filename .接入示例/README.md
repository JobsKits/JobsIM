# JobsIM 标准版 · 接入指南

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、Go 服务端](#server)
- [二、Web 浏览器](#web)
- [三、CLI 极简对话窗口](#cli)
- [四、iOS](#ios)
- [五、Android](#android)
- [六、HarmonyOS](#harmony)
- [七、MacOS](#mac)
- [八、WindowsOS](#windows)
- [九、Flutter 第三方宿主](#flutter)
- [十、管理端与受信宿主](#admin)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：99（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本页和[网页指南](./index.html)提供相同的接入步骤。[接口参考](./api.html)可按路径、方法和字段搜索，含示意请求、响应与错误说明。打开文档不会请求业务服务。

使用本期标准版网关和构建收据，登录后从本人会员接口读取本期权益。搜索和收藏上限以实际会员方案为准。

先部署本期网关，再选一个客户端登录。移动端、桌面端、Web 与极简对话 CLI 共七端，共用[同一份服务契约](../项目代码/服务端代码/Go/接口契约/README.md)。另外列出 Flutter 宿主和业务系统的调用方式。

除非另有说明，每组命令均从[本工程根目录](../README.md)单独执行。请将 `example.invalid` 域名替换为实际的受信任服务地址。只使用联调环境和测试账号。

## 一、<span id="server">Go 服务端</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[服务构建说明](../项目代码/服务端代码/Go/README.md#run)准备 [**Go**](https://go.dev/) 工具链和两个独立的 [**PostgreSQL**](https://www.postgresql.org/) 集群，分别配置业务与日志连接。按[本系统部署入口](../部署/README.md)创建隔离实例，记录 HTTPS 网关、部署标识与前端构建收据。业务端统一连接网关，内部角色的 RPC 仅供服务间使用。

先看健康检查的 `status` 是否为 `ok`。再确认启动信息里的 `protocolVersion` 为字符串 `1`、`deploymentId` 与本轮部署一致。任一不符先检查实例和 CA，停止输入凭据。

<details><summary>Go 服务端 示例</summary>

```sh
origin=https://im.example.invalid
curl --fail --silent --show-error "$origin/api/health"
curl --fail --silent --show-error "$origin/api/bootstrap"
```

</details>

## 二、<span id="web">Web 浏览器</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在[浏览器工程](../项目代码/大前端代码/PC／Web端代码/Web/README.md)使用锁文件安装依赖。源码构建前令 `JOBS_IM_FRONTEND_BUILD_RECEIPT` 指向本次部署生成的 `frontend-build.json`，由网关托管构建产物。打开部署终端显示的登录页，在同源页面控制台核对下方结果。登录后打开联系人，发送一条测试消息，再用另一端确认送达。

<details><summary>Web 浏览器 示例</summary>

```sh
cd 项目代码/大前端代码/PC／Web端代码/Web
npm ci
npm run build
```

</details>

<details><summary>核对同源实例 示例</summary>

```javascript
const response = await fetch('/api/bootstrap', { cache: 'no-store' })
if (!response.ok) throw new Error(String(response.status))
const { deploymentId, protocolVersion, name } = await response.json()
if (protocolVersion !== '1') throw new Error('协议版本不符')
console.log(name, deploymentId)
```

</details>

## 三、<span id="cli">CLI 极简对话窗口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

使用[命令行工程](../项目代码/大前端代码/CLI端代码/README.md)按本期收据构建或从部署菜单打开命令行用户端。将生成的 `jobsim` 放入命令搜索路径。若用私有 CA，在动作名之前增加 `--ca` 和受控公开证书路径。

确认启动信息，进入 `jobsim>` 后输入 `login`，等提示再提供凭据。执行 `conversations` 查看会话，输入 `help` 选择聊天对象并回复刚才的消息。

<details><summary>CLI 极简对话窗口 示例</summary>

```sh
jobsim --server https://im.example.invalid bootstrap
jobsim --server https://im.example.invalid interactive
```

</details>

## 四、<span id="ios">iOS</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在 [iOS 工程](../项目代码/大前端代码/移动端代码/iOS/README.md)核对本地 Pods 与当前工作区，按本期收据准备调试连接资料。用 [**Xcode**](https://developer.apple.com/xcode/) 打开工作区，选择 JobsIM 与目标设备。真机先完成签名并信任本期公开 CA。登录后从「消息」进入会话，再回到列表确认最新一条消息。

<details><summary>iOS 示例</summary>

```sh
open 项目代码/大前端代码/移动端代码/iOS/JobsIM.xcworkspace
```

</details>

## 五、<span id="android">Android</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

部署终端提示移动端资料就绪后，用 [**Android Studio**](https://developer.android.com/studio) 打开 [Android 工程](../项目代码/大前端代码/移动端代码/Android/README.md)，按项目设置同步依赖。选择 app 与目标设备运行。核对调试地址和部署实例，再查看同账号历史。模拟器中的回环地址指向模拟器自身。

<details><summary>Android 示例</summary>

```sh
cd 项目代码/大前端代码/移动端代码/Android
./gradlew :app:assembleDebug :app:testDebugUnitTest
```

</details>

## 六、<span id="harmony">HarmonyOS</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[鸿蒙构建说明](../项目代码/大前端代码/移动端代码/HarmonyOS/README.md)准备本期收据和 DevEco Studio。中文路径受工具链限制时使用工程提供的临时英文路径构建入口。选择 entry，签名后安装。在「连接服务器」中导入本期 `connection.json` 或填写网关，验证后登录。下方测试只核对连接资料解析，设备上还要核对收发。

<details><summary>HarmonyOS 示例</summary>

```sh
node --test .测试/前端/HarmonyOS/Unit/Deployment.test.cjs
```

</details>

## 七、<span id="mac">MacOS</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

使用[桌面工程](../项目代码/大前端代码/PC／Web端代码/MacOS/README.md)的调试版或正式版。本地源码用 Xcode 打开工程并运行 JobsIM。调试版展开「调试连接」核对地址和公开证书，正式版在「登录设置」填写 HTTPS 地址。登录后发出消息并切换会话，确认回复归在原会话。

<details><summary>MacOS 示例</summary>

```sh
open 项目代码/大前端代码/PC／Web端代码/MacOS/JobsIM.xcodeproj
```

</details>

## 八、<span id="windows">WindowsOS</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在 Windows x64 上按[构建说明](../项目代码/大前端代码/PC／Web端代码/WindowsOS/Build.ps1/README.md)准备 .NET SDK 和本期发布包。先在本机 PowerShell 验证服务，再运行 [Windows 客户端](../项目代码/大前端代码/PC／Web端代码/WindowsOS/README.md)。在「连接设置」中填写地址或导入 `connection.json`，点击「验证并保存」。登录并打开同一会话，确认消息内容和顺序。

<details><summary>WindowsOS 示例</summary>

```powershell
$service = Invoke-RestMethod "https://im.example.invalid/api/bootstrap"
if ($service.protocolVersion -ne "1") { throw "协议不匹配" }
$service | Select-Object name, deploymentId
```

</details>

## 九、<span id="flutter">Flutter 第三方宿主</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

本期单独交付七种客户端。第三方 [**Flutter**](https://flutter.dev/) 移动或桌面工程可通过 `dart:io` 匿名验证服务，Android 宿主需网络权限。把网关根地址和预期部署标识传给下列函数，成功返回实例名。聊天组件的接入另见 [JobsIMKits](../项目代码/项目依赖/JobsIMKits/.接入示例/README.md)。

<details><summary>Flutter 第三方宿主 示例</summary>

```dart
import 'dart:convert';
import 'dart:io';

Future<String> checkServer(Uri origin, String expectedID) async {
  if (origin.scheme != 'https' || expectedID.isEmpty) {
    throw ArgumentError('请提供可信入口和部署标识');
  }
  final client = HttpClient();
  try {
    final request = await client.getUrl(origin.resolve('/api/bootstrap'));
    request.followRedirects = false;
    final response = await request.close();
    if (response.statusCode != 200) throw HttpException('无法读取启动信息');
    final result = jsonDecode(await utf8.decoder.bind(response).join());
    if (result['protocolVersion'] != '1' || result['deploymentId'] != expectedID) {
      throw StateError('目标实例不符');
    }
    return result['name'] as String;
  } finally {
    client.close(force: true);
  }
}
```

</details>

## 十、<span id="admin">管理端与受信宿主</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

管理员从本期部署菜单打开管理入口，使用本实例管理员和二次验证进入总控工作台。先核对服务角色及在线用户统计。业务系统只在自己的服务端保存监控凭据，调用宿主监控接口，将脱敏结果展示给获授权的操作员。凭据缺失时应显示未配置，不继续请求。

<details><summary>管理端与受信宿主 示例</summary>

```javascript
const endpoint = new URL('/api/host/monitor', process.env.IM_ORIGIN)
const token = process.env.IM_MONITOR_TOKEN
if (endpoint.protocol !== 'https:' || !token) throw new Error('请配置监控入口与授权')
const result = await fetch(endpoint, {
  headers: { Authorization: 'Bearer ' + token },
  redirect: 'error'
})
if (!result.ok) throw new Error(String(result.status))
const summary = await result.json()
```

</details>

<details><summary>标准版会话内核对本人权益 示例</summary>

```javascript
const result = await fetch('/api/me/membership', {credentials: 'same-origin'})
if (!result.ok) throw new Error(String(result.status))
console.log(await result.json())
```

</details>

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
