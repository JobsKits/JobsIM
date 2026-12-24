# MacOS 部署测试

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [运行方式](#jobs-toc-heading-2)
- [数据库数据归零专项](#jobs-toc-heading-3)
- [2026-11-14 实际结果](#jobs-toc-heading-4)
- [自托管 NATS 独立专项](#jobs-toc-heading-5)
- [成对反部署的当前入口](#jobs-toc-heading-6)

</details>
<!-- jobs-toc:end -->

## 🔥 <span id="前言">前言</span>

> 当前总行数：31（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[分期搬迁测试](./工作树搬迁.py/README.md)覆盖 MacOS 和四个 Linux 发行版共十份脚本。与[反部署安全](./反部署安全.mjs/README.md)、[成对原生集成](./成对原生集成.py/README.md)分开记录，历史结果不累计。

当前验收入口为[成对部署／反部署汇总](../../../.项目相关报告/测试/部署/20261118-成对部署反部署/MacOS/summary.json)：真实服务器模式与仅本机模式、50项安全夹具、16项搬迁门禁、独立NATS协议专项及最终H5严格HTTPS资产增量分别记录源SHA和范围。默认用户实例不参与测试，公网穿透与正式生产环境仍需另外验收。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">运行方式</span><!-- jobs-toc:heading-end -->

[自包含测试入口](./运行测试.command/运行测试.command)默认执行不启动服务的检查：

```sh
./运行测试.command/运行测试.command unit
```

核对实际交付的 JobsIMKits 清单版本和 `Web/JobsIMHostChat.js` 的 SHA-256，再验证MacOS及Ubuntu／Debian／RockyLinux／AlibabaCloudLinux当前实现语法、check／plan不创建state、拒绝陌生非空state并保留哨兵文件。PowerShell解析与非Windows拒绝是另外执行的宿主检查，不在此unit入口中冒充Windows测试。

[成对原生集成](./成对原生集成.py/README.md)使用已有Python作为测试驱动，自动创建全新的源码外私密目录、独立端口、合成SAN证书及真实测试账户，实际经PTY/fzf操作正式服务器部署和保留数据的反部署；不使用已有state或全局信任：

```sh
./运行测试.command/运行测试.command integration --yes
```

端口由本轮动态选择；冲突拒绝接管，不指向用户已运行实例。正式反部署按原点撤回运行资源，保留业务数据库、Application、独立 journal、Secrets/TLS、已有外置备份和恢复钥，结果为部分完成。原生集成对照日志、前后 SHA 和严格 HTTPS 静态资产；完整加密归档由归零专项独立验证。

[ContractSmoke.mjs](./ContractSmoke.mjs)要求显式 HTTPS 地址和当前进程专用 `NODE_EXTRA_CA_CERTS`。只注册测试账户、接受联系人、创建单聊、发送带原restoreEpoch／sendAdmission的文本、以原clientMsgId重试、使用epoch:seq读取对端历史并登出；不放宽TLS或把账号令牌打印到日志。不能指向生产账号实例。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">数据库数据归零专项</span><!-- jobs-toc:heading-end -->

[隔离归零测试](./数据库数据归零.py)仅操作随机端口和独立临时目录。准备可用的 [**fzf**](https://formulae.brew.sh/formula/fzf)，传入当前 [**Go**](https://go.dev/) 源码构建的 `jobsimd` 与 [**PostgreSQL**](https://www.postgresql.org/) 19 或兼容回归所需的 18.x、[**NATS**](https://nats.io/) 和 [**OpenSSL**](https://www.openssl.org/) 工具。

```sh
python3 数据库数据归零.py --pg-bin "/path/to/pg/bin" --jobsimd "/path/to/jobsimd" --nats-server "/path/to/nats-server" --openssl "/path/to/openssl" --go "/path/to/go"
```

传入 `--go` 并备好本机 [**Go**](https://go.dev/) 模块缓存，可同时验证[归零流程](../../../部署/README.md#database-reset)对 CLI [**SQLite**](https://sqlite.org/) 的处理。测试在隔离目录中为两个实例写入同名账号的旧版待核对登录记录，先取消并逐字节核对两份认证库，再验证账号锁被占用时预检会阻止清理。释放锁后重试，只删除目标实例的认证库。省略 `--go` 时不执行这项检查。

通过伪终端按回车选择默认的备份方式，再按 ↓ 和回车选择自定义目录。加上 `--without-backup` 可改测「不备份直接归零」和大写 `YES` 确认。两种方式均覆盖实际九角色迁移、注册、带外键的会话及消息记录。使用原部署身份重启双 [**PostgreSQL**](https://www.postgresql.org/) 和 JetStream，验证旧账号、消息及同步引用未恢复，原用户名可再次注册。另核对删除地板、同步时钟、独立恢复日志和本地附件保留。两套原生反部署实现使用隔离文件夹验证跳过归零后撤回已登记运行资源、保护数据库和业务文件，以及归零备份失败时停止。

2026-12-08 使用从官方源码编译的 PostgreSQL 19.0，通过上述真实双集群、Go 九角色迁移、TLS 和 JetStream 启停回归。已验证自定义目录的加密备份及大写 `YES` 直接归零两条路径，核对独立日志与恢复代际保留、旧账号无法登录和同名重新注册。

将 `--pg-bin` 指向 18.x 并加上 `--upgrade-to-pg-bin <19.x bin>`，可在归零前测试双库主版本迁移。测试核验旧双库保留、业务库切换后独立日志库可接续、重跑可返回同一结果。迁移后以新双库重启 Go 九角色、TLS 和 JetStream，核对真实登录、消息及日志恢复代际。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">2026-11-14 实际结果</span><!-- jobs-toc:heading-end -->

[自动集成记录](../../../.项目相关报告/测试/部署/MacOS/20261114-233934/result.txt)、[启动日志](../../../.项目相关报告/测试/部署/MacOS/20261114-233934/run.log)、[聊天结果](../../../.项目相关报告/测试/部署/MacOS/20261114-233934/smoke.log)、[备份停止日志](../../../.项目相关报告/测试/部署/MacOS/20261114-233934/backup-stop.log)均来自本机实际执行。工具为 Go1.27.4、PostgreSQL18.7、Node26.13.1、OpenSSL4.1.0；这些是本轮实际版本，未声称第三方最新。

- 两个独立PG数据目录、六业务域库／用户与journal库真实创建；Go／Web构建成功，HTTPS严格验证通过。
- 两账户注册、联系人接受、文本发送／原ID重试对账和接收历史通过，restoreEpoch为十进制字符串。
- 七库custom dump、pg_restore目录、CMS AES256-GCM加密、解密目录验真和SHA256成功；默认stop后本轮服务和两PG退出，原数据与密钥保留。
- 另一次手动同state重开保留deploymentId；对该运行控制器发送SIGINT后，本实例服务与两PG均退出，原有8443联调服务仍运行。该手动检查未自动化为GUI终端关闭测试。
- 最新路径隔离保护变更已通过unit检查；核心服务／备份链路无改动。Linux仅Bash解析、Windows仅PowerShell宿主解析／帮助／平台阻断。

历史该轮未执行真实断电、数据库还原／恢复代次演练、升级回滚、异机恢复、目标容量、二维码、完整管理后台或生产强保护验收。备份目录可解密不等于数据库能恢复。独立journal不能随业务库回滚，部署入口未提供自动restore。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">自托管 NATS 独立专项</span><!-- jobs-toc:heading-end -->

[专用入口](./NATS专项.command/NATS专项.command)只启动本轮随机端口broker，不构建Go／Web、不初始化PG、不接管既有realm。必须显式`--yes`；可用`JOBS_IM_NATS_BIN`指定已安装工具，测试另支持`JOBS_IM_TEST_NODE`指定既有健康Node。token只从私有文件读取，协议测试不把秘密放argv／报告。

```sh
zsh ./NATS专项.command/NATS专项.command --yes
```

本节[NATS限定证据](../../../.项目相关报告/测试/部署/NATS/README.md)记录缺／错token拒绝、JetStream file发布／重启读回、token保留、秘密不进argv／日志、配置漂移／陌生PID拒绝及冷态broker清单；专项自身不执行PG／应用／加密备份。完整链路见上方当前汇总，2026-11-14七库旧记录仍保持原义；本机证据不代表Linux／Windows原生验收或broker灾难恢复。

双集群长路径的限定验证见[双PG长路径报告](../../../.项目相关报告/测试/部署/MacOS/20261116-双PG长路径/README.md)：真实执行两份 MacOS 实现的集群函数，在中文、空格且旧式 socket 路径为189字节的隔离目录中启停双集群，并验证禁用 Unix socket、仅回环 TCP、重启保持身份／密码／测试行及最终端口释放。该专项未执行应用、NATS或加密备份流程，未操作既有实例。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">成对反部署的当前入口</span><!-- jobs-toc:heading-end -->

[终端配色专项](./反部署安全.mjs/README.md#terminal-colors)使用独立伪终端和临时源码树，验证无参双击继承 `NO_COLOR` 时的彩色提示与二维码开关，并对照带参调用、原生入口、显式禁色、取消、各阶段样式和纯文本日志。终端设置见[配色与无色排查](../../../部署/MacOS/README.md#terminal-colors)。

[安全夹具](./反部署安全.mjs/README.md)读取两份正式MacOS源码，验证真实文件系统清理与协议注入反例；[原生集成](./成对原生集成.py/README.md)独立验证真实双PG/NATS、严格TLS、双账户、保留数据库和业务文件的反部署。失败与后续审计单独保留，不改历史SHA，不凭退出0或旧summary追认缺项归档。

[菜单缩放专项](./菜单缩放.py/README.md)只运行真实PTY／fzf和临时假服务，覆盖备用屏尺寸变化、选择／收起／重开及控制器中断，不为菜单验证重启真实部署。
