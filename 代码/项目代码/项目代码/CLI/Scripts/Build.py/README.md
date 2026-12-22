# CLI 原生凭据随包构建

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、依赖来源与构建命令](#%E4%BE%9D%E8%B5%96%E6%9D%A5%E6%BA%90%E4%B8%8E%E6%9E%84%E5%BB%BA%E5%91%BD%E4%BB%A4)
- [二、构建收据与签名](#%E6%9E%84%E5%BB%BA%E6%94%B6%E6%8D%AE%E4%B8%8E%E7%AD%BE%E5%90%8D)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：12（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从脚本实际位置定位CLI，Go主程序固定`CGO_ENABLED=0`及锁定依赖。显式`--output`保存产物，不初始化数据库、不启动服务、不修改系统信任。macOS另用系统Swift编译[自有助手](../../原生助手/Keychain/README.md)，签名后生成单项SHA256SUMS；Win／Linux只构建当前平台接口，跨平台编译不等于目标系统凭据验证。

## 一、<span id="依赖来源与构建命令">依赖来源与构建命令</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

构建沿用已指定的 `GOPROXY`。默认配置下，仅中国大陆出口会探测 `goproxy.cn`，选中时可回退到 [**Go 官方代理**](https://proxy.golang.org/) 和模块上游。境外或地区未知时仅使用官方代理和上游。

```text
JOBS_IM_FRONTEND_BUILD_RECEIPT="/部署终端打印的路径/frontend-build.json" \
python3 Build.py --go <已核验Go> --output <外置发行目录> --sign-identity <已有授权身份> --application-id <实际获权应用标识>
```

## 二、<span id="构建收据与签名">构建收据与签名</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

前端正常打包读取已通过健康检查的公开 `frontend-build.json`。收据包含 `debug` 或 `online`、带显式端口的 HTTPS origin 及部署 UUID。Debug 可通过 `JOBS_IM_FRONTEND_PUBLIC_CA_FILE` 提供一张公开 PEM CA。CLI 使用收据地址时先验证 TLS，再对照 bootstrap 的部署 UUID。独立开发可设 `JOBS_IM_ALLOW_UNCONFIGURED_BUILD=1` 生成无默认地址的产物，使用 `--server` 启动。

本机独立诊断可明确用`--local-adhoc --application-id <独立诊断标识>`替代发行签名。它不伪造TeamID，不代表正式发行或Keychain运行通过；是否可使用DP Keychain仍以实际读写结果为准，拒绝时不降级classic。命令不接收AT、RT、密码或OTP。

`BuildReceipt.json` 记录架构、签名性质、资产摘要及可选的公开构建收据。脚本使用已有工具链，缺 Go、Swift 或签名授权时直接失败。数据与凭据运行验证由 [CLI 外置测试](../../../../../../测试/CLI/README.md)分别执行。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
