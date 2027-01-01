# <span id="前言">02　共享核心与三端桥接</span>

## 🔥 前言

> 当前总行数：19（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<img src="../../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

本页对照共享核心与三端原生桥接的职责和验证条件。

## 一、<span id="原型进度与分层">原型进度与分层</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**当前进度**　[A1 至 A6 评审](../../../.项目相关报告/跨端移动数据库/架构评审/README.md)已完成。[两种原生探针](../../../项目代码/项目依赖/JobsMobileDB/项目代码/Experiments/Native/README.md)均可构建，保留 [C++17 共享核心](../../../项目代码/项目依赖/JobsMobileDB/README.md)。[iOS](../../../项目代码/项目依赖/JobsMobileDB/项目代码/Bridges/iOS/README.md) 和 [Android](../../../项目代码/项目依赖/JobsMobileDB/项目代码/Bridges/Android/README.md) 已在模拟器重开验证。[HarmonyOS](../../../项目代码/项目依赖/JobsMobileDB/项目代码/Bridges/Harmony/README.md) 已交叉编译，主机调用不计鸿蒙运行。[浏览器](../../../项目代码/项目依赖/JobsMobileDB/项目代码/Bridges/Web/README.md) 在桌面 Chrome 实测同源核心、配额异常和跨标签重开。

**原型对比。** 选一份模拟数据和一套接口，分别验证 [**Rust**](https://www.rust-lang.org/) 与 [**C++**](https://isocpp.org/) 在三个目标平台的编译、链接、调试和释放。同步验证浏览器能否运行同源核心、持久保存并安全处理多标签竞争。对比跨语言调用成本、包体增量、崩溃定位、升级难度与第三方许可。记录选择依据，正式版只维护一份核心。

**建议的第一条调用路径**　宿主打开独立测试库，批量写入带稳定 ID 的记录，提交后关闭并重开，分页读取最近 50 条，最后核对顺序、条数和内容摘要。再让其中一次写入失败，确认整笔事务回滚。

| 层次 | 原型要回答的问题 |
| --- | --- |
| 共享核心 | 优先复用 [**SQLite**](https://www.sqlite.org/)，按库调度单写和有限并发读。比较系统与随包引擎的补丁、许可、包体和符号共存成本，记录实际引擎版本。 |
| 跨语言接口 | 建议用版本化 C ABI，即约定好函数、参数与内存归属的公共边界。封装不透明句柄、批量参数、错误码、取消与释放，禁止异常越过边界。 |
| [**iOS**](https://developer.apple.com/ios/) | 试验 C 接口与原生封装，分别验证模拟器和真机，确认与宿主已有数据库共存。 |
| [**Android**](https://developer.android.com/ndk/guides/jni-tips) | 试验 JNI 批量传递，核查架构包、线程归属、引用释放和任务取消。 |
| [**HarmonyOS**](https://developer.huawei.com/consumer/cn/harmonyos/) | 试验原生模块与 ArkTS 桥接，核实目标工具链、异步回调与页面退出后的清理。 |

## 二、<span id="行为约束与演示条件">行为约束与演示条件</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**必须守住的行为**

- 同一事务中的记录与进度一起提交，失败时一起回滚。读取可并发，写事务内不等待网络。用户主动发送与后台补拉之间只在安全的事务边界让出执行机会。
- [分页](../00-总体架构设计/README.md#reads)使用稳定排序字段与唯一 ID。实时列表验证同时间戳、插入、删除和权限失效后的刷新行为。完整导出用固定快照验证不重不漏。界面不在主线程等待整段历史解码。
- 区分锁忙、满盘、权限、密钥不可用与取消。无法判定的提交先按操作 ID 核对，文件打不开时保留原件，不推断为损坏。关闭后不能回调已销毁的宿主。加密与普通存储分别验证，不降低[消息持久性要求](../../../.需求/IM前端架构表.md/IM前端架构表.md#storage-gates)换取跑分。

**进入 Demo 的条件**　同一版本的核心在三端跑通上述用例，重开结果一致。提交记录、构建方式、内存与线程检查和失败样本可复核。缺证据的平台独立标注，不能由另一端代验。

[返回专项提纲](../README.md) · [查看排期](../../TODO.md) · <a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
