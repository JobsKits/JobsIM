# JobsRemoteKits · MacOS 演示助手

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、启动与退出](#start)
- [二、授权边界](#contract)
- [三、分层复验](#test)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：25（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

**仅让受邀者对一个 PDF 翻页或滚动。** 默认关闭。在 Mac 的“预览”中打开一份 PDF，启动助手后再从它的浮窗进入 Chrome。普通共享入口始终只看。支持上一页、下一页、向上和向下滚动。未开放任意键入、全局指针、剪贴板、文件和后台控制。

## 一、<span id="start">启动与退出</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在独立组件根目录可运行 `swift test --package-path 项目代码/Packages/MacOS`。以下产品联调命令从 JobsRemote 根目录执行。需要 Swift、Node.js 和桌面 Chrome。本机验证组合为 MacOS 27.3、Swift 6.4.4、Chrome 159。当前为本地开发程序，无安装包或公证。

```sh
swift build -c release --package-path 项目代码/项目依赖/JobsRemoteKits/项目代码/Packages/MacOS
PORT=4282 node 部署/Serve.mjs --mac
```

1. 在系统“预览”中打开一份可分享的 PDF，保持窗口可见。在助手点「打开协作页面」。若默认浏览器不支持窗口编号，请使用普通只看共享。需要跨设备时先阅读受控部署 `部署/README.md`。
2. Chrome 需要录屏许可。助手需有辅助功能和发送事件的许可。程序只检查现有权限，不自动修改设置。若不能确认窗口或权限，使用普通只看入口。切勿为不可信程序开放权限。
3. 点「选择预览窗口」，只选该文档。核对画面后复制一次性邀请。对方请求观看时先通过可信渠道核对数字，再允许观看。视频会显示这个窗口的可见内容，切换敏感文档前务必停止共享。
4. 观看者「申请控制」后，回到 PDF，把窗口放在最前面，核对浮窗中的文档名，再允许 30 秒。观看端可用按钮操作。聚焦画面后支持翻页键、上下方向键和滚轮。
5. 在浮窗收回控制可继续观看。点「停止协助」或在浏览器停止共享。前台终端按 Ctrl+C 退出。离开后不安装常驻服务。

## 二、<span id="contract">授权边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 浏览器 `项目代码/大前端代码/PC／Web端代码/Web/App.mjs`发送 Chrome 的窗口编号。JobsRemote 的 `部署/Serve.mjs` 保留原命令和接口，`项目代码/服务端代码/Serve.mjs` 内的本机管道只接受一次性入口，并将房间绑定到当前助手。助手未确认前不展示邀请。普通邀请不能发起助手会话。
- [窗口适配](./Sources/JobsPresenter/Preview.swift)核对系统窗口编号、所属进程、应用路径及唯一匹配的辅助功能窗口，绑定本地 PDF。前台窗口、文档身份及权限不匹配时拒绝执行。翻页使用限定到“预览”进程的 Page Up 和 Page Down，滚动使用文档区域的纵向滚动条。没有可用滚动条时不动作。多窗口重叠或浏览器无法提供可识别编号时可能无法使用。
- [本机面板](./Sources/JobsPresenter/main.swift)独占批准动作。[授权状态](./Sources/JobsPresenter/Presenter.swift)复用 Apple 包的 Rust 会话，检查房间、许可、递增序号、30 秒期限和最小 100 毫秒操作间隔。失焦收回，换文档、关窗、睡眠或约 4 秒无心跳会停止协助。后台限速也可能触发停止，须重新邀请。网络延迟和系统切换尚未全面验收。
- 普通页面不启动助手，不接受任意命令。许可仅存内存，进程退出清理。范围限有人值守的一对一开发预览。

## 三、<span id="test">分层复验</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在项目根运行。默认单测不向系统发事件。后三个命令仅适用于本机已授权的隔离测试环境，会临时打开新建的八页 PDF 并将该测试窗口置前，结束后关闭测试实例。请勿在测试中切换焦点。浏览器联调依赖前端测试包 `.测试/README.md`，强制中继另需回环测试工具 `.测试/中继/README.md`。

```sh
swift test --package-path 项目代码/项目依赖/JobsRemoteKits/项目代码/Packages/MacOS
JR_PREVIEW_FIXTURE=1 swift test --package-path 项目代码/项目依赖/JobsRemoteKits/项目代码/Packages/MacOS
export JR_WINDOW_SCRIPT="$PWD/.测试/浏览器/Window.mjs"
JR_PREVIEW_FIXTURE=1 JR_WINDOW_SMOKE=1 swift test --package-path 项目代码/项目依赖/JobsRemoteKits/项目代码/Packages/MacOS --filter PreviewSmoke
JR_PREVIEW_FIXTURE=1 JR_WINDOW_SMOKE=1 JR_WINDOW_RELAY=1 swift test --package-path 项目代码/项目依赖/JobsRemoteKits/项目代码/Packages/MacOS --filter PreviewSmoke
```

实测覆盖[授权与回收](./Tests/PresenterTests/Contract.swift)、[四个方向实际位置变化](./Tests/PresenterTests/PreviewSmoke.swift)和Chrome 双端 `.测试/浏览器/Window.mjs`直连与本机强制中继。联调只把助手发出的一次性链接交给临时浏览器，在测试机上自动点击本次助手的按钮，核对真实 PDF 的窗口编号与滚动位置。未验公网、其他应用、其他系统和多显示器。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
