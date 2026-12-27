# <span id="前言">【Windows】反部署.ps1</span>

<img src="../../../%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/%E9%A1%B9%E7%9B%AE%E4%BB%A3%E7%A0%81/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [反部署流程图](#undeployment-flow)
- [一、入口与范围](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：36（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[实施脚本](./【Windows】反部署.ps1) · [平台说明](../README.md)。快捷入口通过本包的 `undeployment.entry` 标记识别反部署脚本。

## <span id="undeployment-flow">反部署流程图</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

```mermaid
flowchart TD
  A["核对 Windows 实例和数据范围"] --> M{"选择反部署操作"}
  M -->|取消| X["退出本次操作"]
  M -->|默认| T["仅停止本实例，保留数据与部署资料"]
  M -->|清理| C{"选择执行，再以空行确认范围"}
  C -->|未确认| X
  C -->|确认| P{"已有清理断点？"}
  P -->|有| R["复核 undo.json、原点摘要与原策略"]
  R -->|不匹配| F["停止处理，保留现场供核查"]
  R -->|校验通过| V
  P -->|无| D{"本地调试实例是否进入归零菜单？"}
  D -->|输入字符跳过或不适用| S["停止受管服务，锁定实例并核对封存清单"]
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
  V -->|是| U["撤回清单内资源，按本期实例收据核对并撤回匹配的移动资料"]
  U -->|中断| E["保留断点，重试时沿用原计划"]
  U -->|核对剩余项| O["报告撤回结果，保留外部数据库和恢复资料"]
```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">一、入口与范围 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

只有实际需要下载且已锁定 SHA-256 的公开归档才会选路。系统 curl 查询 [Cloudflare](https://www.cloudflare.com/cdn-cgi/trace) 出口地区，仅使用地区码。境外、港澳台和地区未知时只测官方源。确认在中国大陆时，才对官方源及 Go 的[阿里云镜像](https://mirrors.aliyun.com/golang/)与 Node.js 的[npmmirror 镜像](https://developer.aliyun.com/mirror/npm) 读取 64 KiB 样本。大陆优先使用可用镜像。若首选低于 128 KiB/s 且另一条更快，改用快线。有备选时，首次传输持续 20 秒低速或遇到可重试的网络故障会切换线路。重试前重新核对地区，境外和地区未知时不会沿用大陆镜像。完整归档仍按原有摘要核验，校验失败不执行。

[原生实施脚本](./【Windows】反部署.ps1)：选择仅停保留或进入清理。确认范围后按回车进入[共用归零流程](../../README.md#database-reset)，输入任意字符再回车跳过。随后按原点撤回运行资源并保留 PostgreSQL、业务文件及恢复资料。依赖、参数、默认值、确认、数据原点、资源保护与Windows原生未验边界以[平台说明](../README.md)为准。实现自包含，不加载其它平台的生命周期函数库。

新计划保留业务数据库、Application、独立 journal、外部 PostgreSQL、备份与匹配恢复钥。

<a id="🔚" href="#前言">返回前言</a>
