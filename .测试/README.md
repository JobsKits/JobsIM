# <span id="前言">JobsIM 测试</span>

![JobsIM](../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、执行入口](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、执行入口 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

- [工程统计](./工程统计/统计项目.mjs/README.md)按本期源码统计业务、外置测试和配置／脚本的物理行数。
- [后端](./后端/README.md)：真实HTTPS/PostgreSQL集成与权限、幂等验证。
- [Web](./前端/Web/README.md)：浏览器交互、十语、主题、响应布局及真实API集成。
- [官网](./前端/项目官网/README.md)核对产品线和各语言的页面导航。[三期交互回归](./前端/项目官网/demo.mjs/README.md)覆盖移动端账号页和聊天、PC 端三种模式、Web 端及多类本地消息。[前端同步检查](./前端/项目官网/check-demo.mjs/README.md)核对本次改动与演示是否一起维护。[后台注册用户](./前端/Web/browser.cjs/README.md)覆盖进入明细、筛选和分页。
- [iOS](./前端/iOS/README.md)：单元／模拟器／真机各自取证。
- [Android](./前端/Android/README.md)：JVM、仪器测试、模拟器及真机。
- [HarmonyOS](./前端/HarmonyOS/README.md)：Hvigor/Hypium环境检查与设备模式，缺SDK不标通过。
- [CLI](./CLI/README.md)：真实SQLite故障隔离、事务与HTTPS双账户联调。
- [MacOS](./前端/MacOS/README.md) 验证 Swift 网络层、桌面会话和通用应用包。
- [WindowsOS](./前端/WindowsOS/README.md) 验证协议、资源和 Windows x64 发布包，窗口交互单独取证。

报告与截图位于各端“报告”目录；构建、浏览器、模拟器与真机结果分开。原243主验收项不因局部测试通过而整项通过。

<a id="🔚" href="#前言">回到首页</a>
