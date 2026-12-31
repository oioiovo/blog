---
slug: android-framework-roadmap
title: "Framework 学习路径"
summary: "Framework 开发这个说法，通常指的是 Android Framework 开发，也就是 Android 系统层、系统服务、Binde…"
date: 2026-07-20
tags: [Android, Framework, 职业发展]
dir: android/framework
---
Framework 开发这个说法，通常指的是 **Android Framework 开发**，也就是 Android 系统层、系统服务、Binder、AMS/WMS/PMS、SystemUI、HAL/Native、AOSP 定制等方向。

## 一、目标定位

你的目标是达到目前主流公司对 Android Framework 开发岗位的要求，通常需要具备以下能力：

### 1. 基础能力

需要掌握：

- Java / Kotlin 基础
- C / C++ 基础
- Linux 基础
- Android 应用开发基础
- Android 系统启动流程
- AOSP 编译、刷机、调试
- Git / Repo / Shell 使用

### 2. Framework 核心能力

需要深入理解：

- Binder 机制
- Handler / Looper / MessageQueue
- SystemServer
- ActivityManagerService，简称 AMS
- WindowManagerService，简称 WMS
- PackageManagerService，简称 PMS
- PowerManagerService
- Input 系统
- SurfaceFlinger
- SystemUI
- Android 启动流程
- App 启动流程
- 四大组件启动流程
- 权限机制
- SELinux 基础
- Native 层与 HAL 基础

### 3. 工程能力

需要能做：

- 修改系统源码
- 增加系统 API
- 增加系统服务
- 定制开机动画、系统设置、导航栏、状态栏
- 定制权限、安装策略、应用白名单
- 分析 ANR、Crash、卡顿、黑屏、启动慢等问题
- 看懂 logcat、dmesg、tombstone、bugreport
- 做系统稳定性和性能优化

# 二、总体学习周期建议

如果你已有 Android 应用开发基础，建议用 **6 个月** 达到可面试 Framework 开发岗位的程度。

如果你基础较弱，建议用 **8 到 10 个月**。

下面按 **6 个月计划** 来安排。

# 三、阶段一：基础补齐阶段

## 时间：第 1 到第 4 周

目标：补齐 Android Framework 所需的基础能力。

## 第 1 周：Java / Kotlin / Android 基础回顾

### 学习目标

你需要确保自己能熟练理解 Android 应用层代码，因为 Framework 很多流程都是从 App 调用开始的。

### 学习内容

重点掌握：

1. Java 基础
    - 面向对象
    - 接口、抽象类
    - 泛型
    - 反射
    - 注解
    - 异常机制
    - 多线程
    - synchronized
    - volatile
    - 线程池

2. Android 基础
    - Activity 生命周期
    - Service 生命周期
    - BroadcastReceiver
    - ContentProvider
    - Intent
    - Context
    - Application
    - View 绘制流程基础

3. Android 进程模型
    - App 进程
    - system_server 进程
    - zygote 进程
    - native 进程

### 实践任务

- 写一个简单 App，包含 Activity、Service、BroadcastReceiver。
- 使用 adb 查看 App 进程信息：

```bash
adb shell ps -A | grep 包名
adb shell dumpsys activity activities
adb shell dumpsys package 包名
```

### 本周成果

你应该能回答：

- Activity 是如何启动的？
- Context 是什么？
- App 是如何运行在独立进程中的？
- Service 和 Activity 有什么区别？

## 第 2 周：Linux / Shell / Git / Repo

### 学习目标

Framework 开发大量依赖 Linux 环境、源码管理和命令行操作。

### 学习内容

1. Linux 基础命令
    - cd、ls、cp、mv、rm
    - grep、find、sed、awk
    - chmod、chown
    - ps、top、kill
    - df、du
    - tar、zip

2. Shell 脚本基础
    - 变量
    - if 判断
    - for 循环
    - 函数
    - 参数传递

3. Git
    - clone
    - branch
    - checkout
    - commit
    - reset
    - revert
    - rebase
    - cherry-pick
    - diff
    - log

4. Repo
    - repo init
    - repo sync
    - repo status
    - repo forall
    - repo start
    - repo upload

### 实践任务

- 在 Linux 或 WSL 中搭建开发环境。
- 熟练使用 Git 提交和回退代码。
- 写一个 Shell 脚本，自动拉取代码、编译、输出日志。

### 本周成果

你应该能做到：

- 独立操作 Linux 开发环境。
- 使用 Git 管理源码。
- 看懂 Android 源码工程结构。

## 第 3 周：C / C++ / JNI 基础

### 学习目标

Android Framework 不只包括 Java 层，也涉及 Native 层，例如 Binder 驱动、SurfaceFlinger、HAL、Input 系统等。

### 学习内容

1. C 基础
    - 指针
    - 结构体
    - 内存管理
    - 函数指针
    - 头文件
    - Makefile 基础

2. C++ 基础
    - class
    - 继承
    - 多态
    - 智能指针
    - namespace
    - 模板基础

3. JNI
    - Java 调用 Native
    - Native 调用 Java
    - jni.h 基础
    - JNI 注册方式
    - 动态注册
    - 静态注册

### 实践任务

- 写一个 JNI Demo。
- Java 层调用 Native 方法返回字符串。
- Native 层调用 Java 方法。
- 编译 so 库并在 App 中使用。

### 本周成果

你应该能看懂：

- Android 源码中的 JNI 桥接代码。
- Java 层和 Native 层如何通信。

## 第 4 周：Android 编译环境与 AOSP 入门

### 学习目标

真正开始接触 Android 系统源码。

### 学习内容

1. AOSP 目录结构

重点目录：

```latex
frameworks/base
frameworks/native
system/core
packages/apps
packages/services
vendor
hardware
device
build
art
bionic
external
```

2. Android 编译系统
    - Android.bp
    - Android.mk
    - Soong
    - lunch
    - make
    - m
    - mm
    - mmm

3. 常用编译命令

```bash
source build/envsetup.sh
lunch
make -j8
m framework
mmm frameworks/base/services
```

4. 刷机和运行
    - emulator
    - fastboot
    - adb
    - system.img
    - boot.img
    - vendor.img

### 实践任务

- 下载一份 AOSP 或厂商源码。
- 成功编译一次系统。
- 修改系统默认字符串，例如 Settings 中某个文字。
- 编译并验证修改生效。

### 本周成果

你应该做到：

- 能编译系统。
- 能定位源码目录。
- 能修改系统应用或 Framework 代码。

# 四、阶段二：Framework 核心机制阶段

## 时间：第 5 到第 12 周

目标：掌握 Framework 的核心运行机制。

## 第 5 周：Android 系统启动流程

### 学习目标

理解从按下电源键到桌面显示出来，中间发生了什么。

### 学习内容

启动流程：

```latex
Bootloader
  ↓
Kernel
  ↓
init 进程
  ↓
Zygote
  ↓
SystemServer
  ↓
System Services
  ↓
Launcher
```

重点源码：

```latex
system/core/init
frameworks/base/cmds/app_process
frameworks/base/core/java/com/android/internal/os/ZygoteInit.java
frameworks/base/services/java/com/android/server/SystemServer.java
```

### 必须理解

- init.rc 做了什么？
- Zygote 是什么？
- system_server 是如何启动的？
- SystemServer 中启动了哪些服务？
- Launcher 是如何启动的？

### 实践任务

- 在 SystemServer 中添加日志。
- 编译并观察启动日志。
- 使用 logcat 跟踪系统启动流程。

### 本周成果

你应该能画出 Android 系统启动流程图。

## 第 6 周：Handler / Looper / MessageQueue

### 学习目标

掌握 Android 消息机制，这是 Framework 中最基础、最常见的机制。

### 学习内容

源码路径：

```latex
frameworks/base/core/java/android/os/Handler.java
frameworks/base/core/java/android/os/Looper.java
frameworks/base/core/java/android/os/MessageQueue.java
frameworks/base/core/jni/android_os_MessageQueue.cpp
```

重点理解：

- Looper.prepare()
- Looper.loop()
- Handler.sendMessage()
- MessageQueue.next()
- nativePollOnce()
- epoll 机制基础
- 同步屏障
- IdleHandler

### 实践任务

- 手写一个简化版 Handler。
- 分析主线程 Looper 是如何创建的。
- 观察 Choreographer 与同步屏障。

### 本周成果

你应该能回答：

- Handler 为什么不会导致主线程一直空转？
- MessageQueue 为空时线程在做什么？
- 同步屏障有什么作用？

## 第 7 到第 8 周：Binder 机制

### 学习目标

Binder 是 Android Framework 的核心，必须重点学习。

### 学习内容

分为四层理解：

1. Java Binder
2. Native Binder
3. Binder 驱动
4. AIDL

重点源码：

```latex
frameworks/base/core/java/android/os/Binder.java
frameworks/base/core/java/android/os/IBinder.java
frameworks/base/core/java/android/os/Parcel.java
frameworks/native/libs/binder
frameworks/native/cmds/servicemanager
drivers/android/binder.c 或 common/drivers/android/binder.c
```

重点概念：

- IPC
- Binder Client
- Binder Server
- ServiceManager
- BpBinder
- BBinder
- BinderProxy
- Parcel
- transact
- onTransact
- handle
- death recipient
- one-way 调用
- Binder 线程池

### 实践任务

1. 写一个 AIDL Demo。
2. 分析 App 调用系统服务的流程。
3. 添加一个自定义系统服务。
4. 用 ServiceManager 注册服务。
5. 通过 App 调用该服务。

### 本阶段重点项目

实现一个自定义系统服务，例如：

```latex
MyDeviceManagerService
```

功能可以包括：

- 获取设备序列号
- 设置某个系统属性
- 返回系统运行状态
- 控制某个模拟开关

### 本周成果

你应该能清楚讲出：

```latex
App 调用 ActivityManagerService 的 Binder 通信流程
```

## 第 9 周：AMS，ActivityManagerService

### 学习目标

理解 App、Activity、Service、Broadcast 的管理机制。

### 学习内容

重点源码：

```latex
frameworks/base/services/core/java/com/android/server/am
frameworks/base/core/java/android/app/ActivityThread.java
frameworks/base/core/java/android/app/Instrumentation.java
frameworks/base/core/java/android/app/Activity.java
```

重点理解：

- Activity 启动流程
- startActivity 流程
- ActivityStack / Task
- ProcessRecord
- ActivityRecord
- ServiceRecord
- BroadcastRecord
- App 进程创建
- Zygote fork
- ActivityThread.main()
- Application 创建
- attachApplication
- ANR 机制

### 实践任务

- 跟踪 startActivity 完整流程。
- 添加关键日志。
- 故意制造 ANR 并分析。
- 使用 dumpsys activity 查看栈信息。

### 本周成果

你应该能回答：

- 一个 App 进程是如何被创建的？
- ActivityThread 是什么？
- AMS 在 Activity 启动中负责什么？
- ANR 是如何触发的？

## 第 10 周：WMS，WindowManagerService

### 学习目标

理解窗口管理和显示流程。

### 学习内容

重点源码：

```latex
frameworks/base/services/core/java/com/android/server/wm
frameworks/base/core/java/android/view
frameworks/base/core/java/android/view/ViewRootImpl.java
```

重点理解：

- Window
- DecorView
- ViewRootImpl
- WindowManager
- WindowManagerService
- Surface
- SurfaceControl
- Token
- 窗口层级
- 输入焦点
- addView 流程
- relayout 流程

### 实践任务

- 分析 Dialog 添加窗口流程。
- 分析 Activity 窗口创建流程。
- 使用 dumpsys window 查看窗口信息。
- 修改窗口策略，例如限制某类窗口显示。

### 本周成果

你应该能讲清楚：

```latex
Activity 的 View 是如何显示到屏幕上的？
```

## 第 11 周：PMS，PackageManagerService

### 学习目标

理解应用安装、扫描、权限、签名等机制。

### 学习内容

重点源码：

```latex
frameworks/base/services/core/java/com/android/server/pm
frameworks/base/core/java/android/content/pm
```

重点理解：

- APK 扫描
- AndroidManifest 解析
- 应用安装流程
- 应用卸载流程
- 权限授予
- 签名校验
- 系统应用与普通应用
- priv-app 权限
- sharedUserId
- dexopt
- installd

### 实践任务

- 跟踪 APK 安装流程。
- 修改系统默认权限策略。
- 增加一个系统白名单机制。
- 禁止某个包名安装。

### 本周成果

你应该能回答：

- APK 安装时 PMS 做了什么？
- 系统应用和普通应用有什么区别？
- priv-app 权限是如何控制的？

## 第 12 周：Input 系统和事件分发

### 学习目标

理解触摸事件、按键事件从底层到 App 的完整链路。

### 学习内容

重点源码：

```latex
frameworks/native/services/inputflinger
frameworks/base/services/core/java/com/android/server/input
frameworks/base/core/java/android/view
```

重点流程：

```latex
硬件中断
  ↓
Kernel input driver
  ↓
EventHub
  ↓
InputReader
  ↓
InputDispatcher
  ↓
ViewRootImpl
  ↓
DecorView
  ↓
Activity
  ↓
ViewGroup / View
```

重点理解：

- InputReader
- InputDispatcher
- InputChannel
- InputMonitor
- View 事件分发
- dispatchTouchEvent
- onInterceptTouchEvent
- onTouchEvent

### 实践任务

- 使用 getevent 查看输入事件。
- 修改某个按键行为。
- 屏蔽某类触摸事件。
- 跟踪一次点击事件完整流程。

### 本周成果

你应该能讲清楚：

```latex
一次手指点击是如何传递到 Button 的 onClick 的？
```

# 五、阶段三：系统服务与系统定制阶段

## 时间：第 13 到第 18 周

目标：具备实际 Framework 开发和系统定制能力。

## 第 13 周：自定义系统服务

### 学习目标

掌握系统服务开发，这是 Framework 岗位常见需求。

### 学习内容

需要掌握：

- AIDL 定义
- Manager 类封装
- Service 实现
- SystemServer 注册
- Context 获取服务
- 权限控制
- SELinux 配置基础

### 实践项目

实现一个完整系统服务：

```latex
DevicePolicyExtService
```

功能示例：

- 设置设备模式
- 获取设备状态
- 限制某些 App 运行
- 控制系统属性
- 提供给系统 App 调用

### 输出成果

你需要形成：

- 服务端代码
- AIDL 文件
- Manager API
- SystemServer 注册代码
- 测试 App
- 调试文档

## 第 14 周：SystemUI 定制

### 学习目标

掌握状态栏、导航栏、通知栏、快捷设置等定制。

### 学习内容

重点源码：

```latex
frameworks/base/packages/SystemUI
```

重点模块：

- StatusBar
- NavigationBar
- QSPanel
- NotificationPanel
- Keyguard
- Recent Apps
- Volume Dialog

### 实践任务

- 修改状态栏图标。
- 修改下拉快捷开关。
- 增加一个 QS Tile。
- 修改导航栏按钮。
- 定制锁屏显示内容。

### 本周成果

你应该能完成常见系统 UI 定制需求。

## 第 15 周：Settings 定制

### 学习目标

掌握系统设置应用的开发和修改。

### 学习内容

重点源码：

```latex
packages/apps/Settings
```

重点内容：

- PreferenceFragment
- Settings Provider
- 系统属性
- 数据库存储
- 开发者选项
- 网络设置
- 显示设置
- 应用设置

### 实践任务

- 在 Settings 中增加一个一级菜单。
- 增加一个开关项。
- 开关控制系统属性。
- 开关调用自定义系统服务。

### 本周成果

完成：

```latex
设置页新增一个功能入口，并能控制 Framework 层行为
```

## 第 16 周：权限机制和 SELinux

### 学习目标

Framework 开发一定会遇到权限和 SELinux 问题。

### 学习内容

1. Android 权限
    - 普通权限
    - 危险权限
    - 签名权限
    - privileged 权限
    - AppOps

2. SELinux
    - enforcing
    - permissive
    - domain
    - type
    - allow 规则
    - avc denied 分析

重点命令：

```bash
adb shell getenforce
adb shell setenforce 0
adb logcat | grep avc
adb shell dmesg | grep denied
```

### 实践任务

- 给系统 App 增加 privileged 权限。
- 分析一次 avc denied。
- 编写 SELinux allow 规则。
- 解决自定义服务访问权限问题。

### 本周成果

你应该能独立解决常见权限问题。

## 第 17 周：SurfaceFlinger 与显示系统入门

### 学习目标

理解 Android 图形显示链路。

### 学习内容

重点源码：

```latex
frameworks/native/services/surfaceflinger
frameworks/native/libs/gui
frameworks/base/core/java/android/view/Surface.java
frameworks/base/core/java/android/view/SurfaceControl.java
```

重点理解：

- Surface
- BufferQueue
- SurfaceFlinger
- Layer
- HWC
- VSYNC
- Choreographer
- Triple Buffer
- 合成流程

### 实践任务

- 使用 dumpsys SurfaceFlinger。
- 分析 App 界面如何提交 Buffer。
- 观察 Layer 信息。
- 分析卡顿日志。

### 本周成果

能从 Framework 角度理解显示异常、黑屏、闪屏、卡顿问题。

## 第 18 周：PowerManager 与系统电源管理

### 学习目标

理解亮灭屏、休眠、唤醒、WakeLock。

### 学习内容

重点源码：

```latex
frameworks/base/services/core/java/com/android/server/power
frameworks/base/core/java/android/os/PowerManager.java
```

重点理解：

- PowerManagerService
- WakeLock
- 亮屏流程
- 灭屏流程
- Doze
- 休眠
- 电源键处理
- DisplayPowerController

### 实践任务

- 跟踪电源键亮灭屏流程。
- 修改默认休眠时间。
- 分析 WakeLock。
- 实现一个系统级禁止休眠开关。

### 本周成果

具备基本电源管理定制能力。

# 六、阶段四：问题分析与工程实战阶段

## 时间：第 19 到第 24 周

目标：达到可面试、可上手项目的水平。

## 第 19 周：Log 分析能力

### 学习目标

Framework 开发非常依赖日志分析。

### 必须掌握的日志

```bash
adb logcat
adb shell dmesg
adb shell dumpsys
adb shell bugreport
adb shell dumpsys activity
adb shell dumpsys window
adb shell dumpsys package
adb shell dumpsys power
adb shell dumpsys SurfaceFlinger
adb shell dumpsys input
```

### 重点分析场景

- App Crash
- Native Crash
- ANR
- Watchdog
- SystemServer 重启
- 开机卡住
- 黑屏
- 触摸无响应
- 安装失败
- 权限失败
- Binder 调用失败

### 实践任务

- 制造 Java Crash 并分析。
- 制造 ANR 并分析。
- 制造 Native Crash 并分析 tombstone。
- 分析一次 bugreport。

## 第 20 周：ANR / Crash / Tombstone

### 学习目标

掌握稳定性问题定位能力。

### 学习内容

1. ANR
    - Input ANR
    - Service ANR
    - Broadcast ANR
    - ContentProvider ANR
    - traces.txt
    - CPU 使用率
    - 主线程阻塞

2. Java Crash
    - RuntimeException
    - NullPointerException
    - SecurityException
    - ClassNotFoundException

3. Native Crash
    - tombstone
    - signal 11
    - signal 6
    - backtrace
    - addr2line

### 实践任务

- 编写 Demo 触发各种 ANR。
- 分析 traces。
- 编写 Native Crash Demo。
- 使用 addr2line 定位源码行。

## 第 21 周：性能优化

### 学习目标

具备基本性能问题分析能力。

### 学习内容

重点工具：

- systrace
- perfetto
- simpleperf
- top
- dumpsys meminfo
- dumpsys gfxinfo
- binder_calls_stats

重点问题：

- 启动慢
- 掉帧
- 卡顿
- 内存泄漏
- CPU 占用高
- Binder 调用耗时
- I/O 阻塞

### 实践任务

- 用 Perfetto 抓一次 App 启动 trace。
- 分析主线程耗时。
- 分析一次滑动卡顿。
- 使用 dumpsys gfxinfo 查看帧耗时。

## 第 22 到第 23 周：综合项目实战

### 推荐项目一：企业设备管控系统

实现内容：

1. 新增系统服务 DeviceControlService。
2. Settings 中新增设备管控页面。
3. SystemUI 中新增快捷开关。
4. 实现以下能力：
    - 禁止安装指定 App
    - 禁止卸载指定 App
    - 禁止状态栏下拉
    - 禁止导航栏返回键
    - 设置开机默认启动 App
    - 控制屏幕常亮

这个项目非常适合面试展示，因为它覆盖：

- Binder
- SystemServer
- PMS
- WMS
- SystemUI
- Settings
- PowerManager
- 权限控制

### 推荐项目二：定制 Android 启动流程

实现内容：

1. 修改开机动画。
2. 添加系统启动日志。
3. 修改 Launcher 启动策略。
4. 开机自动拉起指定系统 App。
5. 监听 BOOT_COMPLETED。
6. 分析开机耗时。

覆盖能力：

- init
- Zygote
- SystemServer
- AMS
- Launcher
- 系统广播
- 性能分析

### 推荐项目三：应用安装管控系统

实现内容：

1. 在 PMS 中增加安装白名单。
2. Settings 中增加白名单配置页面。
3. 增加系统 API 查询白名单。
4. 安装非白名单应用时返回错误。
5. 增加日志和提示。

覆盖能力：

- PMS
- PackageInstaller
- 权限
- Settings
- Binder
- 系统 API

## 第 24 周：面试准备与简历包装

### 学习目标

将学习成果转化为求职竞争力。

### 简历项目描述示例

可以这样写：

负责 Android Framework 层系统服务开发与系统定制，基于 AOSP 实现 DeviceControlService，完成 SystemServer 服务注册、AIDL 接口定义、Manager API 封装，并在 Settings 和 SystemUI 中接入控制入口。实现应用安装管控、状态栏控制、导航栏限制、屏幕常亮策略等功能。熟悉 Binder 通信、AMS、PMS、WMS、PowerManagerService 等核心模块，具备 ANR、Crash、Tombstone、Bugreport 分析能力。

# 七、每周学习节奏建议

如果你是在职学习，建议每周投入：

- 工作日每天 1.5 到 2 小时
- 周末每天 4 到 6 小时
- 每周总计 15 到 20 小时

推荐节奏：

| 时间 | 内容 |
| --- | --- |
| 周一 | 看源码和文档 |
| 周二 | 梳理调用流程 |
| 周三 | 添加日志验证 |
| 周四 | 写 Demo 或修改源码 |
| 周五 | 总结笔记 |
| 周六 | 做实战项目 |
| 周日 | 复盘、画流程图、准备面试题 |

# 八、重点源码阅读路线

建议不要一上来乱看源码，按照下面路线：

## 第一条路线：系统启动

```latex
init
ZygoteInit
SystemServer
ActivityManagerService
Launcher
```

## 第二条路线：App 启动

```latex
Activity.startActivity
Instrumentation.execStartActivity
ActivityTaskManagerService
ActivityManagerService
ZygoteProcess
ActivityThread.main
ActivityThread.handleLaunchActivity
Activity.onCreate
```

## 第三条路线：Binder

```latex
ServiceManager
Binder
BinderProxy
Parcel
transact
onTransact
Native Binder
Binder Driver
```

## 第四条路线：窗口显示

```latex
Activity.setContentView
Window
DecorView
ViewRootImpl
WindowManagerGlobal
WindowManagerService
Surface
SurfaceFlinger
```

## 第五条路线：应用安装

```latex
PackageInstaller
PackageManagerService
PackageParser
InstallPackageHelper
installd
dexopt
```

# 九、推荐学习资料

## 官方资料

1. Android 官方文档 
[https://source.android.com/](https://source.android.com/)
2. AOSP 源码 
[https://android.googlesource.com/](https://android.googlesource.com/)
3. Android Codelab 
[https://developer.android.com/codelabs](https://developer.android.com/codelabs)

## 推荐书籍

1. 《Android 进阶解密》
2. 《深入理解 Android 内核设计思想》
3. 《Android 系统源代码情景分析》
4. 《Android Framework 开发揭秘》
5. 《深入理解 Android：卷一、卷二、卷三》

## 推荐重点搜索关键词

你可以按这些关键词学习：

```latex
Android Framework Binder 机制
Android SystemServer 启动流程
Android AMS Activity 启动流程
Android WMS 窗口机制
Android PMS 安装流程
Android SystemUI 定制
Android SELinux avc denied
Android ANR 分析
Android tombstone 分析
Android SurfaceFlinger 原理
```

# 十、面试重点清单

如果你要准备 Framework 岗位，下面这些问题一定要会。

## Binder 高频面试题

1. Binder 相比 Socket 有什么优势？
2. Binder 一次拷贝是怎么回事？
3. ServiceManager 的作用是什么？
4. Binder 死亡通知是什么？
5. AIDL 生成的 Stub 和 Proxy 分别是什么？
6. Binder 线程池是怎么工作的？
7. system_server 中的服务如何被 App 调用？

## AMS 高频面试题

1. startActivity 完整流程？
2. App 进程是如何创建的？
3. Zygote 为什么要预加载类和资源？
4. ActivityThread 是线程吗？
5. Application 是什么时候创建的？
6. ANR 是如何产生的？
7. Broadcast ANR 和 Input ANR 有什么区别？

## WMS 高频面试题

1. Window、DecorView、ViewRootImpl 的关系？
2. Activity 的窗口何时添加？
3. WMS 如何管理窗口层级？
4. Token 是什么？
5. Dialog 为什么需要依附 Activity？
6. 悬浮窗权限是如何控制的？

## PMS 高频面试题

1. APK 安装流程？
2. 系统应用和普通应用区别？
3. priv-app 权限机制？
4. AndroidManifest 是如何解析的？
5. 签名校验在哪里完成？
6. 如何禁止某个应用安装？

## Handler 高频面试题

1. Handler 机制原理？
2. Looper.loop 为什么不会导致 CPU 空转？
3. MessageQueue 没消息时在做什么？
4. Handler 内存泄漏原因？
5. 同步屏障是什么？
6. Choreographer 和 Handler 的关系？

## 稳定性分析题

1. 如何分析 ANR？
2. 如何分析 Native Crash？
3. tombstone 中重点看什么？
4. system_server 重启怎么排查？
5. 开机卡住怎么定位？
6. 黑屏问题怎么分析？
7. 触摸无响应怎么分析？

# 十一、最终能力验收标准

学完之后，你最好达到以下标准：

## 初级 Framework 开发

你应该能做到：

- 编译 AOSP
- 修改 Settings / SystemUI
- 看懂部分 Framework 流程
- 分析简单 log
- 修改系统默认配置

## 中级 Framework 开发

你应该能做到：

- 独立添加系统服务
- 熟悉 Binder
- 理解 AMS / PMS / WMS 基本流程
- 能定位 ANR / Crash
- 能完成系统定制需求
- 能分析权限和 SELinux 问题

## 较强竞争力水平

你应该能做到：

- 深入理解系统启动、App 启动、窗口显示、应用安装流程
- 能分析复杂稳定性问题
- 能做性能优化
- 能跨 Java / Native / Kernel 简单追踪问题
- 能独立负责一个系统定制模块

# 十二、建议你优先做的三个作品

为了职业发展，我建议你最终沉淀这三个项目：

## 项目 1：自定义系统服务

关键词：

```latex
Binder、AIDL、SystemServer、Manager、权限控制
```

这是 Framework 岗位最能体现能力的项目。

## 项目 2：系统管控功能

关键词：

```latex
PMS、WMS、AMS、Settings、SystemUI
```

例如：

- 禁止安装黑名单 App
- 禁止状态栏下拉
- 限制指定 App 启动
- 开机自启动指定应用

## 项目 3：ANR / Crash 分析案例集

关键词：

```latex
logcat、bugreport、traces、tombstone、perfetto
```

准备 3 到 5 个真实或模拟案例，面试非常加分。

# 十三、你可以按这个顺序开始

如果你今天就开始，我建议第一步这样做：

1. 确认电脑环境
    - Ubuntu 20.04 / 22.04
    - 至少 16GB 内存，建议 32GB
    - 磁盘至少 300GB，建议 500GB 以上

2. 下载或准备 AOSP / 设备厂商源码。
3. 学会编译和刷机。
4. 从 `SystemServer.java` 开始阅读。
5. 第一周先不要追求理解所有细节，先跑通环境。

# 十四、最推荐的学习路线总结

简单总结就是：

```latex
Android 应用基础
  ↓
Linux / Git / Shell / C++
  ↓
AOSP 编译
  ↓
系统启动流程
  ↓
Handler
  ↓
Binder
  ↓
AMS / WMS / PMS
  ↓
SystemUI / Settings 定制
  ↓
SELinux / 权限
  ↓
SurfaceFlinger / Input / Power
  ↓
ANR / Crash / 性能分析
  ↓
综合项目 + 面试准备
```

如果你愿意，我还可以继续帮你做一份更落地的版本，比如：

1. **按 24 周拆成每日任务清单**
2. **Framework 面试题和答案合集**
3. **Android Framework 源码阅读路线图**
4. **自定义系统服务完整实战方案**
5. **根据你的当前基础，定制个人学习计划**
