# <span id="前言">JobsIM 项目官网 · 浏览器回归</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、构建与运行](#run)
- [二、验证范围](#coverage)
- [三、本地验收](#verified)

</details>
<!-- jobs-toc:end -->

---

## 一、<span id="run">构建与运行</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[正文回归](./browser.mjs)和[三维回归](./scene.mjs)用本机 Chrome 打开 `代码/项目官网/Dist/index.html`。准备 [**Node.js**](https://nodejs.org) 22.12 或更高版本、[业务 Web 的构建依赖](../../../代码/项目代码/项目代码/Web/README.md)和[官网依赖](../../../代码/项目官网/package.json)。首次安装官网依赖可在 `代码/项目官网/` 运行 `npm ci`。从 JobsIM 根目录执行以下命令。

```sh
npm --prefix 代码/项目官网 run build
node 测试/前端/项目官网/browser.mjs
node 测试/前端/项目官网/scene.mjs
npm --prefix 代码/项目官网 run build:pages
node 测试/前端/项目官网/pages.mjs
```

浏览器装在自定义位置时，设置 `BROWSER_EXECUTABLE` 指向实际可执行文件。脚本从官网工程加载 `playwright-core`，根据脚本位置定位文件。通过时在终端列出检查范围，失败时输出断言或异常并返回非零退出码。

## 二、<span id="coverage">验证范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 从页头、窄屏菜单及「多端接续」进入[产品线](../../../代码/项目官网/README.md#products)。核对七端使用说明对应的本地文件、桌面试用标记、四项配套入口、十语导航及锚点刷新，检查 1271 像素宽度下品牌、导航和偏好控件的位置。
- [发布目录回归](./pages.mjs)用 `/JobsIM/` 子路径打开本地构建，检查产品线跳转、两组图表加载、窄屏徽标、语言切换和全部请求。资源越出目录、出现后端请求或脚本错误均失败。
- 核对[后端微服务](../../../代码/项目官网/README.md#services)十个角色的名称、职责、十种语言和未执行脚本时的正文，检查服务目录没有端口。
- 对照[官网正文](../../../代码/项目官网/index.html)和[翻译表](../../../代码/项目官网/translations.js)，核对关键栏目、数据库版本、链接和页内锚点。按十种语言检查 1440、390、320 像素宽度下的页面横向溢出，切换四种主题并刷新核对偏好。
- 检查首屏没有轮播控制栏和地球提示。禁用 WebGL 并开启减少动态效果后，检查静态地球 `Globe.svg` 已加载，聚焦文案区，用左右方向键切换三组标题和说明。横拖 1 像素松手双向换页，点击及纵向拖动保持当前页。检查扫码入口隐藏、蓝底白色耳麦图标与触摸尺寸、离线咨询提示和 Esc 收起。
- 切换六张部署图和四张架构图，核对原图链接，验证键盘缩放、复位，逐项展开五条 FAQ。
- 从 [JobsMobileDB 介绍](../../../代码/项目官网/README.md#jobs-mobile-db)直达[架构图](../../../README.md#jobs-mobile-db-architecture)，刷新后核对选图、十种语言的节点与连线标签和切出后的地址。关闭脚本后核对数据库说明与 [JobsIMKits 业务限时示例](../../../代码/项目官网/README.md#jobsim-kits)。

[三维回归](./scene.mjs)使用支持 WebGL 2 的浏览器，允许 SwiftShader 软件渲染。对照地球拖动、方向键、Home 复位与纸飞机放飞前后的画面。模拟上下文丢失，核对静态地球显示、文案切换和三维恢复后的页码。聚焦文案区按空格暂停，再按空格恢复，移走键盘焦点后等待定时换页。

脚本在浏览器内拦截测试域名请求，用标志图代替二维码，核对三项入口的显示与放大、咨询草稿与模拟发送、窄屏菜单。手机真机、外链可达性、实际部署的扫码与咨询收发需单独验证。

## 三、<span id="verified">本地验收</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

2026-12-19 在隔离目录按 Git 的 Markdown 目录过滤规则处理图表来源，使用 Node.js 24.24.0 执行[工作流](../../../.github/workflows/jobsim-pages.yml)中的安装和构建命令。14 个静态文件与本地发布包逐字节一致。Chrome 用 `/JobsIM/` 子路径核对七端入口、部署图、架构图及两枚[桌面技术徽标](../../../项目相关报告/测试/前端/项目官网/桌面技术徽标.png)。在 1440、390、320 像素下切换简体中文、英文和藏文均通过，未发起后端或站外资源请求。远端发布需在首次推送工作流后另行核对。

2026-12-18 在 [**Chrome**](https://www.google.com/chrome/) 运行两组脚本均通过。离线包覆盖 103 项正文翻译键、十种语言、四种主题、三档视口和十张图，包含 JobsMobileDB 直达、刷新、切图和静态文案核对。

2026-12-13 在 MacOS 以 [**Node.js**](https://nodejs.org) 26.15.0 和 Chrome 159.0.8154.59 运行两组脚本，均以 0 退出。正文检查覆盖 93 个翻译键、十种语言和三档视口。静态地球在禁用 WebGL 和模拟丢失上下文时均可见，恢复三维后保留当前文案。两种显示状态均未出现轮播控制栏或地球提示。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
