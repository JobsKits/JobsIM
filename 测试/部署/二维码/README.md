# JobsIM 离线二维码验证

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、执行](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：8（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

构建[二维码组件](../../../部署/公共组件/地址二维码/README.md)，实际生成 HTML／SVG／PNG，核对页面与 SVG 内嵌的 JobsIM 品牌图。Mac 使用系统 CoreImage 解码 PNG，逐字核对公网三入口、回环地址、253 字符域名及过长地址的黑白码回退。测试还核对带凭据或令牌的网址被拒绝。测试不公开服务、建立隧道或打开真实浏览器。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、执行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

设置`JOBS_IM_GO`指向健康Go，依赖已按go.sum准备后运行[验证入口](./验证二维码.mjs/验证二维码.mjs)。测试编译使用`GOPROXY=off`，输出在本轮临时目录。平台实际菜单、地址变化、退出失效和失败保服务由各平台测试分别取证。

[终端二维码定向入口](./终端二维码.py/README.md)使用独立 PTY 验证终端中的整模块与紧凑二维码、NO_COLOR、空间不足提示、非交互输出和菜单重绘。把终端实际输出经 AppKit 成像后交由 CoreImage 解码，离线 PNG 另行验证。
<a id="🔚" href="#前言">返回前言</a>
