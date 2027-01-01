# <span id="前言">JobsIM 待办目录</span>

## 🔥 前言

> 当前总行数：8（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<img src="../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

[**工作排期**](./TODO.md)记录当前成果、未完成项与接入顺序。[独立库源码与运行方法](../项目代码/项目依赖/JobsMobileDB/README.md)可直接复现实验。

## 一、<span id="当前优先级与专项安排">当前优先级与专项安排</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**I 基础版优先**　先打磨界面与使用体验，整合、封装、升级 [JobsIMKits](../项目代码/项目依赖/JobsIMKits/README.md) 和 [JobsMobileDB](../项目代码/项目依赖/JobsMobileDB/README.md)。标准版继承基础版，进阶版继续继承标准版。

**01 · [跨端移动数据库](./01-跨端移动数据库/README.md)**　先读[总体架构设计](./01-跨端移动数据库/00-总体架构设计/README.md)，再用[现状基线](./01-跨端移动数据库/01-调研与现状基线/README.md)核对设计假设。架构评审通过后才写原型。JobsBaseConfig 全部子仓接入并通过功能验证和压测后，最后接入 JobsIM。

**02 · 屏幕共享与远程控制**　[标准版独立组件需求](./02-远程控制/README.md) · [总体架构设计](./02-远程控制/00-总体架构设计/README.md) · [验证与验收](./02-远程控制/01-验证与验收/README.md)。共享可单独接入，控制按需授权。当前只做需求和架构评审，开发另行安排。

每项新工作独立建目录，用目录内的 `README.md` 说明目标、前置条件、产出与验收。更新进度时在 `TODO.md` 关联实际成果和下一步。提纲、源码实现、真机验证和正式发布分别记录。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
