# <span id="前言">统计项目.mjs</span>

![JobsIM](../../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、用途与运行](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：8（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、用途与运行 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

在分期根目录执行 `node .测试/工程统计/统计项目.mjs/统计项目.mjs`，或进入脚本目录执行 `node 统计项目.mjs`。脚本使用 [**Node.js**](https://nodejs.org/) 内置模块，从自身位置解析本期根目录，无须安装依赖。

脚本只读 `项目代码/`、`.测试/`、`部署/`，将逐文件路径、分类、物理行数与统计时间写入 `.项目相关报告/项目统计/报告.json`。每次运行都会更新本期报告，包内的 [报告.json](./报告.json) 是指向该文件的相对链接。详见[统计说明](../../../.项目相关报告/项目统计/README.md)。

物理行数含空白和注释。按[脚本](./统计项目.mjs)的扩展名和排除清单统计，跳过符号链接、报告和已列出的依赖、资源及构建目录。`项目代码/项目依赖/` 下符合条件的文件仍计入。`.测试/工程统计/` 的脚本归配置／脚本，其余外置测试按原规则归类。代码规模与功能验收分别记录。

<a id="🔚" href="#前言">回到首页</a>
