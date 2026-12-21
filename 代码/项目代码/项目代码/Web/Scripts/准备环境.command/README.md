# <span id="前言">Web 环境准备</span>

![JobsIM](../../Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、用途与操作](#jobs-toc-heading-2)
- [二、脚本入口](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：8（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、用途与操作 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

双击同目录的[准备环境.command](./准备环境.command)，按回车执行，误输入时重新等待。`--check` 仅检查 Node/npm；`--yes` 用于已知范围的自动执行。

依赖安装到用户缓存，工程只创建依赖链接；已有实体目录或不同链接时保留现场并停止。失败后可重新执行，锁文件和 npm 校验继续生效，不需要全局升级工具。此入口只准备依赖，服务启动／停止／备份见[部署目录](../../../../../../部署/README.md)。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、脚本入口 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

`main` → `init_paths` 从脚本位置确定工程 → `check_tools` 检查用户现有工具 → `prepare` 复制锁文件、安装缓存依赖并将本地 [JobsMobileDB](../../../../../项目依赖/JobsMobileDB/代码/项目代码/Packages/Web/package.json) 的缓存链接指回本仓源码，再创建工程依赖链接。`JOBSIM_WEB_CACHE` 可指定缓存目录。

<a id="🔚" href="#前言">回到首页</a>
