# <span id="前言">JobsIM 聊天库隔离重放</span>

## 🔥 前言

> 当前总行数：12（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<img src="../../../../项目代码/大前端代码/PC／Web端代码/Web/Public/Logo.svg" width="72" height="72" alt="JobsIM">

[Replay.py](./Replay.py) 只生成测试消息，复用工程中现行表、排序键及 [**Room**](https://developer.android.com/training/data-storage/room) 9 号结构。它从源码位置寻找三端输入，检查关键语句，避免悄悄用旧查询代表新实现。现有聊天库、测试账号和服务均不参与。

## 一、<span id="运行与参数">运行与参数</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**直接运行**　在本目录使用 [**Python**](https://www.python.org/) 3.10 以上，标准库需支持 [**SQLite**](https://www.sqlite.org/) 的 WAL、FULL、表达式索引与两项 fullfsync 设置。不会安装依赖。省略 `--run` 仅显示帮助。进入自动化模式后在系统临时目录创建一次性文件库，逐样本回收，标准错误显示用途，标准输出给出 JSON。

```shell
out="$(mktemp -d)"
python3 ./Replay.py --run --rows 10000 --rounds 6 > "$out/10000.json"
python3 ./Replay.py --run --rows 100000 --rounds 6 > "$out/100000.json"
```

- `--rows` 支持 10000、100000、1000000，默认 10000。百万档全量解码消耗较多内存，先测小档。`--rounds` 取 1～100，默认 3。每轮每个模型跑三组，轮换组序。
- `--fixture iOS` 或 `--fixture Android` 改为只生成私有临时 `seed.db` 并输出路径。下游[原生探针](../README.md)按 1 万档断言，请沿用默认行数。该模式保留样例供复制，不输出成绩。
- 报告保留各轮耗时、执行计划、聚合分位、错误和超时分母。主机截止标记为读就绪或写成功超过 5000 ms，保留慢样本。数据库锁等待另限 5 秒。异常、数据不符或超时返回非零，先查 `cases.*.errors`、`late` 和输入摘要。可用 Ctrl+C 取消，部分输出不能作为成功证据。
- 测量方法、参考序列与未验证范围见[基线报告](../../../../.项目相关报告/跨端移动数据库/基线/README.md)。主机时间含解释器与主机文件系统开销，不可用于手机排名。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
