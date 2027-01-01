# JobsRemoteKits · 浏览器双端演练与离线练习

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、一台电脑扮演双方](#exercise)
- [二、各宿主复用的离线示例](#offline)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：12（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

首次检出源码请先按[组件首页](../../../README.md)构建浏览器模块。从组件根运行 `node .测试/接入验证/Web/Preview.mjs`，打开终端显示的 `/demo/`。编译后只需本机浏览器和 [**Node.js**](https://nodejs.org/)，无需登录其他产品。只检查[授权接口](./Consent.mjs)时，在组件根运行 `node .测试/接入验证/Web/Verify.mjs`。

## 一、<span id="exercise">一台电脑扮演双方</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

1. 选择「开始双端演练」，等到观看端出现带时钟的画面。这是两条本机 WebRTC 连接之间传递的一条屏幕轨道。
2. 点「测试一次输入」，尚未授权时应被拦截。申请控制后可以拒绝，时钟继续走。
3. 再次申请，在共享端点「允许 30 秒」，在观看画面点击一点。共享端更新坐标，结果通过视频传回。
4. 收回控制或等待到期，再试输入。旧许可失效，时钟继续走。停止后两边清屏。刷新不能恢复授权。

## 二、<span id="offline">各宿主复用的离线示例</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

直接打开[练习页面](./Embedded/index.html)。它内含与原生库同源的 WebAssembly 授权和映射核心，不拉取远端资源、不申请录屏、不建立远程连接。页面隐藏时停控、清屏。正式产品另有邀请与实际共享流程。

[源页面](./Source/Offline.html)与[会话封装](../../../项目代码/Packages/Web/Session.mjs)通过 `node .测试/接入验证/Web/BuildEmbedded.mjs` 生成离线文件。核心更新后须同时复验原生接口、双端演练和宿主内嵌副本。禁止直接改内嵌字符串。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
