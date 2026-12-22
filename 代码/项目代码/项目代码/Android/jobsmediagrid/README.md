# JobsMediaGrid

## 🔥 <span id="前言">前言</span>

> 当前总行数：4（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

原生 Android 三列媒体网格。通过 `bind` 提供稳定 ID、媒体数据、编辑状态和回调。编辑模式最多九项，添加格留在末尾。长按已有资源触发系统反馈和拖动，拖入底部红区删除，剩余格子补位。只读模式点按或长按从当前项进入全屏阅览。

## 一、<span id="本地媒体读取">本地媒体读取</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

本地媒体直接使用 `Uri`。受权远程媒体由宿主在 `PreviewResolver` 中按需取回，切页或退出调用返回的取消回调。相机、相册、账号授权和文件生命周期由宿主负责。Android 9 起使用系统 ImageDecoder 展示动图，较早版本提供静态预览。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
