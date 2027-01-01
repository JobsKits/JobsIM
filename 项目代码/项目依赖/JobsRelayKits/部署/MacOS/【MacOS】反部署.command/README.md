# JobsRelayKits · MacOS 反部署

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、实例停机与多节点选项](#%E5%AE%9E%E4%BE%8B%E5%81%9C%E6%9C%BA%E4%B8%8E%E5%A4%9A%E8%8A%82%E7%82%B9%E9%80%89%E9%A1%B9)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

使用 [【MacOS】双击反部署（快捷入口）.command](../【MacOS】双击反部署（快捷入口）.command) 或直接运行 [【MacOS】反部署.command](./【MacOS】反部署.command)。请保留分发目录层级，快捷入口只转交参数。

## 一、<span id="实例停机与多节点选项">实例停机与多节点选项</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```shell
zsh "./【MacOS】反部署.command" --debug --stop
```

命令只停止当前用户本机实例。`--remove` 另需输入 YES，先做备份再移出，保留历史文件。

[同机多节点](../../README.md#nodes)通过 `--instance=alpha` 指定目标。保持部署时的名称、运行根和模式。停止不释放已登记端口。

按空回车进入 fzf 独立全屏菜单，用上下键或 Tab 切换，回车确认。Esc 或 Ctrl+C 取消并恢复原屏。详见[系统流程与依赖](../README.md)和[命令表](../../README.md#commands)。
Apple Silicon 上实跑源码构建、本机 UDP 与 TCP 业务探针、设备示例、官网、状态检查、备份与重复停机。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
