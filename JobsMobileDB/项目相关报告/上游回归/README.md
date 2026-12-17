# <span id="前言">JobsMobileDB 上游问题回归</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

2026-12-15 在 [**MacOS**](https://www.apple.com/macos/) 27.2.1 arm64 上测试 0.1.0-dev，使用 [**SQLite** 3.53.0](https://www.sqlite.org/releaselog/3_53_0.html) 和系统 [**SQLite**](https://www.sqlite.org/) 的独立符号。五组隔离断言连续通过五轮，另在地址和未定义行为检查下通过一轮。[测试源码](../../Tests/Upstream.cpp) 通过库的公共接口操作业务数据，只有构造异常时才接触内嵌引擎。没有链接 [**WCDB**](https://github.com/Tencent/wcdb)，这些结果不能判定原帖中的故障已经修复。

| 线索与原帖环境 | 隔离输入及通过条件 | [实测输出](./sanitizer.txt) 与仍待验证的边界 |
| --- | --- | --- |
| DB-01 [#1564](https://github.com/Tencent/wcdb/issues/1564) · 2.1.11，[**iOS**](https://developer.apple.com/ios/) | 同一内嵌引擎的额外连接执行 [**FTS5**](https://www.sqlite.org/fts5.html) 一致性检查并保持写事务。前台保存必须在 5 秒内返回忙，旧页、待发、进度和回执不变。解锁后用原 ID 只写一份。 | 285 ms 返回忙。解锁后从 1 份变 2 份。保持读快照时检查点写回 0/5 帧，释放后写回 5/5。仅模拟写锁竞争，大库持续维护和系统抢占另测。 |
| DB-02 [#1563](https://github.com/Tencent/wcdb/issues/1563) · [**Tencent/sqlcipher**](https://github.com/Tencent/sqlcipher) 1.4.7，运行时报告 4.1.0 | 测试进程临时注册文件系统适配器，单次 [**WAL**](https://www.sqlite.org/wal.html) 写返回 `SQLITE_FULL`。提交结果未知时必须停止报成功，关闭后查原 ID。 | 返回 `unknown` 和底层码 13。重开只有第一笔，第二笔同 ID 重试两次只新增一份。没有写满物理磁盘，也未注入加密页异常。 |
| DB-03 [#1562](https://github.com/Tencent/wcdb/issues/1562) · 2.1.16，[**Xcode**](https://developer.apple.com/xcode) 27，多组件同进程 | 系统引擎持有未提交写入时，让内嵌引擎在另一文件写入同名表。检查入口地址、两份读回与实际源码标识。 | 两库独立，来源分别为系统 `8fa8248…aapl` 和内嵌 `4525003…f20b`。没有复现原帖的工具诊断及具体组件组合。 |
| DB-04 [#1557](https://github.com/Tencent/wcdb/issues/1557) · 2.1.14，[**Android**](https://developer.android.com/)，加密库 | 建立触发器、视图及一条 [**FTS5**](https://www.sqlite.org/fts5.html) 文档，备份后在源库继续写，拒绝覆盖备份。独立重开快照，校验正文、原单、进度、回执、触发器和 [**FTS5**](https://www.sqlite.org/fts5.html) 索引。 | 快照仍有两条，原库三条。快照重投第二笔不重复，追加第三笔后有三条审计记录。全文检索命中一条，完整性检查成功。FTS 夹具由测试直接建立，未开放虚表迁移。 |
| DB-05 [#1545](https://github.com/Tencent/wcdb/issues/1545) · 2.1.15，明文迁加密 | 对已有明文库要求加密，对新库提供密钥引用。两次都须在碰文件前拒绝。 | 均返回 `encryption_unavailable`。明文主文件逐字节不变，原单和回执可读，未创建目标文件和占用标记。未实现 [**SQLCipher**](https://www.zetetic.net/sqlcipher/sqlcipher-api/) 的密钥及格式迁移。 |

**复现**　在本目录使用 [**CMake**](https://cmake.org/) 3.21 以上和 [**Apple Clang**](https://developer.apple.com/xcode/cpp/)。默认配置按[依赖清单](../../Dependencies.cmake)下载并校验锁定源码。离线时在配置命令末尾加 `-DJMDB_DEPS_DIR="$JMDB_DEPS_DIR"`，指向已备好的依赖目录。测试仅在临时目录写合成数据，正常退出自动清理，遇到断言失败保留现场并返回非零。

```shell
out="$(mktemp -d)"
flags="-fsanitize=address,undefined -fno-omit-frame-pointer"
cmake -S ../.. -B "$out" -DJMDB_TESTS=ON -DCMAKE_BUILD_TYPE=Debug \
  -DCMAKE_C_FLAGS="$flags" -DCMAKE_CXX_FLAGS="$flags"
cmake --build "$out" --target Upstream --parallel 3
UBSAN_OPTIONS=halt_on_error=1 "$out/Upstream"
ctest --test-dir "$out" -R '^Upstream$' --repeat until-fail:5 --output-on-failure
```

[返回库说明](../../README.md) · <a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
