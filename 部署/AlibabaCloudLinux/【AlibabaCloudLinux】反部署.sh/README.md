# <span id="前言">【AlibabaCloudLinux】反部署.sh</span>

<img src="../../../%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [反部署流程图](#undeployment-flow)
- [一、运行](#jobs-toc-heading-3)
- [二、安全与记录](#jobs-toc-heading-4)
- [三、范围与验收](#jobs-toc-heading-5)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：44（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[实施脚本](./【AlibabaCloudLinux】反部署.sh) · [平台说明](../README.md)

仅停止或归零会保留[移动端构建资料](../../README.md#mobile-build-handoff)。反部署清理核验本实例收据和资料摘要后才撤回本机构建文件，已修改的资料及设备文件保留。

## <span id="undeployment-flow">反部署流程图</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

```mermaid
flowchart TD
  A["选择 AlibabaCloudLinux 实例并核对归属"] --> M{"选择反部署操作"}
  M -->|取消| X["退出本次操作"]
  M -->|默认仅停止| Q{"回车确认停止范围？"}
  Q -->|否| X
  Q -->|是| T["仅停止本实例，保留数据与部署资料"]
  M -->|清理| C{"核对撤回范围，单独回车确认"}
  C -->|未确认| X
  C -->|确认| P{"已有清理断点？"}
  P -->|有| R["复核实例身份、原策略及清理断点"]
  R -->|不匹配| F["停止处理，保留现场供核查"]
  R -->|校验通过| V
  P -->|无| D{"本地调试实例是否进入归零菜单？"}
  D -->|输入字符跳过或不适用| S["锁定实例并停止受管进程，核对资源原点"]
  D -->|回车| B{"选择归零方式并确认"}
  B -->|返回| D
  B -->|备份后归零| H["备份并验真"]
  H -->|失败| F
  H -->|通过| Z["归零业务数据"]
  B -->|确认不备份| Z
  Z -->|未完成| F
  Z -->|完成| S
  S -->|异常| F
  S -->|通过| N["记录本次撤回计划和检查点"]
  N --> V{"待撤回资源仍与原清单一致？"}
  V -->|否| F
  V -->|是| U["仅撤回计划内的本实例资源"]
  U -->|中断| E["保留断点，重试时沿用原计划"]
  U -->|核对剩余项| O["报告已撤回与保留项，有未还原资源时标明部分完成"]
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">一、运行 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

在本目录运行下列命令，或使用上一级的[双击反部署快捷入口](../双击反部署（快捷入口）.desktop)。脚本按自身位置定位工程，独立运行，无须加载其他系统的实现。

```bash
/bin/bash './【AlibabaCloudLinux】反部署.sh' undeploy
/bin/bash './【AlibabaCloudLinux】反部署.sh' check
```

先选择仅停止保留或进入反部署清理。确认范围后可按回车进入[共用归零流程](../../README.md#database-reset)，输入任意字符后回车跳过。路径、工具与参数见[本平台说明](../README.md)。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">二、安全与记录 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

先按[分期部署](../../README.md#edition-state)核对本期代码、发行版、模式和实例目录。旧工作树变为分组时只允许登记的基础版接续。指定 `--state` 不修改默认引用。

生命周期、资源原点、UID／设备／inode与进程身份直接内嵌；程序、双PG、NATS、TLS和媒体只限本实例。受保护journal／秘密／实例身份文件、共享工具、已有外置归档与恢复钥保留；未知／并发变化不删，部分完成不说全量恢复。执行前阅读[验证与恢复边界](../README.md#前言)。

通过 `fzf` 选择实例和操作。新清理计划保留业务数据库与 `Application` 目录。单独执行 `stop` 或 `backup` 时只做对应的运维操作。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">三、范围与验收 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[平台完整说明](../README.md)定义工具、预算、真实HTTPS／CA、实例归属、独立journal及秘密保留、检查点与失败边界。源码存在或隔离测试通过不代表Linux目标机原生验收。

<a id="🔚" href="#前言">返回前言</a>
