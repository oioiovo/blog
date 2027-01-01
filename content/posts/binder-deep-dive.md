---
slug: binder-deep-dive
title: "Binder"
summary: "面向 AOSP/Android 平台系统工程师的 Binder 深度解析，涵盖概念、架构、核心流程、关键类、调度机制与常见扩展特性。文中引用…"
date: 2026-07-17
tags: [Android, Binder]
dir: android/framework
---
面向 AOSP/Android 平台系统工程师的 Binder 深度解析，涵盖概念、架构、核心流程、关键类、调度机制与常见扩展特性。文中引用代码可在 `frameworks/native/libs/binder/`、`system/core/rootdir/`、`system/sepolicy/` 等目录找到对应实现。

## 核心概念

- **Binder 驱动** `/dev/binder` `/dev/vndbinder` `/dev/hwbinder`：内核模块 (drivers/android/binder.c) 维护引用计数、事务队列、跨进程对象映射。Android 10+ 支持 **binderfs**，可在 `/dev/binderfs/<instance>/binder` 等挂载点提供多实例命名空间，隔离不同 profile 或容器的 IPC 域。
- **Binder 进程 / 线程状态** `ProcessState`, `IPCThreadState`：分别为进程/线程级用户态封装，负责 mmap 驱动缓冲区、维护句柄表、调度命令循环。
- **Binder 对象模型**：`IBinder` 为抽象接口；`BBinder` 是服务端本地实现；`BpBinder` 是客户端代理；AIDL 生成的 `BnInterface`/`BpInterface` 在其上扩展类型安全。
- **交易 (Transaction)**：一次跨进程方法调用，包含 `binder_transaction_data`、`Parcel` 序列化数据、事务码、标志 (`TF_ONE_WAY` 等)。
- **句柄 (Handle)**：32 位整型索引跨进程引用远端对象；驱动内部以 `struct binder_ref` 跟踪；libbinder 以 `handle_entry` 维护。
- **ServiceManager (Context Manager)**：系统进程中的 Binder 服务注册/查找中枢。普通进程通过 handle 0 与其通信。
- **线程池**：内核按需唤醒 binder 线程处理入站事务；用户态通过 `ProcessState::startThreadPool`、`IPCThreadState::joinThreadPool` 注册。
- **安全属性**：驱动自动附带调用方 PID/UID；SELinux 结合 binder 主题类型；`Binder::setRequestingSid` 控制 SID 传播。

## 架构分层

```mermaid
flowchart TB
    subgraph UserSpace
        direction TB
        App[App / Framework Service]
        AIDL[AIDL Stub / Proxy]
        Libbinder[libbinder C++ / Binder.java]
    end
    Kernel["/dev/binder Driver"]
    ServiceProc[System / Vendor Service Process]

    App --> AIDL --> Libbinder
    Libbinder -->|ioctl BINDER_WRITE_READ| Kernel
    Kernel -->|Wakeup + Copy Data| ServiceProc
    ServiceProc -->|Reply/Oneway| Kernel --> Libbinder --> App
```

关键组件职责

- `frameworks/native/libs/binder/ProcessState.*`：管理驱动 fd、mmap 缓冲区、句柄表、线程池上限；支持多种 binder 驱动 (`initWithDriver`).
- `frameworks/native/libs/binder/IPCThreadState.*`：每线程状态机，封装命令循环、事务发送 (`transact`)、命令分发 (`executeCommand`).
- `frameworks/native/libs/binder/Binder.cpp`：`BBinder` 基类、`Parcel` 读写工具、`BpBinder` 代理逻辑、死亡通知机制。
- `frameworks/native/cmds/servicemanager`：Context manager 实现，维护服务名到 binder 引用映射。
- `frameworks/base/core/java/android/os`：Java Binder 桥接层（`Binder`, `BinderProxy`, `ServiceManager`）。
- `system/core/libutils`：`RefBase`, `sp<>`/`wp<>` 智能指针支撑 binder 生命周期管理。

类关系 (C++)

```mermaid
classDiagram
    class IBinder {
        +transact(code, data, reply, flags)
        +linkToDeath(...)
        +getInterfaceDescriptor()
    }
    class BBinder {
        +onTransact(code, data, reply, flags)
        +setExtension()
    }
    class BpBinder {
        -ObjectManager
        +transact(...)
    }
    class ProcessState {
        +startThreadPool()
        +getStrongProxyForHandle()
    }
    class IPCThreadState {
        +transact(handle, code, data, reply, flags)
        +joinThreadPool()
    }
    class Parcel {
        +writeInt32()
        +readStrongBinder()
    }
    class IServiceManager {
        <<interface>>
    }
    IBinder <|-- BBinder
    IBinder <|-- BpBinder
    ProcessState --> IPCThreadState
    BpBinder --> ProcessState
    BBinder --> Parcel
    IServiceManager <|.. BBinder
    IServiceManager <|.. BpBinder
```

核心流程

### 1. 进程初始化

1. 进程首次调用 `ProcessState::self()` (`ProcessState.cpp`)：
    - `open(driver)` 获取 fd。
    - `mmap` 获得 binder 共享缓冲区。
    - 初始化句柄缓存 `mHandleToObject`。

2. `IPCThreadState::self()` 为线程分配状态对象，记录 `mProcess`、输入输出 `Parcel` 缓冲区。
3. 典型主线程调用 `ProcessState::startThreadPool()` 并在合适位置调用 `IPCThreadState::joinThreadPool()` 加入内核线程池。

### 2. 服务注册 (`addService`)

```mermaid
sequenceDiagram
    participant ServerProc as Service Process
    participant Stub as Service Stub (BBinder)
    participant PS as ProcessState
    participant ITS as IPCThreadState
    participant Driver as Binder Driver
    participant SM as ServiceManager
    ServerProc->>PS: ProcessState::self()
    ServerProc->>PS: startThreadPool()
    ServerProc->>SM: BnServiceManager::addService(name, Stub)
    note over ServerProc: handle=0 (context manager)
    Stub->>ITS: IPCThreadState::transact(handle=0, ADD_SERVICE)
    ITS->>Driver: BC_TRANSACTION (Parcel: name + flat_binder)
    Driver->>SM: BR_TRANSACTION
    SM->>Stub: onTransact(ADD_SERVICE)
    Stub-->>SM: status_t NO_ERROR
    SM-->>Driver: BC_REPLY
    Driver-->>ITS: BR_REPLY
    ITS-->>ServerProc: status OK
```

关键点：

- `flat_binder_object` 嵌入 Parcel，驱动创建 `binder_node`。
- ServiceManager 将名字映射到 `binder_node` handle。
- Vendor/System server 选择不同的 context manager (e.g. `servicemanager`, `hwservicemanager`, `vndservicemanager`).

### 3. 服务发现 (`getService`)

1. 客户端向 handle 0 (`ServiceManager`) 发起 `CHECK_SERVICE` 事务。
2. 驱动返回 `flat_binder_object`，客户端 `BpBinder::create(handle)` 创建代理。
3. AIDL 生成的 `BpInterface` 包装 `sp<IBinder>` 并缓存接口描述符。

### 4. 远程方法调用

```mermaid
sequenceDiagram
    participant App as ClientApp
    participant Bp as Bp#60;Interface#62;
    participant Client as Client IPCThreadState
    participant Driver as Binder Driver
    participant Server as Server IPCThreadState
    participant Bn as Bn#60;Interface#62;/BBinder
    participant Parcel

    App->>Bp: interfaceCall(args)
    Bp->>Parcel: writeInterfaceToken()
    Bp->>Client: transact(handle, code, data, reply, flags)
    Client->>Driver: BC_TRANSACTION
    Driver-->>Client: (if ONEWAY) BC_FREE_BUFFER and return
    Driver->>Server: BR_TRANSACTION (wake binder thread)
    Server->>Bn: onTransact(code, data, reply)
    alt synchronous
        Bn-->>Server: status
        Server->>Driver: BC_REPLY(reply)
        Driver-->>Client: BR_REPLY
        Client-->>Bp: reply Parcel
        Bp-->>App: return value / status_t
    else oneway
        Bn-->>Driver: async complete (no reply)
    end
```

要点：

- `transact` flags：`TF_ONE_WAY`, `TF_CLEAR_BUF`, vendor 私有标志等。
- 调用过程中 `IPCThreadState::talkWithDriver()` 批量写入命令缓冲区，使用 `BINDER_WRITE_READ` ioctl。
- 驱动在服务进程维护 per-thread 待办事务队列，按需拉起线程。

### 5. Binder 线程池调度

1. `ProcessState::setThreadPoolMaxThreadCount(N)` 配置内核可启动的最大懒线程。
2. `IPCThreadState::joinThreadPool(isMain)` 进入循环：
    - 调用 `talkWithDriver()` 阻塞在 ioctl。
    - 收到 `BR_TRANSACTION`、`BR_REPLY` 等命令后，调用 `executeCommand`。

3. 内核依据活跃事务数、等待线程数 `mWaitingForThreads` 触发 `BR_SPAWN_LOOPER`，用户态 `spawnPooledThread` 拉起新线程。

### 6. 死亡通知

```mermaid
sequenceDiagram
    participant Client
    participant Proxy as BpBinder
    participant Driver
    participant Server
    Client->>Proxy: linkToDeath(recipient)
    Proxy->>Driver: BC_REQUEST_DEATH_NOTIFICATION
    Driver-->>Proxy: BC_REPLY (OK)
    Driver--x Server: detects proc exit
    Driver-->>Proxy: BR_DEAD_BINDER
    Proxy->>Client: recipient.binderDied()
    Proxy->>Driver: BC_RELEASE (cleanup)
```

相关实现：`BpBinder::linkToDeath` 维护 `mObituaries`；驱动层 `binder_release` 触发 `BR_DEAD_BINDER`。客户端在回调中不能直接调用阻塞性 binder 操作以免死锁。

### 7. 句柄回收与引用计数

- 强引用增减 (`incStrongHandle`, `decStrongHandle`) 与弱引用 (`incWeakHandle`, `decWeakHandle`) 由 `IPCThreadState` 与驱动通信。
- 驱动维护跨进程强/弱引用计数，用于确定 binder 对象生命周期。
- `ProcessState::expungeHandle` 清理无效 handle。

数据流与内核协议

| 数据结构 | 定义位置 | 作用 |
| --- | --- | --- |
| `binder_transaction_data` | `uapi/linux/android/binder.h` | 传递事务元信息（code、flags、sender_euid、data.ptr.buffer、offsets 等）。 |
| `flat_binder_object` | 同上 | 在 Parcel 中嵌入 Binder 对象或文件描述符。 |
| `binder_write_read` | 同上 | `BINDER_WRITE_READ` ioctl 的参数，封装写入/读取命令缓冲区。 |
| `binder_ptr_cookie` | 同上 | 内核节点与用户态对象之间的映射。 |

常见命令流 (用户态 → 驱动)

- `BC_TRANSACTION`, `BC_REPLY`: 发送事务 / 回复。
- `BC_INCREFS`, `BC_ACQUIRE`: 增加弱/强引用。
- `BC_FREE_BUFFER`: 释放驱动分配的事务缓冲区。
- `BC_REGISTER_LOOPER`, `BC_ENTER_LOOPER`, `BC_EXIT_LOOPER`: 线程池协商。

常见驱动事件 (驱动 → 用户态)

- `BR_TRANSACTION`, `BR_REPLY`: 入站事务 / 回复。
- `BR_TRANSACTION_COMPLETE`: 发送完成通知。
- `BR_ACQUIRE_RESULT`: 引用计数结果。
- `BR_DEAD_BINDER`, `BR_CLEAR_DEATH_NOTIFICATION_DONE`: 死亡通知。
- `BR_SPAWN_LOOPER`: 建议拉起更多线程。

时序图：onTransact 调用栈

```mermaid
sequenceDiagram
    participant Bn as BnInterface::onTransact
    participant Binder as BBinder::transact
    participant IPC as IPCThreadState::executeCommand
    participant Driver

    Bn->>Binder: onTransact(code, data, reply)
    Binder-->>IPC: status_t
    IPC->>Driver: BC_REPLY/BC_FREE_BUFFER
    Driver-->>IPC: BR_TRANSACTION_COMPLETE
    IPC-->>Bn: command loop continues
```

Java 层桥接

- `android/os/Binder`：native `execTransact` 调用 `Parcel` JNI 序列化、分发到 Java Service。
- `android/os/BinderProxy`：持有 native `BpBinder` 指针，方法调用通过 JNI → native `transact`。其 `finalize`/`destroy` 路径会调用 native `BinderProxy::destroy`，从而在 C++ 侧释放引用并触发 `BpBinder::detachObject` 等清理，避免代理泄漏。
- `BinderInternal`：负责线程初始化、`getContextObject` 等辅助。
- Java 层同样区分同步 / 异步，支持 `linkToDeath`、`clearCallingIdentity`。

跨进程安全模型

- PID/UID 注入：驱动写入 `binder_transaction_data.sender_euid/sender_pid`，用户态 `IPCThreadState::getCallingUid/Pid` 读取。
- SELinux：`binder_transaction` 钩子校验 subject 与 object context；`Binder::setRequestingSid` 控制是否附带 SID。
- 权限边界：同一 binder context (system/vendor) 内共享命名空间，跨 context 需通过 HIDL/AIDL 与 hwservicemanager。

## 性能与调优

- **线程池大小**：`persist.sys.binder_threadpool.size` 或调用 `ProcessState::setThreadPoolMaxThreadCount` 调整。
- **延迟检测**：`ProcessState::enableOnewaySpamDetection` 与 `IPCThreadState::SpammingCache` 监控 oneway 滥用。
- **零拷贝优化**：大块数据通过 `Parcel::writeFileDescriptor` + `ashmem`/`memfd` 传递，避免内核复制。
- **事务录制**：`BpBinder::startRecordingBinder` 用于 debug；录制文件可配合 `binder_record_replay` 分析。
- **StrictMode 回溯**：`IPCThreadState::setStrictModePolicy` 与 Java `StrictMode` 协同定位 Binder 阻塞。

扩展场景

- **RPC over Binder**：`RpcSession` 支持基于 binder 接口封装 socket RPC；`BpBinder::isRpcBinder()` 区分。
- **冻结/解冻**：`IPCThreadState::freeze(pid, enabled, timeout_ms)` 控制进程交易冻结，用于 low-power 场景。
- **多服务管理器**：`isVndservicemanagerEnabled()` 及 `initWithDriver` 决定使用 `/dev/binder` 或 `/dev/vndbinder`。
- **WorkSource 传播**：`setCallingWorkSourceUid()` 支持电量统计 attribution。

数据流图：同步调用路径

```mermaid
flowchart LR
    Caller[Client Thread]
    Parceller[Parcel Marshalling]
    ITS[IPCThreadState::transact]
    Driver["/dev/binder"]
    ServerITS[Server IPCThreadState]
    Stub[BBinder::onTransact]
    Reply[Reply Parcel]

    Caller --> Parceller --> ITS --> Driver --> ServerITS --> Stub
    Stub --> ServerITS --> Driver --> ITS --> Reply --> Caller
```

常用调试命令

- `adb shell service list`：列出 ServiceManager 注册记录。
- `adb shell dumpsys -l`：所有可用 `dumpsys` 服务。
- `adb shell dumpsys activity service <name>`：单个服务状态。
- `adb shell cat /sys/kernel/debug/binder/state`：查看驱动内部事务、引用计数、线程队列。
- `adb shell binder_calls_stats`：调用统计。
- `adb shell lshal` / `hwservicemanager`：HAL Binder 服务列表。

常见问题与排查路径

- **死锁**：检查是否在 binder 回调中执行新的同步 binder 调用；使用 `StrictMode#setBinderThreadPolicy` 捕获。
- **线程池耗尽**：`BR_SPAWN_LOOPER` 频繁 → 调整线程池上限或分析长耗时事务。
- **句柄泄漏**：`getBinderProxyCount` 警告；排查未释放的强引用或 binder 服务未死亡。
- **安全拒绝**：SELinux 策略 (`neverallow`) 触发，可查 `dmesg` 中 `avc: denied`。
- **Oneway 滥用**：启用 oneway spam detection，分析 `logcat` 中的节流告警。

参考代码索引

- `frameworks/native/libs/binder/IPCThreadState.cpp`：`talkWithDriver`, `executeCommand` 实现。
- `frameworks/native/libs/binder/ProcessState.cpp`：句柄管理、线程池控制。
- `frameworks/native/libs/binder/BpBinder.cpp`, `BBinder.cpp`：代理/本体生命周期管理。
- `frameworks/base/core/java/android/os/Binder.java`：Java 层 `execTransact` 桥接。
- `system/core/libbinder/ndk`：AIDL NDK (AIBinder) 封装。
- `frameworks/native/cmds/servicemanager`：Context manager 主循环。
- `system/sepolicy/private/service_contexts`：服务名 → SELinux 类型映射。

进一步阅读

- Android Source：`docs/native`、`docs/ideas/service_finder.md`。
- Google I/O 2019 “Binder: A Deep Dive” 演讲。
- Documentation: `Documentation/android/binderfs.txt`（binderfs & namespacing）与 Android 10 及之后的多实例 binder 说明。
- `system/tools/hidl`、`system/tools/aidl` 中关于代码生成的实现详情。

附录：binder 命令速查

| Command | 方向 | 描述 |
| --- | --- | --- |
| `BC_TRANSACTION` | Userspace → Kernel | 发起事务，包含 data/offsets 指针。 |
| `BC_REPLY` | Userspace → Kernel | 同步回复。 |
| `BC_FREE_BUFFER` | Userspace → Kernel | 释放驱动输出缓冲。 |
| `BC_ACQUIRE` / `BC_INCREFS` | Userspace → Kernel | 增强/弱引用。 |
| `BR_TRANSACTION` | Kernel → Userspace | 入站事务，唤醒服务线程。 |
| `BR_REPLY` | Kernel → Userspace | 同步调用返回。 |
| `BR_DEAD_BINDER` | Kernel → Userspace | 目标死亡。 |
| `BR_SPAWN_LOOPER` | Kernel → Userspace | 请求拉起新线程。 |

结语

Binder 是 Android 进程间通信的基石。理解用户态 libbinder、内核驱动与 AIDL 生成代码之间的协同，对于系统服务性能、稳定性与安全性至关重要。本文档可作为深入阅读源码时的导航索引与设计参考。
