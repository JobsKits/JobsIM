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

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、用途与操作 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

双击同目录的[准备环境.command](./准备环境.command)，按回车执行，误输入时重新等待。`--check` 仅检查 [**Node.js**](https://nodejs.org/) 和 [**npm**](https://www.npmjs.com/)，`--yes` 用于已知范围的自动执行。

各版本分别运行脚本，即使锁文件相同也各用一份安装目录。安装成功后，工程的 `node_modules` 指向本版缓存。只迁移指向原默认位置 `~/.cache/JobsIM/Web/node_modules` 或本次明确指定的 `$JOBSIM_WEB_CACHE/node_modules` 的旧链接，保留旧目标。遇到实体目录或其他链接会在安装前停止。确认其归属后再重试。

此入口不升级全局工具。服务启动、停止及备份见[部署目录](../../../../../../部署/README.md)。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、脚本入口 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

`init_paths` 从脚本位置确定 Web 工程。缓存根默认为 `~/.cache/JobsIM/Web`，可由 `JOBSIM_WEB_CACHE` 指定，相对值从本版 Web 目录解析。子目录为 `Worktrees/<标识>/node_modules`。标识取 Web 目录物理绝对路径的 UTF-8 字节（不含换行）的 SHA-256 小写十六进制值。

`check_tools` 检查工具后，`prepare` 在专属目录按锁文件运行 `npm ci`，将 `@jobs/mobile-db` 指回同版 [JobsMobileDB](../../../../../项目依赖/JobsMobileDB/代码/项目代码/Packages/Web/package.json) 并复核链接。各版只共享 `~/.cache/JobsIM/Npm` 下载缓存。

<a id="🔚" href="#前言">回到首页</a>
