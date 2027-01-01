# JobsRelayKits · 副本维护规约

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、修改与确认](#sync)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[独立组件](./README.md)和 JobsRemote、JobsIM 各在用期 `项目代码/项目依赖/JobsRelayKits/` 维护同一份源码。修改任一处时，同轮逐文件合并到所有副本，按[副本同步说明](./.测试/副本同步/README.md)执行。

## 一、<span id="sync">修改与确认</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 手动同步时，编辑前从组件目录执行 `node .测试/副本同步/Sync.mjs --snapshot`。存在差异时先查明来源，保留并合并已有改动。禁止覆盖整个目录、自动选择一方或用软链接代替实体副本。
- 手动编辑后带同一基线先 `--plan` 再 `--apply`，复核新增、改名与删除，运行无参数只读检查。新建、改名或移除文档时，同步每个宿主自己的目录过滤器清单和属性。独立工作流、仓库元数据、项目技能、凭据、机器报告和构建缓存单独维护。
- 交互编辑可先运行 `node .测试/副本同步/Sync.mjs --watch`，自动建立基线、列出改动并同步。遇到冲突或删除时用提示的基线手动复核。停止监听后须再做无参数检查。
- 依照[测试计划](./.测试/README.md)验证受影响的组件、宿主和分期。八个系统的[部署脚本](./部署/README.md)按单系统独立交付规则同步。JobsRemote 按需联动本机中继或接入已有受控节点。JobsIM 基础版仅保留源码，标准版接入另行验收。
- 在 JobsProds 工作区变更时，同步相关工程说明和父仓总览。独立检出缺少其余副本时明确报告，禁止将单仓检查当作全部通过。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
