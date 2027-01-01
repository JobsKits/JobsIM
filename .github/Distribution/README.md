# JobsIM · 构建与发行

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、选包与部署](#matrix)
- [二、构建与验收](#gates)
- [三、发布草稿与故障处理](#draft)
- [四、本地复验](#local)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：33（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[CI 工作流](../workflows/CI.yml) · [发布工作流](../workflows/Release.yml) · [五个压缩包清单](./assets.json) · [打包规则](./files.mjs) · [部署及项目说明](../../README.md)

## 一、<span id="matrix">选包与部署</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

JobsIM 按标签交付五个服务器与 Web 压缩包。下载时按目标系统和架构选择，在解压前对照同版本的 `SHA256SUMS`，解压后查看 `Usage.txt`。

| 目标系统 | 架构 | 格式 |
| --- | --- | --- |
| Linux | x86_64、arm64 | tar.gz |
| macOS | x86_64、arm64 | tar.gz |
| Windows | x86_64 | ZIP |

每个包有 `jobsimd`、`jobsimops` 和同源 Web 静态文件。部署时准备独立实例、数据库、消息服务、证书与配置，用 `--web-dir` 指定解压后的 Web 目录。各包按白名单取文件，不收集部署回执、账号数据、构建缓存、开发机配置或移动客户端安装包。平台二进制未作签名或公证。

## 二、<span id="gates">构建与验收</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

每次分支推送、拉取请求或手动运行 CI 都会构建主程序并验收两项内嵌依赖。只有发布流程调用 CI 并显式传入 `release: true` 时，才暂存本次构建的压缩包，保留 3 天。

- **JobsIM** 用 [**Go**](https://go.dev/) 1.27.4 校验依赖、运行静态检查和[后端测试](../../.测试/后端/运行测试.py)。两个隔离的 PostgreSQL 实例验证空库迁移，并发消息发布和恢复单独重复 20 次。验收脚本要求这两项实际通过，其他需要额外环境的用例按测试入口决定是否跳过，日志分列通过和跳过数量。
- Web 使用 [**Node.js**](https://nodejs.org/) 24 和锁文件执行类型检查和构建，关闭源码映射，逐项校验静态文件和聊天模块摘要。[打包脚本](./package.mjs)交叉编译五种目标，读取两个程序的构建信息检查命令路径、平台和架构。CI 另解压 Linux x86_64 包，检查 Web 入口和两个程序的帮助命令。交叉编译无法证明五种目标的实机运行情况。
- Web 构建后、打包前，CI 安装[官网锁定依赖](../../.官网/package-lock.json)，运行[离线 UI 同步测试](../../.测试/前端/离线预览/parity.test.mjs)，逐字节核对[预览成品](../../.UI/index.html)。分支推送与推送前的提交比较，拉取请求与目标分支基线比较。手动运行、标签发布和首次推送新分支没有比较基线，仍检查成品和测试。校验失败会阻止打包。[双向核对说明](../../.测试/前端/离线预览/README.md)列出无可见变化时所需的验证依据与本地交互回归。

JobsIM 直接检查本仓 `项目代码/项目依赖/` 中的依赖副本，不需要检出同级仓库。两项开发包由各自独立仓库发布。

- [JobsIMKits](../../项目代码/项目依赖/JobsIMKits/README.md) 对照浏览器入口摘要，运行 ArkTS 会话契约测试。在 Chrome 用模拟宿主分别打开单聊和群聊，各加载 100 条消息，再发送和销毁面板。
- [JobsMobileDB](../../项目代码/项目依赖/JobsMobileDB/README.md) 编译 C++ 核心，运行 CTest 和 10,000 行、100 轮负载测试。检查宿主消费的关键 Web 文件摘要，再构建示例并验证 OPFS 写入、刷新、重读和重复写入。

[验收脚本](./verify.mjs)直接检查产物。原有[后端](../workflows/jobsim-backend.yml)、[前端](../workflows/jobsim-frontend.yml)、[原生 iOS](../workflows/jobsim-ios-native.yml)和[站点](../workflows/jobsim-pages.yml)工作流独立保留。发布流程不等待这四个工作流，核对平台覆盖时须分别查看同一提交的运行记录。

## 三、<span id="draft">发布草稿与故障处理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

推送版本标签（如 `v0.1.0` 或 `v0.1.0-rc.1`），或在 Release 工作流中填写已有标签。手动选中的分支或标签须指向同一提交。[发布脚本](./release.mjs)复核标签和提交，复用当前提交的 CI，核验五个压缩包的名称、数量、可读性和摘要，生成 `SHA256SUMS`。仅草稿任务有写权限。

同名草稿或版本已存在时会停止。上传后还要核对远端附件状态、大小和摘要。中途失败可能留下不完整草稿，重试前请人工核实。工作流不会创建标签、覆盖既有版本或自动公开发布。

## 四、<span id="local">本地复验</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`.发布包/` 留给本机编译、调试和离线部署，由 Git 忽略。请在独立、干净的仓库副本根目录遵循 [CI 的 JobsIM 步骤](../workflows/CI.yml)。`BUSINESS_PORT` 和 `JOURNAL_PORT` 仅可指向两个可丢弃的本机测试实例。构建可复用 Web 时，确保未设置 `JOBS_IM_FRONTEND_BUILD_RECEIPT`，按工作流使用 `JOBS_IM_ALLOW_UNCONFIGURED_BUILD=1`。

完成 Web 构建后，准备好 Go 1.27.4、Node.js 24、tar、zip 和 unzip，在 Linux x86_64 的仓库根目录执行以下命令。macOS 本机复验请把最后一条验收命令的压缩包换成对应本机架构的 macOS 文件。

```sh
(
  set -eu
  output="$(mktemp -d)"
  node --test .github/Distribution/package.test.mjs .github/Distribution/release.test.mjs
  node .github/Distribution/package.mjs JobsIM "$output"
  node .github/Distribution/verify.mjs JobsIM "$output/JobsIM-Linux-x86_64.tar.gz"
  printf '%s\n' "$output"
)
```

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
