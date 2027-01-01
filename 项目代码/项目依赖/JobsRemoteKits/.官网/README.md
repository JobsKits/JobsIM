# JobsRemoteKits 组件官网

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、启动与重新构建](#jobs-toc-heading-2)
- [二、源码、交互与验证](#jobs-toc-heading-3)
- [三、工程评分](#engineering-score)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：22（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[组件首页](./index.html)从售后协助讲起，演示如何申请与撤销控制。能力边界说明适用范围，技术说明涵盖授权、坐标和媒体分工。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、启动与重新构建 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

从组件根目录运行 `node .测试/接入验证/Web/Preview.mjs`，在终端显示的本机地址打开 `/kits/`，点「运行独立 Demo」进入 `/demo/`。

直接双击首页可以离线操作三维示意图。此时「运行独立 Demo」打开随组件提供的[离线练习](../.测试/接入验证/Web/Embedded/index.html)，产品链接打开 [**JobsRemote** 官网](https://jobskits.github.io/JobsRemote/)。静态发布版的演示入口指向本页接入步骤。

双击时[测试报告](./index.html#results)显示构建时打包的 [Results.json](./Results.json)。通过服务访问时读取同目录下的文件，缺失或结果为空时保留未加载提示。发布时同目录提供 `index.html`、`App.js`、`Style.css`、`Mark.svg`、`THREE.txt`及脱敏的 `Results.json`。

两站共用[源码](./Src/)和[构建入口](./build.mjs)。默认仅构建和检查组件官网。若由 JobsRemote 同时构建两站，先将 `JOBS_REMOTE_SITE` 指向产品的 `.官网`，相对路径以本目录为基准。在本目录执行以下命令，依赖可放入独立的临时工具目录，运行网页无需在线加载库。

```sh
export JOBS_WEB_DEPS="$(mktemp -d)"
cp package.json package-lock.json "$JOBS_WEB_DEPS/"
(cd "$JOBS_WEB_DEPS" && npm ci --ignore-scripts)
node build.mjs
node verify.mjs
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、源码、交互与验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- [页面和图源](./Src/Page.mjs)与[样式](./Src/Style.css)生成本页。顶栏按正文顺序直达六个分组，末项为[数据库与版本](./index.html#databases)。顶栏始终置顶，组名滚到顶栏下沿后保持可见，随本组末尾移出。右下角箭头立即跳到页首或页尾。页首只显示向下，页尾只显示向上，页中双向可用，整页可见时隐藏两键。组件站的[主题与语言控件](./Src/Language.js)默认跟随系统。可固定白天或黑夜，语言可选简体中文、繁体中文、藏文、英文、日文、法文、西班牙文、德文、俄文和韩文。浏览器允许存储时会记住选择。切换时保留演示和问题展开状态。[离线词典](./Src/Words.js)覆盖导航、介绍、演示提示、授权步骤、常见问题、技术说明和评分栏目。工程评分原始依据、测试记录及命令保留原文。
- [场景](./Src/Scene.js)用 [**Three.js**](https://threejs.org/) 0.180.0 与自绘模型，授权见 [MIT 文本](./THREE.txt)。浏览器窗口、授权盾牌和坐标网格分别对应画面交互、会话校验和落点映射。两块画布共用同一对归一化坐标，左上角为原点。拖动、方向键旋转，Home 复位，空格、点按或按钮切换示意状态。离屏和后台停绘，减少动态效果时只按交互绘制，失去图形上下文后保留静态示意。示意不申请录屏与控制授权。
- [技术说明](./index.html#architecture)中的「组件职责」和「本地运行」为静态三步图，随可用宽度横排或竖排，滚轮和触控照常滚动页面。[页面脚本](./Src/App.js)在测试报告延迟加载时保持下方锚点位置。箭头状态随滚动和页面高度变化重算，不写入浏览器偏好。本机 Chrome 已验桌面、窄屏和横屏的吸顶、组末退出及首尾跳转，手机真机和线上新版待验。
- [回归](./verify.mjs)使用本机 Chrome 和 Playwright Core 1.56.1，临时启动本机静态服务，核对十语内容、系统语言与明暗变化、刷新恢复、双击离线入口后关闭服务。可改用 `node verify.mjs http://127.0.0.1:4280` 核对已启动的整站。截图位置由命令输出。已验证本机静态服务、320 至 1440 像素视口、模拟触控、鼠标、键盘、分组跳转与刷新、图形上下文丢失。正式站和手机真机另验。

## 三、<span id="engineering-score">工程评分</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[组件官网](./index.html#engineering-score)按 2026-12-20 至 22 日的开发版记录自评 **80/100**。授权规则 20、核心回归 20、平台接入 15、示例宿主 15、桌面兼容 10。每个分项有四个验收点，每点通过得 5 分。鸿蒙真机、React Native 原生交互、WindowsOS 和四款 Linux 发行版的本机回归共四点待验，均计 0 分。

[核心与合成输入](../项目代码/Core/README.md#results)、[Apple](../项目代码/Packages/Apple/README.md#checks)、[Android](../项目代码/Packages/Android/README.md)、[鸿蒙](../项目代码/Packages/HarmonyOS/README.md#build)、[桌面](../项目代码/Packages/Desktop/README.md#evidence)与[宿主测试摘要](./index.html#results)分别记录验证条件。iPhone 13 的独立探针两轮各通过 16 项原生检查和 8 项离线网页检查，真机记录见 JobsRemote 仓库 `.测试/iOS真机/DeviceResult.json`。合成输入只覆盖授权与会话状态，终端翻译运行仅证明调用约定。各宿主的交互范围另见 JobsRemote 产品仓库 `.测试/README.md` 的「宿主与原生包」。

2026-12-22 复核。分值从[验收点清单](./Src/Engineering.mjs)计算并写入静态 HTML。待验数量和失分项的分数以黄底红色粗体显示，展开可查同样标记的待验原因。[官网回归](./verify.mjs)核对每行通过数、四段刻度、分项分数与总分，并检查 HTTP 键盘展开和断网双击 HTML 的触控展开。测试报告和评分各有取值来源，替换结果文件时需据实复核清单、更新回归预期并重新构建。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
