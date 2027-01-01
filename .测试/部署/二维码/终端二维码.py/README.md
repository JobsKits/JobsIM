# <span id="前言">终端二维码定向验证</span>

![JobsIM](../../../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、入口与范围](#jobs-toc-heading-2)
- [二、可视与解码](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：11（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、入口与范围 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[测试入口](./终端二维码.py)使用已有 Python、Go 与 MacOS 系统 AppKit／CoreImage，直接加载两份正式 MacOS 二维码函数。在新建目录和真实 PTY 中验证已就绪的局域网和 Quick Tunnel 地址的内联码、窄屏、低高度、`NO_COLOR` 空值、`TERM=dumb`、非 TTY、地址回退和真实 `fzf` 菜单按需打开。运行菜单用本轮短 `sleep` 代替服务存活。所有网址均用于离线测试，不请求目标地址或运行 Go 业务、PG、NATS 或隧道。

```shell
python3 ./终端二维码.py --report 相对或绝对的新报告目录
```

`JOBS_IM_GO`须指定已准备的健康Go。测试以 `GOPROXY=off` 构建小二维码工具，依赖取自本地缓存。输出目录须为新目录。测试通过隔离的打开命令检查自动预览是否被调用。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、可视与解码 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

核对三张离线 PNG 经 MacOS CoreImage 解码的地址，逐一比较 HTML、SVG、终端单行标题、完整网址和唯一页面路径。尺寸变化后从运行菜单选择「打开网页二维码」，夹具接收且只接收同一有效路径。切换至公网和回退局域网均重新生成页面，旧页标为失效并清除旧图片，各阶段终端码只包括当时生效的三条网址。图片生成失败保留完整网址，回环入口维持仅本机使用。

局域网和 Quick Tunnel 模式均从真实 PTY 捕获各网址紧下方的三组 ANSI 码。局域网按 `192.168.1.15:9443` 核对三个路由及结尾斜杠。宽高充足时，每个方格用两个同色实心字符。紧凑码用下半块字符压缩高度，较矮而仍够宽时，整方格码进入普通滚屏。用 AppKit 的 Menlo 字体在浅色和深色底色下栅格化，再逐张用 CoreImage 解码。检查标题和地址唯一，二维码数据及 ANSI 保持在部署日志之外。尺寸过窄、无法读取尺寸和禁色时检查实际原因提示，重定向和正式部署继续保留网址及离线扫码页。

原件包括逐场 PTY 日志、纯文本运行日志、生成图片和源码前后 SHA-256。公开示例地址为离线合成值。私有验证器继续使用独立的终端矩阵测试。[验证器二维码](../../../../部署/README.md#deploy-qr)

<a id="🔚" href="#前言">回到首页</a>
