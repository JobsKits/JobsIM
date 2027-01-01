# JobsIM · 项目依赖

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、组件与使用阶段](#%E7%BB%84%E4%BB%B6%E4%B8%8E%E4%BD%BF%E7%94%A8%E9%98%B6%E6%AE%B5)
- [二、各使用方同步](#%E5%90%84%E4%BD%BF%E7%94%A8%E6%96%B9%E5%90%8C%E6%AD%A5)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：14（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

JobsIM 在本目录保留四个独立组件的源码副本。

## 一、<span id="组件与使用阶段">组件与使用阶段</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 模块 | 源码位置 | 使用阶段 |
| --- | --- | --- |
| [JobsIMKits](./JobsIMKits/README.md) | [组件工程](./JobsIMKits/项目代码/README.md) | 基础版聊天接入 |
| [JobsMobileDB](./JobsMobileDB/README.md) | [核心、桥接和五端包](./JobsMobileDB/项目代码/README.md) · [分端示例](./JobsMobileDB/.接入示例/README.md) | 基础版本地存储与隔离验证 |
| [JobsRemoteKits](./JobsRemoteKits/README.md) | [组件工程](./JobsRemoteKits/项目代码/README.md) · [Apple 接入](./JobsRemoteKits/.测试/接入验证/Apple/CocoaPods/README.md) | 标准版预留 |
| [JobsRelayKits](./JobsRelayKits/README.md) | [网络中间件](./JobsRelayKits/项目代码/README.md) | 标准版中继和组网预留 |

四个模块分别对应 JobsProds 一级同名工程。这里保留可独立检出的副本，供[宿主工程](../../README.md)按阶段使用。基础版不注册远控、录屏、组网或中继服务，也不把两份预留组件装入发行包。

## 二、<span id="各使用方同步">各使用方同步</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从独立工程或副本修改后，同轮逐文件核对改动，先合并双边差异，再同步全部使用方。JobsRemoteKits 和 JobsRelayKits 还要同步 JobsRemote 下的同名副本。中继组件按[副本核对、演练和同步](./JobsRelayKits/.测试/副本同步/README.md)执行。依赖自身的仓库元数据、工作流、本地技能、编译目录和发布包不随副本嵌套。用独立组件的 CI 和宿主构建各验一次，数据库另跑[包一致性检查](./JobsMobileDB/.测试/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
