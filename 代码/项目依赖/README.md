# JobsIM · 项目依赖

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：13（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

| 模块 | 源码位置 | 使用阶段 |
| --- | --- | --- |
| [JobsIMKits](./JobsIMKits/README.md) | [组件工程](./JobsIMKits/代码/项目代码/README.md) | 基础版聊天接入 |
| [JobsMobileDB](./JobsMobileDB/README.md) | [核心、桥接和五端包](./JobsMobileDB/代码/项目代码/README.md) · [分端示例](./JobsMobileDB/代码/接入示例/README.md) | 基础版本地存储与隔离验证 |
| [JobsRemoteKits](./JobsRemoteKits/README.md) | [组件工程](./JobsRemoteKits/代码/项目代码/README.md) · [Apple 接入](./JobsRemoteKits/代码/接入示例/Apple/CocoaPods/README.md) | 标准版预留 |
| [JobsRelayKits](./JobsRelayKits/README.md) | [网络中间件](./JobsRelayKits/代码/项目代码/README.md) | 标准版中继和组网预留 |

四个模块分别对应 JobsProds 一级同名工程。这里保留可独立检出的副本，供[宿主工程](../../README.md)按阶段使用。基础版不注册远控、录屏、组网或中继服务，也不把两份预留组件装入发行包。

从独立工程或副本修改后，同轮逐文件核对改动，先合并双边差异，再同步全部使用方。JobsRemoteKits 还要同步 JobsRemote 下同名副本。依赖自身的仓库元数据、工作流、本地技能、编译目录和发布包不随副本嵌套。用独立组件的 CI 和宿主构建各验一次，数据库另跑[包一致性检查](./JobsMobileDB/测试/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
