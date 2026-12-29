---
slug: android-service
title: "Service"
summary: "适配 API 34 ~ API 36，内容均参考 Android 官方文档，附带原文链接 语言：Kotlin；场景兼容 Compose 单 …"
date: 2026-07-20
tags: [Android, 四大组件]
dir: android/framework
---
# Android Service 官方学习笔记

适配 API 34 ~ API 36，内容均参考 Android 官方文档，附带原文链接  
语言：Kotlin；场景兼容 Compose 单 Activity 架构

## 目录

1. [基础概念](#1-基础概念)
2. [Service 两大类型](#2-service-两大类型)
3. [前台服务 Foreground Service（重点）](#3-前台服务-foreground-service重点)
4. [清单文件注册规范](#4-清单文件注册规范)
5. [各系统版本重要变更](#5-各系统版本重要变更)
6. [Service vs WorkManager 选型指南](#6-service-vs-workmanager-选型指南)
7. [高频误区（官方明确提醒）](#7-高频误区官方明确提醒)
8. [Compose 中调用 Service 实践](#8-compose-中调用-service-实践)
9. [全部官方文档链接汇总](#9-全部官方文档链接汇总)

## 1. 基础概念

官方主文档：[https://developer.android.com/develop/background-work/services?hl=zh-cn](https://developer.android.com/develop/background-work/services?hl=zh-cn)

### 定义

Service 是 Android 四大组件之一，**无界面**，用于后台执行任务。

- 默认运行在**主线程（UI 线程）**，耗时操作必须手动创建子线程 / 协程，否则触发 ANR；
- Service 依附 App 进程，进程被杀则 Service 同步销毁；**不存在永久保活方案**；
- 分为：**启动服务****(****Started Service****)**、**绑定服务****(****Bound Service****)**，支持混合模式。

### 生命周期核心方法

```kotlin
override fun onCreate() {}       // 首次实例化仅调用一次
override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {} // startService触发，可多次执行
override fun onBind(intent: Intent): IBinder? {} // bindService触发
override fun onUnbind(intent: Intent?): Boolean {}
override fun onDestroy() {}      // 销毁，释放资源
```

### onStartCommand 返回策略

1. `START_STICKY` 
进程被杀后自动重启 Service，重启后 intent = null；适合音乐播放类场景。
2. `START_NOT_STICKY` 
进程被杀**不会自动重启**；适合一次性后台同步任务。
3. `START_REDELIVER_INTENT` 
被杀重启，并携带上次原始 Intent；适合必须完成的下载任务。

## 2. Service 两大类型

### 2.1 启动服务 Started Service

调用入口：  
`context.startService(intent)` / `context.startForegroundService(intent)`

特点：

1. 启动后独立于调用方（Activity 销毁服务依旧运行）；
2. 必须主动停止：`stopSelf()` / `stopService(intent)`；
3. 多次调用 startService 只会创建单个实例，但会多次执行 `onStartCommand`。

⚠️ API 26（Android 8.0）限制：后台应用禁止普通 `startService()`，直接抛出异常；长期后台任务必须使用前台服务。

### 2.2 绑定服务 Bound Service

官方文档：[https://developer.android.com/develop/background-work/services/bound-services?hl=zh-cn](https://developer.android.com/develop/background-work/services/bound-services?hl=zh-cn)  
调用入口：`context.bindService(intent, connection, flags)`

特点：

1. 建立客户端 ↔ Service 双向通信通道（IBinder）；
2. 所有客户端全部 unbind 后，服务自动销毁；
3. 常用于本地模块通信（播放器控制、蓝牙管理）；支持 AIDL / Messenger 跨进程 IPC。

混合模式小知识：

同时执行 `startService + bindService`  
即使全部客户端 unbind，Service 依旧存活，必须手动调用 `stopSelf()` 销毁。

## 3. 前台服务 Foreground Service（重点）

官方文档：[https://developer.android.com/develop/background-work/services/fgs?hl=zh-cn](https://developer.android.com/develop/background-work/services/fgs?hl=zh-cn)

### 核心规则

1. 必须持续展示一条用户可见通知；
2. 系统进程优先级远高于普通后台 Service，更难被回收；
3. API 26+ 使用 `startForegroundService(intent)` 启动；
4. **启动 5 秒内必须调用 startForeground****(****id, notification****)**，否则系统直接 ANR 崩溃。

### Android 14（API34）强制约束

清单必须声明 `android:foregroundServiceType`  
可选类型：`mediaPlayback`、`location`、`camera`、`microphone`、`dataSync`、`phoneCall`  
类型完整清单：[https://developer.android.com/develop/background-work/services/fgs/service-types?hl=zh-cn](https://developer.android.com/develop/background-work/services/fgs/service-types?hl=zh-cn)

```xml
<service
    android:name=".MediaPlayService"
    android:foregroundServiceType="mediaPlayback"/>
```

### Android 12（API31）重大限制

**App 处于后台时，禁止启动前台服务，抛出 ****`ForegroundServiceStartNotAllowedException`**  
文档：[https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start?hl=zh-cn](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start?hl=zh-cn)

少数豁免场景：

- 用户主动点击通知触发；
- 闹钟同步；来电；地理位置触发器等。

### 权限说明

- Android13+：前台通知需要运行时权限 `POST_NOTIFICATIONS`；
- 不同 foregroundServiceType 要求配套 `FOREGROUND_SERVICE_*` 权限。

## 4. 清单文件注册规范

```xml
<service
    android:name=".MyService"
    android:exported="false"
    android:enabled="true"
    android:foregroundServiceType="mediaPlayback"/>
```

- `exported="false"`：推荐默认值，禁止外部 App 随意调用，安全；
- 需要 adb 命令启动服务时，才临时设置 `exported="true"`；正式打包务必关闭；
- 不要滥用隐式 Intent 启动 Service，规避组件导出安全风险。

官方 service 标签说明：[https://developer.android.com/guide/topics/manifest/service-element?hl=zh-cn](https://developer.android.com/guide/topics/manifest/service-element?hl=zh-cn)

## 5. 各系统版本重要变更

1. **Android 8****.****0****(****API26****)** 
禁止后台调用普通 startService；新增 startForegroundService；强制通知渠道。 
文档：[https://developer.android.com/about/versions/oreo/background?hl=zh-cn](https://developer.android.com/about/versions/oreo/background?hl=zh-cn)
2. **Android 10****(****API29****)** 
后台位置权限收紧，前台位置服务增加约束。
3. **Android 12****(****API31****)** 
后台无法拉起前台服务；引入应用待机分组。
4. **Android14****(****API34****)** 
强制前台服务声明 foregroundServiceType，缺失直接崩溃。
5. **Android15****(****API35****)** 
新增 mediaProcessing 前台类型，增加服务超时回收机制。

## 6. Service vs WorkManager 选型指南

后台任务总览文档：[https://developer.android.com/develop/background-work/background-tasks?hl=zh-cn](https://developer.android.com/develop/background-work/background-tasks?hl=zh-cn)

| 方案 | 适用场景 | 核心限制 |
| --- | --- | --- |
| 普通后台 Service | 基本淘汰，仅前台极短期任务 | Android8.0 后后台无法启动，极易被杀 |
| 前台 Foreground Service | 用户持续感知长时间任务：音乐、录音、导航 | 常驻通知；Android12 禁止后台拉起；耗电需要用户知情 |
| WorkManager | 可延迟、需要保证执行：日志上传、定时同步、离线预处理 | 不适合无限持续运行；无法实时交互控制 |

✅ 官方标准建议：

任务不属于「用户正在持续感知的长时间行为」，优先选择 WorkManager，不要手写 Service。

业务选型参考：

- 音乐播放器、持续录音、实时导航 → 前台服务
- 一次性上传、定时同步、离线缓存处理 → WorkManager
- UI 页面常驻控制器（播放器本地控制）→ 绑定服务 Bound Service

## 7. 高频误区（官方明确提醒）

1. ❌ Service ≠ 独立线程 
Service 运行在主线程，耗时逻辑必须开启协程 / 子线程。
2. ❌ Service 可以永久保活 
Doze、应用待机、内存压力都会杀死进程，不存在稳定保活方案。
3. ❌ IntentService / JobIntentService 可用 
两类类全部废弃，官方推荐协程 + WorkManager。
4. ❌ startForegroundService 和 startService 混用 
API26 环境混用直接崩溃。
5. ❌ 在 onBind () 执行耗时操作，阻塞主线程。

## 8. Compose 中调用 Service 实践

适配你的单 Activity Compose 项目

### 要点

1. 使用 `LocalContext.current` 获取上下文启动服务；
2. **不要在重组循环内反复 bind/unbindService；**
3. bindService 推荐写在 `LaunchedEffect`；
4. 通信逻辑尽量封装至 ViewModel，UI 层只做调用，不持有 Service 连接；
5. 页面销毁必须 unbindService，防止内存泄漏。

### 启动前台服务示例

```kotlin
@Composable
fun ServiceTestPage() {
    val context = LocalContext.current
    Column(
        modifier = Modifier.fillMaxSize(),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Button(onClick = {
            val intent = Intent(context, MediaPlayService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                ContextCompat.startForegroundService(context, intent)
            } else {
                context.startService(intent)
            }
        }) {
            Text("启动前台播放服务")
        }
    }
}
```

## 9. 全部官方文档链接汇总

1. Service 总入口指南 
[https://developer.android.com/develop/background-work/services?hl=zh-cn](https://developer.android.com/develop/background-work/services?hl=zh-cn)
2. 绑定服务 
[https://developer.android.com/develop/background-work/services/bound-services?hl=zh-cn](https://developer.android.com/develop/background-work/services/bound-services?hl=zh-cn)
3. 前台服务总文档 
[https://developer.android.com/develop/background-work/services/fgs?hl=zh-cn](https://developer.android.com/develop/background-work/services/fgs?hl=zh-cn)
4. 前台服务类型清单 
[https://developer.android.com/develop/background-work/services/fgs/service-types?hl=zh-cn](https://developer.android.com/develop/background-work/services/fgs/service-types?hl=zh-cn)
5. Android12 后台启动前台服务限制 
[https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start?hl=zh-cn](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start?hl=zh-cn)
6. Android8.0 后台执行限制 
[https://developer.android.com/about/versions/oreo/background?hl=zh-cn](https://developer.android.com/about/versions/oreo/background?hl=zh-cn)
7. 后台任务选型总览（WorkManager vs Service） 
[https://developer.android.com/develop/background-work/background-tasks?hl=zh-cn](https://developer.android.com/develop/background-work/background-tasks?hl=zh-cn)
8. manifest 标签说明 
[https://developer.android.com/guide/topics/manifest/service-element?hl=zh-cn](https://developer.android.com/guide/topics/manifest/service-element?hl=zh-cn)

你可以直接全选复制以上内容，保存为 `Android_Service_Note.md` 使用。  
需要我再追加一份 **可直接复制的完整前台 Service Kotlin 模板** 追加到这份 md 末尾吗？

（注：部分内容可能由 AI 生成）
