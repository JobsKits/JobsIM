# JobsRemoteKits 组件官网

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、启动与重新构建](#jobs-toc-heading-2)
- [二、源码、交互与验证](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：17（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[组件首页](./index.html)从售后协助讲起，点「运行独立 Demo」进入 `/demo/`。能力边界说明适用范围，技术说明涵盖授权、坐标和媒体分工。测试报告入口 `/kits/#results` 读取同目录 `Results.json`，文件缺失或结果为空时保留未加载提示。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、启动与重新构建 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

从组件根目录运行 `node 代码/接入示例/Web/Preview.mjs`，在终端显示的本机地址打开 `/kits/`。直接双击 HTML 只能预览静态内容，不含应用和跨站路由。发布时同目录提供 `index.html`、`App.js`、`Style.css`、`Mark.svg`、`THREE.txt`及脱敏的 `Results.json`。

两站共用[源码](./Src/)和[构建入口](./build.mjs)。默认仅构建和检查组件官网。若由 JobsRemote 同时构建两站，先将 `JOBS_REMOTE_SITE` 指向产品的 `官网`，相对路径以本目录为基准。在本目录执行以下命令，依赖可放入独立的临时工具目录，运行网页无需在线加载库。

```sh
export JOBS_WEB_DEPS="$(mktemp -d)"
cp package.json package-lock.json "$JOBS_WEB_DEPS/"
(cd "$JOBS_WEB_DEPS" && npm ci --ignore-scripts)
node build.mjs
node verify.mjs
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、源码、交互与验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- [页面和图源](./Src/Page.mjs)与[样式](./Src/Style.css)生成本页。技术说明和 `#databases` 分别说明运行方式和存储范围。仅展示简体中文。产品页跟随系统明暗，组件页保留暗色技术插图风格。
- [场景](./Src/Scene.js)用 [**Three.js**](https://threejs.org/) 0.180.0 与自绘模型，授权见 [MIT 文本](./THREE.txt)。拖动、方向键旋转，Home 复位，空格、点按或按钮切换示意状态。离屏和后台停绘，减少动态效果时只按交互绘制，失去图形上下文后保留静态示意。示意不申请录屏与控制授权。
- [交互](./Src/App.js)支持双指捏合、滚轮、中键纵向缩放、拖动与键盘平移，按 Home 适屏。状态仅保留在页面内，刷新复位。
- [回归](./verify.mjs)使用本机 Chrome 和 Playwright Core 1.56.1，自动临时启动本机静态服务并关闭。可改用 `node verify.mjs http://127.0.0.1:4280` 核对已启动的整站。截图位置由命令输出。已验证本机静态服务、320 至 1440 像素视口、模拟触控、鼠标、键盘、页面定位和图形上下文丢失。正式站和手机真机另验。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
