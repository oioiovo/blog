---
slug: android-binder-mechanism
title: "Android Binder机制"
summary: "Binder机制是一种IPC（跨进程通信）方式，其在Android中被广泛运用。framework曾通过Binder进行跨进程调用，应用层则…"
date: 2023-03-25
tags: [Android, Binder]
dir: android/framework
---
Binder机制是一种IPC（跨进程通信）方式，其在Android中被广泛运用。framework曾通过Binder进行跨进程调用，应用层则主要通过AIDL，而AIDL本质上其实也是通过Binder实现。

## ServiceManager

ServiceManager是Android中各个Binder的大管家，或者说是DNS。各个进程通过ServiceManager注册自己的服务，或者获取其他进程服务的代理对象。其底层是通过ioctl与/dev/binder驱动交互来完成这些工作。

首先分析下ServiceManager进程是如何启动的。ServiceManager进程是通过init进程来启动（关于init进程的信息请查询相关资料）。在frameworks/native/cmds/servicemanager/servicemanager.rc中配置了init进程该启动ServiceManager。

```plain
service servicemanager /system/bin/servicemanager
    class core animation
    user system
    group system readproc
    critical
    onrestart setprop servicemanager.ready false
    onrestart restart apexd
    onrestart restart audioserver
    onrestart restart gatekeeperd
    onrestart class_restart --only-enabled main
    onrestart class_restart --only-enabled hal
    onrestart class_restart --only-enabled early_hal
    task_profiles ServiceCapacityLow
    shutdown critical
```

该程序的代码在frameworks/native/cmds/servicemanager/main.cpp中。在下面的代码中可以看到，servicemanager做的第一件事是调用ProcessState::initWithDriver方法获得一个ProcessState对象。

```cpp
int main(int argc, char** argv) {
    if (argc > 2) {
        LOG(FATAL) << "usage: " << argv[0] << " [binder driver]";
    }
    const char* driver = argc == 2 ? argv[1] : "/dev/binder";

    sp<ProcessState> ps = ProcessState::initWithDriver(driver);
    ps->setThreadPoolMaxThreadCount(0);
    ps->setCallRestriction(ProcessState::CallRestriction::FATAL_IF_NOT_ONEWAY);

    sp<ServiceManager> manager = sp<ServiceManager>::make(std::make_unique<Access>());
    if (!manager->addService("manager", manager, false /*allowIsolated*/, IServiceManager::DUMP_FLAG_PRIORITY_DEFAULT).isOk()) {
        LOG(ERROR) << "Could not self register servicemanager";
    }

    IPCThreadState::self()->setTheContextObject(manager);
    ps->becomeContextManager();

    sp<Looper> looper = Looper::prepare(false /*allowNonCallbacks*/);

    BinderCallback::setupTo(looper);
    ClientCallbackCallback::setupTo(looper, manager);
    
    while(true) {
        looper->pollAll(-1);
    }

    // should not be reached
    return EXIT_FAILURE;
}
```
