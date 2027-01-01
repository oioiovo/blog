---
slug: intentservice
title: "IntentService"
summary: "Android Service子类，用于方便的处理后台任务。自Android 11 / API 30被废弃，转而推荐使用WorkManage…"
date: 2026-07-20
tags: [Android, 后台任务]
dir: android/framework
---
Android Service子类，用于方便的处理后台任务。**自Android 11 / API 30被废弃**，转而推荐使用WorkManager、JobIntentService、JobScheduler、ForegroundService等

***IntentService = 自带工作线程 + 串行任务队列 + 任务处理完自动停止的 Service。***

不同于普通Service，普通Service的生命周期运行在主线程，所以如果遇到耗时操作，很容易导致ANR。IntentService 会自己创建一个工作线程，并维护一个工作队列。每个Intent将会排队依次处理。并在完成后自动stopSelf

| 对比项 | Service | IntentService |
| --- | --- | --- |
| 是否默认在主线程 | 是 | 生命周期仍在主线程，但任务在子线程 |
| 是否自动创建工作线程 | 否 | 是 |
| 是否自动停止 | 否 | 是 |
| 多个任务如何执行 | 由你决定 | 串行排队执行 |
| 适合场景 | 长生命周期组件、绑定服务、前台服务等 | 短时间异步任务 |
| 是否已废弃 | 否 | 是，API 30 废弃 |

### 流程图

```mermaid
flowchart TD
    A[客户端调用 startService Intent] --> B{IntentService 是否已创建}
    B -->|未创建| C[创建 IntentService 实例]
    B -->|已创建| H[回调 onStartCommand]
    C --> D[回调 onCreate]
    D --> E[创建 HandlerThread 工作线程]
    E --> F[启动 HandlerThread]
    F --> G["创建 ServiceHandler<br/>绑定工作线程 Looper"]
    G --> H
    H --> I[调用 onStart]
    I --> J[封装 Intent 和 startId 为 Message]
    J --> K[Message 发送到 ServiceHandler]
    K --> L[Intent 进入工作线程消息队列]
    L --> M{队列中是否有待处理任务}
    M -->|有| N[ServiceHandler 取出一个 Message]
    N --> O[在子线程调用 onHandleIntent Intent]
    O --> P["执行具体耗时任务<br/>网络请求 / 文件读写 / 数据同步等"]
    P --> Q[任务执行完成]
    Q --> R[调用 stopSelf startId]
    R --> S{是否还有更新的 startId 或待处理任务}
    S -->|有| M
    S -->|没有| T[停止 IntentService]
    T --> U[回调 onDestroy]
    U --> V[退出 HandlerThread / 清理资源]
    M -->|没有| T
```

### 使用示例：

```kotlin
class AIntentService : IntentService("AIntentService") {

    @Deprecated("演示")
    override fun onHandleIntent(intent: Intent?) {
        intent?.also {
            Log.i(TAG, "handle intent $intent")
            Toast.makeText(this, "${this.packageName} handle intent", Toast.LENGTH_LONG).show()
        }
    }

    companion object {
        private const val TAG = "AIntentService"
    }
}
```

### 废弃原因

#### 1. 后台限制

Android 8.0 / API 26后对后台启动Service有了更严格的限制。当你的应用进入后台以后，你尝试启动Service，将会遇到`IllegalStateException: Not allowed to start service Intent ...`

#### 2. 不可靠

当遇到进程被杀、系统回收内存、设备重启等场景IntentService不能保证每个任务都完成（虽然可以通过设置`setIntentRedelivery(true)`来让系统尝试重新投递Intent，但可靠性依然比不上WorkManager

#### 3. 不支持现代后台调度策略

IntentService只是普通的Service，它不支持让系统根据系统状态来在合适的时机调度执行任务。

### 与其他方案对比

| 方案 | 是否适合后台任务 | 是否可靠 | 是否需要通知 | 是否适合长任务 | 当前推荐程度 |
| --- | --- | --- | --- | --- | --- |
| IntentService | 现代 Android 不推荐 | 较弱 | 不需要 | 不适合 | 已废弃 |
| WorkManager | 适合 | 强 | 不一定 | 适合可延迟任务 | 推荐 |
| ForegroundService | 适合用户可见任务 | 中等 | 必须 | 适合 | 特定场景推荐 |
| Executor/Coroutine | 只适合进程内任务 | 进程死则丢 | 不需要 | 看情况 | 常用 |
| JobScheduler | 适合系统调度任务 | 较强 | 不需要 | 可调度 | 常用底层方案 |
