# <span id="前言">跨端移动数据库建设提纲</span>

## 🔥 前言

> 当前总行数：18（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<img src="../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

**先读[总体架构设计](./00-总体架构设计/README.md)**　从离线保存一条笔记到重启核对，理解共享核心、平台桥接与应用的分工。本文保留建设原因和各项工作入口。

## 一、<span id="现状与建设原因">现状与建设原因</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**当前实现**　[JobsMobileDB](../../项目代码/项目依赖/JobsMobileDB/README.md) 位于本仓独立目录，不依赖 JobsIM。对照 [**Rust**](https://www.rust-lang.org/) 与 [**C++**](https://isocpp.org/) [原生探针](../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/原生平台/README.md)后选定 C++17 和随包引擎。三端桥接、浏览器实测和未验边界见[资产盘点](../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/README.md)。

**建设原因**

三端都有整段读取会话的路径。iOS 的 [`JobsIMStorage`](../../项目代码/大前端代码/移动端代码/iOS/JobsByPods/JobsIMStorage/JobsIMStorage.podspec) 是本地 Pod，[实际使用的 `DatabaseQueue`](../../项目代码/大前端代码/移动端代码/iOS/JobsByPods/JobsIMStorage/Core/IMLocalStore/IMLocalStore.swift) 与[架构文档中的连接池](../../.需求/IM前端架构表.md/IM前端架构表.md#storage-selection) 有差异，主线程可能等待查询和解码。[Android 的会话查询](../../项目代码/大前端代码/移动端代码/Android/app/src/main/java/com/jobs/im/Store.kt) 没有分页限制。[鸿蒙的列表读取与待发入队](../../项目代码/大前端代码/移动端代码/HarmonyOS/entry/src/main/ets/Data/Store.ets) 共用串行队列。

本机 10 万条模拟数据的内存库实验中，原查询即使只取 50 条仍需临时排序。增加匹配排序的联合索引后，执行计划省去了临时排序，最近 50 条与原结果一致。实验仅验证查询计划，尚无真机证据证明 [**SQLite**](https://www.sqlite.org/) 已达到写入上限。

## 二、<span id="共享职责与实施顺序">共享职责与实施顺序</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**共享到哪一层**

| 归属 | 长期职责 |
| --- | --- |
| 独立库 | 优先沿用 SQLite，统一连接调度、事务、参数绑定、批量操作、迁移与诊断。研究 [**WCDB**](https://github.com/Tencent/wcdb) 的设计和问题，不引入它作为依赖。 |
| 三端桥接 | 管理调用线程、对象生命周期、错误转换、沙盒路径与系统密钥服务。宿主使用本端语言调用同一核心。 |
| JobsIM | 定义账号隔离、排序、待发、去重、撤回和同步进度。现有三端存储先保留作对照和回退。 |
| JobsBaseConfig | 作为实验、验证与演示场地，用可重放的样例检验库的行为，避免直接在真实聊天数据上试错。 |

**交付范围**　[独立产品示例](../../项目代码/项目依赖/JobsMobileDB/.接入示例/README.md)只展示最短接入路径。综合靶场负责多场景回归，JobsIM 负责隔离验证。[三处同步](../../项目代码/项目依赖/JobsMobileDB/项目代码/Tools/README.md)在同一轮执行。

**实施顺序**　[01 找到瓶颈](./01-调研与现状基线/README.md) → [评审架构、接口和验收标准](./00-总体架构设计/README.md#review) → [02 验证原型、选型并实现核心](./02-共享核心与三端桥接/README.md) → [03 接入 JobsBaseConfig 全部子仓并验证](./03-JobsBaseConfig演示与验证/README.md) → [04 逐仓压测并核对结果](./04-压测与同行对比/README.md) → [05 JobsIM 隔离接入，验收后验证迁移与回退](./05-JobsIM迁移与回退/README.md)。[06 库文档与官网](./06-库文档与官网/README.md) 随原型和测评同步推进。

**重连补拉期间发一条消息，本地入队成功后强退再打开，这条消息是否仍在且只出现一次？** 先验证数据正确，再比较耗时。技术取舍由研发依据实验记录给出结论。

[查看排期](../TODO.md) · <a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
