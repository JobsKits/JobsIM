# <span id="前言">JobsMobileDB 三处同步</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

改动 JobsMobileDB 后，同时核对产品内的[极简示例](../Examples/README.md)、JobsIM 各端的隔离接入和 13 个综合靶场。以[产品包](../Packages/README.md)为来源。示例和同仓客户端优先用相对路径。需独立检出的工程内保留管理器可直接加载的副本。

在产品根目录使用 [**Node.js**](https://nodejs.org/) 22.12 以上与 `tar`。以下命令均可从其他目录传入脚本路径运行。

```sh
node Tools/Sync.mjs --product
node Tools/Sync.mjs --local
node Tools/Sync.mjs
```

| 检查 | 覆盖范围 |
| --- | --- |
| `--product` | 七个本地包的[文件摘要](../Packages/Checksums.json)、原生切片、浏览器运行文件、源码快照和五个独立示例的依赖声明 |
| `--local` | 追加同仓 JobsIM 客户端的依赖声明、验证入口、苹果与鸿蒙本地包副本，供单仓工作流使用 |
| 默认 | 再按父仓 `.gitmodules` 核对 12 个子仓及独立的 `JobsOCBaseConfigDemo@ByPods`，逐文件比对包和各自的校验清单 |
| `--sync` | 预检全部目标，重算安卓和鸿蒙模块的 `SHA256SUMS`，写回已知文件、缺少的包文件及摘要。保留宿主界面和 OC 新工程专用说明。遇到包文件本地改动先停止，人工核对后再运行 |

默认按 `JobsProds/JobsIM/JobsMobileDB`、`JobsBaseConfig` 和 `JobsOCBaseConfigDemo@ByPods` 的相邻布局定位，可传 `--base` 和 `--pods` 指定两个外部目录。新 OC 工程通过 [**CocoaPods**](https://cocoapods.org/) 引入，旧 OC 是唯一例外，在主目标编译桥接并链接同一份静态库。

**苹果端**　<u>[**Swift**](https://www.swift.org/)</u> 的两个靶场、JobsIM 客户端和独立示例均在 `Podfile.deps` 引入 `JobsByPods/JobsMobileDB@Pods`，组件源为[通用组件](../Packages/Apple/README.md)。检查依赖声明、`Stability`、锁文件和主工程链接，拒绝回流的 `Package.swift` 及旧包引用。更新组件后，在受影响的宿主执行 `pod install` 并通过工作区复测。纯 OC 新工程继续使用[演示组件](../Packages/CocoaPods/README.md)。

**更新顺序**　从[核心](../Core/Database.cpp)和[演示源码](../Demo/README.md)构建受影响的制品。刷新包内编译输入和相同架构的切片，更新需要变化的依赖声明和锁文件。用 `cmake -DOUT="$PWD/Packages/Android/Native/Source.tar.gz" -P Demo/Package.cmake` 生成源码包，鸿蒙包使用相同归档。先检查差异，再运行以下命令。

```sh
node Tools/Sync.mjs --sync
node Tools/Sync.mjs
```

[同步工具](./Sync.mjs)不安装依赖、不删文件、不提交。移除文件须单独审查旧清单及宿主路径。写入按文件替换，遇到文件系统错误先检查已写入项。鸿蒙模块根下的 `BuildProfile.ets` 和 `oh-package-lock.json5` 由构建工具生成，不参与分发。摘要只能证明内容一致。仍应分别执行示例测试、JobsIM 隔离读写、各端首页回归和构建，更新资产盘点与验证记录。未验证真实业务迁移前保留原有会话存储。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
