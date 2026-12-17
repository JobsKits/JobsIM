# <span id="前言">JobsMobileDB 官网资产与验证</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

2026-12-15 · 核心 0.1.0-dev · [官网构建和部署](../../Site/README.md) · [测试输出](./verify.txt) · [桌面截图](./desktop.png) · [手机宽度截图](./mobile.png)

**结论**　独立站已在本机预览，6 项自动化测试通过。[**MacOS**](https://www.apple.com/macos/) 27.2.1 arm64、[**Node.js**](https://nodejs.org) 26.15.0、[**Chrome**](https://www.google.com/chrome/) 159.0.8154.59。按路由计 1 个页面，接入、版本、测评为页内锚点，切换菜单不另计页面。无业务后端。正式结果[索引](../../Site/public/Results/latest.json)保持第 0 版，后续批次实验仅使用临时生成的测试数据。

| 入口和资产 | 源码、默认行为及生命周期 | 已验证与限制 |
| --- | --- | --- |
| [首页](../../Site/public/index.html) | 桌面左右排列事务说明与[三维模型](../../Site/Src/layers.mjs)，窄屏改为上下排列。笔记层默认选中，点按切层，拖动或方向键旋转，静止或离屏停止绘制 | 测试浏览器开启软件渲染，验证鼠标拖动、键盘、触控模拟、上下文丢失和恢复。禁用 [**WebGL**](https://www.khronos.org/webgl/) 仍可切换静态图 |
| [快速接入](../../Site/public/index.html#start) | 使用[实际测试样例](../../Tests/Example.cpp)及两个配套头文件，正文提供接口片段。代码复制失败时允许手动选取 | 核对示例返回内容与原文件字节一致，链接均可访问。未验证各浏览器剪贴板授权 |
| [数据库与版本](../../Site/public/index.html#databases) | 对照[引擎锁](../../Dependencies.cmake)、[核心版本和日志模式](../../Core/Database.cpp)、[桥接 ABI](../../Include/jmdb.h)。明文原型，原生 [**WAL**](https://www.sqlite.org/wal.html)，Web 试验 DELETE，示例业务结构为 1。官网本身不打开数据库 | 展示 [**iOS**](https://developer.apple.com/ios/)、[**Android**](https://developer.android.com/) 的 arm64 模拟器通过，鸿蒙 arm64 交叉编译通过，[**Chrome**](https://www.google.com/chrome/) 159 的[**Worker**](https://developer.mozilla.org/en-US/docs/Web/API/Worker) [同源实现](../../Bridges/Web/Worker.mjs) 通过 [**OPFS**](https://developer.mozilla.org/en-US/docs/Web/API/File_System_API/Origin_private_file_system) [跨标签用例](../../Bridges/Web/Test.mjs)。官网回归核对展示和示例，移动真机仍待验证 |
| [偏好与导航](../../Site/Src/main.mjs) | 默认跟随系统。[十种语言](../../Site/Src/languages.mjs)和主题共用站点 [**localStorage**](https://developer.mozilla.org/en-US/docs/Web/API/Window/localStorage) 键 `JobsMobileDB.site`。未匹配语言回退英文。长页显示右侧锚点 | 320、390、880、1360 [**CSS**](https://www.w3.org/Style/CSS/) 像素宽，十语切换、暗色重载、液态玻璃跟随系统、上下锚点、短页隐藏、键盘退出和焦点返回。未做人工母语校订或实际读屏器验收 |
| [测评](../../Site/public/index.html#results) | [隔离测试命令](../../Site/README.md#start)启动本地 HTTPS，已打开页面每 30 秒重新核验批次、SHA-256 和派生指标。数据仅在当前页面内存保留 | 用浏览器虚拟计时推进 30 秒验证首次更新，另验重复、错序、错误分母、报告直达、正确性失败、模拟性能下降的批次、断网恢复、损坏拦截和回退。静态文件离线打开显示预览提示 |

**验收边界**　未绑定正式测评任务，未对外发布，未验证公网缓存与正式证书。手机宽度和触控是浏览器模拟，没有用主机数据代替真机成绩。恢复测试覆盖结果文件和索引顺序，未注入主机掉电。

**构建核对**　[锁文件](../../Site/package-lock.json)安装后执行 `npm test`。仅记录本次本地构建 SHA-256，代码或依赖改动后应重建。

| 相对 `Site/public/` 的资源 | SHA-256 |
| --- | --- |
| `index.html` | `af42450f2a35667a09b811f5b200fce4191c35fa273142015774e26b3c4b5310` |
| `site.css` | `55823b83109301ee05f900c111307dd8a14580321aa8f5436f37bc21d01813bd` |
| `Dist/layers.js` | `3c979a3dfb7ab400530527ac9cf3023eb4fab6ab9c6bf14a3b29453b0ca4686b` |
| `Dist/main.js` | `b98e9021ded2d9fcb142b17840c97127b9eac44393088c2a9bc26c02a41d5fb2` |

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
