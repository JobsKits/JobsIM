# Native conversation system

## 🔥 <span id="前言">前言</span>

> 当前总行数：8（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

This guide covers the native conversation interface on iPhone.

## 一、<span id="color-navigation-and-typography">Color, navigation and typography</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

The implementation follows the explicit brief: warm white (#FAF9F6), ink black (#101512), restrained pine green (#287C66). It is an Operate surface. The first viewport leads with conversations, people and the latest message; compact native bars and generous message spacing keep content primary. The visual world and conversation-first viewport are pinned by the parent task.

UIKit navigation stacks, a three-section tab bar along the bottom or side, system sheets, document/photo pickers and previews follow iOS conventions. The repeated signatures are quiet rounded avatars, clear message bubbles and persistent demo identity. Labels use system Dynamic Type, user size adjustment, semantic foreground colors and one green action tint. Light/dark/system appearance share the same roles.

The common type scale uses system UI fonts with language-appropriate fallback. At standard size, navigation and list titles use 17 pt semibold, chat and form copy use 16 pt regular, subtitles use 14 pt, and dates and metadata use 11–13 pt. Personal identity uses 24 pt semibold. Existing JobsIM text-size choices offset these base values before UIKit applies Dynamic Type. Search uses a common type treatment and matching highlights; incoming bubbles use soft green-gray surfaces with a readable foreground, while pine-green outgoing bubbles retain their contrast.

## 二、<span id="icons-and-verification">Icons and verification</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

The template iconfont catalog was checked and its ten bundled glyphs do not include conversation/contact/settings semantics. The iOS implementation therefore uses Apple's bundled SF Symbols through Jobs APIs; it downloads no remote imagery. The bundled Logo.svg reuses the Jobs-authored Web/Public/Logo.svg from this repository, SHA256 recorded in the test summary. It is the immediate avatar fallback. Authenticated avatars replace it asynchronously only for the current connection/account/epoch; missing metadata, denied access and cell reuse clear the prior photo first. There is no remote placeholder dependency. Source: https://developer.apple.com/sf-symbols/ .

Verify with real Simulator captures, enlarged text and the settings appearance controls; desktop web is independently designed elsewhere.

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
