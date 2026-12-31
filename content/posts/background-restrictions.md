---
slug: background-restrictions
title: "后台限制"
summary: "1. 后台 Service 限制 2. 前台服务 Foreground Service 限制 3. 广播 Broadcast 限制 4. 定…"
date: 2026-07-20
tags: [Android, 后台任务]
dir: android/framework
---
1. **后台 Service 限制**
2. **前台服务 Foreground Service 限制**
3. **广播 Broadcast 限制**
4. **定时任务 / Job / Alarm 限制**
5. **Doze / App Standby / 电量限制**
6. **后台启动 Activity 限制**
7. **权限与隐私限制对后台任务的影响**

先给一个总览结论：

Android 后台限制的演进方向是：  
**从“App 想什么时候跑就什么时候跑”**  
逐步变成  
**“由系统根据用户可感知性、电量、网络、权限、任务类型统一调度”**。

# 1. 先明确：后台限制主要限制什么？

在早期 Android 里，App 可以比较自由地做这些事情：

```latex
后台启动 Service
后台长期运行 Service
后台接收大量隐式广播
后台定时唤醒
后台轮询网络
后台启动 Activity
后台持续定位
后台常驻 socket
```

但这些行为会导致：

```latex
耗电
卡顿
后台进程过多
用户不可感知
隐私风险
系统调度混乱
```

所以 Android 后续版本逐步限制这些能力。

# 2. Android 版本后台限制总览表

| Android 版本 | API | 主要后台限制变化 |
| --- | --- | --- |
| Android 5.0 | 21 | 引入 JobScheduler，鼓励系统调度后台任务 |
| Android 6.0 | 23 | 引入 Doze、App Standby |
| Android 7.0 | 24 | Doze 加强，部分隐式广播受限 |
| Android 8.0 | 26 | 重大变化：后台 Service 限制、隐式广播限制、startForegroundService |
| Android 9.0 | 28 | App Standby Buckets、前台服务权限 |
| Android 10 | 29 | 后台启动 Activity 限制、后台定位权限加强 |
| Android 11 | 30 | IntentService 废弃，权限和后台访问进一步收紧 |
| Android 12 | 31 | 后台启动 ForegroundService 限制、精确闹钟权限 |
| Android 12L | 32 | 大屏适配，后台限制同 31 |
| Android 13 | 33 | 通知运行时权限、前台服务通知可见性受影响 |
| Android 14 | 34 | 前台服务类型强制化、精确闹钟默认更严、cached 广播排队 |
| Android 15 | 35 | dataSync/mediaProcessing 前台服务运行时长配额、启动场景继续收紧 |
| Android 16 | 36 | 后台调度补偿限制、健康权限精细化 |

**参考链接**：[Android 版本概览](https://developer.android.google.cn/about/versions?hl=zh-cn)

下面详细讲。

# 3. Android 5.0 之前：后台相对自由

在 Android 5.0 之前，App 后台行为相对宽松。

常见做法是：

```java
startService(new Intent(context, SyncService.class));
```

或者：

```latex
AlarmManager 定时唤醒
BroadcastReceiver 接收广播
Service 后台常驻
线程循环轮询
```

这时候很多 App 会做：

```latex
后台保活
后台轮询
定时同步
常驻 Service
监听网络变化
监听开机广播
```

问题是这些行为非常耗电。

所以从 Android 5.0 开始，Google 开始引导开发者把后台任务交给系统调度。

# 4. Android 5.0 / API 21：引入 JobScheduler

Android 5.0 引入了：

```latex
JobScheduler
```

它的意义很大：

系统开始鼓励 App 不要自己随便后台跑，而是声明任务条件，让系统统一调度。

比如任务可以声明：

```latex
需要网络
需要充电
设备空闲时执行
周期性执行
延迟执行
```

典型代码：

```java
JobInfo jobInfo = new JobInfo.Builder(jobId, componentName)
        .setRequiredNetworkType(JobInfo.NETWORK_TYPE_UNMETERED)
        .setRequiresCharging(true)
        .build();

JobScheduler scheduler = 
        (JobScheduler) context.getSystemService(Context.JOB_SCHEDULER_SERVICE);

scheduler.schedule(jobInfo);
```

这时候还没有特别强的后台 Service 限制，但 Android 已经开始转向：

```latex
不要自己常驻后台
让系统统一调度
```

**参考链接**：[Android 5.0 API 概览 - JobScheduler](https://developer.android.google.cn/about/versions/android-5.0?hl=zh-cn#JobScheduler)

# 5. Android 6.0 / API 23：Doze 和 App Standby

Android 6.0 是后台限制的重要节点，引入了两个核心机制：

```latex
Doze
App Standby
```

## 5.1 Doze 是什么？

Doze 可以理解为：

当设备长时间静止、息屏、未充电时，系统进入深度省电模式。

进入 Doze 后，系统会限制：

```latex
网络访问
wakelock
Alarm
JobScheduler
后台同步
后台扫描
```

也就是说，即使你的 App 进程还在，系统也不一定让你随时执行后台任务。

## 5.2 Doze 下哪些行为会被推迟？

Doze 模式下，通常会推迟：

```latex
普通 Alarm
JobScheduler 任务
SyncAdapter 同步
后台网络请求
后台 wakelock
```

系统会周期性进入一个短暂的维护窗口：

```latex
Maintenance Window
```

在这个窗口里，App 可以短时间执行一些被延迟的任务。

## 5.3 Doze 下 Alarm 的影响

普通 Alarm 可能被推迟：

```java
alarmManager.set(...)
alarmManager.setRepeating(...)
```

如果确实需要在 Doze 中唤醒，可以使用：

```java
setAndAllowWhileIdle()
setExactAndAllowWhileIdle()
```

但这些 API 也会被系统限制频率，不是想用多少就用多少。

## 5.4 App Standby 是什么？

App Standby 针对的是：

用户长时间没有使用某个 App 时，系统降低它后台执行机会。

例如用户很久没打开你的 App，系统可能限制它：

```latex
网络
Job
Alarm
后台同步
```

**参考链接**：[Android 6.0 API 概览 - 低电耗模式和应用待机模式](https://developer.android.google.cn/about/versions/marshmallow/android-6.0?hl=zh-cn) | [Android 6.0 行为变更](https://developer.android.google.cn/about/versions/marshmallow/android-6.0-changes?hl=zh-cn)

# 6. Android 7.0 / API 24：Doze 加强，广播开始收紧

Android 7.0 对 Doze 进行了增强。

Android 6.0 的 Doze 通常要求设备：

```latex
静止
息屏
未充电
```

Android 7.0 开始，设备即使在移动中，只要息屏一段时间，也可能进入较轻量的 Doze。

这意味着后台任务更容易被延迟。

## 6.1 部分隐式广播受限

Android 7.0 开始，部分系统隐式广播不再适合通过 Manifest 静态注册接收。

典型例子是：

```latex
CONNECTIVITY_ACTION
```

以前很多 App 会在 Manifest 中注册网络变化广播：

```xml
<receiver android:name=".NetworkReceiver">
    <intent-filter>
        <action android:name="android.net.conn.CONNECTIVITY_CHANGE" />
    </intent-filter>
</receiver>
```

Android 7.0 后，如果你的 App target 较新版本，这种方式会受到限制。

更推荐：

```latex
动态注册 BroadcastReceiver
ConnectivityManager.NetworkCallback
JobScheduler / WorkManager 设置网络约束
```

**参考链接**：[Android 7.0 Nougat](https://developer.android.google.cn/about/versions/nougat?hl=zh-cn) | [Android 7.0 行为变更](https://developer.android.google.cn/about/versions/nougat/android-7.0-changes?hl=zh-cn)

# 7. Android 8.0 / API 26：后台限制重大分水岭

Android 8.0 是 Android 后台限制最重要的版本之一。

主要变化有两个：

```latex
1. 后台 Service 限制
2. 隐式广播限制
```

这也是你前面问的：

```latex
IllegalStateException: Not allowed to start service Intent...
```

最相关的版本。

# 8. Android 8.0：后台 Service 限制

Android 8.0 开始，如果 App 进入后台，系统会限制它运行普通后台 Service。

大致规则是：

App 进入后台后，会有一个短暂宽限期。宽限期结束后，后台 Service 会被停止，且后台 App 不允许随意启动新的后台 Service。

危险代码：

```java
context.startService(new Intent(context, UploadService.class));
```

如果此时 App 已经是后台，在 Android 8.0+，尤其 targetSdkVersion >= 26 时，可能抛：

```latex
IllegalStateException: Not allowed to start service Intent...
```

## 8.1 为什么 IntentService 受影响？

因为 `IntentService` 本质上也是一个普通 started Service。

它的典型启动方式是：

```java
startService(new Intent(context, MyIntentService.class));
```

所以它也会受到 Android 8.0 后台 Service 限制影响。

这就是 IntentService 后来被废弃的重要原因之一。

## 8.2 Android 8.0 后台 Service 限制示例

比如：

```java
@Override
public void onReceive(Context context, Intent intent) {
    Intent serviceIntent = new Intent(context, SyncIntentService.class);
    context.startService(serviceIntent);
}
```

如果这个 Receiver 是在 App 后台时被触发，就可能崩溃。

## 8.3 Android 8.0 提供了 startForegroundService

为了解决“后台确实需要立即执行用户可感知任务”的场景，Android 8.0 引入：

```java
startForegroundService(intent);
```

然后 Service 内必须尽快调用：

```java
startForeground(notificationId, notification);
```

否则系统会在约 5 秒后停止该服务并报告 ANR，常见日志为：

```latex
Context.startForegroundService() did not then call Service.startForeground()
```

简单理解：

```latex
普通后台任务：不要 startService，用 WorkManager / JobScheduler
用户可感知立即任务：startForegroundService + startForeground
```

# 9. Android 8.0：隐式广播限制

Android 8.0 还限制了很多 Manifest 静态注册的隐式广播。

例如以前很多 App 会监听：

```latex
网络变化
拍照完成
系统状态变化
安装变化
时间变化
```

系统发现这种广播会把大量 App 拉起来，造成严重耗电。

所以 Android 8.0 之后：

大多数隐式广播不再允许通过 Manifest 静态注册接收。

但仍然有一些例外，例如：

```latex
BOOT_COMPLETED
LOCKED_BOOT_COMPLETED
部分 locale/timezone 变化
USB 相关
蓝牙相关部分广播
```

不过即使收到广播，也不能随便在后台启动普通 Service。

# 10. Android 8.0：后台位置限制

Android 8.0 也开始限制后台定位频率。

如果 App 在后台请求位置更新，系统会降低更新频率。

也就是说，即使你注册了定位监听，后台也不会像前台一样频繁收到位置。

**参考链接**：[Android 8.0 Oreo](https://developer.android.google.cn/about/versions/oreo?hl=zh-cn) | [Android 8.0 后台执行限制](https://developer.android.google.cn/about/versions/oreo/background?hl=zh-cn) | [Android 8.0 广播限制](https://developer.android.google.cn/about/versions/oreo/android-8.0-changes?hl=zh-cn#broadcasts)

# 11. Android 9.0 / API 28：App Standby Buckets

Android 9.0 引入了更细粒度的：

```latex
App Standby Buckets
```

系统会根据用户使用频率，把 App 分到不同桶里。

常见桶包括：

```latex
Active
Working Set
Frequent
Rare
Restricted
```

越往后，后台执行机会越少。

## 11.1 各桶大致含义

| 桶 | 含义 | 后台限制 |
| --- | --- | --- |
| Active | 用户正在使用或刚用过 | 限制较少 |
| Working Set | 经常使用 | 有一定限制 |
| Frequent | 偶尔使用 | Job/Alarm 受更多限制 |
| Rare | 很少使用 | 后台机会很少 |
| Restricted | 被严重限制 | 后台执行非常受限 |

## 11.2 对 Job / Alarm / 网络的影响

App 所处桶越低，系统越可能限制：

```latex
JobScheduler 执行频率
Alarm 触发频率
后台网络访问
后台同步
```

这意味着同样的代码，在不同用户使用习惯下，表现可能不同。

## 11.3 Android 9.0 前台服务权限

Android 9.0 开始，如果 App 要使用前台服务，需要声明权限：

```xml
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
```

如果 targetSdkVersion >= 28，不声明可能会出问题。

**参考链接**：[Android 9.0 Pie](https://developer.android.google.cn/about/versions/pie?hl=zh-cn) | [App Standby Buckets](https://developer.android.google.cn/topic/performance/power/power-details?hl=zh-cn)

# 12. Android 10 / API 29：后台启动 Activity 限制

Android 10 开始，系统强烈限制：

App 在后台直接启动 Activity。

以前有些 App 会在后台突然弹页面：

```java
startActivity(intent);
```

例如：

```latex
广告弹窗
强制拉起页面
后台推送直接打开 Activity
后台任务完成后弹界面
```

Android 10 开始，这种行为大多会被限制。

## 12.1 正确方式是什么？

如果后台任务需要提醒用户，应该使用：

```latex
Notification
```

让用户点击通知后再打开 Activity。

例如：

```latex
后台下载完成
    ↓
发通知
    ↓
用户点击通知
    ↓
打开 Activity
```

# 13. Android 10：后台定位权限加强

Android 10 引入了更明确的后台定位权限：

```xml
ACCESS_BACKGROUND_LOCATION
```

定位权限开始分为：

```latex
仅使用期间允许
始终允许
拒绝
```

如果 App 在后台持续获取位置，需要申请后台定位权限。

这对这些场景影响很大：

```latex
地图导航
运动轨迹
外勤打卡
地理围栏
共享位置
物流定位
```

**参考链接**：[Android 10](https://developer.android.google.cn/about/versions/10?hl=zh-cn) | [Android 10 后台启动 Activity 限制](https://developer.android.google.cn/about/versions/10/privacy/changes?hl=zh-cn#background-activity-starts) | [后台定位权限](https://developer.android.google.cn/training/location/permissions?hl=zh-cn#background)

# 14. Android 11 / API 30：IntentService 废弃，权限继续收紧

Android 11 开始，`IntentService` 被标记为 deprecated。

原因不是它内部的 HandlerThread 技术不能用，而是：

```latex
它依赖 startService()
而 startService() 在现代 Android 后台场景中不可靠
```

Android 11 也进一步强化了权限管理：

```latex
一次性权限
权限自动重置
后台定位申请流程更严格
```

这间接影响后台任务，例如后台定位、后台录音、后台相机等场景。

**参考链接**：[Android 11](https://developer.android.google.cn/about/versions/11?hl=zh-cn) | [Android 11 行为变更](https://developer.android.google.cn/about/versions/11/behavior-changes-11?hl=zh-cn) | [IntentService 已废弃](https://developer.android.google.cn/reference/android/app/IntentService?hl=zh-cn)

# 15. Android 12 / API 31：后台启动 ForegroundService 限制

Android 12 是另一个重要节点。

之前 Android 8.0 虽然限制后台 `startService()`，但你还可以在很多情况下用：

```java
startForegroundService()
```

Android 12 开始，系统进一步限制：

后台 App 不能随意启动 ForegroundService。

如果不满足豁免条件，可能抛：

```latex
ForegroundServiceStartNotAllowedException
```

## 15.1 Android 12 后台启动 FGS 的危险代码

```java
if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
    context.startForegroundService(intent);
} else {
    context.startService(intent);
}
```

在 Android 12+，如果 App 在后台，并且不满足豁免条件，也可能失败。

## 15.2 哪些场景可能允许后台启动 ForegroundService？

通常是用户可感知或系统认可的场景，例如：

```latex
用户点击通知
用户点击 Widget
高优先级 FCM
蓝牙设备事件
媒体播放相关
电话/通话相关
地理围栏或活动识别部分场景
精确闹钟触发后的特定场景
```

但这些豁免条件很细，且不同版本持续收紧。

# 16. Android 12：精确闹钟权限

Android 12 引入了精确闹钟相关的特殊权限：

```xml
SCHEDULE_EXACT_ALARM
```

精确闹钟包括：

```java
setExact()
setExactAndAllowWhileIdle()
setAlarmClock()
```

系统认为精确闹钟会频繁唤醒设备，所以开始限制。

适合精确闹钟的场景：

```latex
闹钟 App
日历提醒
计时器
用户明确设置的时间提醒
```

不适合滥用精确闹钟做：

```latex
后台轮询
定时上传
保活
定时拉取数据
```

# 17. Android 12：Expedited Work

Android 12 之后，WorkManager 支持：

```latex
Expedited Work
```

它适合“需要尽快执行，但不一定要启动前台服务”的短任务。

例如：

```latex
用户点击发送消息后立即上传
用户保存内容后立即同步
短时间重要任务
```

不过 expedited work 也有配额限制，不是无限使用。

**参考链接**：[Android 12](https://developer.android.google.cn/about/versions/12?hl=zh-cn) | [Android 12 行为变更](https://developer.android.google.cn/about/versions/12/behavior-changes-12?hl=zh-cn) | [前台服务启动限制](https://developer.android.google.cn/guide/components/foreground-services?hl=zh-cn#background-start-restrictions) | [精确闹钟权限](https://developer.android.google.cn/training/scheduling/alarms?hl=zh-cn#exact)

# 18. Android 13 / API 33：通知权限影响前台服务体验

Android 13 引入通知运行时权限：

```xml
POST_NOTIFICATIONS
```

用户可以拒绝通知权限。

这对前台服务有间接影响，因为 ForegroundService 要显示通知。

需要注意：

即使用户拒绝通知权限，前台服务仍然需要创建通知，但通知展示方式可能受系统策略影响。

这会影响用户感知和前台服务体验。

## 18.1 Android 13 对后台任务的实际影响

Android 13 继续强化：

```latex
通知权限
后台权限
电池限制
精确闹钟策略
前台服务可见性
```

它没有像 Android 8/12 那样单点爆炸式改变，但整体趋势是继续收紧。

**参考链接**：[Android 13](https://developer.android.google.cn/about/versions/13?hl=zh-cn) | [Android 13 行为变更](https://developer.android.google.cn/about/versions/13/behavior-changes-13?hl=zh-cn) | [通知运行时权限](https://developer.android.google.cn/about/versions/13/changes/notification-permission?hl=zh-cn)

# 19. Android 14 / API 34：前台服务类型强制化

Android 14 对 ForegroundService 做了更严格限制。

以前你可以比较笼统地启动一个前台服务。

Android 14 开始，如果 targetSdkVersion >= 34，通常需要更明确声明：

```xml
android:foregroundServiceType="location|mediaPlayback|dataSync|camera|microphone..."
```

并且还要声明对应权限。

例如：

```xml
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION" />

<service
    android:name=".LocationService"
    android:foregroundServiceType="location" />
```

## 19.1 Android 14 常见前台服务类型

常见类型包括：

```latex
dataSync
mediaPlayback
phoneCall
location
connectedDevice
mediaProjection
camera
microphone
health
remoteMessaging
shortService
specialUse
systemExempted
```

不同类型有不同要求。

## 19.2 Android 14 while-in-use 权限限制

这是一个很重要的点。

某些权限只在 App 前台时有效，例如：

```latex
相机
麦克风
定位
身体传感器
```

如果你的 App 在后台启动一个需要这些权限的 ForegroundService，可能会失败。

例如后台启动相机前台服务：

```latex
App 后台
    ↓
启动 camera 类型 ForegroundService
    ↓
需要 CAMERA 权限
    ↓
但 CAMERA 是 while-in-use 权限
    ↓
后台不可用
    ↓
抛 SecurityException 或启动失败
```

这对这些场景影响很大：

```latex
后台录音
后台拍摄
后台定位
后台健康传感器采集
```

## 19.3 Android 14 shortService

Android 14 引入/强化了 `shortService` 类型。

它适合短时间完成的任务，系统对运行时间有严格限制。

如果超时不停止，可能导致：

```latex
ANR
服务被杀
系统报错
```

## 19.4 Android 14 精确闹钟更严格

Android 14 对 `SCHEDULE_EXACT_ALARM` 更严格。

对于大多数新安装应用，精确闹钟权限默认可能不是授予状态。

如果你的业务依赖：

```java
setExactAndAllowWhileIdle()
```

需要检查权限：

```java
alarmManager.canScheduleExactAlarms()
```

如果没有权限，要引导用户授权，或者降级为非精确调度。

## 19.5 Android 14 cached 进程广播排队

Android 14 对 cached 状态 App 的广播分发做了优化。

如果 App 处于 cached 状态，某些上下文注册广播可能会被系统排队，等 App 重新活跃后再分发。

这意味着：

```latex
后台 cached App 不一定能立即收到所有广播
```

**参考链接**：[Android 14](https://developer.android.google.cn/about/versions/14?hl=zh-cn) | [Android 14 行为变更](https://developer.android.google.cn/about/versions/14/behavior-changes-14?hl=zh-cn) | [前台服务类型强制化](https://developer.android.google.cn/about/versions/14/changes/fgs-types-required?hl=zh-cn) | [cached 广播排队](https://developer.android.google.cn/about/versions/14/behavior-changes-all?hl=zh-cn#pending-broadcasts-queued)

# 20. Android 15 / API 35：前台服务时长配额加强

Android 15 继续收紧前台服务，特别是长时间运行的类型。

比较重要的是：

```latex
dataSync
mediaProcessing
```

这类前台服务可能受到运行时长配额限制。

大致思路是：

在一个 24 小时窗口内，这些类型的前台服务有总运行时长限制，例如 6 小时级别。

达到限制后，系统会回调：

```java
Service.onTimeout(...)
```

App 必须尽快停止服务：

```java
stopSelf()
```

否则可能导致：

```latex
ANR
系统停止服务
应用异常
```

## 20.1 为什么限制 dataSync？

因为很多 App 会把 `dataSync` 当前台服务“万能类型”使用。

例如：

```latex
后台上传
后台下载
后台同步
后台备份
后台日志传输
```

如果所有 App 都用 dataSync 长时间前台跑，系统电量和体验会很差。

所以 Android 15 开始对这类前台服务运行时长做更明确限制。

## 20.2 Android 15 BOOT_COMPLETED 启动 FGS 限制

Android 15 对开机广播后启动前台服务也更严格。

以前很多 App 在：

```latex
BOOT_COMPLETED
```

后立即启动前台服务做初始化、同步、保活。

Android 15 对某些类型的 ForegroundService 从开机广播启动进行了限制。

这意味着：

```latex
开机自启 + 前台服务保活
```

越来越不可行。

## 20.3 Android 15 悬浮窗豁免变严

以前某些拥有：

```latex
SYSTEM_ALERT_WINDOW
```

权限的 App，可以利用悬浮窗相关能力获得后台启动前台服务的豁免。

Android 15 开始，这类豁免更严格，通常要求：

```latex
当前确实有可见悬浮窗
```

仅仅拥有权限不一定够。

**参考链接**：[Android 15](https://developer.android.google.cn/about/versions/15?hl=zh-cn) | [Android 15 行为变更](https://developer.android.google.cn/about/versions/15/behavior-changes-15?hl=zh-cn) | [dataSync FGS 超时](https://developer.android.google.cn/about/versions/15/behavior-changes-15?hl=zh-cn#datasync-timeout) | [BOOT_COMPLETED FGS 限制](https://developer.android.google.cn/about/versions/15/behavior-changes-15?hl=zh-cn#fgs-boot-completed) | [SAW FGS 限制](https://developer.android.google.cn/about/versions/15/behavior-changes-15?hl=zh-cn#fgs-sysalert)

# 21. Android 16 / API 36：后台调度与健康权限调整

Android 16 延续“系统统一调度”的方向，但官方文档将变化聚焦在现有机制的细化，而非再新增一轮通用配额约束：

- **固定频率任务的补偿执行被限制**：当应用因为处于非有效进程生命周期而错过 `ScheduledExecutorService#scheduleAtFixedRate` 的执行时，返回活跃生命周期后最多只会补偿一次，避免后台任务堆积，需要开发者及时将长期任务迁移到 WorkManager / JobScheduler 等更可靠的调度框架。[官方说明](https://developer.android.google.cn/about/versions/16/behavior-changes-16?hl=zh-cn#schedule-at-fixed-rate)
- **健康与健身相关权限改用精细分组**：原本依赖 `BODY_SENSORS`/`BODY_SENSORS_BACKGROUND` 获取心率等数据（含 `FOREGROUND_SERVICE_TYPE_HEALTH`）的场景，需改为申请 `android.permissions.health` 下的精细权限，后台健康采集必须满足新的授权流程。[官方说明](https://developer.android.google.cn/about/versions/16/behavior-changes-16?hl=zh-cn#health-fitness-permissions)

整体而言，Android 16 没有公布新的前台服务时间配额或统一后台限额，但进一步要求开发者按任务类型选择合适 API，并确保权限声明、生命周期管理与系统调度保持一致。

**参考链接**：[Android 16 行为变更](https://developer.android.google.cn/about/versions/16/behavior-changes-16?hl=zh-cn)

# 22. 按能力维度总结各版本限制

下面换一个角度，更实用一些。

# 23. 后台启动 Service 限制

## Android 8.0 之前

后台可以比较自由地：

```java
startService(intent);
```

## Android 8.0 之后

后台 App 调用：

```java
startService(intent);
```

启动普通 Service，可能抛：

```latex
IllegalStateException: Not allowed to start service Intent...
```

影响对象：

```latex
普通 Service
IntentService
后台 started Service
```

推荐替代：

```latex
WorkManager
JobScheduler
ForegroundService
```

**参考链接**：[Android 8.0 后台执行限制](https://developer.android.google.cn/about/versions/oreo/background?hl=zh-cn#services) ｜ [后台工作指南](https://developer.android.google.cn/develop/background-work/services?hl=zh-cn)

# 24. 后台启动 ForegroundService 限制

## Android 8.0

引入：

```java
startForegroundService()
```

要求短时间内调用：

```java
startForeground()
```

## Android 12

后台启动 ForegroundService 也被限制。

可能抛：

```latex
ForegroundServiceStartNotAllowedException
```

## Android 14+

前台服务必须声明合适类型，并满足对应权限。

## Android 15+

部分类型有时长配额，例如：

```latex
dataSync
mediaProcessing
```

**参考链接**：[前台服务组件指南](https://developer.android.google.cn/guide/components/foreground-services?hl=zh-cn) ｜ [后台启动前台服务限制](https://developer.android.google.cn/develop/background-work/services/fgs/restrictions-bg-start?hl=zh-cn) ｜ [Android 15 FGS 行为变更](https://developer.android.google.cn/about/versions/15/behavior-changes-15?hl=zh-cn#datasync-timeout)

# 25. 广播限制

## Android 7.0

部分隐式广播受限，例如网络变化。

## Android 8.0

大量 Manifest 静态注册隐式广播受限。

推荐：

```latex
动态注册
JobScheduler
WorkManager
系统专用 API
```

## Android 14+

cached App 的部分广播可能排队，不一定立即分发。

**参考链接**：[Android 7.0 行为变更](https://developer.android.google.cn/about/versions/nougat/android-7.0-changes?hl=zh-cn#bg_opt) ｜ [Android 8.0 广播限制](https://developer.android.google.cn/about/versions/oreo/android-8.0-changes?hl=zh-cn#broadcasts) ｜ [Android 14 广播排队](https://developer.android.google.cn/about/versions/14/behavior-changes-all?hl=zh-cn#pending-broadcasts-queued)

# 26. Alarm 限制

## Android 6.0

Doze 影响 Alarm。

普通 Alarm 可能延迟。

## Android 12+

精确闹钟需要特殊权限：

```xml
SCHEDULE_EXACT_ALARM
```

## Android 14+

精确闹钟权限默认策略更严格。

推荐：

```latex
普通任务：WorkManager
非精确提醒：setWindow / setInexactRepeating
真正闹钟：setAlarmClock / exact alarm
```

**参考链接**：[AlarmManager 官方指南](https://developer.android.google.cn/training/scheduling/alarms?hl=zh-cn) ｜ [Android 12 精确闹钟权限](https://developer.android.google.cn/about/versions/12/behavior-changes-12?hl=zh-cn#exact_alarms) ｜ [Android 14 精确闹钟政策](https://developer.android.google.cn/about/versions/14/changes/schedule-exact-alarms?hl=zh-cn)

# 27. Job / WorkManager 限制

JobScheduler 和 WorkManager 是推荐方向，但不代表无限制。

它们也受：

```latex
Doze
App Standby Buckets
电池优化
配额
网络条件
充电条件
设备空闲状态
```

影响。

## WorkManager 适合什么？

适合：

```latex
可延迟
需要可靠执行
需要重试
需要网络约束
App 退出后仍希望执行
系统重启后继续
```

例如：

```latex
上传日志
同步数据
清理缓存
备份数据
定期刷新
```

## WorkManager 不适合什么？

不适合：

```latex
精确到秒的任务
实时长连接
音乐播放
导航定位
录音
持续蓝牙通信
```

这些要考虑：

```latex
ForegroundService
AlarmManager
专用系统 API
```

**参考链接**：[WorkManager 官方文档](https://developer.android.google.cn/topic/libraries/architecture/workmanager?hl=zh-cn) ｜ [后台任务开发指南](https://developer.android.google.cn/develop/background-work/background-tasks?hl=zh-cn)

# 28. 后台启动 Activity 限制

## Android 10+

后台 App 直接：

```java
startActivity(intent);
```

通常会被限制。

推荐：

```latex
发通知
用户点击通知后打开 Activity
使用 PendingIntent
```

**参考链接**：[Android 10 后台启动 Activity 限制](https://developer.android.google.cn/about/versions/10/privacy/changes?hl=zh-cn#background-activity-starts) ｜ [后台启动指南](https://developer.android.google.cn/guide/components/activities/background-starts?hl=zh-cn)

# 29. 后台定位限制

## Android 8.0

后台定位频率降低。

## Android 10

引入后台定位权限：

```xml
ACCESS_BACKGROUND_LOCATION
```

## Android 11+

后台定位申请流程更严格。

## Android 14+

如果在后台启动 location 类型前台服务，还要考虑 while-in-use 权限限制。

**参考链接**：[Android 定位权限指南](https://developer.android.google.cn/training/location/permissions?hl=zh-cn#background) ｜ [Android 10 隐私变更 - 后台定位](https://developer.android.google.cn/about/versions/10/privacy/changes?hl=zh-cn#location-data) ｜ [前台服务类型（location）要求](https://developer.android.google.cn/about/versions/14/changes/fgs-types-required?hl=zh-cn#location)

# 30. 前台服务类型限制总结

现代 Android 中，ForegroundService 不是一个万能后台容器。

你需要回答系统几个问题：

```latex
你为什么要启动前台服务？
用户是否能感知？
服务类型是什么？
是否有对应权限？
是否允许从后台启动？
是否有运行时长限制？
```

例如：

| 场景 | 推荐类型/方案 |
| --- | --- |
| 音乐播放 | mediaPlayback FGS |
| 导航定位 | location FGS |
| 文件上传下载 | WorkManager / user-initiated data transfer / dataSync FGS |
| 短时间收尾任务 | shortService |
| 录音 | microphone FGS，需要权限和前台条件 |
| 相机 | camera FGS，需要权限和前台条件 |
| 数据同步 | WorkManager 优先，必要时 dataSync FGS |

**参考链接**：[前台服务类型要求](https://developer.android.google.cn/about/versions/14/changes/fgs-types-required?hl=zh-cn) ｜ [前台服务开发指南](https://developer.android.google.cn/develop/background-work/services/fgs/service-types?hl=zh-cn)

# 31. 哪些限制跟 targetSdkVersion 有关？

这是一个非常重要的问题。

Android 的很多行为变化，取决于：

```latex
设备系统版本
targetSdkVersion
```

一般来说：

```latex
设备版本决定系统能力
targetSdkVersion 决定是否启用某些新限制
```

例如：

```latex
Android 8.0 后台 Service 限制：对 target 26+ 更严格
Android 12 FGS 后台启动限制：对 target 31+ 明显
Android 14 FGS 类型强制：对 target 34+ 明显
```

但注意：

即使 targetSdkVersion 较低，系统和厂商也可能通过电池策略限制后台行为。

所以不能简单认为“我不升级 targetSdk 就没事”。

**参考链接**：[targetSdkVersion 官方说明](https://developer.android.google.cn/guide/topics/manifest/uses-sdk-element?hl=zh-cn#target)

# 32. 厂商后台限制

除了 Android 官方限制，国内很多厂商还有自己的后台管理策略。

例如：

```latex
小米
华为
荣耀
OPPO
vivo
三星
一加
魅族
```

可能会额外限制：

```latex
自启动
后台运行
关联启动
后台弹出界面
锁屏运行
后台定位
后台网络
通知展示
前台服务保活
Alarm 唤醒
```

所以实际项目中经常出现：

```latex
Pixel 上正常
国内手机不正常
```

这不是你代码一定错了，而是厂商策略更激进。

**参考链接**：[电池优化与设备厂商策略](https://developer.android.google.cn/topic/performance/power/battery-optimizations?hl=zh-cn)

# 33. 实战选型建议

## 33.1 后台上传日志

推荐：

```latex
WorkManager
```

不要用：

```latex
IntentService
后台 startService
Alarm + Service
```

## 33.2 用户点击后立即上传文件

如果文件不大：

```latex
WorkManager expedited work
```

如果文件很大，用户明确感知：

```latex
ForegroundService
```

如果是 Android 新版本且符合条件，也可以考虑：

```latex
用户发起的数据传输任务
```

## 33.3 音乐播放

推荐：

```latex
ForegroundService + mediaPlayback
```

## 33.4 导航定位

推荐：

```latex
ForegroundService + location
```

并处理：

```latex
定位权限
后台定位权限
通知
前台服务类型
Android 14+ while-in-use 限制
```

## 33.5 定时同步

推荐：

```latex
WorkManager PeriodicWorkRequest
```

不要追求精确时间。

## 33.6 精确定时提醒

如果是闹钟、日历：

```latex
AlarmManager exact alarm
```

并处理：

```latex
SCHEDULE_EXACT_ALARM
USE_EXACT_ALARM（Android 13+）
权限检查
降级方案
```

## 33.7 推送后处理任务

短任务：

```latex
直接在推送回调中处理
```

可靠任务：

```latex
WorkManager
```

用户可见长任务：

```latex
ForegroundService
```

**参考链接**：[WorkManager 官方文档](https://developer.android.google.cn/topic/libraries/architecture/workmanager?hl=zh-cn) ｜ [用户发起的数据传输任务](https://developer.android.google.cn/develop/background-work/background-tasks/uidt?hl=zh-cn) ｜ [前台服务类型指南](https://developer.android.google.cn/develop/background-work/services/fgs/service-types?hl=zh-cn) ｜ [AlarmManager 精确闹钟](https://developer.android.google.cn/training/scheduling/alarms?hl=zh-cn#exact)

# 34. 和 IntentService 的关系总结

IntentService 在早期很好用：

```latex
startService
    ↓
后台线程串行处理 Intent
    ↓
处理完自动 stopSelf
```

但现代 Android 中，它的问题是：

```latex
1. 依赖 startService
2. 后台 startService 被 Android 8.0+ 限制
3. 不支持任务约束
4. 不支持可靠重试
5. 不适配 Doze/App Standby
6. 不适合长期任务
```

所以新项目不要再用 IntentService。

**参考链接**：[IntentService 文档（已废弃）](https://developer.android.google.cn/reference/android/app/IntentService?hl=zh-cn) ｜ [从 IntentService 迁移到 WorkManager](https://developer.android.google.cn/topic/libraries/architecture/workmanager/migrating?hl=zh-cn#intentservice)

# 35. 一张简化时间线

```latex
Android 5.0
    JobScheduler 出现，开始鼓励系统调度

Android 6.0
    Doze / App Standby，后台任务会被延迟

Android 7.0
    Doze 加强，部分隐式广播受限

Android 8.0
    后台 Service 限制
    隐式广播限制
    startForegroundService 出现

Android 9.0
    App Standby Buckets
    ForegroundService 权限

Android 10
    后台启动 Activity 限制
    后台定位权限

Android 11
    IntentService 废弃
    权限自动重置/一次性权限等

Android 12
    后台启动 ForegroundService 限制
    精确闹钟权限

Android 13
    通知运行时权限影响 FGS 体验

Android 14
    ForegroundService 类型强制
    精确闹钟更严
    while-in-use 权限限制 FGS

Android 15
    dataSync/mediaProcessing FGS 时长配额
    BOOT_COMPLETED 启动 FGS 更严格

Android 16
    scheduleAtFixedRate 错过任务仅补偿一次
    健康权限迁移至 android.permissions.health
```

# 36. 最后总结

Android 后台限制的核心演进是：

```latex
早期：
App 自己随便跑后台 Service

Android 5.0：
引导使用 JobScheduler

Android 6.0：
Doze / App Standby 限制后台唤醒

Android 8.0：
禁止后台随意启动普通 Service

Android 10：
限制后台启动 Activity

Android 12：
限制后台启动 ForegroundService

Android 14：
前台服务类型和权限强制化

Android 15+：
前台服务运行时长和启动场景继续收紧
```

所以现代 Android 后台任务设计原则是：

```latex
可延迟可靠任务：WorkManager
系统调度任务：JobScheduler
用户可见长任务：ForegroundService
精确时间提醒：AlarmManager + exact alarm 权限
短时间进程内异步：Coroutine / Executor
跨进程服务调用：Bound Service / AIDL
```

一句话概括：

**现在 Android 不鼓励 App 自己“偷偷在后台跑”，而是要求 App 明确告诉系统：这个任务是否用户可见、是否可延迟、是否需要精确时间、是否有权限、是否值得消耗电量。**
