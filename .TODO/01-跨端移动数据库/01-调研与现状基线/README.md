# <span id="前言">01　调研与现状基线</span>

## 🔥 前言

> 当前总行数：23（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<img src="../../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

**当前证据（2026-12-15）**　[主机与模拟器基线报告](../../../.项目相关报告/跨端移动数据库/基线/README.md)记录 108 轮主机重放和 18 轮模拟器驱动测试。[重放入口](../../../.测试/跨端移动数据库/基线/README.md)可重复生成隔离数据。原有业务库保持不变，鸿蒙端内、三端真机、主线程和首屏渲染仍待验证。

## 一、<span id="现状对照与上游研究">现状对照与上游研究</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**先建立对照。** 用同一份可重复生成的模拟聊天记录，在[三端当前版本](../../../.官网/README.md#databases)分别测原实现、仅增加分页与排序索引、再调整读写调度三组。记录版本、执行计划、首屏时间、主线程等待、发送入队耗时和写入量。对会话删除、相同时间戳、重复消息和跨账号切换逐条核对结果。

**从上游学什么**

| 研究对象 | 要验证的问题 |
| --- | --- |
| [**SQLite**](https://www.sqlite.org/wal.html) | 同一库只有一个写入者。读事务持续不结束时，预写日志能否及时回收？[执行计划](https://www.sqlite.org/eqp.html)是否出现临时排序？ |
| [**WCDB**](https://github.com/Tencent/wcdb) | 连接池、批量写入、压缩和修复各解决什么问题？关闭单项功能后，延迟、空间和失败行为怎样变化？ |
| [**SQLCipher**](https://www.zetetic.net/sqlcipher/sqlcipher-api/) | 如何验证密钥、迁移旧格式和检查加密页完整性？错密钥、写盘失败与文件损坏能否区分？ |
| [**GRDB**](https://github.com/groue/GRDB.swift/blob/v7.11.1/GRDB/Documentation.docc/Concurrency.md) | 串行队列与单写多读连接池分别适合哪些负载？如何保证一次读取看到同一份快照？ |
| [**Room**](https://developer.android.com/training/data-storage/room) 与 [**ObjectBox**](https://docs.objectbox.io/) | 对比关系型访问层和对象数据库的接入、迁移与查询成本，先对齐可观察结果与持久性。 |

## 二、<span id="问题复现与交付">问题复现与交付</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**把 [WCDB Issues](https://github.com/Tencent/wcdb/issues) 变成测试**

2026-12-15 复核下列五篇原帖，页面均显示 Open，Development 栏未列关联分支或合并请求。已对 JobsMobileDB 完成[五组隔离回归](../../../项目代码/项目依赖/JobsMobileDB/.项目相关报告/上游回归/README.md)，未复现 WCDB 本身或加密依赖的故障。每次选型或升级都复查原帖、关联修复及实际打包版本。按发生条件和后果排序，保留已解决问题的回归用例。

| 用例与原帖 | 报告现象 | 隔离环境中的验证方法与通过条件 |
| --- | --- | --- |
| DB-01 [#1564](https://github.com/Tencent/wcdb/issues/1564) | 大库全文索引完整性检查期间持续出现忙等待 | 让索引检查与读历史、发消息并行，记录锁等待和超时。维护任务可让步或取消，前台请求有明确结果，恢复后逐条对账。 |
| DB-02 [#1563](https://github.com/Tencent/wcdb/issues/1563) | 报告者在特定加密依赖中注入页加密失败，发现异常日志页 | 在测试副本模拟写入失败并重开，失败事务不能报告成功，旧数据可读，消息与游标不出现部分提交。 |
| DB-03 [#1562](https://github.com/Tencent/wcdb/issues/1562) | 同一宿主集成多个数据库组件后操作失败 | 分别单独和同时链接旧库与新库，使用不同文件，核对实际加载的引擎、符号和读写结果。保留诊断开关并记录差异。 |
| DB-04 [#1557](https://github.com/Tencent/wcdb/issues/1557) | 含触发器或全文虚表的库备份失败 | 在新目录独立恢复，核对正文、触发器效果、搜索结果、待发和游标。 |
| DB-05 [#1545](https://github.com/Tencent/wcdb/issues/1545) | 从明文库迁往加密库时出错 | 模拟错密钥、满盘、迁移中断和重试，原库可读、目标可核对，成功后只切换一次。 |

**交付条件**　每个问题留下最小样例、版本与依赖、预期和实际结果、复现状态、处理决定及证据链接。单列 [WAL 重置缺陷](https://www.sqlite.org/wal.html#walresetbug) 的引擎版本和补丁核验，不能仅凭版本号认定受影响。输出基线报告和取舍记录，交给[架构评审](../00-总体架构设计/README.md#review)。确认接口和验收标准后再进入[核心原型](../02-共享核心与三端桥接/README.md)。

[返回专项提纲](../README.md) · [查看排期](../../TODO.md) · <a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
