# <span id="前言">JobsIM 项目官网</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

[toc]

---

## 一、<span id="deployment">构建与访问</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

介绍页说明三个版本的主要能力。每次改动先维护[现行版本需求](../../需求/IM需求明细表.md/IM需求明细表.md#edition-profiles)，在同一任务核对官网版本标题与功能范围，并同步受影响的文案。网页随 JobsIM Web 一起打包，由同一 HTTPS 网关在 `/website/` 发布。Web 客户端使用 `/`，管理端使用 `/admin/`。

官网首页展示项目特色与版本说明。前端 Web 和后端管理入口集中在右上角的「实例入口」下拉菜单。首图 [signal-valley.webp](./signal-valley.webp) 由内置 ImageGen 生成，主题为「晨光山谷中的翡翠玻璃中继」，随官网本地打包。

测试与正式环境均使用 HTTPS。默认浏览器打开前检查实际网址及本机信任。首次调试请从可信终端核对并导入本实例公开 CA，再用终端菜单重新打开。[部署说明](../../部署/README.md#local-browser-trust)

<a id="🔚" href="#前言">返回前言</a>
