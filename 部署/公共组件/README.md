# JobsIM 部署公共组件

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、模块](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：14（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

各系统原生部署／反部署保留自身生命周期，公共组件提供版本解析、只读依赖报告、离线二维码、移动端联调及归零时共用的数据库脚本。原生入口管理实例锁和进程。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、模块 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 组件 | 职责 |
| --- | --- |
| [依赖版本](./依赖版本/README.md) | 查询官方稳定目标、检查精确资产／摘要、比较版本、只读模块报告 |
| [地址二维码](./地址二维码/README.md) | 本地生成终端及HTML／SVG／PNG二维码，不外发部署地址 |
| [移动端联调](./移动端联调/mobile.mjs) | 用现有 Node.js 准备三端共用的公开资料、核对 Android 和鸿蒙设备回读，按本期归属撤回。iPhone 配对传输由 MacOS 入口处理。[使用说明](../README.md#mobile-build-handoff) |
| [数据库数据归零](./数据库数据归零/reset.sql) | 校验 PostgreSQL 实例和域归属，事务内清空业务表。预检后按部署标识[清理本机 CLI](../../代码/项目代码/项目代码/CLI/internal/localreset/reset.go) 的 [**SQLite**](https://sqlite.org/) 数据。独立、部署和反部署入口调用 [Bash／zsh 共用流程](./数据库数据归零/reset.sh)或 [Windows 共用流程](./数据库数据归零/reset.ps1) |

[MacOS 与 Linux 归零检查](./数据库数据归零/reset.sh)发现工作树搬迁时保留原数据。先按[分期部署说明](../README.md#edition-state)完成保留数据的启动，再使用新调试收据归零。

源码和工具引导锁来源于李林哲项目的Jobs自有部署辅助模块，按JobsIM适配；二维码依赖保留原MIT许可及go.sum。编译产物、下载及模块缓存放在机器管理位置，运行卡片归本实例会话，不把第三方源码或SDK混入生命周期实现。原生入口按[部署导航](../README.md)调用。
<a id="🔚" href="#前言">返回前言</a>
