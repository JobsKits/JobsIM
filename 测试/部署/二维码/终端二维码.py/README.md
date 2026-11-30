# <span id="前言">终端二维码定向验证</span>

![JobsIM](../../../../代码/项目代码/前端/Web/Public/Logo.svg)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、入口与范围](#jobs-toc-heading-1)
- [二、可视与解码](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、入口与范围 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[测试入口](./终端二维码.py)使用已有Python／Go及MacOS系统AppKit／CoreImage，直接加载两份正式MacOS二维码函数，在新建目录与真实 PTY 中验证尺寸、紧凑二维码、NO_COLOR 空值、TERM=dumb、非 TTY、扫码留屏和真实 fzf 菜单重绘。只用本轮短sleep模拟菜单的服务存活，不运行Go业务、PG、NATS或隧道。

```shell
python3 ./终端二维码.py --report 相对或绝对的新报告目录
```

`JOBS_IM_GO`须指定已准备的健康Go。测试以 `GOPROXY=off` 构建小二维码工具，依赖取自本地缓存。输出目录须为新目录。测试通过隔离的打开命令检查自动预览是否被调用。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、可视与解码 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[AppKit渲染器](./渲染终端码.js)读取PTY实际输出的ANSI／字符，以Menlo与真实单元背景成像，再由CoreImage解码逐字核对原URL。足尺寸黑白整模块和较小窗口的紧凑黑白半块分别校验原始 URL。NO_COLOR 与 TERM=dumb 核对字符图和无 ANSI 输出，字符图的对比由终端主题决定。尺寸不足时核对放大提示、URL 和备份路径。菜单入口以新尺寸绘制，再按回车进入运行菜单。

原件包括逐场PTY日志、纯文本运行日志、终端成像PNG、生成PNG与前后SHA。公开示例地址是离线合成文字，不代表该域名存在或可达；回环标签保持“仅本机，手机不可用”。Linux／Windows的调用合同和解析与目标系统原生显示效果分别记录。

<a id="🔚" href="#前言">回到首页</a>
