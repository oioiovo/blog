---
slug: activitythread-launch
title: "ActivityThread启动流程"
summary: "ActivityThread是Android中每个APP最开始执行的地方，这里有Java的main入口。"
date: 2023-09-22
tags: [Android, AMS]
dir: android/framework
---
ActivityThread是Android中每个APP最开始执行的地方，这里有Java的main入口。

# main

main函数中，第一行是在做OS对象的初始化，该对象用于完成Android上的Syscall。然后是为当前的用户初始化用户环境(UserEnviroment：提供对外部存储的访问)。之后是创建ActivityThread对象，并调用其attach方法。

```java
public static void main(String[] args) {
    Trace.traceBegin(Trace.TRACE_TAG_ACTIVITY_MANAGER, "ActivityThreadMain");

    // Install selective syscall interception
    AndroidOs.install();
    
	//......

    Environment.initForCurrentUser();

    //......

    Looper.prepareMainLooper();

    //......
    ActivityThread thread = new ActivityThread();
    thread.attach(false, startSeq);

    if (sMainThreadHandler == null) {
        sMainThreadHandler = thread.getHandler();
    }

    //......
    Looper.loop();

    throw new RuntimeException("Main thread loop unexpectedly exited");
}
```

在`thread.attach(false, startSeq)`中，false以为着这不是system_sever进程，而是一个普通的APP，这两者之间的创建流程是不一样的。这里我们先只关注APP的创建。

在attach中，核心代码在于调用ActivityManagerService的attachApplication。这里的第一个参数`mAppThread`是一个ApplicationThread实例，其继承自`IApplicationThread.Stub`。熟悉AIDL的朋友都知道这是一个AIDL的服务端，其实现在APP的ActivityThread内部。所以将其作为`ActivityManagerService.attachApplication`的第一个参数传入，是为了方便后续AMS能够通过ApplicationThread提供的接口，调用APP客户端的一些功能。

```java
@UnsupportedAppUsage
private void attach(boolean system, long startSeq) {
    sCurrentActivityThread = this;
    mConfigurationController = new ConfigurationController(this);
    mSystemThread = system;
    if (!system) {
        //......
        final IActivityManager mgr = ActivityManager.getService();
        try {
            mgr.attachApplication(mAppThread, startSeq);
        } catch (RemoteException ex) {
            throw ex.rethrowFromSystemServer();
        }
        // Watch for getting close to heap limit.
        //......
        });
    } else {
        //......
    }

    ViewRootImpl.ConfigChangedCallback configChangedCallback = (Configuration globalConfig) -> {
        synchronized (mResourcesManager) {
            // We need to apply this change to the resources immediately, because upon returning
            // the view hierarchy will be informed about it.
            if (mResourcesManager.applyConfigurationToResources(globalConfig,
                                                                null /* compat */)) {
                mConfigurationController.updateLocaleListFromAppContext(
                    mInitialApplication.getApplicationContext());

                // This actually changed the resources! Tell everyone about it.
                final Configuration updatedConfig =
                    mConfigurationController.updatePendingConfiguration(globalConfig);
                if (updatedConfig != null) {
                    sendMessage(H.CONFIGURATION_CHANGED, globalConfig);
                    mPendingConfiguration = updatedConfig;
                }
            }
        }
    };
    ViewRootImpl.addConfigCallback(configChangedCallback);
}
```

在AMS的attachApplicaiton，其实现比较复杂，这里我们只抽取其核心的一些代码分段学习。attachApplication中没有什么内容，主要是获取客户端的Pid和Uid。并在加锁的情况下调用attachApplicationLock。

attachApplicationLocked代码就很长了，先从最开始的三个if来看。这其实主要就是做一件事，获取该进程对应的ProcessRecord实例（该实例在startProcessLocked创建，对应的EventsLog是am_proc_start）。如果没有对应的实例，则退出该进程。

```java
@Override
public final void attachApplication(IApplicationThread thread, long startSeq) {
    if (thread == null) {
        throw new SecurityException("Invalid application interface");
    }
    synchronized (this) {
        int callingPid = Binder.getCallingPid();
        final int callingUid = Binder.getCallingUid();
        final long origId = Binder.clearCallingIdentity();
        attachApplicationLocked(thread, callingPid, callingUid, startSeq);
        Binder.restoreCallingIdentity(origId);
    }
}

@GuardedBy("this")
private boolean attachApplicationLocked(@NonNull IApplicationThread thread,
        int pid, int callingUid, long startSeq) {

    // Find the application record that is being attached...  either via
    // the pid if we are running in multiple processes, or just pull the
    // next app record if we are emulating process with anonymous threads.
    ProcessRecord app;
    long startTime = SystemClock.uptimeMillis();
    long bindApplicationTimeMillis;
    if (pid != MY_PID && pid >= 0) {
        synchronized (mPidsSelfLocked) {
            app = mPidsSelfLocked.get(pid);
        }
        //......
    } else {
        app = null;
    }

	// It's possible that process called attachApplication before we got a chance to
    // update the internal state.
    if (app == null && startSeq > 0) {
        //......
    }

    if (app == null) {
        Slog.w(TAG, "No pending application record for pid " + pid
                + " (IApplicationThread " + thread + "); dropping process");
        EventLogTags.writeAmDropProcess(pid);
        if (pid > 0 && pid != MY_PID) {
            killProcessQuiet(pid);
            //TODO: killProcessGroup(app.info.uid, pid);
            // We can't log the app kill info for this process since we don't
            // know who it is, so just skip the logging.
        } else {
            try {
                thread.scheduleExit();
            } catch (Exception e) {
                // Ignore exceptions.
            }
        }
        return false;
    }

	//......
```
