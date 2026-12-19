# JobsIM 前端测试证据

![Jobs出品，必属精品](../../../代码/项目代码/项目代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、五端原始输出](#jobs-toc-heading-2)
- [二、桌面端与官网 · 2026-12-19](#desktop-pages)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、五端原始输出 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

- [Android](./Android/README.md)：S2当前5774产品11 JVM／23原生／3真实HTTPS与UI，旧包／认证与原失败分开。
- [iOS](./iOS/README.md)：S2界面当前30原生通过，真实专项在执行；原21＋12与旧4HTTPS各自固定输入。
- [HarmonyOS](./HarmonyOS/README.md)：S2当前35host／41旧规则分别通过，双HAP及37方法仅编译，设备／真实HTTPS待验。
- [Web](./Web/README.md)：S2当前D5产品26浏览器／11真实HTTPS与UI／16模拟认证分别通过，原DXdl范围不追认新包。

CLI 无图形界面，证据位于[CLI 域](../CLI/README.md)。

## 二、<span id="desktop-pages">桌面端与官网 · 2026-12-19</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- [桌面多账号](../../资产盘点/原生桌面/iOS功能对照.md#account-switch)记录两端切换、返回和身份撤销检查，包含 MacOS 离屏预览和 WindowsOS 目标机待验项。
- [三站发布回归](../../../测试/前端/项目官网/README.md#coverage)记录本地构建、互链和窄屏预览。此前主站提交 `f8e2558` 的 [Pages 发布](https://github.com/JobsKits/JobsIM/actions/runs/50463892032)已成功。本轮新增子站待推送后核对。
- [自托管三站](../../../测试/前端/项目官网/README.md#self-hosted-sites)在隔离 Go HTTPS 网关下验证主站进入子站、刷新、子站互访和返回，15 个组件文件与构建产物逐字节一致。JobsMobileDB 板块直接显示架构图，可查看[桌面截图](./项目官网/JobsMobileDB板块-桌面.png)与[手机宽度截图](./项目官网/JobsMobileDB板块-手机.png)。
- 同一提交的[前端检查](https://github.com/JobsKits/JobsIM/actions/runs/50463892018)另有两项失败。Android 在 Gradle 配置时未解析到 KSP 2.3.12 的插件标记，原因待核。iOS 锁定安装时 JobsMobileDB 的校验和由 `4f54554` 变为 `79ac95b`，CocoaPods 拒绝安装。本轮保留移动端依赖和锁文件。

<a id="🔚" href="#前言">我是有底线的➤点我回到首页</a>
