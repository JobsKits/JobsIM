# JobsRelayKits · MacOS 部署

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、只读检查与实例启动](#%E5%8F%AA%E8%AF%BB%E6%A3%80%E6%9F%A5%E4%B8%8E%E5%AE%9E%E4%BE%8B%E5%90%AF%E5%8A%A8)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

使用 [【MacOS】双击部署（快捷入口）.command](../【MacOS】双击部署（快捷入口）.command) 或直接运行 [【MacOS】部署.command](./【MacOS】部署.command)。请保留分发目录层级，快捷入口只转交参数。

## 一、<span id="只读检查与实例启动">只读检查与实例启动</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```shell
zsh "./【MacOS】部署.command" --check --offline
```

只读检查系统、锁与工具。通过后加 `--debug` 启动本机服务。`--production` 另需确认线上范围。

[同机多节点](../../README.md#nodes)通过 `--instance=alpha` 指定目标。首次部署设置独立的 `JR_PORT_BASE`。`--status`、`--restart`、`--restore` 沿用原节点名称与模式。

按空回车进入 fzf 独立全屏菜单，用上下键或 Tab 切换，回车确认。Esc 或 Ctrl+C 取消并恢复原屏。详见[系统流程与依赖](../README.md)和[命令表](../../README.md#commands)。
Apple Silicon 上实跑源码构建、本机 UDP 与 TCP 业务探针、设备示例、官网、状态检查、备份与重复停机。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
