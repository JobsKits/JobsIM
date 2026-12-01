# <span id="前言">JobsIM MacOS 反部署入口</span>

![JobsIM](../../../代码/项目代码/项目代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、选择与确认](#jobs-toc-heading-1)
- [二、归属与保留](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、选择与确认 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

双击[反部署快捷入口](../【MacOS】双击反部署（快捷入口）.command)。首层默认仅停止并保留，进入清理后先显示撤回范围并独立回车确认，非空或 EOF 取消。随后按回车打开[共用归零菜单](../../README.md#database-reset)，输入任意字符再回车跳过。

在归零菜单选择备份时，归档在 state 及源码之外加密保存，逐域 dump 检查、解密验真通过后清空业务库。失败停在归零流程。归零或跳过后继续撤回已登记的运行资源。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、归属与保留 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

只清原点明确为本实例新建且身份与文件摘要仍匹配的资源。新快照核对卷 UUID 与 inode。链接、未知顶层、错用户、对象替换、目录新增或确认后内容变化都会阻断。按快照逐项 unlink/rmdir。中断按原断点和原范围续跑，旧快照保留原设备编号校验，部署入口会阻止已有清理断点的实例新建业务库。

新计划保留 `MainDatabase`、`JournalDatabase`、`Application`、`Secrets`、`TLS`、原点审计、外置备份及恢复钥。只有在共用流程中完成归零才会清空业务表，跳过时保留表数据。清理结果记为部分完成。复用／共享工具、源码、无归属依据的旧部署和系统信任由原边界保护。[平台说明](../README.md)

<a id="🔚" href="#前言">回到首页</a>
