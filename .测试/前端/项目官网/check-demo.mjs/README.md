# JobsIM 前端与官网演示变更核对

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、选择比较范围](#run)
- [二、内部改动无可见变化时](#evidence)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：18（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[检查脚本](./check-demo.mjs)按[项目规约](../../../../AGENTS.md#website-demo)提示前端与官网演示是否在同一轮更新。使用 [**Node.js**](https://nodejs.org/) 和 [**Git**](https://git-scm.com/)，从脚本位置定位 JobsIM 子仓，仅读取当前工作区。

## 一、<span id="run">选择比较范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在各受影响的分支根分别运行。开工前用第一条保存基线，提交前执行第二条，提交后在同一终端执行第三条。

```sh
base=$(git rev-parse HEAD)
node .测试/前端/项目官网/check-demo.mjs/check-demo.mjs
node .测试/前端/项目官网/check-demo.mjs/check-demo.mjs --base "$base"
```

- 默认比较 `HEAD` 和当前工作树的最终内容，包含暂存、未暂存、删除及未忽略的新文件。提交后工作树干净时必须指定 `--base` 才能检查已提交的差异。浅克隆缺基线时先补齐可核对的历史。
- 对照移动端、桌面端、Web／H5、管理端、CLI 与内嵌聊天、远程组件的前端源码和资源。跳过测试、文档、外部依赖和构建目录。脚本检查 `.官网/Src/demo*.js` 及 `.官网/index.html`、`.官网/space.css`、`.官网/translations.js` 中与演示有关的改动。仅改时间、打包产物或说明无法通过。
- 失败时对照列出的文件，在本期和继承该功能的各期补齐演示。检查只判断是否有同轮改动，无法推断行为等价。仍需人工核对后端和共用依赖引发的变化，并按[官网回归说明](../README.md#coverage)实际操作验证。

## 二、<span id="evidence">内部改动无可见变化时</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

仅当本轮所有命中的改动都不影响界面和操作时，在仓内受跟踪或新建且未忽略的文档中新增核对记录。逐项用反引号写出完整仓库相对路径，并分别写明原因和实际验证结果。示例仅说明记录格式。

```markdown
- `项目代码/大前端代码/CLI端代码/cmd/jobsim/chat.go`
- 无可见变化：只抽取内部格式化函数，收发命令、参数和终端显示不变。
- 验证依据：使用相同输入对照改动前后的命令输出，逐行一致。
```

命令追加 `--evidence <本轮记录的相对路径.md>`，仍按本次基线核对新增内容。每次复核原始证据，不复用旧记载或用该选项跳过可见改动。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
