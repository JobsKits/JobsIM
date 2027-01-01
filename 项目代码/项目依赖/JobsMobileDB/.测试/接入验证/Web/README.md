# <span id="前言">JobsMobileDB · 一条离线笔记</span>

![Platform Web](https://img.shields.io/badge/platform-Web-2563eb) ![Demo JobsMobileDB](https://img.shields.io/badge/demo-JobsMobileDB-0369a1)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、运行示例](#jobs-toc-heading-2)
- [二、写入与重开](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：13（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行示例 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

在本目录用 [**Node.js**](https://nodejs.org/) 22.12 以上和 [**npm**](https://www.npmjs.com/) 运行。打开终端显示的本机地址。使用支持 [**JSPI**](https://v8.dev/blog/jspi) 的 [**Chrome**](https://www.google.com/chrome/)。

```sh
npm ci
npm run dev
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、写入与重开 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 输入一条测试笔记，点「写入」。退出并重开同一个地址，点「重开读取」。文字不变。
- 点「重复提交」。以同一个操作标识、相同内容重新写入，回执复用，条数不变。再点「写入」才会创建下一条记录。
- 展开「查看接入代码」阅读[实际存储逻辑](./Store.mjs)。[安装声明](./package.json)通过相对路径消费[本地包](../../../项目代码/Packages/Web/README.md)，[构建配置](./vite.config.mjs)只注册运行需要的资源。迁入自己的项目时将包路径改为对应位置。

**数据边界**　一个页面，一张表。同源 [**OPFS**](https://developer.mozilla.org/en-US/docs/Web/API/File_System_API/Origin_private_file_system) 在 `first-note.db` 保存明文样例，按写入顺序读取最后一条。每次操作后关闭连接。清除站点数据会丢失样例。浏览器不支持时提示错误。

**复验**　`npm test` 构建到 `Dist/`，用独立临时浏览器执行[写入与回执测试](./Tests/Browser.test.mjs)。可将 `CHROME_BIN` 指向本机浏览器可执行文件。[单页入口](./index.html) · [操作](./Main.mjs) · [系统语言](./Strings.mjs) · [样式](./Style.css) · [构建说明](./vite.config.mjs)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
