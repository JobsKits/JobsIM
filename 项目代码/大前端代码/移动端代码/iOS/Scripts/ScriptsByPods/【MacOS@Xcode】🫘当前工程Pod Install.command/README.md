# <span id="前言">Xcode · 当前工程 Pod Install</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、用途与操作](#jobs-toc-heading-2)
- [二、只读检查与日志](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：14（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、用途与操作 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

[主脚本](<./【MacOS@Xcode】🫘当前工程Pod Install.command>)由 `Xcode → Behaviors → 🫘当前工程 · Pod Install` 手动启动，识别当前 iOS 工作区及最近的 Podfile，再由 Terminal 列出两种模式的区别，只在末尾提示一次按键。直接回车执行 `pod install`，精确输入大写 `YES` 先运行 `pod --version` 后进入完整安装流程；其它输入、EOF 或 Ctrl+C 取消。无 Xcode 上下文的双击会停止，终端可用 `--xcode-path` 明确传入现存工程的绝对路径。

本包与输出脚本一起随工程复制，复用现有 [**CocoaPods**](https://cocoapods.org/)，不安装或升级全局工具。安装可能下载依赖并修改 Pods、锁文件和工作区；保留 JobsIM 当前 Podfile 的内联配置 hook，仅本人组件使用本地路径，外部库由 CocoaPods 按[依赖清单](../../../Podfile.deps)安装。两种模式均支持[官方 CDN 下载重试](../README.md#trunk-retry)。开关、目标校验、配色恢复与迁移要求见[目录说明](../README.md)。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、只读检查与日志 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

在本脚本包目录运行：

```shell
/bin/zsh './【MacOS@Xcode】🫘当前工程Pod Install.command' \
  --check --xcode-path "$(cd ../../.. && pwd)/JobsIM.xcworkspace"
```

`--check` 只读定位，不调用 pod、不写日志、不打开 Terminal；`--help` 显示参数说明，`--terminal` 仅供内部交接使用。确认安装后才创建系统临时目录内的独立 `jobs-xcode-pod-install.log.*`，实际路径在终端显示。安装或日志写入失败保留非零退出码；依赖操作开始后的改动不会自动回滚。

彩色终端用红色加粗显示确认提示。带 `✔`、`✓`、`✅` 的成功行（含时间戳）以及 `Got dependencies!`、`Pod installation complete!` 等完成提示整行绿色加粗。最终结论按失败、跳过、成功的顺序判定，分别显示红色 `[ERROR]`、黄色 `[SKIP]`、绿色 `[OK]`，保留命令退出码。下载时行尾显示旋转指示，克隆时另起一行循环显示一至三个点。日志保留纯文本。迁移时保留 [终端输出说明](../jobs_pod_output.rb/README.md) 中的同名脚本包。

脚本字节、执行位、语法及只读路径定位已核对，真实安装／构建未验。需要重新解析全部依赖时使用[Pod Update](<../【MacOS@Xcode】🫘当前工程Pod Update.command/README.md>)。

[返回入口说明](../README.md) · [返回工程配置](../../../README.md#native-project-support)

<a id="🔚" href="#前言">返回前言</a>
