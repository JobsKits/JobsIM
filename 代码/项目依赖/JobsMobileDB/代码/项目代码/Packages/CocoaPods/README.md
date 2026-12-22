# <span id="前言">JobsMobileDB · [**CocoaPods**](https://cocoapods.org/) 演示包</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

## 🔥 前言

> 当前总行数：14（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本目录提供苹果端的 JobsMobileDB 本地组件。

## 一、<span id="本地组件声明">本地组件声明</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

把本目录放在宿主的 `JobsByPods/JobsMobileDB@Pods` 下。在目标的 `Podfile` 内加入以下声明并执行 `pod install`。从工作空间打开应用。需要测试时在声明中追加 `, :testspecs => ['Stability']`。

```ruby
pod 'JobsMobileDB', :path => './JobsByPods/JobsMobileDB@Pods'
```

## 二、<span id="接口调用与行为">接口调用与行为</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在 [**Objective-C**](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html) 的工作队列传入宿主创建的私有目录。账号固定为 A 或 B，仅用于明文回归。示例操作见[测试](./Tests/JobsMobileDBStabilityTests/JobsMobileDBStabilityTests.m)。

```objective-c
#import <JobsMobileDB/JobsMobileDB.h>

NSDictionary *result = JMDBDemoExecute(@{
    @"dir": directory.path,
    @"account": @"A",
    @"action": @"status",
    @"page": @0
});
```

[桥接](./Core/JMDBDemoBridge/JMDBDemoBridge.m)封装固定演示动作。自定义表和事务使用[原生通用包](../Apple/README.md)。一个应用只链接一套核心。新靶场使用此[模块声明](./JobsMobileDB.podspec)，旧靶场直接在应用目标编译桥接并链接同一核心。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
