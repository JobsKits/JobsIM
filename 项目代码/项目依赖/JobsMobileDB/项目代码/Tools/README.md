# <span id="前言">JobsMobileDB 三处同步</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：21（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

改动 JobsMobileDB 后，同时核对产品内的[极简示例](../../.接入示例/README.md)、JobsIM 各端的隔离接入和 13 个综合靶场。以[产品包](../Packages/README.md)为来源。示例和同仓客户端优先用相对路径。需独立检出的工程内保留管理器可直接加载的副本。

## 一、<span id="巡检命令与覆盖范围">巡检命令与覆盖范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**每次巡检或升级的收尾**　JobsIMKits 和 JobsMobileDB 中任一组件完成巡检或升级后，核对实际包与接口，按需同步调用方。用本轮代码逐个编译 JobsIM、学术服务平台、啄木鸟维修平台和 JobsBaseConfig 下各工程，另保留本库的各端示例及独立 OC 新工程。记录每个目标的通过、失败或缺失依赖。将本轮结果分别写入[聊天组件官网](https://github.com/JobsKits/JobsIM/blob/main/项目代码/项目依赖/JobsIMKits/.官网/index.html#test-report)和[数据库官网](../../.官网/index.html#test-report)，验证三站构建与浏览器回归（见 JobsIM 的 `.测试/前端/项目官网/pages.mjs`）。包比对、编译、设备运行和发布分别记录。两站报告仅展示当期结果，不展示开发版本或历史对比。用紧邻数字的小蓝圈白问号解释单位、场景、取值理由和统计方法。分别验证鼠标悬停临时显示、触屏点按切换、键盘操作和窄屏排版。

在产品根目录使用 [**Node.js**](https://nodejs.org/) 22.12 以上与 `tar`。以下命令均可从其他目录传入脚本路径运行。

```sh
node 项目代码/Tools/Sync.mjs --product
node 项目代码/Tools/Sync.mjs --local
node 项目代码/Tools/Sync.mjs
```

| 检查 | 覆盖范围 |
| --- | --- |
| `--product` | 七个本地包的[文件摘要](../Packages/Checksums.json)、原生切片、浏览器运行文件、源码快照和各端示例的依赖声明 |
| `--local` | 追加同仓 JobsIM 客户端的依赖声明、验证入口、苹果与鸿蒙本地包副本，供单仓工作流使用 |
| 默认 | 再按父仓 `.gitmodules` 核对 12 个子仓及独立的 `JobsOCBaseConfigDemo@ByPods`，逐文件比对包和各自的校验清单 |
| `--sync` | 预检全部目标，重算安卓和鸿蒙模块的 `SHA256SUMS`，写回已知文件、缺少的包文件及摘要。保留宿主界面和 OC 新工程专用说明。遇到包文件本地改动先停止，人工核对后再运行 |

## 二、<span id="宿主目录与同步顺序">宿主目录与同步顺序</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

默认按 `JobsProds/JobsMobileDB`、`JobsBaseConfig` 和 `JobsOCBaseConfigDemo@ByPods` 的相邻布局定位，可传 `--base` 和 `--pods` 指定两个外部目录。独立仓检查 `JobsIM/JobsIM@1` 和 `JobsIM/JobsIM@2`，在各期 `项目代码/项目依赖/JobsMobileDB` 内执行时只检查所在期。新 OC 工程通过 [**CocoaPods**](https://cocoapods.org/) 从 `JobsModules/JobsMobileDB@Pods` 引入演示包。检查时核对 `Podfile.deps`、`Podfile.lock` 和根 `Package.swift` 指向同一目录。旧 OC 在主目标编译桥接并链接同一份静态库。

**苹果端**　<u>[**Swift**](https://www.swift.org/)</u> UIKit 靶场通过 `Podfile.deps` 引入 `JobsModules/JobsMobileDB@Pods`。旧版基座只有 `JobsByPods/` 时仍按本地 Pod 校验。新版同目录保留独立的 `Package.swift`，供其他宿主选择，当前主工程和 `JobsAllPods` 均不再链接第二份数据库。SwiftUI 靶场、JobsIM 客户端和独立示例沿用 `JobsByPods/JobsMobileDB@Pods`，只允许本地 Pod。Swift UIKit 靶场保留宿主生成的 README、官网与验证记录，同步工具校验三种接入入口和记录格式并更新摘要。同步时按宿主路径校验[通用组件](../Packages/Apple/README.md)、说明与官网、`Stability`、锁文件及主工程链接。更新组件后，在受影响的宿主执行 `pod install` 并通过工作区复测。纯 OC 新工程与[独立回执示例](../../.测试/接入验证/Apple/CocoaPods/README.md)使用[演示组件](../Packages/CocoaPods/README.md)。[桌面示例](../../.测试/接入验证/Apple/MacOS/README.md)直接链接源码目标。

**更新顺序**　从[核心](../Core/Database.cpp)和[演示源码](../../.测试/接入验证/Cpp/README.md)构建受影响的制品。刷新包内编译输入和相同架构的切片，更新需要变化的依赖声明和锁文件。进入 `项目代码/`，用 `cmake -DOUT="$PWD/Packages/Android/Native/Source.tar.gz" -P ../.测试/接入验证/Cpp/Package.cmake` 生成源码包，鸿蒙包使用相同归档。返回项目根后先检查差异，再运行以下命令。

```sh
node 项目代码/Tools/Sync.mjs --sync
node 项目代码/Tools/Sync.mjs
```

[同步工具](./Sync.mjs)不安装依赖、不删文件、不提交。移除文件须单独审查旧清单及宿主路径。写入按文件替换，遇到文件系统错误先检查已写入项。鸿蒙模块根下的 `BuildProfile.ets` 和 `oh-package-lock.json5` 由构建工具生成，不参与分发。摘要只能证明内容一致。仍应分别执行示例测试、JobsIM 隔离读写、各端首页回归和构建，更新资产盘点与验证记录。未验证真实业务迁移前保留原有会话存储。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
