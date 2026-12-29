---
slug: android-notes-wip
title: "Android 笔记（更新ing）"
summary: "本文基于AOSP Android 13 (T)"
date: 2023-09-20
tags: [Android, AOSP]
dir: android/framework
---
本文基于AOSP Android 13 (T)

# **通用**

## **源码管理**

Android 项目是由很多个项目构建而成，Google为了方便管理这些项目，开发了repo工具来管理Android项目。在Manifest的xml文件中可以看到Android依赖的项目

### **拉取**

TODO

之后通过./.repo/repo/repo sync -c -j16 2>&1 |tee ../sync.l同步代码

### **编译**

TODO

## **repo 常用命令**

| repo init | 初始化repo仓库 |
| --- | --- |
| repo sync | 同步代码 |
| repo forall -c "git checkout -b ti origin/sprdr_t606_int" | 统一切代码分支 |

# **基础模块**

## **Java Handler/Looper**

Android 在Java层提供了一种消息处理机制，即Handler/Looper。该机制用于在一个线程中循环获取Message、并进行异步处理。

![image](/blog/images/posts/android-notes-wip/001-331398bc.png)

### **基本使用**

| `import android.os.Looper;  public MyThread extends Thread {      Handler handler;          static final int MSG_HELLO_WORLD = 0;          @Override     public void run() {         //准备线程唯一的Looper对象，如果Looper对象已被初始化，则会抛出异常         //在应用开发中，主线程不需要调用这个方法，因为其在APP创建过程中已被初始化过         Looper.prepare();         //通过Looper.myLooper获取之前初始化的Looper对象，并用其构建Handler         handler = new Handler(Looper.myLooper()) {             @Override             public void handleMessage(Message msg){                 switch (msg.what) {                     case MSG_HELLO_WORLD :                         System.out.println("Hello world");                         break;                     default :                         Log.w(TAG, "What happened?");                 }                 //msg.recyle();                 //不需要调用这个，因为当Looper处理完这个消息后，会将该msg放回消息池中                 //注意，即使msg被处理，并放回池中，msg还是处于IN_USE状态                 //此时调用这个虽然不会报错，但多余，如果是在msg处理完这个消息后再调用则会报错                 //所以，猜测该方法的用法应该是在获取一个Message对象后，但不使用这个对象，只是将                 //其放入池中，才可能需要用             }         };         //进入循环，处理消息         Looper.loop();     }          public static void sendSimpleMessage() {         //推荐的获取Message对象的方式，         Message msg = Message.obtain();         msg.what = MSG_HELLO_WORLD ;         handler.sendMessage(msg);     } }` |
| --- |

### **实现**

#### **Message**

![image](/blog/images/posts/android-notes-wip/002-dadb8ee9.png)

Message对象，也即消息。可以携带参数（包括一个int型的what，两个int arg1 arg2和一个Object obj），此外Message对象还是一个链表，Message对象之间通过next进行链接。

通常而言，最佳的创建Message的方式是，Message.obtain()这个方法可从一个静态的消息池中，拿出一个可用的Message对象（如果此时的池为空，则new一个）。每当一个消息处理完后，可以通过调用Message.recycle()方法将消息的数据清空，然后将该对象放回至sPool消息池中。但recycle不是一定能回收Message对象，因为消息池是有上限的（最多50个Message）。

注：Message的FLAG_IN_USA是在msg被放入MessageQueue的队列时，即MessageQueue.enqueueMessage被设置。在Message.obtain()时被清除

| `public static Message obtain() {     synchronized (sPoolSync) {         if (sPool != null) {             Message m = sPool;             sPool = m.next;             m.next = null;             m.flags = 0; // clear in-use flag             sPoolSize--;             return m;         }     }     return new Message(); }  public void recycle() {     //如果在入队以后，或者msg被回收后调用，这里可能会报错     if (isInUse()) {         if (gCheckRecycle) {             throw new IllegalStateException("This message cannot be recycled because it "                                             + "is still in use.");         }         return;     }     recycleUnchecked(); }  @UnsupportedAppUsage     void recycleUnchecked() {     // Mark the message as in use while it remains in the recycled object pool.     // Clear out all other details.     flags = FLAG_IN_USE;              ......      synchronized (sPoolSync) {         if (sPoolSize < MAX_POOL_SIZE) {             next = sPool;             sPool = this;             sPoolSize++;         }     } }` |
| --- |

#### **MessageQueue**

![image](/blog/images/posts/android-notes-wip/003-b79e470d.png)

MessageQueue是一个消息Message（本身是一个无界LinkedList）的管理类，负责Message入队、出队、阻塞唤醒等操作。它按时序将消息插入队列，最小的时间戳将会被首先处理。handler.sendMessage()主要工作就是将需要发送的消息放入该队列中，供Looper使用

在上图中，有个叫Barrier的东西（实质是一个msg.target == null 的Message对象），这其实Android 消息队列里面一个很奇怪的机制。它的作用是阻塞当前同步消息的处理，让Looper去优先处理异步消息，直到Barrier被移除。（这里的同步异步其实不准确，本身都是在Looper所在的线程中处理，其作用只是为了提高某些消息的优先级。即使是优先处理异步消息，不处理同步消息，但实际上，这些所谓的异步消息还是按msg.when的大小顺序执行。）如果没有及时调用MessageQueue.removeSyncBarrier()将导致队列中的所有同步消息不被处理，这可能直接导致APP甚至系统卡死。不过目前这类API并没有提供给APP使用。

在Looper调用MessageQueue.next()时，如果队列没有可用的消息时，将在JNI层通过epoll机制阻塞在mWakeEventFd这个唤醒时间中，直到有新消息入队或者Looper退出循环时，调用MessageQueue.nativeWake()唤醒队列。

这里的没有可用消息具体上可以分为三种情况，三种情况略有不同：

1. 消息队列为空

当消息队列为空，理所应当，此时Looper将在下面的代码无限期阻塞

| `int Looper::pollInner(int timeoutMillis) {     ......      int eventCount = epoll_wait(mEpollFd.get(), eventItems, EPOLL_MAX_EVENTS, timeoutMillis);     ...... }` |
| --- |

2. 消息队列不为空，但处于队列头的消息now < msg.when

此时Looper将在上面的代码处阻塞msg.when - now的时间

| `if (now < msg.when) {     // Next message is not ready.  Set a timeout to wake up when it is ready.     nextPollTimeoutMillis = (int) Math.min(msg.when - now, Integer.MAX_VALUE); }` |
| --- |

3. 消息队列不为空，但队列头是一个Barrier，且队列中没有异步消息

则也会和情况a一样，一直阻塞。有些不同的时，在情况a，只要有新消息入队，就会调用MessageQueue.nativeWake()唤醒Looper。而在情况c，则只有在新入队的消息是队列中最早的异步消息的情况下，才会去唤醒Looper

重要补充：

在MessageQueue中可以看到下面几个native方法

| `private native static long nativeInit(); private native static void nativeDestroy(long ptr); private native void nativePollOnce(long ptr, int timeoutMillis); private native static void nativeWake(long ptr); private native static boolean nativeIsPolling(long ptr); private native static void nativeSetFileDescriptorEvents(long ptr, int fd, int events);` |
| --- |

这几个方法将在JNI层调用NativeMessageQueue相关方法，最终调用底层的Looper对象，system的Looper将通过epoll和eventFd去完成包括阻塞、唤醒等操作。关于/[system](http://aospxref.com/android-13.0.0_r3/xref/system/)/[core](http://aospxref.com/android-13.0.0_r3/xref/system/core/)/[libutils](http://aospxref.com/android-13.0.0_r3/xref/system/core/libutils/)/[Looper.cpp](http://aospxref.com/android-13.0.0_r3/xref/system/core/libutils/Looper.cpp)的实现请参考下面System Looper部分

##### **入队**

入队之前首先会检查msg的target handler是否是null（Looper将通过这个调用相应的handler方法），之后就是检查msg是否正在被使用以及队列是否正在退出。之后就是常规的入队操作，不过这个队列是有序的，里面的msg按msg.when从小到大的顺序排列

| `boolean enqueueMessage(Message msg, long when) {     if (msg.target == null) {         throw new IllegalArgumentException("Message must have a target.");     }      synchronized (this) {         if (msg.isInUse()) {             throw new IllegalStateException(msg + " This message is already in use.");         }          if (mQuitting) {             IllegalStateException e = new IllegalStateException(                 msg.target + " sending message to a Handler on a dead thread");             Log.w(TAG, e.getMessage(), e);             msg.recycle();             return false;         }          msg.markInUse();         msg.when = when;         Message p = mMessages;         boolean needWake;         if (p == null \|\| when == 0 \|\| when < p.when) {             //新的头，如果此时队列是被阻塞的则在之后唤醒它             msg.next = p;             mMessages = msg;             needWake = mBlocked;         } else {             //在队列中间插入消息。通常我们不需要唤醒事件队列直到队列头是一个Barrier，且新消息             //是队列中最早的异步消息             needWake = mBlocked && p.target == null && msg.isAsynchronous();             Message prev;             for (;;) {                 prev = p;                 p = p.next;                 if (p == null \|\| when < p.when) {                     break;                 }                 if (needWake && p.isAsynchronous()) {                     needWake = false;                 }             }             msg.next = p; // invariant: p == prev.next             prev.next = msg;         }          // We can assume mPtr != 0 because mQuitting is false.         if (needWake) {             nativeWake(mPtr);  //唤醒被阻塞的队列         }     }     return true; }` |
| --- |

##### **出队**

消息出队，首先会在循环中调用nativePollOnce，这个方法会在JNI层调用System Looper的pollOnce方法。这个方法可能导致阻塞。第二个参数nextPollTimeoutMillis，代表了阻塞的超时时间。如果此时到达超时时间，或者事件队列中有事件则会继续往下执行。

nativePollOnce之后，首先会判断消息头是否是一个Barrier，如果是一个Barrier则查找出一个异步消息。之后判断消息是否null（这可能是队列为空；或者消息头为Barrier，但没找到异步消息）。如果不为空，则判断now < msg.when，这意味着，当前的消息是否是在以后处理，如果需要在以后处理，则设置下一次nativePollOnce的等待超时时间为两者的差值。反之则从队列中取出该消息，返回给Looper处理。另外如果是队列为空，或者是消息头为Barrier，但没找到异步消息的情况，那么将下一次的等待超时时间设为-1（无限期等待）

| `Message next() {     //如果消息循环已经退出或者被放弃，就直接在这返回     //如果应用尝试在退出后重启一个looper，就会发生这种情况     //这是不支持的     final long ptr = mPtr;     if (ptr == 0) {         return null;     }      int pendingIdleHandlerCount = -1; // -1 待执行IdleHandler数量 只在第一次初始化时遍历     int nextPollTimeoutMillis = 0;  //下一次循环中调用nativePollOnce的阻塞超时时间     for (;;) {         if (nextPollTimeoutMillis != 0) {             Binder.flushPendingCommands();         }          nativePollOnce(ptr, nextPollTimeoutMillis);          synchronized (this) {             //尝试检索下一条消息。如果找到则返回             final long now = SystemClock.uptimeMillis();             Message prevMsg = null;             Message msg = mMessages;             if (msg != null && msg.target == null) {                 //被Barrier阻碍，不再处理同步消息。在队列中查找一个异步消息                 do {                     prevMsg = msg;                     msg = msg.next;                 } while (msg != null && !msg.isAsynchronous());             }             if (msg != null) {                 if (now < msg.when) {                     //下一条消息还没准备好，设置一个超时时间在它准备好后唤醒队列                     nextPollTimeoutMillis = (int) Math.min(msg.when - now, Integer.MAX_VALUE);                 } else {                     //找到一个可处理的消息                     mBlocked = false;                     if (prevMsg != null) {                         prevMsg.next = msg.next;                     } else {                         mMessages = msg.next;                     }                     msg.next = null;                     if (DEBUG) Log.v(TAG, "Returning message: " + msg);                     msg.markInUse();                     return msg;                 }             } else {                 // 队列中没有可用的消息（空队列，或者是一个Barrier开头且无异步消息的队列）                 nextPollTimeoutMillis = -1;             }              // Process the quit message now that all pending messages have been handled.             if (mQuitting) {                 dispose();                 return null;             }              //如果是第一次空闲, 那么获取需要运行的IdleHandler的数量             //IdleHandler只有在队列为空，或者队列头（可能是一个Barrier）由于要在未来处理时才运行             if (pendingIdleHandlerCount < 0                 && (mMessages == null \|\| now < mMessages.when)) {                 pendingIdleHandlerCount = mIdleHandlers.size();             }             if (pendingIdleHandlerCount <= 0) {                 //没有要运行的IdleHandler，循环并且等待一会                 mBlocked = true;                 continue;             }              if (mPendingIdleHandlers == null) {                 mPendingIdleHandlers = new IdleHandler[Math.max(pendingIdleHandlerCount, 4)];             }             mPendingIdleHandlers = mIdleHandlers.toArray(mPendingIdleHandlers);         }          //运行IdleHandler         //我们只在外层的for(;;)循环第一次遍历的时候会到达这个代码块         for (int i = 0; i < pendingIdleHandlerCount; i++) {             final IdleHandler idler = mPendingIdleHandlers[i];             mPendingIdleHandlers[i] = null; //释放到这个Handler的引用              boolean keep = false;             try {                 keep = idler.queueIdle(); //该方法的返回值代表着它是否只运行一次就被移除             } catch (Throwable t) {                 Log.wtf(TAG, "IdleHandler threw exception", t);             }              if (!keep) {                 synchronized (this) {                     mIdleHandlers.remove(idler);                 }             }         }          //重置待执行的IdleHandler数量为0，所以我们不再会运行它们         pendingIdleHandlerCount = 0;          //当调用一个IdleHandler，一个新的Message可能已经被派发         //所以不再等待，返回并再次查找待处理的消息         nextPollTimeoutMillis = 0;     } }` |
| --- |

#### **Handler**

![image](/blog/images/posts/android-notes-wip/004-fcb6cd87.png)

Handler定义了一些和消息的发送、删除、处理相关的方法。对于消息的发送，主要分为send*、post*两种，前者用于发送在子类实现的handleMessage中处理的方法，后者用于发送一个带Runable回调的方法。

##### **send***

send*方法都是和发送消息相关的方法，通过调用不同的重载实现，可以控制消息的处理时机。并最终将消息放入队列中。

| `public final boolean sendMessage(@NonNull Message msg) {     return sendMessageDelayed(msg, 0); }  public final boolean sendMessageDelayed(@NonNull Message msg, long delayMillis) {     if (delayMillis < 0) {         delayMillis = 0;     }     return sendMessageAtTime(msg, SystemClock.uptimeMillis() + delayMillis); }  public boolean sendMessageAtTime(@NonNull Message msg, long uptimeMillis) {     MessageQueue queue = mQueue;     if (queue == null) {         RuntimeException e = new RuntimeException(                 this + " sendMessageAtTime() called with no mQueue");         Log.w("Looper", e.getMessage(), e);         return false;     }     return enqueueMessage(queue, msg, uptimeMillis); }  private boolean enqueueMessage(@NonNull MessageQueue queue, @NonNull Message msg,         long uptimeMillis) {     msg.target = this;     msg.workSourceUid = ThreadLocalWorkSource.getUid();      if (mAsynchronous) {         msg.setAsynchronous(true);     }     return queue.enqueueMessage(msg, uptimeMillis); }` |
| --- |

##### **post***

post*方法类似于send*方法，也有许多重载实现用于控制消息处理时机。略微不同点在于，调用post*只需传入一个Runnable对象，handler会自己从消息池中取出一个消息，并将该对象作为其callback参数。最会通过send*方法将该消息入队。

| `public final boolean post(@NonNull Runnable r) {     return sendMessageDelayed(getPostMessage(r), 0); }  private static Message getPostMessage(Runnable r) {     Message m = Message.obtain();     m.callback = r;     return m; }` |
| --- |

##### **dispatchMessage**

Message的实际处理方法。在这里，如果消息是带Runnable回调参数的，则直接调用该回调的run方法。否则由子类实现的handleMessage去决定如何处理。

| `public void dispatchMessage(@NonNull Message msg) {     if (msg.callback != null) {         handleCallback(msg);     } else {         if (mCallback != null) {             if (mCallback.handleMessage(msg)) {                 return;             }         }         handleMessage(msg);     } }  private static void handleCallback(Message message) {     message.callback.run(); }  /**  * Subclasses must implement this to receive messages.  */ public void handleMessage(@NonNull Message msg) {     //子类实现 }` |
| --- |

#### **Looper**

Looper是一个ThreadLocal管理的变量，每个线程所拥有的Looper都是不同的。其核心代码就是在调用Looper.loop后，使线程无限循环处理消息。

| `public static void loop() {     final Looper me = myLooper();     if (me == null) {         throw new RuntimeException("No Looper; Looper.prepare() wasn't called on this thread.");     }      me.mInLoop = true;     ......          for (;;) {         if (!loopOnce(me, ident, thresholdOverride)) {             return;         }     } }` |
| --- |

除去和日志、性能追踪相关的代码。Looper.loopOnce()的工作极其简单，只是将从MessageQueue中获取到的消息，派发给消息对应的Handler进行处理。

| `private static boolean loopOnce(final Looper me,             final long ident, final int thresholdOverride) {         Message msg = me.mQueue.next(); // might block         ......         ......         try {             msg.target.dispatchMessage(msg);  //将消息派发给相应的Handler进行处理             ......         } catch (Exception exception) {             ......             throw exception;         } finally {             ......         }          ......          msg.recycleUnchecked();  //处理完后回收          return true;     }` |
| --- |

## **C++ AHandler/ALooper**

AHandler 是Android 在C++层的一种类似于Java Handler的消息机制。由AMessage、AHandler、ALooper和ALooperRoster组成。

### **消息派发**

ALooper持有一个线程，会在这个线程里面持续调用ALooper的loop方法。在loop中，先是判断事件队列是否为空，如果为空则阻塞当前线程直至post进一个新的消息。之后是检查event是否是延迟执行的，如果是阻塞线程直至超时或者被signal。如果是要及时处理的事件，则将其从消息队列中取出，并调用AMessage的deliver()去处理这个消息。

| `bool ALooper::loop() {     Event event;      {         Mutex::Autolock autoLock(mLock);         if (mThread == NULL && !mRunningLocally) {             return false;         }         if (mEventQueue.empty()) {             mQueueChangedCondition.wait(mLock);             return true;         }         int64_t whenUs = (*mEventQueue.begin()).mWhenUs;         int64_t nowUs = GetNowUs();          if (whenUs > nowUs) {             int64_t delayUs = whenUs - nowUs;             if (delayUs > INT64_MAX / 1000) {                 delayUs = INT64_MAX / 1000;             }             mQueueChangedCondition.waitRelative(mLock, delayUs * 1000ll);              return true;         }          event = *mEventQueue.begin();         mEventQueue.erase(mEventQueue.begin());     }      event.mMessage->deliver();     return true; }` |
| --- |

AMessage构造时会传入两个参数，一个是无符号整型的what，另一个则AHandler对象。当调用deliver()就会去执行AHandler对象的deliverMessage(AMessage)，并将自身作为参数传递给AHandler处理。

AHandler中的deliverMessage方法已经在AHandler.cpp中被定义了，其功能是调用Handler实际实现的onMessageReceived()。

| `void AHandler::deliverMessage(const sp<AMessage> &msg) {     onMessageReceived(msg);     mMessageCounter++;     ...... }` |
| --- |

### **消息提交**

消息的提交是通过创建一个AMessage对象，并调用其post方法。(new AMessage(int, AHandler))->post()

这里面的第一个参数是自己定义的消息常量，第二个即为处理这个消息的Handler。在创建消息时，会通过setTarget，用Handler的id、Looper初始化Message对象。之后在post方法中调用，Looper的post

### **注册AHandler**

Handler对象在创建后需要在Looper中的ALooperRoster注册。Handler注册后会获得一个id。并在设置ID时会将Looper对象设置到其mLooper中。

## **System Looper**

除了java层的Looper和C++层的Alooper机制外，Android的system/core下还有一种依赖epoll机制的Looper

### **初始化**

TODO

**init进程**

## **Zygote 启动流程**

Android 在用户空间首先会去执行init进程，init的进程主要负责挂载文件系统、配置SELinux策略和从init.rc中启动一些重要的服务

在init.rc中，会引入init.zygote64.rc中定义的zygote服务，并在zygote-start触发时启动这个服务。

| `service zygote /system/bin/app_process64 -Xzygote /system/bin --zygote --start-system-server 	class main 	priority -20 	user root 	group root readproc reserved_disk 	socket zygote stream 660 root system 	socket usap_pool_primary stream 660 root system 	onrestart exec_background - system system -- /system/bin/vdc volume abort_fuse 	onrestart write /sys/power/state on 	onrestart restart audioserver 	onrestart restart cameraserver 	onrestart restart media 	onrestart restart netd 	onrestart restart wificond 	writepid /dev/cpuset/foreground/tasks 	critical window=${zygote.critical_window.minute:-off} target=zygote-fatal` |
| --- |

可以看到，这个服务是去执行/system/bin/app_process64这个程序。这个程序是由frameworks/base/cmds/app_process/app_main.cpp编译而来。

| `// app_main.cpp int main(int argc, char* const argv[]) {     AppRuntime runtime(argv[0], computeArgBlockSize(argc, argv));     // Process command line arguments     // ignore argv[0]     argc--;     argv++;      const char* spaced_commands[] = { "-cp", "-classpath" };     // Allow "spaced commands" to be succeeded by exactly 1 argument (regardless of -s).     bool known_command = false;      int i;     for (i = 0; i < argc; i++) {         if (known_command == true) {             runtime.addOption(strdup(argv[i]));             // The static analyzer gets upset that we don't ever free the above             // string. Since the allocation is from main, leaking it doesn't seem             // problematic. NOLINTNEXTLINE             ALOGV("app_process main add known option '%s'", argv[i]);             known_command = false;             continue;         }          for (int j = 0;             j < static_cast<int>(sizeof(spaced_commands) / sizeof(spaced_commands[0]));             ++j) {                 if (strcmp(argv[i], spaced_commands[j]) == 0) {                     known_command = true;                     ALOGV("app_process main found known command '%s'", argv[i]);                 }             }          if (argv[i][0] != '-') {             break;         }         if (argv[i][1] == '-' && argv[i][2] == 0) {             ++i; // Skip --.             break;         }          runtime.addOption(strdup(argv[i]));         // The static analyzer gets upset that we don't ever free the above         // string. Since the allocation is from main, leaking it doesn't seem         // problematic. NOLINTNEXTLINE         ALOGV("app_process main add option '%s'", argv[i]);     }      // Parse runtime arguments.  Stop at first unrecognized option.     bool zygote = false;     bool startSystemServer = false;     bool application = false;     String8 niceName;     String8 className;      ++i;  // Skip unused "parent dir" argument.     while (i < argc) {         const char* arg = argv[i++];         if (strcmp(arg, "--zygote") == 0) {             zygote = true;             niceName = ZYGOTE_NICE_NAME;         } else if (strcmp(arg, "--start-system-server") == 0) {             startSystemServer = true;         } else if (strcmp(arg, "--application") == 0) {             application = true;         } else if (strncmp(arg, "--nice-name=", 12) == 0) {             niceName.setTo(arg + 12);         } else if (strncmp(arg, "--", 2) != 0) {             className.setTo(arg);             break;         } else {             --i;             break;         }     }      Vector<String8> args;     if (!className.isEmpty()) {         args.add(application ? String8("application") : String8("tool"));         runtime.setClassNameAndArgs(className, argc - i, argv + i);          if (!LOG_NDEBUG) {             String8 restOfArgs;             char* const* argv_new = argv + i;             int argc_new = argc - i;             for (int k = 0; k < argc_new; ++k) {                 restOfArgs.append("\"");                 restOfArgs.append(argv_new[k]);                 restOfArgs.append("\" ");         }             ALOGV("Class name = %s, args = %s", className.string(), restOfArgs.string());         }         } else {             // We're in zygote mode.             maybeCreateDalvikCache();              if (startSystemServer) {             args.add(String8("start-system-server"));         }              char prop[PROP_VALUE_MAX];             if (property_get(ABI_LIST_PROPERTY, prop, NULL) == 0) {             LOG_ALWAYS_FATAL("app_process: Unable to determine ABI list from property %s.",             ABI_LIST_PROPERTY);             return 11;         }              String8 abiFlag("--abi-list=");             abiFlag.append(prop);             args.add(abiFlag);              // In zygote mode, pass all remaining arguments to the zygote             // main() method.             for (; i < argc; ++i) {             args.add(String8(argv[i]));         }         }              if (!niceName.isEmpty()) {             runtime.setArgv0(niceName.string(), true /* setProcName */);         }              if (zygote) {             runtime.start("com.android.internal.os.ZygoteInit", args, zygote);         } else if (className) {             runtime.start("com.android.internal.os.RuntimeInit", args, zygote);         } else {             fprintf(stderr, "Error: no class name or --zygote supplied.\n");             app_usage();             LOG_ALWAYS_FATAL("app_process: no class name or --zygote supplied.");         }         }` |
| --- |

app_process首先会创建AndroidRuntime，并将--或者非-参数之前的参数（即-Xzygote）加入AndroidRuntime的option中。紧接着跳过parent dir（/system/bin）解析后面的参数，并执行AndroidRuntime.start，去启动相应的Java进程。

| `// ZygoteInit.java public static void main(String[] argv) {         ZygoteServer zygoteServer = null;          // Mark zygote start. This ensures that thread creation will throw         // an error.         ZygoteHooks.startZygoteNoThreadCreation();          // Zygote goes into its own process group.         try {             Os.setpgid(0, 0);         } catch (ErrnoException ex) {             throw new RuntimeException("Failed to setpgid(0,0)", ex);         }          Runnable caller;         try {             // Store now for StatsLogging later.             final long startTime = SystemClock.elapsedRealtime();             final boolean isRuntimeRestarted = "1".equals(                     SystemProperties.get("sys.boot_completed"));              String bootTimeTag = Process.is64Bit() ? "Zygote64Timing" : "Zygote32Timing";             TimingsTraceLog bootTimingsTraceLog = new TimingsTraceLog(bootTimeTag,                     Trace.TRACE_TAG_DALVIK);             bootTimingsTraceLog.traceBegin("ZygoteInit");             RuntimeInit.preForkInit();              boolean startSystemServer = false;             String zygoteSocketName = "zygote";             String abiList = null;             boolean enableLazyPreload = false;             for (int i = 1; i < argv.length; i++) {                 if ("start-system-server".equals(argv[i])) {                     startSystemServer = true;                 } else if ("--enable-lazy-preload".equals(argv[i])) {                     enableLazyPreload = true;                 } else if (argv[i].startsWith(ABI_LIST_ARG)) {                     abiList = argv[i].substring(ABI_LIST_ARG.length());                 } else if (argv[i].startsWith(SOCKET_NAME_ARG)) {                     zygoteSocketName = argv[i].substring(SOCKET_NAME_ARG.length());                 } else {                     throw new RuntimeException("Unknown command line argument: " + argv[i]);                 }             }              final boolean isPrimaryZygote = zygoteSocketName.equals(Zygote.PRIMARY_SOCKET_NAME);             if (!isRuntimeRestarted) {                 if (isPrimaryZygote) {                     FrameworkStatsLog.write(FrameworkStatsLog.BOOT_TIME_EVENT_ELAPSED_TIME_REPORTED,                             BOOT_TIME_EVENT_ELAPSED_TIME__EVENT__ZYGOTE_INIT_START,                             startTime);                 } else if (zygoteSocketName.equals(Zygote.SECONDARY_SOCKET_NAME)) {                     FrameworkStatsLog.write(FrameworkStatsLog.BOOT_TIME_EVENT_ELAPSED_TIME_REPORTED,                             BOOT_TIME_EVENT_ELAPSED_TIME__EVENT__SECONDARY_ZYGOTE_INIT_START,                             startTime);                 }             }              if (abiList == null) {                 throw new RuntimeException("No ABI list supplied.");             }              // In some configurations, we avoid preloading resources and classes eagerly.             // In such cases, we will preload things prior to our first fork.             if (!enableLazyPreload) {                 bootTimingsTraceLog.traceBegin("ZygotePreload");                 EventLog.writeEvent(LOG_BOOT_PROGRESS_PRELOAD_START,                         SystemClock.uptimeMillis());                 preload(bootTimingsTraceLog);                 EventLog.writeEvent(LOG_BOOT_PROGRESS_PRELOAD_END,                         SystemClock.uptimeMillis());                 bootTimingsTraceLog.traceEnd(); // ZygotePreload             }              // Do an initial gc to clean up after startup             bootTimingsTraceLog.traceBegin("PostZygoteInitGC");             gcAndFinalize();             bootTimingsTraceLog.traceEnd(); // PostZygoteInitGC              bootTimingsTraceLog.traceEnd(); // ZygoteInit              Zygote.initNativeState(isPrimaryZygote);              ZygoteHooks.stopZygoteNoThreadCreation();              zygoteServer = new ZygoteServer(isPrimaryZygote);              if (startSystemServer) {                 Runnable r = forkSystemServer(abiList, zygoteSocketName, zygoteServer);                  // {@code r == null} in the parent (zygote) process, and {@code r != null} in the                 // child (system_server) process.                 if (r != null) {                     r.run();                     return;                 }             }              Log.i(TAG, "Accepting command socket connections");              // The select loop returns early in the child process after a fork and             // loops forever in the zygote.             caller = zygoteServer.runSelectLoop(abiList);         } catch (Throwable ex) {             Log.e(TAG, "System zygote died with fatal exception", ex);             throw ex;         } finally {             if (zygoteServer != null) {                 zygoteServer.closeServerSocket();             }         }          // We're in the child process and have exited the select loop. Proceed to execute the         // command.         if (caller != null) {             caller.run();         }     }` |
| --- |

ZygoteInit，顾名思义，其工作内容就是完成Zygote的初始化。首先会设置自己的进程GroupID，之后再预加载一下库和字体资源到内存，加快后续app的启动。之后再完成本地状态的初始化（这里的native方法没找到，不清楚具体初始化了什么），然后创建一个ZygoteServer对象。这个对象在创建时会使用init.rc脚本创建的文件描述符去创建一个LocalServerSocket。紧接着去fork出SystemServer进程，SystemServer将会创建Android的各个重要Service。之后Zygote在调用runSelectLoop，进入到等待fork子进程命名的循环之中，至此Zygote的大致流程就完成了

其大致流程可用下图表示

![image](/blog/images/posts/android-notes-wip/005-df57dee3.png)

## **SystemServer：TODO**

SystemServer是一个Java进程，会启动Android中的各种Service（Java）。例如AudioService，就是由它启动。通过调用AudioService.Lifecycle的onstart方法，将AudioService注册到ServiceManager中供其他进程使用。

## **Binder 机制 （重要）**

Binder机制是一种IPC（跨进程通信）方式，其在Android中被广泛运用。framework层通过Binder进行跨进程调用，应用层则主要通过AIDL，而AIDL本质上其实也是通过Binder实现。

### **ServiceManager**

#### **启动流程**

ServiceManager是Android中各个Binder的大管家，或者说是DNS。各个进程通过ServiceManager注册自己的服务，或者获取其他进程服务的代理对象。其底层是通过ioctl与/dev/binder驱动交互来完成这些工作。

首先分析下ServiceManager进程是如何启动的。ServiceManager进程是通过init进程来启动（关于init进程的信息请查询相关资料）。在frameworks/native/cmds/servicemanager/servicemanager.rc中配置了init进程该启动ServiceManager。

| `//frameworks/native/cmds/servicemanager/servicemanager.rc service servicemanager /system/bin/servicemanager 	class core animation 	user system 	group system readproc 	critical 	onrestart setprop servicemanager.ready false 	onrestart restart apexd 	onrestart restart audioserver 	onrestart restart gatekeeperd 	onrestart class_restart --only-enabled main 	onrestart class_restart --only-enabled hal 	onrestart class_restart --only-enabled early_hal 	task_profiles ServiceCapacityLow 	shutdown critical` |
| --- |

该程序的代码在frameworks/native/cmds/servicemanager/main.cpp中。在下面的代码中可以看到，servicemanager做的第一件事是调用ProcessState::initWithDriver方法获得一个ProcessState对象。

| `//frameworks/native/cmds/servicemanager/main.cpp int main(int argc, char** argv) {     if (argc > 2) {      }     const char* driver = argc == 2 ? argv[1] : "/dev/binder";      sp<ProcessState> ps = ProcessState::initWithDriver(driver);     ps->setThreadPoolMaxThreadCount(0);     ps->setCallRestriction(ProcessState::CallRestriction::FATAL_IF_NOT_ONEWAY);      sp<ServiceManager> manager = sp<ServiceManager>::make(std::make_unique<Access>());     if (!manager->addService("manager", manager, false /*allowIsolated*/, IServiceManager::DUMP_FLAG_PRIORITY_DEFAULT).isOk()) {         LOG(ERROR) << "Could not self register servicemanager";     }      IPCThreadState::self()->setTheContextObject(manager);     ps->becomeContextManager();      sp<Looper> looper = Looper::prepare(false /*allowNonCallbacks*/);      BinderCallback::setupTo(looper);     ClientCallbackCallback::setupTo(looper, manager);      while(true) {         looper->pollAll(-1);     }      // should not be reached     return EXIT_FAILURE; }` |
| --- |

initWithDriver实际执行的是init方法，这里面的主要工作是打开

| `sp<ProcessState> ProcessState::init(const char *driver, bool requireDefault) {     if (driver == nullptr) {         std::lock_guard<std::mutex> l(gProcessMutex);         if (gProcess) {             verifyNotForked(gProcess->mForked);         }         return gProcess;     }      [[clang::no_destroy]] static std::once_flag gProcessOnce;     std::call_once(gProcessOnce, [&](){         if (access(driver, R_OK) == -1) {             ALOGE("Binder driver %s is unavailable. Using /dev/binder instead.", driver);             driver = "/dev/binder";         }          // we must install these before instantiating the gProcess object,         // otherwise this would race with creating it, and there could be the         // possibility of an invalid gProcess object forked by another thread         // before these are installed         int ret = pthread_atfork(ProcessState::onFork, ProcessState::parentPostFork,                                  ProcessState::childPostFork);         LOG_ALWAYS_FATAL_IF(ret != 0, "pthread_atfork error %s", strerror(ret));          std::lock_guard<std::mutex> l(gProcessMutex);         gProcess = sp<ProcessState>::make(driver);     });      if (requireDefault) {         // Detect if we are trying to initialize with a different driver, and         // consider that an error. ProcessState will only be initialized once above.         LOG_ALWAYS_FATAL_IF(gProcess->getDriverName() != driver,                             "ProcessState was already initialized with %s,"                             " can't initialize with %s.",                             gProcess->getDriverName().c_str(), driver);     }      verifyNotForked(gProcess->mForked);     return gProcess; }` |
| --- |

## **常用adb命令**

| 查看当前Activity的全限定类名 | adb shell "dumpsys window \| grep mCurrentFocus" |
| --- | --- |
| 获取系统属性 | adb shell getprop |
| 打印日志 | adb logcat |
| 查看版本信息 | adb shell "dumpsys package com.android.contacts \| grep versionName" |
| 设置电量百分比 | adb shell dumpsys battery set level 100 |

# **多媒体模块**

## **媒体播放器 MediaPlayer**

MediaPlayer 是Android提供的一组高度封装的用于播放媒体资源的API

### **基本使用**

MediaPlayer使用uri标识一个媒体资源，对于本地资源也可以直接使用id进行访问

#### **本地资源**

| `MediaPlayer mediaPlayer = MediaPlayer.create(context, R.raw.sound_file_1); mediaPlayer.start(); // no need to call prepare(); create() does that for you` |
| --- |

#### **内部URI**

当你需要使用ContentProvider打开一个，可以使用带Context参数的setDataSource

| `Uri myUri = ....; // initialize Uri here MediaPlayer mediaPlayer = new MediaPlayer(); mediaPlayer.setAudioStreamType(AudioManager.STREAM_MUSIC); mediaPlayer.setDataSource(getApplicationContext(), myUri); mediaPlayer.prepare(); mediaPlayer.start();` |
| --- |

#### **网络资源**

流式媒体文件，在这里应该是可以渐进式下载的

| `String url = "http://........"; // your URL here MediaPlayer mediaPlayer = new MediaPlayer(); mediaPlayer.setAudioStreamType(AudioManager.STREAM_MUSIC); mediaPlayer.setDataSource(url); mediaPlayer.prepare(); // might take long! (for buffering, etc) mediaPlayer.start();` |
| --- |

prepare可能会准备较长时间，不要在UI线程中使用，或者使用prepareAsync。如果你使用的是prepareAsync，你需要实现[MediaPlayer.OnPreparedListener](https://developer.android.google.cn/reference/android/media/MediaPlayer.OnPreparedListener?hl=zh-cn)监听器

#### **资源释放**

MediaPlayer会占用系统资源，在使用完毕后，请及时释放

| `mediaPlayer.release(); mediaPlayer = null;` |
| --- |

#### **状态图**

![image](/blog/images/posts/android-notes-wip/006-6d4e33d5.png)

#### **使用注意事项**

1. 请勿某个状态调用不支持的方法，会抛出异常
2. prepare方法可能会准备很长时间，建议使用prepareAsyn
3. 一定要调用release，释放系统资源

### **源码分析**

#### **JNI 初始化**

MediaPlayer的功能很多是依靠native层的来实现的，所有在加载MediaPlayer类时，会首先加载media_jni，并执行其初始化方法。

| `static {     System.loadLibArary("media_jni");     native_init(); }` |
| --- |

首先来看下native_init的做了什么。这是一个native方法，MediaPlayer的JNI实现在android_media_MediaPlayer.cpp中。

| `// This function gets some field IDs, which in turn causes class initialization. // It is called from a static block in MediaPlayer, which won't run until the // first time an instance of this class is used. static void android_media_MediaPlayer_native_init(JNIEnv *env) {     // 初始化fields     ......          // Modular DRM         FIND_CLASS(clazz, "android/media/MediaDrm$MediaDrmStateException");     if (clazz) {         GET_METHOD_ID(gStateExceptionFields.init, clazz, "<init>", "(ILjava/lang/String;)V");         gStateExceptionFields.classId = static_cast<jclass>(env->NewGlobalRef(clazz));          env->DeleteLocalRef(clazz);     } else {         ALOGE("JNI android_media_MediaPlayer_native_init couldn't "             "get clazz android/media/MediaDrm$MediaDrmStateException");     }      gPlaybackParamsFields.init(env);     gSyncParamsFields.init(env);     gVolumeShaperFields.init(env); }` |
| --- |

这里面主要都是在将Java层的方法，变量填充到JNI中的fields中，没啥实际内容。

#### **MediaPlayer 创建**

实际使用MediaPlayer，有两种方式创建MediaPlayer对象。一种是通过create方法创建，另一种是直接new一个MediaPlayer对象。

| `public MediaPlayer() {     this(AudioSystem.AUDIO_SESSION_ALLOCATE); }  private MediaPlayer(int sessionId) {     super(new AudioAttributes.Builder().build(),           AudioPlaybackConfiguration.PLAYER_TYPE_JAM_MEDIAPLAYER);  	Looper looper; 	if ((looper = Looper.myLooper()) != null) { 	    mEventHandler = new EventHandler(this, looper); 	} else if ((looper = Looper.getMainLooper()) != null) { 	    mEventHandler = new EventHandler(this, looper); 	} else { 	    mEventHandler = null; 	} 	 	mTimeProvider = new TimeProvider(this); 	mOpenSubtitleSources = new Vector<InputStream>(); 	 	AttributionSource attributionSource = AttributionSource.myAttributionSource(); 	// set the package name to empty if it was null 	if (attributionSource.getPackageName() == null) { 	    attributionSource = attributionSource.withPackageName(""); 	} 	 	/* Native setup requires a weak reference to our object. 	* It's easier to create it here than in C++. 	*/ 	try (ScopedParcelState attributionSourceState = attributionSource.asScopedParcelState()) { 	    native_setup(new WeakReference<MediaPlayer>(this), attributionSourceState.getParcel()); 	} 	 	baseRegisterPlayer(sessionId); }` |
| --- |

首先看下MediaPlayer的构造函数。Player有两个构造函数，一个是无参构造，另一个是带sessionId的有参构造。MediaPlayer的创建必须要指定一个sessionId，这个sessionId一般是通过AudioSystem.newAudioSessionId() 来获取。接着创建一个EventHandler，这个Handler将在底层调用notify回传回传消息，并最终调用Java层MediaPlayer的postEventFromNative时，处理其中的消息。

接下来就是调用native_setup，到C++层去完成MediaPlayer的创建工作了。这里将Java层的MediaPlayer对象作为一个弱引用和attributionSource一起传入JNI的native_setup方法中。

| `static void android_media_MediaPlayer_native_setup(JNIEnv *env, jobject thiz, jobject weak_this, jobject jAttributionSource) {     ALOGV("native_setup");      Parcel* parcel = parcelForJavaObject(env, jAttributionSource);     android::content::AttributionSourceState attributionSource;     attributionSource.readFromParcel(parcel);     sp<MediaPlayer> mp = new MediaPlayer(attributionSource);     if (mp == NULL) {         jniThrowException(env, "java/lang/RuntimeException", "Out of memory");         return;     }      // create new listener and give it to MediaPlayer     sp<JNIMediaPlayerListener> listener = new JNIMediaPlayerListener(env, thiz, weak_this);     mp->setListener(listener);      // Stow our new C++ MediaPlayer in an opaque field in the Java object.     setMediaPlayer(env, thiz, mp); }` |
| --- |

在native_setup中，主要是创建native层的MediaPlayer对象，并将之前Java层的MediaPlayer的弱引用设置为该对象的监听器。最后将该对象的指针保存到Java-MediaPlayer对象的mNativeContext中。

**MediaPlayer 设置数据源**

在创建MediaPlayer后，需要去设置一个数据源以供播放器播放。setDataSource有很多个重载方法，但基本都会走到下面这个方法里面。

| Javaprivate void setDataSource(String path, String[] keys, String[] values,<br>List<HttpCookie> cookies)<br>throws IOException, IllegalArgumentException, SecurityException, IllegalStateException {<br>final Uri uri = Uri.parse(path);<br>final String scheme = uri.getScheme();<br>if ("file".equals(scheme)) {<br>path = uri.getPath();<br>} else if (scheme != null) {<br>// handle non-file sources<br>nativeSetDataSource(<br>MediaHTTPService.createHttpServiceBinderIfNecessary(path, cookies),<br>path,<br>keys,<br>values);<br>return;<br>}<br><br>final File file = new File(path);<br>try (FileInputStream is = new FileInputStream(file)) {<br>setDataSource(is.getFD());<br>}<br>} |
| --- |

首先是判断是否是一个本地文件uri，如果是一个文件uri就是直接拿到文件路径创建File对象，并获取文件描述符，最后调用jni文件描述符设置数据源的方法。反之则调用nativeSetDataSource()

JNI中，实际执行的是setDataSourceAndHeaders。因为在JNI初始化阶段就通过getMethods对Java native方法和JNI方法进行了映射。

| Javastatic void android_media_MediaPlayer_setDataSourceAndHeaders(<br>JNIEnv *env, jobject thiz, jobject httpServiceBinderObj, jstring path,<br>jobjectArray keys, jobjectArray values) {<br><br>sp<MediaPlayer> mp = getMediaPlayer(env, thiz);<br><br>......<br><br>status_t opStatus =<br>mp->setDataSource(<br>httpService,<br>pathStr,<br>headersVector.size() > 0? &headersVector : NULL);<br><br>process_media_player_call(<br>env, thiz, opStatus, "java/io/IOException",<br>"setDataSource failed." );<br>} |
| --- |

JNI方法中首先是用java:MediaPlayer保存的native:MediaPlayer对象的地址获取MediaPlayer对象。之后调用native:MediaPlayer对象的setDataSource方法。最后一个方法如果结果是正确的，那就啥也不干，如果有错误就通过notify通知java层，或者如果有异常，则通过JNI的机制抛出一个Java异常。

接下来看native:MediaPlayer是如何设置数据源的。在这里首先会从ServiceManager中拿到IMediaPlayerService对象。接着通过Binder机制调用MediaPlayerService服务的create方法，从而创建一个IMediaPlayer客户端。

注意：此处的IMediaPlayer客户端和MediaPlayer不是一个东西，这里实际创建的是MediaPlayerService中定义的Client对象，该对象持有一个MediaPlayerBase类型的播放器，也即多媒体中很重要的NuPlayer播放器等，最终执行的也是这些播放器实现的setDataSource方法。

最后在attachNewPlayer中完成将新的播放器设置到native:MediaPlayer对象，并断开旧播放器的连接后，设置数据源的工作就算大致完成了。

| C++status_t MediaPlayer::setDataSource(<br>const sp<IMediaHTTPService> &httpService,<br>const char *url, const KeyedVector<String8, String8> *headers)<br>{<br>ALOGV("setDataSource(%s)", url);<br>status_t err = BAD_VALUE;<br>if (url != NULL) {<br>const sp<IMediaPlayerService> service(getMediaPlayerService());<br>if (service != 0) {<br>sp<IMediaPlayer> player(service->create(this, mAudioSessionId, mAttributionSource));<br>if ((NO_ERROR != doSetRetransmitEndpoint(player)) \|\|<br>(NO_ERROR != player->setDataSource(httpService, url, headers))) {<br>player.clear();<br>}<br>err = attachNewPlayer(player);<br>}<br>}<br>return err;<br>} |
| --- |

再补充一下MediaPlayerService创建Client对象的流程，也即上述的create方法。

| C++sp<IMediaPlayer> MediaPlayerService::create(const sp<IMediaPlayerClient>& client,<br>audio_session_t audioSessionId, const AttributionSourceState& attributionSource)<br>{<br>//原子自增，获取这次连接的ID<br>int32_t connId = android_atomic_inc(&mNextConnId);<br>//设置verifiedAttributionSource<br>......<br>sp<Client> c = new Client(<br>this, verifiedAttributionSource, connId, client, audioSessionId);<br><br>//将Client对象的弱指针加入mClients中<br>......<br>return c;<br>}<br><br>MediaPlayerService::Client::Client(<br>const sp<MediaPlayerService>& service, const AttributionSourceState& attributionSource,<br>int32_t connId, const sp<IMediaPlayerClient>& client,<br>audio_session_t audioSessionId)<br>: mAttributionSource(attributionSource)<br>{<br>mConnId = connId;<br>mService = service;<br>mClient = client;<br>mLoop = false;<br>mStatus = NO_INIT;<br>mAudioSessionId = audioSessionId;<br>mRetransmitEndpointValid = false;<br>mAudioAttributes = NULL;<br>mListener = new Listener(this);<br>} |
| --- |

create方法中除了创建Client对象外，就是简单的设置了下参数。创建Client对象也同样是简单的设置下参数。值得注意的是这里最后设置的mListener属性，传入的是之前的native:MediaPlayer，也同样是用于通过notify方法在下层发生事件时，向上层传递消息。

这里会发现最重要的mPlayer，也即播放器没有设置。其实播放器是在调用Client对象的setDataSource时去设置的。

| C++status_t MediaPlayerService::Client::setDataSource(<br>const sp<IMediaHTTPService> &httpService,<br>const char *url,<br>const KeyedVector<String8, String8> *headers)<br>{<br>//如果为网络请求着检查网络权限<br>......<br><br>if (strncmp(url, "content://", 10) == 0) {<br>// get a filedescriptor for the content Uri and<br>// pass it to the setDataSource(fd) method<br>//处理content模式的uri<br>......<br>} else {<br>player_type playerType = MediaPlayerFactory::getPlayerType(this, url);<br>sp<MediaPlayerBase> p = setDataSource_pre(playerType);<br>if (p == NULL) {<br>return NO_INIT;<br>}<br><br>return mStatus =<br>setDataSource_post(<br>p, p->setDataSource(httpService, url, headers));<br>}<br>} |
| --- |

在获取MediaPlayerBase播放器之前，首先要确定播放器的类型。其确认方式是每个播放器工厂对象的scoreFactory方法，获取一个评分。如果这个播放器支持处理这个数据源，则给出一个自己分数，最后找到分数最大的播放器工厂，并返回其播放器类型。默认是采用NuPlayer作为播放器。

之后就是在setDataSource_pre中创建播放器，并打开其Output。再调用播放器的setDataSource，并再成功后，将Client的mPlayer设置为该播放器。

**MediaPlayer 准备**

MediaPlayer的prepare有两种方法。一种是同步prepare() ，一种是异步prepareAysnc() 。如果是用的第一种方式，可能会导致过长的等待时间。如果使用prepareAysnc，那你需要设置一个onPreparedListener，当下层准备完毕，触发MEDIA_PREPARED事件时，会调用监听器的onPrepared方法。

从本质上讲，这两种方式没有太大的区别，实际都是异步执行的。不过如果是调用的prepare()方法会在native:MediaPlayer中通过类似java的wait/notify机制阻塞当前线程，直至NuPlayer完成准备工作。所以我们直接分析prepare()即可。

| Java public void prepare() throws IOException, IllegalStateException {<br>_prepare();<br>scanInternalSubtitleTracks();<br><br>// DrmInfo, if any, has been resolved by now.<br>synchronized (mDrmLock) {<br>mDrmInfoResolved = true;<br>}<br>} |
| --- |

prepare的依然是先调用jni的android_media_MediaPlayer_prepare(JNIEnv *env, jobject thiz)方法。

| C++static void android_media_MediaPlayer_prepare(JNIEnv *env, jobject thiz)<br>{<br>sp<MediaPlayer> mp = getMediaPlayer(env, thiz);<br>if (mp == NULL ) {<br>jniThrowException(env, "java/lang/IllegalStateException", NULL);<br>return;<br>}<br><br>// Handle the case where the display surface was set before the mp was<br>// initialized. We try again to make it stick.<br>sp<IGraphicBufferProducer> st = getVideoSurfaceTexture(env, thiz);<br>mp->setVideoSurfaceTexture(st);<br><br>process_media_player_call( env, thiz, mp->prepare(), "java/io/IOException", "Prepare failed." );<br>} |
| --- |

_prepare中，会首先获取native:MediaPlayer对象。如果是播放视频，还会将setSurface或者setDisplay时创建的SurfaceTexture对象传递给native:MediaPlayer。之后同样是先调用native:MediaPlayer的prepare，如果有异常则通过notify通知java层处理。

native:MediaPlayer的代码如下。这里实际调用的是异步的prepareAsync_l，但是为了确保同步，采用了调用wait方法阻塞当前线程。直到MEDIA_PREPARED，再通过signal恢复当前线程。

在prepareAsync_l中再去执行NuPlayer的prepareAysnc。

| C++status_t MediaPlayer::prepare()<br>{<br>ALOGV("prepare");<br>Mutex::Autolock _l(mLock);<br>mLockThreadId = getThreadId();<br>if (mPrepareSync) {<br>mLockThreadId = 0;<br>return -EALREADY;<br>}<br>mPrepareSync = true;<br>status_t ret = prepareAsync_l();<br>if (ret != NO_ERROR) {<br>mLockThreadId = 0;<br>return ret;<br>}<br><br>if (mPrepareSync) {<br>mSignal.wait(mLock);  // wait for prepare done<br>mPrepareSync = false;<br>}<br>ALOGV("prepare complete - status=%d", mPrepareStatus);<br>mLockThreadId = 0;<br>return mPrepareStatus;<br>}<br><br><br>status_t MediaPlayer::prepareAsync_l()<br>{<br>if ( (mPlayer != 0) && ( mCurrentState & (MEDIA_PLAYER_INITIALIZED \| MEDIA_PLAYER_STOPPED) ) ) {<br>if (mAudioAttributesParcel != NULL) {<br>mPlayer->setParameter(KEY_PARAMETER_AUDIO_ATTRIBUTES, *mAudioAttributesParcel);<br>} else {<br>mPlayer->setAudioStreamType(mStreamType);<br>}<br>mCurrentState = MEDIA_PLAYER_PREPARING;<br>return mPlayer->prepareAsync();<br>}<br>ALOGE("prepareAsync called in state %d, mPlayer(%p)", mCurrentState, mPlayer.get());<br>return INVALID_OPERATION;<br>} |
| --- |

NuPlayer的prepareAsync是创建了一个AMessage对象，并调用其post方法。这样就会在Looper线程去处理这个消息。这个消息会被NuPlyaer接受（NuPlayer本身也是一个AHandler），所以其处理逻辑在onMessageReceived。

kWhatPrepare的处理逻辑是调用之前setDataSource时创建的数据源的prepareAsync，其大致的逻辑是在这里解析数据源。关于这部分请参考NuPlayer

| C++case kWhatPrepare:<br>{<br>mSource->prepareAsync();<br>break;<br>} |
| --- |

**MediaPlayer 开始播放**

MediaPlayer的播放流程直接从native:MediaPlayer开始分析。这里会先检查播放器的状态。如果符合播放的要求，就设置NuPlayerDriver的音量、是否循环等参数。并调用NuPlayerDriver的start。

| C++status_t MediaPlayer::start()<br>{<br>ALOGV("start");<br><br>status_t ret = NO_ERROR;<br>Mutex::Autolock _l(mLock);<br><br>mLockThreadId = getThreadId();<br><br>if (mCurrentState & MEDIA_PLAYER_STARTED) {<br>ret = NO_ERROR;<br>} else if ( (mPlayer != 0) && ( mCurrentState & ( MEDIA_PLAYER_PREPARED \|<br>MEDIA_PLAYER_PLAYBACK_COMPLETE \| MEDIA_PLAYER_PAUSED ) ) ) {<br>mPlayer->setLooping(mLoop);<br>mPlayer->setVolume(mLeftVolume, mRightVolume);<br>mPlayer->setAuxEffectSendLevel(mSendLevel);<br>mCurrentState = MEDIA_PLAYER_STARTED;<br>ret = mPlayer->start();<br>if (ret != NO_ERROR) {<br>mCurrentState = MEDIA_PLAYER_STATE_ERROR;<br>} else {<br>if (mCurrentState == MEDIA_PLAYER_PLAYBACK_COMPLETE) {<br>ALOGV("playback completed immediately following start()");<br>}<br>}<br>} else {<br>ALOGE("start called in state %d, mPlayer(%p)", mCurrentState, mPlayer.get());<br>ret = INVALID_OPERATION;<br>}<br><br>mLockThreadId = 0;<br><br>return ret;<br>} |
| --- |

NuPlayerDriver是根据当前播放器的状态来决定执行什么步骤。如果是prepared，那么就执行NuPlayer的start。

NuPlayer的start是创建一个kWhatStart的消息，实际处理逻辑还是在onStart中。

**媒体记录器 MediaRecorder**

MediaRecorder是Android提供的一组捕获、保存音视频的API。

**基本使用**

**音频录制**

权限声明<uses-permission android:name="android.permission.RECORD_AUDIO" /> 并使用 [ActivityCompat.requestPermissions()](https://developer.android.google.cn/reference/androidx/core/app/ActivityCompat?hl=zh-cn#requestPermissions(android.app.Activity,%20java.lang.String%5B%5D,%20int)) 请求这项权限

| JavaMediaRecorder recorder = new MediaRecorder();<br>//设置音频源，这里的音频源是麦克风<br>recorder.setAudioSource(MediaRecorder.AudioSource.MIC);<br>//设置输出的音频文件格式<br>recorder.setOutputFormat(MediaRecorder.OutputFormat.THREE_GPP);<br>//设置编码器<br>recorder.setAudioEncoder(MediaRecorder.AudioEncoder.AMR_NB);<br>//输出文件路径<br>recorder.setOutputFile(PATH_NAME);<br>recorder.prepare();<br>recorder.start();   // Recording is now started<br>...<br>recorder.stop();<br>recorder.reset();   // You can reuse the object by going back to setAudioSource() step<br>recorder.release(); // Now the object cannot be reused |
| --- |

**状态图**

![image](/blog/images/posts/android-notes-wip/007-63f4120b.gif)

**源码分析**

**MediaRecorder 创建**

MediaRecorder的创建类似于MediaPlayer，都是先创建一个EventHandler用于处理下层发生的事件。之后调用native_setup方法，在C++层创建一个MadiaRecoder对象，并将该对象的地址用java层中MediaPlayer的一个变量保存，以供后续使用。

| Javapublic MediaRecorder(@NonNull Context context) {<br>Objects.requireNonNull(context);<br>Looper looper;<br>if ((looper = Looper.myLooper()) != null) {<br>mEventHandler = new EventHandler(this, looper);<br>} else if ((looper = Looper.getMainLooper()) != null) {<br>mEventHandler = new EventHandler(this, looper);<br>} else {<br>mEventHandler = null;<br>}<br><br>mChannelCount = 1;<br>try (ScopedParcelState attributionSourceState = context.getAttributionSource()<br>.asScopedParcelState()) {<br>native_setup(new WeakReference<>(this), ActivityThread.currentPackageName(),<br>attributionSourceState.getParcel());<br>}<br>} |
| --- |

| C++static void android_media_MediaRecorder_native_setup(JNIEnv *env, jobject thiz, jobject weak_this,<br>jstring packageName, jobject jAttributionSource)<br>{<br>ALOGV("setup");<br><br>......<br>sp<MediaRecorder> mr = new MediaRecorder(attributionSource);<br><br>......<br><br>// create new listener and give it to MediaRecorder<br>sp<JNIMediaRecorderListener> listener = new JNIMediaRecorderListener(env, thiz, weak_this);<br>mr->setListener(listener);<br><br>// Convert client name jstring to String16<br>const char16_t *rawClientName = reinterpret_cast<const char16_t*>(<br>env->GetStringChars(packageName, NULL));<br>jsize rawClientNameLen = env->GetStringLength(packageName);<br>String16 clientName(rawClientName, rawClientNameLen);<br>env->ReleaseStringChars(packageName,<br>reinterpret_cast<const jchar*>(rawClientName));<br><br>// pass client package name for permissions tracking<br>mr->setClientName(clientName);<br><br>setMediaRecorder(env, thiz, mr);<br>} |
| --- |

在native:MediaRecorder的构造函数中，会通过MediaPlayerService创建一个客户端的MediaRecorderClient对象。

| C++MediaRecorder::MediaRecorder(const AttributionSourceState &attributionSource)<br>: mSurfaceMediaSource(NULL)<br>{<br>ALOGV("constructor");<br><br>const sp<IMediaPlayerService> service(getMediaPlayerService());<br>if (service != NULL) {<br>mMediaRecorder = service->createMediaRecorder(attributionSource);<br>}<br>if (mMediaRecorder != NULL) {<br>mCurrentState = MEDIA_RECORDER_IDLE;<br>}<br><br><br>doCleanUp();<br>} |
| --- |

**MediaRecorder 设置音频源**

MediaRecoder设置音频源的逻辑从native:MediaRecoder开始。在这里首先是进行些常规的参数、状态检测，之后调用在创建时获取的IMediaRecorder客户端的setAudioRecorder。

| C++status_t MediaRecorder::setAudioSource(int as)<br>{<br>ALOGV("setAudioSource(%d)", as);<br>......<br><br>status_t ret = mMediaRecorder->setAudioSource(as);<br>if (OK != ret) {<br>ALOGV("setAudioSource failed: %d", ret);<br>mCurrentState = MEDIA_RECORDER_ERROR;<br>return ret;<br>}<br>mIsAudioSourceSet = true;<br>return ret;<br>} |
| --- |

在创建IMediaRecorder也即MediaRecorderClient时，也创建了一个StagefrightRecorder对象。在MediaRecorderClient检查完as参数和权限以后，就会调用StagefrightRecorder的音频源设置。

| C++status_t MediaRecorderClient::setAudioSource(int as)<br>{<br>ALOGV("setAudioSource(%d)", as);<br>if (as < AUDIO_SOURCE_DEFAULT<br>\|\| (as >= AUDIO_SOURCE_CNT && as != AUDIO_SOURCE_FM_TUNER)) {<br>ALOGE("Invalid audio source: %d", as);<br>return BAD_VALUE;<br>}<br><br>if ((as == AUDIO_SOURCE_FM_TUNER<br>&& !(captureAudioOutputAllowed(mAttributionSource)<br>\|\| captureTunerAudioInputAllowed(mAttributionSource)))<br>\|\| !recordingAllowed(mAttributionSource, (audio_source_t)as)) {<br>return PERMISSION_DENIED;<br>}<br>Mutex::Autolock lock(mLock);<br>if (mRecorder == NULL)  {<br>ALOGE("recorder is not initialized");<br>return NO_INIT;<br>}<br>return mRecorder->setAudioSource((audio_source_t)as);<br>} |
| --- |

| C++MediaRecorderClient::MediaRecorderClient(const sp<MediaPlayerService>& service,<br>const AttributionSourceState& attributionSource)<br>{<br>ALOGV("Client constructor");<br>// attribution source already validated in createMediaRecorder<br>mAttributionSource = attributionSource;<br>mRecorder = new StagefrightRecorder(attributionSource);<br>mMediaPlayerService = service;<br>} |
| --- |

最后在StagefrightRecorder中设置音频源。

| C++status_t StagefrightRecorder::setAudioSource(audio_source_t as) {<br>ALOGV("setAudioSource: %d", as);<br>if (as < AUDIO_SOURCE_DEFAULT \|\|<br>(as >= AUDIO_SOURCE_CNT && as != AUDIO_SOURCE_FM_TUNER && as != AUDIO_SOURCE_RECORD_NO_AUDIO)) {<br>ALOGE("Invalid audio source: %d", as);<br>return BAD_VALUE;<br>}<br><br>if (as == AUDIO_SOURCE_DEFAULT) {<br>mAudioSource = AUDIO_SOURCE_MIC;<br>} else {<br>mAudioSource = as;<br>}<br>// Reset privacy sensitive in case this is the second time audio source is set<br>mPrivacySensitive = PRIVACY_SENSITIVE_DEFAULT;<br>return OK;<br>} |
| --- |

**MediaRecorder 设置输出文件格式**

流程与上面的类似，最后都是在StagefrightRecorder中设置参数

| C++status_t StagefrightRecorder::setOutputFormat(output_format of) {<br>ALOGV("setOutputFormat: %d", of);<br>if (of < OUTPUT_FORMAT_DEFAULT \|\|<br>of >= OUTPUT_FORMAT_LIST_END) {<br>ALOGE("Invalid output format: %d", of);<br>return BAD_VALUE;<br>}<br><br>if (of == OUTPUT_FORMAT_DEFAULT) {<br>mOutputFormat = OUTPUT_FORMAT_THREE_GPP;<br>} else {<br>mOutputFormat = of;<br>}<br><br>return OK;<br>} |
| --- |

**MediaRecorder 编码器设置**

同上

| C++status_t StagefrightRecorder::setAudioEncoder(audio_encoder ae) {<br>ALOGV("setAudioEncoder: %d", ae);<br>if (ae < AUDIO_ENCODER_DEFAULT \|\|<br>ae >= AUDIO_ENCODER_LIST_END) {<br>ALOGE("Invalid audio encoder: %d", ae);<br>return BAD_VALUE;<br>}<br><br>if (ae == AUDIO_ENCODER_DEFAULT) {<br>mAudioEncoder = AUDIO_ENCODER_AMR_NB;<br>} else {<br>mAudioEncoder = ae;<br>}<br><br>return OK;<br>} |
| --- |

**MediaRecorder 准备**

在prepare之前，必须先setOutputFile设置输出文件。然后在prepare中，会通过_setOutputFile为StagefrightRecorder设置相应的文件描述符，之后再通过_prepare完成准备工作。

| Javapublic void prepare() throws IllegalStateException, IOException<br>{<br>if (mPath != null) {<br>RandomAccessFile file = new RandomAccessFile(mPath, "rw");<br>try {<br>_setOutputFile(file.getFD());<br>} finally {<br>file.close();<br>}<br>} else if (mFd != null) {<br>_setOutputFile(mFd);<br>} else if (mFile != null) {<br>RandomAccessFile file = new RandomAccessFile(mFile, "rw");<br>try {<br>_setOutputFile(file.getFD());<br>} finally {<br>file.close();<br>}<br>} else {<br>throw new IOException("No valid output file");<br>}<br><br>_prepare();<br>} |
| --- |

prepare阶段的工作，主要是根据输出格式类型，创建合适的MediaWriter。

| C++status_t StagefrightRecorder::prepareInternal() {<br>ALOGV("prepare");<br>if (mOutputFd < 0) {<br>ALOGE("Output file descriptor is invalid");<br>return INVALID_OPERATION;<br>}<br><br>status_t status = OK;<br><br>switch (mOutputFormat) {<br>case OUTPUT_FORMAT_DEFAULT:<br>case OUTPUT_FORMAT_THREE_GPP:<br>case OUTPUT_FORMAT_MPEG_4:<br>case OUTPUT_FORMAT_WEBM:<br>status = setupMPEG4orWEBMRecording();<br>break;<br><br>case OUTPUT_FORMAT_AMR_NB:<br>case OUTPUT_FORMAT_AMR_WB:<br>status = setupAMRRecording();<br>break;<br><br>case OUTPUT_FORMAT_AAC_ADIF:<br>case OUTPUT_FORMAT_AAC_ADTS:<br>status = setupAACRecording();<br>break;<br><br>case OUTPUT_FORMAT_RTP_AVP:<br>status = setupRTPRecording();<br>break;<br><br>case OUTPUT_FORMAT_MPEG2TS:<br>status = setupMPEG2TSRecording();<br>break;<br><br>case OUTPUT_FORMAT_OGG:<br>status = setupOggRecording();<br>break;<br><br>case OUTPUT_FORMAT_MP3:<br>status = setupMP3Recording();<br>break;<br><br>default:<br>ALOGE("Unsupported output file format: %d", mOutputFormat);<br>status = UNKNOWN_ERROR;<br>break;<br>}<br><br>ALOGV("Recording frameRate: %d captureFps: %f",<br>mFrameRate, mCaptureFps);<br><br>return status;<br>} |
| --- |

以MP3格式举例。首先是检查编码器是否设置的是MP3的编码器，之后创建MP3Writer对象并在setupRawAudioRecording中设置AudioSource、文件大小限制、监听器等参数。

| C++status_t StagefrightRecorder::setupMP3Recording() {<br>CHECK(mOutputFormat == OUTPUT_FORMAT_MP3);<br><br>if (mAudioEncoder != AUDIO_ENCODER_MP3) {<br>ALOGE("Invlaid encoder %d used for MP3 recording",<br>mAudioEncoder);<br>return BAD_VALUE;<br>}<br><br>mWriter = new MP3Writer(mOutputFd);<br>return setupRawAudioRecording();<br>}<br><br>status_t StagefrightRecorder::setupRawAudioRecording() {<br>if (mAudioSource >= AUDIO_SOURCE_CNT && mAudioSource != AUDIO_SOURCE_FM_TUNER) {<br>ALOGE("Invalid audio source: %d", mAudioSource);<br>return BAD_VALUE;<br>}<br><br>status_t status = BAD_VALUE;<br>if (OK != (status = checkAudioEncoderCapabilities())) {<br>return status;<br>}<br><br>sp<MediaCodecSource> audioEncoder = createAudioSource();<br>if (audioEncoder == NULL) {<br>return UNKNOWN_ERROR;<br>}<br><br>CHECK(mWriter != 0);<br>mWriter->addSource(audioEncoder);<br>mAudioEncoderSource = audioEncoder;<br><br>if (mMaxFileDurationUs != 0) {<br>mWriter->setMaxFileDuration(mMaxFileDurationUs);<br>}<br>if (mMaxFileSizeBytes != 0) {<br>mWriter->setMaxFileSize(mMaxFileSizeBytes);<br>}<br>mWriter->setListener(mListener);<br><br>return OK;<br>} |
| --- |

**MediaRecorder 开始记录**

StagefrightRecorder中的start，会根据输出格式类型构建相应的MetaData，之后调用MediaWriter的start。

| C++status_t StagefrightRecorder::start() {<br>ALOGV("start");<br>Mutex::Autolock autolock(mLock);<br>......<br><br>switch (mOutputFormat) {<br>case OUTPUT_FORMAT_DEFAULT:<br>case OUTPUT_FORMAT_THREE_GPP:<br>case OUTPUT_FORMAT_MPEG_4:<br>case OUTPUT_FORMAT_WEBM:<br>{<br>bool isMPEG4 = true;<br>if (mOutputFormat == OUTPUT_FORMAT_WEBM) {<br>isMPEG4 = false;<br>}<br>sp<MetaData> meta = new MetaData;<br>setupMPEG4orWEBMMetaData(&meta);<br>status = mWriter->start(meta.get());<br>break;<br>}<br><br>case OUTPUT_FORMAT_AMR_NB:<br>case OUTPUT_FORMAT_AMR_WB:<br>case OUTPUT_FORMAT_MP3:<br>case OUTPUT_FORMAT_AAC_ADIF:<br>case OUTPUT_FORMAT_AAC_ADTS:<br>case OUTPUT_FORMAT_RTP_AVP:<br>case OUTPUT_FORMAT_MPEG2TS:<br>case OUTPUT_FORMAT_OGG:<br>{<br>sp<MetaData> meta = new MetaData;<br>int64_t startTimeUs = systemTime() / 1000;<br>meta->setInt64(kKeyTime, startTimeUs);<br>meta->setInt32(kKeySelfID, mSelfID);<br>meta->setInt32(kKeyPayloadType, mPayloadType);<br>meta->setInt64(kKeySocketNetwork, mRTPSockNetwork);<br>if (mRTPCVOExtMap > 0) {<br>meta->setInt32(kKeyRtpExtMap, mRTPCVOExtMap);<br>meta->setInt32(kKeyRtpCvoDegrees, mRTPCVODegrees);<br>}<br>if (mRTPSockDscp > 0) {<br>meta->setInt32(kKeyRtpDscp, mRTPSockDscp);<br>}<br><br>status = mWriter->start(meta.get());<br>break;<br>}<br><br>default:<br>{<br>ALOGE("Unsupported output file format: %d", mOutputFormat);<br>status = UNKNOWN_ERROR;<br>break;<br>}<br>}<br>......<br>return status;<br>} |
| --- |

以MP3为例。首先是调用MediaSource.start()。MediaSource是数据的来源，这里实际调用的是MediaCodecSource.java

| C++status_t MP3Writer::start(MetaData * /* params */) {<br>......<br><br>status_t err = mSource->start();<br><br>if (err != OK) {<br>return err;<br>}<br><br>pthread_attr_t attr;<br>pthread_attr_init(&attr);<br>pthread_attr_setdetachstate(&attr, PTHREAD_CREATE_JOINABLE);<br><br>mReachedEOS = false;<br>mDone = false;<br><br>pthread_create(&mThread, &attr, ThreadWrapper, this);<br>pthread_attr_destroy(&attr);<br><br>mStarted = true;<br><br>return OK;<br>} |
| --- |

AudioCodecSource部分的代码太长且逻辑复杂，下面只提取最核心的流程来说。

记录音频实际上是使用AudioRecord来完成记录工作。AudioRecord通过AudioFlinger创建了一个IAudioRecord客户端，通过这个客户端去完成一些底层的音频记录工作（这部分需要深入分析，此处暂不做扩展）。之后AudioRecorder通过自己创建的一个线程，处理从底层音频设备写入的数据缓冲区。并在有数据时，调用AudioSource的回调函数，将缓冲区的数据写入AudioSource的mBuffersReceived中。

在MediaCodecSource中，有一个Puller对象，该对象负责将AudioSource接收到的数据周期性的保存到自己的mQuene队列中并发送一个kWhatPullerNotify消息，该消息会告诉MediaCodecSource，Puller已经获取到数据并去执行feedEncoderInputBuffers将获取到的数据填充到Encoder的InputBuffer中，Encoder会对原始的音频数据进行编码，并保存到OutputBuffer中。当Encoder有活动时，会发送kWhatEncoderActivity的消息，如果是完成编码后OutputBuffer可用，即Message中的callbackID ==  MediaCodec::CB_OUTPUT_AVAILABLE，就会将OutputBuffer中的数据拷贝到MediaCodecSource自己的Output结构体中。这上面是mSource->start()的逻辑，真是有够复杂的😅

现在数据有了，下一步就是需要将数据写入相应的文件中。这就是MP3Writer.start()下半部分的主要工作。首先它会创建一个线程，在这个线程中会循环，重复执行MP3Writer.threadFunc方法。在这个方法里面，就会将我们MediaCodecSource已经编码的数据读取出来，写入文件描述符所代表的文件中。

| C++status_t MP3Writer::threadFunc() {<br>......<br>while (!mDone) {<br>MediaBufferBase *buffer;<br>err = mSource->read(&buffer);<br><br>......<br>ssize_t n = write(mFd,<br>(const uint8_t *)buffer->data() + buffer->range_offset(),<br>buffer->range_length());<br><br>......<br>}<br><br>ALOGI("threa exit");<br>if ((err == OK \|\| err == ERROR_END_OF_STREAM) && stoppedPrematurely) {<br>err = ERROR_MALFORMED;<br>}<br><br>close(mFd);<br>mFd = -1;<br>mReachedEOS = true;<br>ALOGI("threa exit 2");<br>if (err == ERROR_END_OF_STREAM) {<br>return OK;<br>}<br>return err;<br>} |
| --- |

**AudioTrack**

在Android 多媒体这块，其实很多的应用使用的并不是原生的MediaPlayer进行播放。更多的是使用三方的多媒体库，这就导致我们在分析三方多媒体问题时会遇上很多奇怪的BUG。因为三方多媒体库可能自己实现了包括解包、编码、视频输出等功能。但不管其内部如何组织这些功能，如果需要使用音频播放，最终都是使用AudioTrack。

AudioTrack 用于管理和播放简单的音频资源。通过[write(byte[],int,int)](https://developer.android.google.cn/reference/kotlin/android/media/AudioTrack?hl=en#write(kotlin.ByteArray,%20kotlin.Int,%20kotlin.Int)), [write(short[],int,int)](https://developer.android.google.cn/reference/kotlin/android/media/AudioTrack?hl=en#write(kotlin.ShortArray,%20kotlin.Int,%20kotlin.Int)), and [write(float[],int,int,int)](https://developer.android.google.cn/reference/kotlin/android/media/AudioTrack?hl=en#write(kotlin.FloatArray,%20kotlin.Int,%20kotlin.Int,%20kotlin.Int)) 将PCM格式数据的buffer写入到Audio Sink中播放。

AudioTrack有下面两种使用方式：

Static 模式

静态模式通常用于播放一些要求低延迟的短音频。例如UI或者游戏声音。这种模式下，在play之前只需要把所有数据通过一次write调用传递到AudioTrack中的内部缓冲区，后续就不必再传递数据了。

Stream 模式

流模式下，通过write一次次把音频数据写到AudioTrack中，这种平时通过write系统调用往文件中写数据类似，但这种工作方式每次都需要把数据从用户提供得Buffer中拷贝到AudioTrack内部的Buffer中，在一定程度上会使引入延时。这种模式适合用于音频对内存需求较大的场景，例如长音频或者高采样音频。

![image](/blog/images/posts/android-notes-wip/008-64cefeeb.png)

AudioTrack、AudioFlinger、AudioPolicyService关系

**基本使用**

Java层AudioTrack接口的基本使用：

| Java//static模式<br>public void staticPlay(byte[] audioData) {<br>AudioTrack track = new AudioTrack(AudioManager.STREAM_MUSIC, 44100,<br>AudioFormat.CHANNEL_OUT_STEREO, AudioFormat.ENCODING_PCM_16BIT,<br>audioData.length, AudioTrack.MODE_STATIC);<br>track.write(audioData, audioData.length);<br>track.play();<br>}<br><br>//stream模式<br>public void streamPlay(InputStream stream) {<br>//计算最小buffer大小<br>int minBufferSize=AudioTrack.getMinBufferSize(sampleRate,channelConfig,audioFormat);<br><br>//构造AudioTrack  不能小于AudioTrack的最低要求，也不能小于我们每次读的大小<br>AudioTrack audioTrack=new AudioTrack(AudioManager.STREAM_MUSIC,44100,<br>AudioFormat.CHANNEL_OUT_MONO,AudioFormat.ENCODING_PCM_16BIT,<br>minBufferSize,AudioTrack.MODE_STREAM);<br>try {<br>//循环读数据,写到播放器去播放<br>int read;<br>//只要没读完,循环播放<br>while((read=inputStream.read(mBuffer)) > 0) {<br>audioTrack.play();<br>int ret = audioTrack.write(mBuffer, 0, read);<br>//检查write的返回值,处理错误<br>switch(ret) {<br>case AudioTrack.ERROR_INVALID_OPERATION:<br>case AudioTrack.ERROR_BAD_VALUE:<br>case AudioManager.ERROR_DEAD_OBJECT:<br>playFail();<br>return;<br>default:<br>break;<br>}<br>}<br>} catch (Exception e) {<br>e.printStackTrace();<br>playFail();<br>} finally {<br>mIsPlaying = false;<br>//关闭文件输入流<br>if(inputStream !=null){<br>closeStream(inputStream);<br>}<br>//播放器释放<br>resetQuietly(audioTrack);<br>}<br>}<br>} |
| --- |

**源码分析**

**static 模式**

**构造函数**

AudioTrack的构造函数最后都是调用的下面这个私有构造。里面大部分代码都是做一些参数的检查和初始化，之后再调用native_setup，调用JNI层的初始化方法。

| Javaprivate AudioTrack(AudioAttributes attributes, AudioFormat format, int bufferSizeInBytes,<br>int mode, int sessionId, boolean offload, int encapsulationMode,<br>@Nullable TunerConfiguration tunerConfiguration)<br>throws IllegalArgumentException {<br>super(attributes, AudioPlaybackConfiguration.PLAYER_TYPE_JAM_AUDIOTRACK);<br>// mState already == STATE_UNINITIALIZED<br><br>mConfiguredAudioAttributes = attributes; // object copy not needed, immutable.<br><br>if (format == null) {<br>throw new IllegalArgumentException("Illegal null AudioFormat");<br>}<br>......<br>Looper looper;<br>if ((looper = Looper.myLooper()) == null) {<br>looper = Looper.getMainLooper();<br>}<br>......<br>mOffloaded = offload;<br>mStreamType = AudioSystem.STREAM_DEFAULT;<br><br>audioBuffSizeCheck(bufferSizeInBytes);<br><br>mInitializationLooper = looper;<br><br>if (sessionId < 0) {<br>throw new IllegalArgumentException("Invalid audio session ID: "+sessionId);<br>}<br><br>//使用数组是为了方便JNI层将新的采样率和sessionId，传回Java层。<br>int[] sampleRate = new int[] {mSampleRate};<br>int[] session = new int[1];<br>session[0] = sessionId;<br>// native initialization<br>int initResult = native_setup(new WeakReference<AudioTrack>(this), mAttributes,<br>sampleRate, mChannelMask, mChannelIndexMask, mAudioFormat,<br>mNativeBufferSizeInBytes, mDataLoadMode, session, 0 /*nativeTrackInJavaObj*/,<br>offload, encapsulationMode, tunerConfiguration,<br>getCurrentOpPackageName());<br>if (initResult != SUCCESS) {<br>loge("Error code "+initResult+" when initializing AudioTrack.");<br>return; // with mState == STATE_UNINITIALIZED<br>}<br>//将新的采样率和sessionId重新赋值<br>mSampleRate = sampleRate[0];<br>mSessionId = session[0];<br>......<br><br>if (mDataLoadMode == MODE_STATIC) {<br>mState = STATE_NO_STATIC_DATA;<br>} else {<br>mState = STATE_INITIALIZED;<br>}<br>......<br>} |
| --- |

在JNI层，会构建一个AudioTrackJniStorage用于底层事件上传。之后如果没有创建nativeAudioTrack，则创建出一个native层的AudioTrack对象。可以看到，在JNI层STATIC模式和STREAM模式的区别就在于，lpTrack（Native层的AudioTrack）set方法的参数不同。

如果采用的是STATIC模式，AudioTrack会根据指定的buffSizeInBytes，分配出一块共享内存。（分配共享内存的细节请参考[https://blog.csdn.net/iteye_3753/article/details/82200286](https://blog.csdn.net/iteye_3753/article/details/82200286)）

| Javastatic jint android_media_AudioTrack_setup(JNIEnv *env, jobject thiz, jobject weak_this,<br>jobject jaa, jintArray jSampleRate,<br>jint channelPositionMask, jint channelIndexMask,<br>jint audioFormat, jint buffSizeInBytes, jint memoryMode,<br>jintArray jSession, jlong nativeAudioTrack,<br>jboolean offload, jint encapsulationMode,<br>jobject tunerConfiguration, jstring opPackageName) {<br>ALOGV("sampleRates=%p, channel mask=%x, index mask=%x, audioFormat(Java)=%d, buffSize=%d,"<br>" nativeAudioTrack=0x%" PRIX64 ", offload=%d encapsulationMode=%d tuner=%p",<br>jSampleRate, channelPositionMask, channelIndexMask, audioFormat, buffSizeInBytes,<br>nativeAudioTrack, offload, encapsulationMode, tunerConfiguration);<br><br>......<br><br>// if we pass in an existing *Native* AudioTrack, we don't need to create/initialize one.<br>sp<AudioTrack> lpTrack;<br>const auto lpJniStorage = sp<AudioTrackJniStorage>::make(clazz, weak_this, offload);<br>if (nativeAudioTrack == 0) {<br>......<br><br>// create the native AudioTrack object<br>ScopedUtfChars opPackageNameStr(env, opPackageName);<br>// TODO b/182469354: make consistent with AudioRecord<br>AttributionSourceState attributionSource;<br>attributionSource.packageName = std::string(opPackageNameStr.c_str());<br>attributionSource.token = sp<BBinder>::make();<br>lpTrack = sp<AudioTrack>::make(attributionSource);<br><br>// read the AudioAttributes values<br>auto paa = JNIAudioAttributeHelper::makeUnique();<br>jint jStatus = JNIAudioAttributeHelper::nativeFromJava(env, jaa, paa.get());<br>if (jStatus != (jint)AUDIO_JAVA_SUCCESS) {<br>return jStatus;<br>}<br>ALOGV("AudioTrack_setup for usage=%d content=%d flags=0x%#x tags=%s",<br>paa->usage, paa->content_type, paa->flags, paa->tags);<br><br>// initialize the callback information:<br>// this data will be passed with every AudioTrack callback<br>......<br><br>// initialize the native AudioTrack object<br>status_t status = NO_ERROR;<br>switch (memoryMode) {<br>case MODE_STREAM:<br>status = lpTrack->set(AUDIO_STREAM_DEFAULT, // stream type, but more info conveyed<br>// in paa (last argument)<br>sampleRateInHertz,<br>format, // word length, PCM<br>nativeChannelMask, offload ? 0 : frameCount,<br>offload ? AUDIO_OUTPUT_FLAG_COMPRESS_OFFLOAD<br>: AUDIO_OUTPUT_FLAG_NONE,<br>lpJniStorage,<br>0,    // notificationFrames == 0 since not using EVENT_MORE_DATA<br>// to feed the AudioTrack<br>0,    // shared mem<br>true, // thread can call Java<br>sessionId, // audio session ID<br>offload ? AudioTrack::TRANSFER_SYNC_NOTIF_CALLBACK<br>: AudioTrack::TRANSFER_SYNC,<br>(offload \|\| encapsulationMode) ? &offloadInfo : NULL,<br>AttributionSourceState(), // default uid, pid values<br>paa.get());<br>break;<br><br>case MODE_STATIC:<br>{<br>// AudioTrack is using shared memory<br>const auto iMem = allocSharedMem(buffSizeInBytes);<br>if (iMem == nullptr) {<br>ALOGE("Error creating AudioTrack in static mode: error creating mem heap base");<br>goto native_init_failure;<br>}<br><br>status = lpTrack->set(AUDIO_STREAM_DEFAULT, // stream type, but more info conveyed<br>// in paa (last argument)<br>sampleRateInHertz,<br>format, // word length, PCM<br>nativeChannelMask, frameCount, AUDIO_OUTPUT_FLAG_NONE,<br>lpJniStorage,<br>0, // notificationFrames == 0 since not using EVENT_MORE_DATA<br>// to feed the AudioTrack<br>iMem,                   // shared mem<br>true,                   // thread can call Java<br>sessionId,              // audio session ID<br>AudioTrack::TRANSFER_SHARED,<br>nullptr ,               // default offloadInfo<br>AttributionSourceState(), // default uid, pid values<br>paa.get());<br>break;<br>}<br>default:<br>ALOGE("Unknown mode %d", memoryMode);<br>goto native_init_failure;<br>}<br><br>if (status != NO_ERROR) {<br>ALOGE("Error %d initializing AudioTrack", status);<br>goto native_init_failure;<br>}<br>// Set caller name so it can be logged in destructor.<br>// MediaMetricsConstants.h: AMEDIAMETRICS_PROP_CALLERNAME_VALUE_JAVA<br>lpTrack->setCallerName("java");<br>} else {  // end if (nativeAudioTrack == 0)<br>lpTrack = sp<AudioTrack>::fromExisting(reinterpret_cast<AudioTrack*>(nativeAudioTrack));<br>}<br>......<br>} |
| --- |

set中主要是做一些AudioTrack参数的初始化，之后创建一个AudioTrackThread。该线程将循环调用AudioTrack.processAudioBuffer处理Buffer数据。

| C++status_t AudioTrack::set(<br>audio_stream_type_t streamType,<br>uint32_t sampleRate,<br>audio_format_t format,<br>audio_channel_mask_t channelMask,<br>size_t frameCount,<br>audio_output_flags_t flags,<br>const wp<IAudioTrackCallback>& callback,<br>int32_t notificationFrames,<br>const sp<IMemory>& sharedBuffer,<br>bool threadCanCallJava,<br>audio_session_t sessionId,<br>transfer_type transferType,<br>const audio_offload_info_t *offloadInfo,<br>const AttributionSourceState& attributionSource,<br>const audio_attributes_t* pAttributes,<br>bool doNotReconnect,<br>float maxRequiredSpeed,<br>audio_port_handle_t selectedDeviceId)<br>{<br>LOG_ALWAYS_FATAL_IF(mInitialized, "%s: should not be called twice", __func__);<br>mInitialized = true;<br>status_t status;<br>uint32_t channelCount;<br>pid_t callingPid;<br>pid_t myPid;<br>uid_t uid = VALUE_OR_FATAL(aidl2legacy_int32_t_uid_t(attributionSource.uid));<br>pid_t pid = VALUE_OR_FATAL(aidl2legacy_int32_t_pid_t(attributionSource.pid));<br>std::string errorMessage;<br>// Note mPortId is not valid until the track is created, so omit mPortId in ALOG for set.<br>ALOGV("%s(): streamType %d, sampleRate %u, format %#x, channelMask %#x, frameCount %zu, "<br>"flags #%x, notificationFrames %d, sessionId %d, transferType %d, uid %d, pid %d",<br>__func__,<br>streamType, sampleRate, format, channelMask, frameCount, flags, notificationFrames,<br>sessionId, transferType, attributionSource.uid, attributionSource.pid);<br><br>......<br><br>if (callback != nullptr) {<br>mAudioTrackThread = sp<AudioTrackThread>::make(*this);<br>mAudioTrackThread->run("AudioTrack", ANDROID_PRIORITY_AUDIO, 0 /*stack*/);<br>// thread begins in paused state, and will not reference us until start()<br>}<br><br>// create the IAudioTrack<br>{<br>AutoMutex lock(mLock);<br>status = createTrack_l();<br>}<br>if (status != NO_ERROR) {<br>if (mAudioTrackThread != 0) {<br>mAudioTrackThread->requestExit();   // see comment in AudioTrack.h<br>mAudioTrackThread->requestExitAndWait();<br>mAudioTrackThread.clear();<br>}<br>// We do not goto error to prevent double-logging errors.<br>goto exit;<br>}<br><br>......<br>AudioSystem::acquireAudioSessionId(mSessionId, pid, uid);<br>......<br>mVolumeHandler = new media::VolumeHandler();<br><br>error:<br>if (status != NO_ERROR) {<br>ALOGE_IF(!errorMessage.empty(), "%s", errorMessage.c_str());<br>reportError(status, AMEDIAMETRICS_PROP_EVENT_VALUE_CREATE, errorMessage.c_str());<br>}<br>// fall through<br>exit:<br>mStatus = status;<br>return status;<br>} |
| --- |

**stream 模式 TODO**

**音频焦点**

为了解决多个应用同时播放音频时对用户造成的困扰，Android引入了音频焦点。这是一种合作模式，是一种音频准则。从Android 12开始，音频焦点由系统管理。当另一个应用程序请求音频焦点时，系统会强制一个应用程序的音频播放淡出。此外，当有来电时，系统也会将音频播放静音。

![image](/blog/images/posts/android-notes-wip/009-495805ea.png)

**基本使用**

低版本的使用方式就不介绍了，下面的是8.0以后请求焦点的方式。

请求音频焦点调用的是AudioManger.requestAudioFocus，但调用前需要通过AudioFocusRequest.Builder构建AudioFoucsRequest对象。为了能正确响应音频焦点变化，还需要实现[AudioManager.OnAudioFocusChangeListener](https://developer.android.google.cn/reference/android/media/AudioManager.OnAudioFocusChangeListener)。

| Java    audioManager = (AudioManager) Context.getSystemService(Context.AUDIO_SERVICE);<br>playbackAttributes = new AudioAttributes.Builder()<br>.setUsage(AudioAttributes.USAGE_GAME)<br>.setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)<br>.build();<br>focusRequest = new AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)<br>.setAudioAttributes(playbackAttributes)<br>.setAcceptsDelayedFocusGain(true)<br>.setOnAudioFocusChangeListener(afChangeListener, handler)<br>.build();<br>mediaPlayer = new MediaPlayer();<br>final Object focusLock = new Object();<br><br>boolean playbackDelayed = false;<br>boolean playbackNowAuthorized = false;<br><br>// ...<br>int res = audioManager.requestAudioFocus(focusRequest);<br>synchronized(focusLock) {<br>if (res == AudioManager.AUDIOFOCUS_REQUEST_FAILED) {<br>playbackNowAuthorized = false;<br>} else if (res == AudioManager.AUDIOFOCUS_REQUEST_GRANTED) {<br>playbackNowAuthorized = true;<br>playbackNow();<br>} else if (res == AudioManager.AUDIOFOCUS_REQUEST_DELAYED) {<br>playbackDelayed = true;<br>playbackNowAuthorized = false;<br>}<br>}<br><br>// ...<br>@Override<br>public void onAudioFocusChange(int focusChange) {<br>switch (focusChange) {<br>//获取音频焦点<br>case AudioManager.AUDIOFOCUS_GAIN:<br>......<br>break;<br>//失去音频焦点<br>case AudioManager.AUDIOFOCUS_LOSS:<br>......<br>break;<br>//暂时性失去焦点<br>case AudioManager.AUDIOFOCUS_LOSS_TRANSIENT:<br>......<br>break;<br>//还是暂时性失去<br>case AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK:<br>// ... pausing or ducking depends on your app<br>break;<br>}<br>}<br>} |
| --- |

**AUDIOFOCUS 相关常量**

| Java/**<br>* 用于表示没有音频焦点获取、丢失或请求<br>*/<br>public static final int AUDIOFOCUS_NONE = 0;<br>/**<br>* 用于表示持续时间未知的获取到音频焦点，或者请求音频焦点<br>*/<br>public static final int AUDIOFOCUS_GAIN = 1;<br>/**<br>* 用于表示一个短暂的焦点获取或者焦点请求，预计持续较短时间<br>*/<br>public static final int AUDIOFOCUS_GAIN_TRANSIENT = 2;<br>/**<br>* 用于表示一个短暂的焦点获取或者焦点请求，预计持续较短时间，且可以接受其他应用降低音量继续播放<br>*/<br>public static final int AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK = 3;<br>/**<br>* 用于表示一个短暂的焦点获取或者焦点请求，预计持续较短时间，但其他应用不允许播放任何声音（包括系统通知声）<br>*/<br>public static final int AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE = 4;<br>/**<br>* 用于表示持续时间未知的音频焦点丢失<br>*/<br>public static final int AUDIOFOCUS_LOSS = -1 * AUDIOFOCUS_GAIN;<br>/**<br>* 用于表示短暂的音频焦点丢失<br>*/<br>public static final int AUDIOFOCUS_LOSS_TRANSIENT = -1 * AUDIOFOCUS_GAIN_TRANSIENT;<br>/**<br>* 用于表示短暂的音频焦点丢失，当焦点丢失时，如果想要继续播放，应该降低音量<br>*/<br>public static final int AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK =<br>-1 * AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK; |
| --- |

**源码分析**

![image](/blog/images/posts/android-notes-wip/010-57ee6e6f.png)

应用请求音频焦点需要通过requestAudioFocus(AudioFocusRequest *focusRequest*)完成，并传入一个AudioFocusRequest参数。之后调用requestAudioFocus(focusRequest, null */* no AudioPolicy*/*)。在该方法中，首先是在mAudioFocusIdListenerMap中保存此次请求的FocusRequestInfo，后续焦点状态改变，mAudioFocusDispatcher调用OnAudioFocusChangeListener时，将根据相应的clientId找到对应的监听器。

| Javapublic int requestAudioFocus(@NonNull AudioFocusRequest afr, @Nullable AudioPolicy ap) {<br>......<br><br>registerAudioFocusRequest(afr);  // APP端保存FocusRequestInfo<br>final IAudioService service = getService();  // 获取IAudioService对象，与服务端通信<br>......<br><br>final String clientId = getIdForAudioFocusListener(afr.getOnAudioFocusChangeListener());<br>......<br>synchronized (mFocusRequestsLock) {<br>try {<br>// TODO status contains result and generation counter for ext policy<br>status = service.requestAudioFocus(afr.getAudioAttributes(),<br>afr.getFocusGain(), mICallBack,<br>mAudioFocusDispatcher,  // 服务端AudioFocus发生改变时，将通过这个通知客户端<br>clientId,<br>getContext().getOpPackageName() /* package name */,<br>getContext().getAttributionTag(),<br>afr.getFlags(),<br>ap != null ? ap.cb() : null,<br>sdk);<br>} catch (RemoteException e) {<br>throw e.rethrowFromSystemServer();<br>}<br>if (status != AudioManager.AUDIOFOCUS_REQUEST_WAITING_FOR_EXT_POLICY) {<br>// default path with no external focus policy<br>return status;<br>}<br>......<br>}<br>......<br>return focusReceiver.requestResult(); //AudioPolicy相关，不重要<br>} |
| --- |

接着AudioManager将通过AIDL调用服务端的audioService.requestAudioFocus，AudioService在完成常规的参数检查和dump相关数据记录后，就继续调用mMediaFocusControl.requestAudioFocus，mMediaFocusControl将负责完成焦点切换的主要工作。

| Javareturn mMediaFocusControl.requestAudioFocus(aa, durationHint, cb, fd,<br>clientId, callingPackageName, attributionTag, flags, sdk,<br>forceFocusDuckingForAccessibility(aa, durationHint, uid), -1 /*testUid, ignored*/); |
| --- |

MediaFocusControl首先会检查当前是否处于铃声或通话中，系统来电的请求焦点是通过AudioManager.requestAudioFocusForCall，该API调用所传的clientId为IN_VOICE_COMM_FOCUS_ID。之后判断是否延迟获取焦点。如果当前焦点是被locked或者当前获取焦点的clientId是来电的ID，那么此时焦点是不能被重新指派的。如果APP想要在这种情况下获取焦点，需要在构建AudioFocusRequest时，加上AudioManager.AUDIOFOCUS_FLAG_DELAY_OK以支持延迟授予焦点。

接着会创建一个AudioFocusDeathHandler对象，该对象的类继承自IBinder.DeathRecipient，之后客户端的IBinder注册这个DeathRecipient。用于当客户端Binder死亡后，清除客户端APP在焦点请求栈内所创建的所有请求。

之后在检查当前请求是否已经获取到了焦点？如果如果已经获取到了焦点，且请求的内容没发生改变，那么就什么也不做，直接返回请求成功。否则会先从栈顶移除并释放请求，再在下面重新入栈。

| Javaprotected int requestAudioFocus(@NonNull AudioAttributes aa, int focusChangeHint, IBinder cb,<br>IAudioFocusDispatcher fd, @NonNull String clientId, @NonNull String callingPackageName,<br>String attributionTag, int flags, int sdk, boolean forceDuck, int testUid) {<br>......<br>......<br><br>synchronized(mAudioFocusLock) {<br>if (mFocusStack.size() > MAX_STACK_SIZE) { //FocusRequest最多100个<br>Log.e(TAG, "Max AudioFocus stack size reached, failing requestAudioFocus()");<br>return AudioManager.AUDIOFOCUS_REQUEST_FAILED;<br>}<br>// 是否是处于响铃或者通过，如果处于该状态，其他APP将暂时无法获取到焦点<br>boolean enteringRingOrCall = !mRingOrCallActive<br>& (AudioSystem.IN_VOICE_COMM_FOCUS_ID.compareTo(clientId) == 0);<br>if (enteringRingOrCall) { mRingOrCallActive = true; }<br>......<br><br>// 延迟授予？如果目前<br>boolean focusGrantDelayed = false;<br>if (!canReassignAudioFocus()) {  // 如果不能重新指派AudioFocus，上述来电就是一种情况<br>if ((flags & AudioManager.AUDIOFOCUS_FLAG_DELAY_OK) == 0) {  // 同时未设置支持延迟<br>return AudioManager.AUDIOFOCUS_REQUEST_FAILED;<br>} else {<br>focusGrantDelayed = true;<br>}<br>}<br>......<br><br>// APP客户端Binder的IBinder.DeathRecipient，用于在客户端Binder死亡后，移除栈内该APP的所有请求<br>AudioFocusDeathHandler afdh = new AudioFocusDeathHandler(cb);<br><br>try {<br>cb.linkToDeath(afdh, 0);<br>} catch (RemoteException e) {<br>// client has already died!<br>Log.w(TAG, "AudioFocus  requestAudioFocus() could not link to "+cb+" binder death");<br>return AudioManager.AUDIOFOCUS_REQUEST_FAILED;<br>}<br><br>if (!mFocusStack.empty() && mFocusStack.peek().hasSameClient(clientId)) {<br>// 如果已经获得了音频焦点，且新的请求没有改变参数，那么就不做任何事，直接返回<br>final FocusRequester fr = mFocusStack.peek();<br>if (fr.getGainRequest() == focusChangeHint && fr.getGrantFlags() == flags) {<br>// 之前已绑定了，去除现在的DeathRecipient，防止gc失败，内存泄漏<br>cb.unlinkToDeath(afdh, 0);<br>.....<br>return AudioManager.AUDIOFOCUS_REQUEST_GRANTED;<br>}<br>// 如果有改变，且不是延迟授予，则弹出并释放栈顶的请求，在下面重新请求焦点<br>if (!focusGrantDelayed) {<br>mFocusStack.pop();<br>// the entry that was "popped" is the same that was "peeked" above<br>fr.release();<br>}<br>}<br><br>// 之前可能请求过了，移除栈内相同clientId的请求，signal代表是否通知<br>removeFocusStackEntry(clientId, false /* signal */, false /*notifyFocusFollowers*/);<br><br>final FocusRequester nfr = new FocusRequester(aa, focusChangeHint, flags, fd, cb,<br>clientId, afdh, callingPackageName, uid, this, sdk);<br>......<br><br>if (focusGrantDelayed) {<br>// 将请求压入栈中合适位置，等哪些Lock AudioFocus的请求全部出栈时，该请求就能获得焦点<br>final int requestResult = pushBelowLockedFocusOwnersAndPropagate(nfr);<br>......<br>return requestResult;<br>} else {<br>// 通过栈传播焦点改变<br>propagateFocusLossFromGain_syncAf(focusChangeHint, nfr, forceDuck);<br><br>// 将请求移入栈顶，即获取到焦点<br>mFocusStack.push(nfr);<br>// 执行因焦点请求而获取焦点的逻辑<br>nfr.handleFocusGainFromRequest(AudioManager.AUDIOFOCUS_REQUEST_GRANTED);<br>}<br>......<br>// 来电状态下，强制播放器静音<br>if (ENFORCE_MUTING_FOR_RING_OR_CALL & enteringRingOrCall) {<br>runAudioCheckerForRingOrCallAsync(true/*enteringRingOrCall*/);<br>}<br>}//synchronized(mAudioFocusLock)<br><br>return AudioManager.AUDIOFOCUS_REQUEST_GRANTED;<br>} |
| --- |

在入栈之前，首先会从栈内移除相同clientId的所有请求。之后构建一个新的FocusRequester，判断是否是延迟授予焦点。如果focusGrantDelayed == true那么就通过pushBelowLockedFocusOwnersAndPropagate将请求压入栈内最底层的LockedFocus请求之下。这样当，上面这些Locked请求焦点被释放后，当前请求也可以及时获得焦点。

如果不是延迟授予焦点，那么首先通过propagateFocusLossFromGain_syncAf通知栈内所有的FocusRequester焦点发生了改变，需要去更新自己的焦点状态。并在焦点明确丢失后，将丢失焦点的请求从栈内移除

| Java@GuardedBy("mAudioFocusLock")<br>private void propagateFocusLossFromGain_syncAf(int focusGain, final FocusRequester fr,<br>boolean forceDuck) {<br>final List<String> clientsToRemove = new LinkedList<String>();<br>// 遍历当前栈，让每个FocusRequester去处理因有新请求获取到焦点，而导致的焦点丢失<br>if (!mFocusStack.empty()) {<br>for (FocusRequester focusLoser : mFocusStack) {<br>final boolean isDefinitiveLoss =<br>focusLoser.handleFocusLossFromGain(focusGain, fr, forceDuck);<br>if (isDefinitiveLoss) {<br>// 如果该请求的焦点状态已经是AudioManager.AUDIOFOCUS_LOSS<br>// 那么就从栈内移除这个请求<br>clientsToRemove.add(focusLoser.getClientId());<br>}<br>}<br>}<br>......<br><br>for (String clientToRemove : clientsToRemove) {<br>removeFocusStackEntry(clientToRemove, false /*signal*/,<br>true /*notifyFocusFollowers*/);<br>}<br>} |
| --- |

FocusRequester中有好几个类似handleFocus*的方法。都是用于处理焦点变化，例如handleFocusLossFromGain用于处理因有请求获取到焦点，而可能导致的焦点丢失。

| Java@GuardedBy("MediaFocusControl.mAudioFocusLock")<br>boolean handleFocusLossFromGain(int focusGain, final FocusRequester frWinner, boolean forceDuck)<br>{<br>final int focusLoss = focusLossForGainRequest(focusGain);<br>handleFocusLoss(focusLoss, frWinner, forceDuck);<br>return (focusLoss == AudioManager.AUDIOFOCUS_LOSS);<br>} |
| --- |

这里面首先会通过focusLossForGainRequest选择出最新的focusLoss，例如如果当前获取了焦点的请求，其请求的焦点是AUDIOFOCUS_GAIN，栈内的某个FocusRequester，如果原本mFocusLossReceived是AUDIOFOCUS_LOSS_TRANSIENT，那么就切换成AUDIOFOCUS_LOSS。

| Javaprivate int focusLossForGainRequest(int gainRequest) {<br>switch(gainRequest) {<br>case AudioManager.AUDIOFOCUS_GAIN:<br>switch(mFocusLossReceived) {<br>case AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK:<br>case AudioManager.AUDIOFOCUS_LOSS_TRANSIENT:<br>case AudioManager.AUDIOFOCUS_LOSS:<br>case AudioManager.AUDIOFOCUS_NONE:<br>return AudioManager.AUDIOFOCUS_LOSS;<br>}<br>case AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE:<br>case AudioManager.AUDIOFOCUS_GAIN_TRANSIENT:<br>switch(mFocusLossReceived) {<br>case AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK:<br>case AudioManager.AUDIOFOCUS_LOSS_TRANSIENT:<br>case AudioManager.AUDIOFOCUS_NONE:<br>return AudioManager.AUDIOFOCUS_LOSS_TRANSIENT;<br>case AudioManager.AUDIOFOCUS_LOSS:<br>return AudioManager.AUDIOFOCUS_LOSS;<br>}<br>case AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK:<br>switch(mFocusLossReceived) {<br>case AudioManager.AUDIOFOCUS_NONE:<br>case AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK:<br>return AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK;<br>case AudioManager.AUDIOFOCUS_LOSS_TRANSIENT:<br>return AudioManager.AUDIOFOCUS_LOSS_TRANSIENT;<br>case AudioManager.AUDIOFOCUS_LOSS:<br>return AudioManager.AUDIOFOCUS_LOSS;<br>}<br>default:<br>Log.e(TAG, "focusLossForGainRequest() for invalid focus request "+ gainRequest);<br>return AudioManager.AUDIOFOCUS_NONE;<br>}<br>} |
| --- |

计算出最新的focusLoss后，handleFocusLoss处理焦点丢失相关流程。如果计算出的最新的focusLoss和之前的mFocusLossReceived一致，那么就什么也不需要做。反之，保存当前的焦点状态mFocusLossReceived = focusLoss。之后通过FocusRequeseter中携带的客户端Binder对象，去调用dispatchAudioFocusChange，通知客户端焦点状态改变。

| Java@GuardedBy("MediaFocusControl.mAudioFocusLock")<br>void handleFocusLoss(int focusLoss, @Nullable final FocusRequester frWinner, boolean forceDuck)<br>{<br>try {<br>if (focusLoss != mFocusLossReceived) {<br>mFocusLossReceived = focusLoss;<br>mFocusLossWasNotified = false;<br><br>// 对于AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK是否需要通知客户端处理<br>if (!mFocusController.mustNotifyFocusOwnerOnDuck()<br>&& mFocusLossReceived == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK<br>&& (mGrantFlags<br>& AudioManager.AUDIOFOCUS_FLAG_PAUSES_ON_DUCKABLE_LOSS) == 0) {<br>if (DEBUG) {<br>Log.v(TAG, "NOT dispatching " + focusChangeToString(mFocusLossReceived)<br>+ " to " + mClientId + ", to be handled externally");<br>}<br>mFocusController.notifyExtPolicyFocusLoss_syncAf(<br>toAudioFocusInfo(), false /* wasDispatched */);<br>return;<br>}<br><br>// check enforcement by the framework<br>......<br><br>final IAudioFocusDispatcher fd = mFocusDispatcher;<br>if (fd != null) {<br>// 通过IAudioFocusDispatcher，调用客户端相关方法，通知客户端焦点丢失<br>......<br>mFocusLossWasNotified = true;  // 该请求已通知客户端焦点丢失<br>fd.dispatchAudioFocusChange(mFocusLossReceived, mClientId);<br>}<br>}<br>} catch (android.os.RemoteException e) {<br>Log.e(TAG, "Failure to signal loss of audio focus due to:", e);<br>}<br>} |
| --- |

焦点状态变化的派发流程比较简单，就不过多赘述了。

| Javaprivate final IAudioFocusDispatcher mAudioFocusDispatcher = new IAudioFocusDispatcher.Stub() {<br>@Override<br>public void dispatchAudioFocusChange(int focusChange, String id) {<br>final FocusRequestInfo fri = findFocusRequestInfo(id);<br>if (fri != null)  {<br>final OnAudioFocusChangeListener listener =<br>fri.mRequest.getOnAudioFocusChangeListener();<br>if (listener != null) {<br>final Handler h = (fri.mHandler == null) ?<br>mServiceEventHandlerDelegate.getHandler() : fri.mHandler;<br>final Message m = h.obtainMessage(<br>MSSG_FOCUS_CHANGE/*what*/, focusChange/*arg1*/, 0/*arg2 ignored*/,<br>id/*obj*/);<br>h.sendMessage(m);<br>}<br>}<br>}<br>......<br>};<br><br>private class ServiceEventHandlerDelegate {<br>private final Handler mHandler;<br><br>ServiceEventHandlerDelegate(Handler handler) {<br>Looper looper;<br>if (handler == null) {<br>if ((looper = Looper.myLooper()) == null) {<br>looper = Looper.getMainLooper();<br>}<br>} else {<br>looper = handler.getLooper();<br>}<br><br>if (looper != null) {<br>// implement the event handler delegate to receive events from audio service<br>mHandler = new Handler(looper) {<br>@Override<br>public void handleMessage(Message msg) {<br>switch (msg.what) {<br>case MSSG_FOCUS_CHANGE: {<br>final FocusRequestInfo fri = findFocusRequestInfo((String)msg.obj);<br>if (fri != null)  {<br>final OnAudioFocusChangeListener listener =<br>fri.mRequest.getOnAudioFocusChangeListener();<br>if (listener != null) {<br>Log.d(TAG, "dispatching onAudioFocusChange("<br>+ msg.arg1 + ") to " + msg.obj);<br>listener.onAudioFocusChange(msg.arg1);<br>}<br>}<br>} break;<br>......<br>default:<br>Log.e(TAG, "Unknown event " + msg.what);<br>}<br>}<br>};<br>} else {<br>mHandler = null;<br>}<br>}<br>......<br>}<br><br>private FocusRequestInfo findFocusRequestInfo(String id) {<br>return mAudioFocusIdListenerMap.get(id);<br>} |
| --- |

另外补充一下，丢弃焦点的流程代码。丢弃焦点本质就是将FocusRequester从栈顶移除，其实现代码在removeFocusStackEntry。这个方法是用于从栈内移除请求的通用方法，第一个参数是请求的clientId，第二个参数如果为true，且clientId在栈顶，那么将通知下一个请求获取到了焦点。

| Javaprotected int abandonAudioFocus(IAudioFocusDispatcher fl, String clientId, AudioAttributes aa,<br>String callingPackageName) {<br>......<br>try {<br>// this will take care of notifying the new focus owner if needed<br>synchronized(mAudioFocusLock) {<br>// external focus policy?<br>......<br><br>boolean exitingRingOrCall = mRingOrCallActive<br>& (AudioSystem.IN_VOICE_COMM_FOCUS_ID.compareTo(clientId) == 0);<br>if (exitingRingOrCall) { mRingOrCallActive = false; }<br>// 从栈中移除焦点请求，signal == true，代表需要通知下一个请求获取到了焦点<br>removeFocusStackEntry(clientId, true /*signal*/, true /*notifyFocusFollowers*/);<br><br>if (ENFORCE_MUTING_FOR_RING_OR_CALL & exitingRingOrCall) {<br>runAudioCheckerForRingOrCallAsync(false/*enteringRingOrCall*/);<br>}<br>}<br>} catch (java.util.ConcurrentModificationException cme) {<br>Log.e(TAG, "FATAL EXCEPTION AudioFocus  abandonAudioFocus() caused " + cme);<br>cme.printStackTrace();<br>}<br><br>return AudioManager.AUDIOFOCUS_REQUEST_GRANTED;<br>} |
| --- |

| Java@GuardedBy("mAudioFocusLock")<br>private void removeFocusStackEntry(String clientToRemove, boolean signal,<br>boolean notifyFocusFollowers) {<br>AudioFocusInfo abandonSource = null;<br>//栈顶移除<br>if (!mFocusStack.empty() && mFocusStack.peek().hasSameClient(clientToRemove))<br>{<br>FocusRequester fr = mFocusStack.pop();<br>fr.maybeRelease();<br>......<br>if (signal) {<br>// 通知当前栈顶的请求，获取到了焦点<br>notifyTopOfAudioFocusStack();<br>}<br>} else {<br>Iterator<FocusRequester> stackIterator = mFocusStack.iterator();<br>while(stackIterator.hasNext()) {<br>FocusRequester fr = stackIterator.next();<br>if(fr.hasSameClient(clientToRemove)) {<br>stackIterator.remove();<br>......<br>fr.maybeRelease();<br>}<br>}<br>}<br>......<br>}<br><br>@GuardedBy("mAudioFocusLock")<br>private void notifyTopOfAudioFocusStack() {<br>// notify the top of the stack it gained focus<br>if (!mFocusStack.empty()) {<br>if (canReassignAudioFocus()) {<br>mFocusStack.peek().handleFocusGain(AudioManager.AUDIOFOCUS_GAIN);<br>}<br>}<br><br>if (mMultiAudioFocusEnabled && !mMultiAudioFocusList.isEmpty()) {<br>for (FocusRequester multifr : mMultiAudioFocusList) {<br>if (isLockedFocusOwner(multifr)) {<br>multifr.handleFocusGain(AudioManager.AUDIOFOCUS_GAIN);<br>}<br>}<br>}<br>}<br><br>@GuardedBy("MediaFocusControl.mAudioFocusLock")<br>void handleFocusGain(int focusGain) {<br>try {<br>......<br>final IAudioFocusDispatcher fd = mFocusDispatcher;<br>if (fd != null) {<br>if (mFocusLossWasNotified) {<br>fd.dispatchAudioFocusChange(focusGain, mClientId);<br>}<br>}<br>......<br>} catch (android.os.RemoteException e) {<br>Log.e(TAG, "Failure to signal gain of audio focus due to: ", e);<br>}<br>} |
| --- |

**媒体存储 MediaStore**

**音视频编码与解码**

**MediaCodec**

MediaCoedc 是Android 提供的一套编解码API。

**状态定义**

![image](/blog/images/posts/android-notes-wip/011-2d416530.png)

| Java enum State {<br>UNINITIALIZED, // 0<br>INITIALIZING,  // 1<br>INITIALIZED,   // 2<br>CONFIGURING,   // 3<br>CONFIGURED,    // 4<br>STARTING,      // 5<br>STARTED,       // 6<br>FLUSHING,      // 7<br>FLUSHED,       // 8<br>STOPPING,      // 9<br>RELEASING,     // 10<br>}; |
| --- |

**基本使用**

**音量调节流程**

![image](/blog/images/posts/android-notes-wip/012-aadd5d2b.png)

**音频系统核心 AudioFlinger TODO**

**铃声配置**

| 音频文件位置 | /vendor/sound/Infinix/vendor/sound/itel//vendor/sound/TECNO |
| --- | --- |
| 配置文件 | /vendor/sound/Infinix/Infinix_all_audio.mk/vendor/sound/itel/itel_all_audio.mk/vendor/sound/TECNO/TECNO_all_audio.mk |
| 引入脚本 | /device/sprd/common/transsion/full_bsp.mk |
| 规范文档路径 | \\10.150.98.90\01_软件工程部\软件产品规划部\01_项目SPD\0-Android S标准化文档\Android S软硬件标准化定义 |
| 铃声资源路径 | \\10.150.98.90\01_软件工程部\软件产品规划部\02.SPP对外共享\铃声\ |

备注：铃声项目Infinix、TECNO量升版本的默认铃声和上一个版本保持一致。

**SoundPicker 源码流程**

在 Android 中，铃声主要是依靠 SoundPicker 这个 app 来完成。SoundPicker调用RingtoneManager的接口，完成设置铃声的功能。

| Java    @Override<br>protected void onCreate(Bundle savedInstanceState) {<br>super.onCreate(savedInstanceState);<br><br>mHandler = new Handler();<br><br>Intent intent = getIntent();<br>mPickerUserId = UserHandle.myUserId();<br>mTargetContext = this;<br><br>// Get the types of ringtones to show<br>mType = intent.getIntExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, -1);<br>// 初始化RingtoneManager，这是铃声功能的核心<br>initRingtoneManager();<br><br>/*<br>* Get whether to show the 'Default' item, and the URI to play when the<br>* default is clicked<br>*/<br>mHasDefaultItem = intent.getBooleanExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true);<br>mUriForDefaultItem = intent.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_DEFAULT_URI);<br>if (mUriForDefaultItem == null) {<br>if (mType == RingtoneManager.TYPE_NOTIFICATION) {<br>mUriForDefaultItem = Settings.System.DEFAULT_NOTIFICATION_URI;<br>} else if (mType == RingtoneManager.TYPE_ALARM) {<br>mUriForDefaultItem = Settings.System.DEFAULT_ALARM_ALERT_URI;<br>} else if (mType == RingtoneManager.TYPE_RINGTONE) {<br>mUriForDefaultItem = Settings.System.DEFAULT_RINGTONE_URI;<br>} else {<br>// or leave it null for silence.<br>mUriForDefaultItem = Settings.System.DEFAULT_RINGTONE_URI;<br>}<br>}<br><br>// Get whether to show the 'Silent' item<br>mHasSilentItem = intent.getBooleanExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, true);<br>// AudioAttributes flags<br>mAttributesFlags \|= intent.getIntExtra(<br>RingtoneManager.EXTRA_RINGTONE_AUDIO_ATTRIBUTES_FLAGS,<br>0 /*defaultValue == no flags*/);<br><br>mShowOkCancelButtons = getResources().getBoolean(R.bool.config_showOkCancelButtons);<br><br>// The volume keys will control the stream that we are choosing a ringtone for<br>setVolumeControlStream(mRingtoneManager.inferStreamType());<br><br>// Get the URI whose list item should have a checkmark<br>mExistingUri = intent<br>.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI);<br><br>// Create the list of ringtones and hold on to it so we can update later.<br>mAdapter = new BadgedRingtoneAdapter(this, mCursor,<br>/* isManagedProfile = */ UserManager.get(this).isManagedProfile(mPickerUserId));<br>if (savedInstanceState != null) {<br>setCheckedItem(savedInstanceState.getInt(SAVE_CLICKED_POS, POS_UNKNOWN));<br>}<br><br>final AlertController.AlertParams p = mAlertParams;<br>p.mAdapter = mAdapter;<br>p.mOnClickListener = mRingtoneClickListener;<br>p.mLabelColumn = COLUMN_LABEL;<br>p.mIsSingleChoice = true;<br>p.mOnItemSelectedListener = this;<br>if (mShowOkCancelButtons) {<br>p.mPositiveButtonText = getString(com.android.internal.R.string.ok);<br>p.mPositiveButtonListener = this;<br>p.mNegativeButtonText = getString(com.android.internal.R.string.cancel);<br>p.mPositiveButtonListener = this;<br>}<br>p.mOnPrepareListViewListener = this;<br><br>p.mTitle = intent.getCharSequenceExtra(RingtoneManager.EXTRA_RINGTONE_TITLE);<br>if (p.mTitle == null) {<br>if (mType == RingtoneManager.TYPE_ALARM) {<br>p.mTitle = getString(com.android.internal.R.string.ringtone_picker_title_alarm);<br>} else if (mType == RingtoneManager.TYPE_NOTIFICATION) {<br>p.mTitle =<br>getString(com.android.internal.R.string.ringtone_picker_title_notification);<br>} else {<br>p.mTitle = getString(com.android.internal.R.string.ringtone_picker_title);<br>}<br>}<br><br>setupAlert();<br>} |
| --- |

虽然这里都叫铃声，但其实系统对铃声做了区分，如下图铃声部分所示，铃声其实分为来电铃声、通知铃声和闹钟铃声这几类。当设置启动SoundPicker的Activity时，会通过intent携带铃声的type信息，后续将更具这个type，到相应的MediaStore中去查询相应的铃声资源。

![image](/blog/images/posts/android-notes-wip/013-965a98f9.jpeg)

在启动这个Activity后，onCreate中首先创建RingtoneManager，并通过RingtoneManager查询到对应类型的铃声资源。

| Javaprivate void initRingtoneManager() {<br>// Reinstantiate the RingtoneManager. Cursor.requery() was deprecated and calling it<br>// causes unexpected behavior.<br>mRingtoneManager = new RingtoneManager(mTargetContext, /* includeParentRingtones */ true);<br>if (mType != -1) {<br>mRingtoneManager.setType(mType);<br>}<br>mCursor = new LocalizedCursor(mRingtoneManager.getCursor(), getResources(), COLUMN_LABEL);<br>} |
| --- |

RingtoneManager通过ContentProvider去访问系统提供的媒体资源。

| Javapublic Cursor getCursor() {<br>if (mCursor != null && mCursor.requery()) {<br>return mCursor;<br>}<br><br>ArrayList<Cursor> ringtoneCursors = new ArrayList<Cursor>();<br>ringtoneCursors.add(getInternalRingtones());<br>ringtoneCursors.add(getMediaRingtones());<br><br>if (mIncludeParentRingtones) {<br>Cursor parentRingtonesCursor = getParentProfileRingtones();<br>if (parentRingtonesCursor != null) {<br>ringtoneCursors.add(parentRingtonesCursor);<br>}<br>}<br><br>return mCursor = new SortCursor(ringtoneCursors.toArray(new Cursor[ringtoneCursors.size()]),<br>MediaStore.Audio.Media.DEFAULT_SORT_ORDER);<br>} |
| --- |

然后初始化各个参数，并通过setVolumeControlStream设置输出音频流，这里会通过铃声类型选择相应的音频流类型。接着设置ListView的Adapter和AlertActivity的参数，最后通过setupAlert方法显示。

**RingtoneManager**

RingtoneManager提供对铃声、通知和其他类型的声音的访问。它管理查询不同的媒体ContentProvider，并将结果合并到单个游标中。它还为每个铃声提供一个Ringtone。我们通常称这些声音为铃声，但是TYPE_RINGTONE指的是适合手机铃声的声音类型。

**AudioPolicyManager**

**创建流程**

AudioPolicyManager是在AudioPolicyService创建时，被一同创建出的。其持有一个AudioPolicyClient对象，从而可以间接的调用AudioPolicyService方法。

| C++void AudioPolicyService::onFirstRef()<br>{<br>......<br>{<br>Mutex::Autolock _l(mLock);<br>......<br>mAudioPolicyClient = new AudioPolicyClient(this);<br>loadAudioPolicyManager();<br>mAudioPolicyManager = mCreateAudioPolicyManager(mAudioPolicyClient);<br>}<br>......<br>}<br><br>static AudioPolicyInterface* createAudioPolicyManager(AudioPolicyClientInterface *clientInterface)181  {<br>AudioPolicyManager *apm = new AudioPolicyManager(clientInterface);<br>status_t status = apm->initialize();<br>if (status != NO_ERROR) {<br>delete apm;<br>apm = nullptr;<br>}<br>return apm;<br>} |
| --- |

在AudioPolicyManager的构造函数中，其主要的是去加载音频策略的配置。其对应的音频策略配置文件为[**/vendor/etc/audio_policy_configuration.xml**](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/audiopolicy/config/audio_policy_configuration.xml)该文件的解析工作交由[PolicySerializer](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/audiopolicy/common/managerdefinitions/src/Serializer.cpp?fi=deserializeAudioPolicyFile#PolicySerializer)对象负责。

| C++AudioPolicyManager::AudioPolicyManager(AudioPolicyClientInterface *clientInterface)         : AudioPolicyManager(clientInterface, false /*forTesting*/)<br>{<br>loadConfig();<br>}<br><br>void AudioPolicyManager::loadConfig() {<br>if (deserializeAudioPolicyXmlConfig(getConfig()) != NO_ERROR) {<br>getConfig().setDefault();<br>}<br>} |
| --- |

**配置文件加载（audio_policy_configuration.xml等）**

APM相关配置文件的解析工作，由PolicySerializer完成，其通过libxml2开源库解析相应的配置文件。并xml中的model、mixPort、devicePort封装成具体对象，最后加载到AudioPolicyConfig中。

PolicySerializer的代码在/[frameworks](http://aospxref.com/android-13.0.0_r3/xref/frameworks/)/[av](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/)/[services](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/)/[audiopolicy](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/audiopolicy/)/[common](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/audiopolicy/common/)/[managerdefinitions](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/audiopolicy/common/managerdefinitions/)/[src](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/audiopolicy/common/managerdefinitions/src/)/[Serializer.cpp](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/audiopolicy/common/managerdefinitions/src/Serializer.cpp)中。其内部定义了各种结构体，例如ModelTraits、MixPortTraits等。这些结构体中包含xml配置文件下<models>、<mixPorts>等父标签及其子标签相关标签名、属性名、和这些标签对应对象信息。

| C++template<typename E, typename C><br>struct AndroidCollectionTraits {<br>typedef sp<E> Element;  //待添加到集合的元素<br>typedef C Collection;   //集合<br>typedef void* PtrSerializingCtx;  //上下文<br><br>//添加元素到集合方法<br>static status_t addElementToCollection(const Element &element, Collection *collection) {<br>return collection->add(element) >= 0 ? NO_ERROR : BAD_VALUE;<br>}<br>};<br><br>//对应<models>、<model>标签<br>struct ModuleTraits : public AndroidCollectionTraits<HwModule, HwModuleCollection><br>{<br>static constexpr const char *tag = "module";  //元素的标签名<br>static constexpr const char *collectionTag = "modules";  //集合的标签名<br><br>static constexpr const char *childAttachedDevicesTag = "attachedDevices";<br>static constexpr const char *childAttachedDeviceTag = "item";<br>static constexpr const char *childDefaultOutputDeviceTag = "defaultOutputDevice";<br><br>struct Attributes  //标签相关属性定义<br>{<br>static constexpr const char *name = "name";<br>static constexpr const char *version = "halVersion";<br>};<br><br>typedef AudioPolicyConfig *PtrSerializingCtx;  //在解析<models>和<model>时的上下文就是AudioPolicyConfig对象<br><br>// Children: mixPortTraits, devicePortTraits, and routeTraits<br>// Need to call deserialize on each child<br>}; |
| --- |

下面的是AOSP中提供的audio_policy_configuration.xml。在旧版本的还使用过.conf格式的配置文件配置音频策略，但这不是我们的重点。音频策略文件的主要内容，就是其中的各个module元素（即HwModule：硬件模块）以及其中相应的devicePort（即DeviceDescriptor：设备描述符）、mixPort（即IOProfile：IO端口），和很重要的路由相关的route（即AudioRoute：音频路由）

在我们使用音频系统进行音频输出/输入时，其实就是借助的mixPort中定义的各个IO端口。这些端口是可以被复用的。当OutputProfile被打开时，就会在AudioFlinger启动对应的PlaybackThread。

| XML<?xml version="1.0" encoding="UTF-8" standalone="yes"?><br><audioPolicyConfiguration version="1.0" xmlns:xi="http://www.w3.org/2001/XInclude"><br><!-- Global configuration Decalaration --><br><globalConfiguration speaker_drc_enabled="true"/><br><br><modules><br><!-- Primary Audio HAL --><br><!-- HwModel --><br><module name="primary" halVersion="3.0"><br><attachedDevices><br><item>Speaker</item>  <!-- 此处对应的DeviceDescriptor会填加到AudioPolicyConfig的mOutputDevices或mInputDevices中 --><br><item>Built-In Mic</item><br><item>Built-In Back Mic</item><br></attachedDevices><br><defaultOutputDevice>Speaker</defaultOutputDevice>  <!-- AudioPolicyConfig.mDefaultOutputDevice --><br><mixPorts><br><!-- IOProfile --><br><!-- OutputProfile -> Source --><br><!-- InputProfile -> Sink --><br><mixPort name="primary output" role="source" flags="AUDIO_OUTPUT_FLAG_PRIMARY"><br><!-- AudioProfile --><br><profile name="" format="AUDIO_FORMAT_PCM_16_BIT"<br>samplingRates="48000" channelMasks="AUDIO_CHANNEL_OUT_STEREO"/><br></mixPort><br><mixPort name="primary input" role="sink"><br><profile name="" format="AUDIO_FORMAT_PCM_16_BIT"<br>samplingRates="8000,11025,12000,16000,22050,24000,32000,44100,48000"<br>channelMasks="AUDIO_CHANNEL_IN_MONO,AUDIO_CHANNEL_IN_STEREO,AUDIO_CHANNEL_IN_FRONT_BACK"/><br></mixPort><br>......<br></mixPorts><br><devicePorts><br><!-- Output devices declaration, i.e. Sink DEVICE PORT --><br><!-- DeviceDescriptor --><br><devicePort tagName="Earpiece" type="AUDIO_DEVICE_OUT_EARPIECE" role="sink"><br><!-- AudioProfile --><br><profile name="" format="AUDIO_FORMAT_PCM_16_BIT"<br>samplingRates="48000" channelMasks="AUDIO_CHANNEL_OUT_MONO"/><br></devicePort><br><devicePort tagName="Speaker" role="sink" type="AUDIO_DEVICE_OUT_SPEAKER" address=""><br><profile name="" format="AUDIO_FORMAT_PCM_16_BIT"<br>samplingRates="48000" channelMasks="AUDIO_CHANNEL_OUT_STEREO"/><br><!-- AudioGain --><br><gains><br><gain name="gain_1" mode="AUDIO_GAIN_MODE_JOINT"<br>minValueMB="-8400"<br>maxValueMB="4000"<br>defaultValueMB="0"<br>stepValueMB="100"/><br></gains><br></devicePort><br>......<br></devicePorts><br><!-- route declaration, i.e. list all available sources for a given sink --><br><routes><br><route type="mix" sink="Earpiece"<br>sources="primary output,deep_buffer,BT SCO Headset Mic"/> <!--此处的Source是上面定义的PolicyAudioPort（即DeviceDescription\|IOProfile），每个Sink和Source都会在mRoutes中记录该路由信息--><br><route type="mix" sink="Speaker"<br>sources="primary output,deep_buffer,compressed_offload,BT SCO Headset Mic,Telephony Rx"/><br><route type="mix" sink="Wired Headset"<br>sources="primary output,deep_buffer,compressed_offload,BT SCO Headset Mic,Telephony Rx"/><br><route type="mix" sink="Wired Headphones"<br>sources="primary output,deep_buffer,compressed_offload,BT SCO Headset Mic,Telephony Rx"/><br><route type="mix" sink="primary input"<br>sources="Built-In Mic,Built-In Back Mic,Wired Headset Mic,BT SCO Headset Mic"/><br><route type="mix" sink="Telephony Tx"<br>sources="Built-In Mic,Built-In Back Mic,Wired Headset Mic,BT SCO Headset Mic, voice_tx"/><br><route type="mix" sink="voice_rx"<br>sources="Telephony Rx"/><br></routes><br><br></module><br>......<br></modules><br>......<br><!-- End of Modules section --><br></audioPolicyConfiguration> |
| --- |

**getOutput(audio_stream_type_t) : audio_io_handle_t**

该接口用于根据指定stream类型，获取合适的Output端口。该接口的处理逻辑是，首先通过Engine（AudioPolicyManager中用于专门处理和产品策略相关逻辑的对象）获取合适Device集合。之后再通过getOutputsForDevices从当前打开的Output端口中，找到哪些端口支持这些设备。最后再通过selectOuptut从端口集合中，选取一个合适的端口。

| C++audio_io_handle_t AudioPolicyManager::getOutput(audio_stream_type_t stream)<br>{<br>DeviceVector devices = mEngine->getOutputDevicesForStream(stream, false /*fromCache*/);<br><br>// Note that related method getOutputForAttr() uses getOutputForDevice() not selectOutput().<br>// We use selectOutput() here since we don't have the desired AudioTrack sample rate,<br>// format, flags, etc. This may result in some discrepancy for functions that utilize<br>// getOutput() solely on audio_stream_type such as AudioSystem::getOutputFrameCount()<br>// and AudioSystem::getOutputSamplingRate().<br><br>SortedVector<audio_io_handle_t> outputs = getOutputsForDevices(devices, mOutputs);<br>const audio_io_handle_t output = selectOutput(outputs);<br><br>ALOGV("getOutput() stream %d selected devices %s, output %d", stream,<br>devices.toString().c_str(), output);<br>return output;<br>} |
| --- |

**getOutputDevicesForStream(audio_stream_type_t, bool) : DeviceVector**

根据stream类型获取OuputDevices，首先是通过getAttributesForStreamType从产品策略的配置文件（默认路径：/vendor/etc/audio_policy_engine_configuration.xml，如果没有该文件，将采用默认策略： /[frameworks](http://aospxref.com/android-13.0.0_r3/xref/frameworks/)/[av](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/)/[services](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/)/[audiopolicy](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/audiopolicy/)/[engine](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/audiopolicy/engine/)/[common](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/audiopolicy/engine/common/)/[src](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/audiopolicy/engine/common/src/)/[EngineDefaultConfig.h](http://aospxref.com/android-13.0.0_r3/xref/frameworks/av/services/audiopolicy/engine/common/src/EngineDefaultConfig.h)）中读取该stream所属的attributes。之后再通过该getOutputDevicesForAttributes获取支持该attributes的设备

| C++DeviceVector Engine::getOutputDevicesForStream(audio_stream_type_t stream, bool fromCache) const<br>{<br>auto attributes = getAttributesForStreamType(stream);<br>return getOutputDevicesForAttributes(attributes, nullptr, fromCache);<br>} |
| --- |

下面是一个产品策略的样例，仅作参考。

| XML<?xml version="1.0" encoding="UTF-8" standalone="yes"?><br><ProductStrategies><br><ProductStrategy name="STRATEGY_PHONE"><br><AttributesGroup streamType="AUDIO_STREAM_VOICE_CALL" volumeGroup="voice_call"><br><Attributes> <Usage value="AUDIO_USAGE_VOICE_COMMUNICATION"/> </Attributes><br></AttributesGroup><br><AttributesGroup streamType="AUDIO_STREAM_BLUETOOTH_SCO" volumeGroup="bluetooth_sco"><br><Attributes> <Usage value="AUDIO_USAGE_BLUETOOTH_SCO"/> </Attributes><br><Attributes> <Flags value="AUDIO_FLAG_SCO"/> </Attributes><br></AttributesGroup><br></ProductStrategy><br>......<br><ProductStrategy name="STRATEGY_MEDIA"><br><AttributesGroup streamType="AUDIO_STREAM_ASSISTANT" volumeGroup="voice_assist"><br><Attributes><br><ContentType value="AUDIO_CONTENT_TYPE_SPEECH"/><br><Usage value="AUDIO_USAGE_ASSISTANT"/><br></Attributes><br></AttributesGroup><br><AttributesGroup streamType="AUDIO_STREAM_MUSIC" volumeGroup="music"><br><Attributes> <Usage value="AUDIO_USAGE_MEDIA"/> </Attributes><br><Attributes> <Usage value="AUDIO_USAGE_GAME"/> </Attributes><br><Attributes> <Usage value="AUDIO_USAGE_ASSISTANT"/> </Attributes><br><Attributes> <Usage value="AUDIO_USAGE_ASSISTANCE_NAVIGATION_GUIDANCE"/> </Attributes><br><Attributes></Attributes><br></AttributesGroup><br><AttributesGroup streamType="AUDIO_STREAM_SYSTEM" volumeGroup="system"><br><Attributes> <Usage value="AUDIO_USAGE_ASSISTANCE_SONIFICATION"/> </Attributes><br></AttributesGroup><br></ProductStrategy><br></ProductStrategies> |
| --- |

在getOutputDevicesForAttributes中，主要是检查是否有PreferredDevice。如果在调用时，指定了preferredDevice就直接返回这个设备。否则通过findPreferredDevice从当前的Ouput端口中，按照一定逻辑查找PreferredDevice设备。如果没有首选设备，则根据fromCache参数判断是否从之前的缓存中获取设备集合。在这里是不走缓存的，所以需要通过getDevicesForProductStrategy，根据产品策略获取设备集合。

| C++DeviceVector Engine::getOutputDevicesForAttributes(const audio_attributes_t &attributes,<br>const sp<DeviceDescriptor> &preferredDevice,<br>bool fromCache) const<br>{<br>// First check for explict routing device<br>if (preferredDevice != nullptr) {<br>ALOGV("%s explicit Routing on device %s", __func__, preferredDevice->toString().c_str());<br>return DeviceVector(preferredDevice);<br>}<br>product_strategy_t strategy = getProductStrategyForAttributes(attributes);<br>const DeviceVector availableOutputDevices = getApmObserver()->getAvailableOutputDevices();<br>const SwAudioOutputCollection &outputs = getApmObserver()->getOutputs();<br><br>// findPreferredDevice<br>// 遍历ouputs，如果遍历过程中存在某个ouput没有激活的TrackClientDescription，则直接返回空指针<br>// 反之，返回最后一次从ouput中查询到的设备<br>// 查询逻辑：<br>// 1、MMAP IO<br>//   对于MMAP IO，不需要在意其TrackClientDes是否激活和是否有首选设备，直接返回第一个产品策略<br>//   等于当前 stragey 的TrackClientDes的首选设备（可能是空指针）<br>// 2、非MMAP IO<br>//   对于非MMAP IO，需要该ouput中的所有TrackClientDes都是激活状态、都有首选设备、产品策略都是<br>//   当前stragey，然后返回第一个TrackClientDes的首选设备。<br>sp<DeviceDescriptor> device = findPreferredDevice(outputs, strategy, availableOutputDevices);<br>if (device != nullptr) {<br>return DeviceVector(device);<br>}<br><br>return fromCache? mDevicesForStrategies.at(strategy) : getDevicesForProductStrategy(strategy);<br>} |
| --- |

在getDevicesForProductStrategy中，首先根据手机状态，调整策略。再通过filterOutputDevicesForStrategy对设备集合进行过滤。之后，getPreferredAvailableDevicesForProductStrategy检查该产品策略是否有首选设备并返回。最后才来到实际获取设备的方法getDevicesForStrategyInt

| C++DeviceVector Engine::getDevicesForProductStrategy(product_strategy_t strategy) const {<br>const SwAudioOutputCollection& outputs = getApmObserver()->getOutputs();<br><br>// 根据上下文调整策略。比如在来电状态下，策略会发生改变。<br>strategy = remapStrategyFromContext(strategy, outputs);<br><br>auto legacyStrategy = mLegacyStrategyMap.find(strategy) != end(mLegacyStrategyMap) ?<br>mLegacyStrategyMap.at(strategy) : STRATEGY_NONE;<br><br>DeviceVector availableOutputDevices = getApmObserver()->getAvailableOutputDevices();<br><br>filterOutputDevicesForStrategy(legacyStrategy, availableOutputDevices, outputs);<br><br>// check if this strategy has a preferred device that is available,<br>// if yes, give priority to it.<br>DeviceVector preferredAvailableDevVec =<br>getPreferredAvailableDevicesForProductStrategy(availableOutputDevices, strategy);<br>if (!preferredAvailableDevVec.isEmpty()) {<br>return preferredAvailableDevVec;<br>}<br><br>return getDevicesForStrategyInt(legacyStrategy,<br>availableOutputDevices,<br>outputs);<br>} |
| --- |

getDevicesForStrategyInt的内容比较复杂，这里只截取两个比较常见的策略分析。

STRATEGY_PHONE

该策略适用于来电通话场景。这里将优先使用AUDIO_DEVICE_OUT_HEARING_AID类型的设备（助听器？）。如果没有该类型设备，则通过getLastRemovableMediaDevices从最近的可移除媒体设备（mLastRemovableMediaDevces）中，获取除AUDIO_DEVICE_OUT_BLE_HEADSET以外的设备类型（返回std::vector<audio_devices_t>）。之后按照这些设备类型的顺序，从可用的输出设备中找到对应设备类型的设备。

如果还是没找到合适的设备，就再找AUDIO_DEVICE_OUT_DGTL_DOCK_HEADSET或者AUDIO_DEVICE_OUT_EARPIECE类型的设备。

如果最后都没有找到，才采用DefaultOutputDevice。

STRATEGY_MEDIA~~（好长。。。有点不想写了）~~

具体就不过多解释，也是根据一定的条件，过滤出符合条件的设备。

此外从下面的代码可以看到，有很多策略会使用相同的设备选取逻辑。

| C++DeviceVector Engine::getDevicesForStrategyInt(legacy_strategy strategy,<br>DeviceVector availableOutputDevices,<br>const SwAudioOutputCollection &outputs) const<br>{<br>DeviceVector devices;<br><br>switch (strategy) {<br><br>case STRATEGY_TRANSMITTED_THROUGH_SPEAKER:<br>devices = availableOutputDevices.getDevicesFromType(AUDIO_DEVICE_OUT_SPEAKER);<br>break;<br><br>case STRATEGY_PHONE: {<br>devices = availableOutputDevices.getDevicesFromType(AUDIO_DEVICE_OUT_HEARING_AID);<br>if (!devices.isEmpty()) break;<br>devices = availableOutputDevices.getFirstDevicesFromTypes(<br>getLastRemovableMediaDevices(GROUP_NONE, {AUDIO_DEVICE_OUT_BLE_HEADSET}));<br>if (!devices.isEmpty()) break;<br>devices = availableOutputDevices.getFirstDevicesFromTypes({<br>AUDIO_DEVICE_OUT_DGTL_DOCK_HEADSET, AUDIO_DEVICE_OUT_EARPIECE});<br>} break;<br><br>......<br><br>case STRATEGY_DTMF:<br>case STRATEGY_ACCESSIBILITY:<br>case STRATEGY_SONIFICATION_RESPECTFUL:<br>case STRATEGY_REROUTING:<br>case STRATEGY_MEDIA: {<br>DeviceVector devices2;<br>......<br><br>if ((devices2.isEmpty()) &&<br>(getForceUse(AUDIO_POLICY_FORCE_FOR_MEDIA) == AUDIO_POLICY_FORCE_SPEAKER)) {<br>devices2 = availableOutputDevices.getDevicesFromType(AUDIO_DEVICE_OUT_SPEAKER);<br>}<br>......<br><br>if (devices2.isEmpty() && (getLastRemovableMediaDevices().size() > 0)) {<br>if ((getForceUse(AUDIO_POLICY_FORCE_FOR_MEDIA) != AUDIO_POLICY_FORCE_NO_BT_A2DP)) {<br>// Get the last connected device of wired and bluetooth a2dp<br>devices2 = availableOutputDevices.getFirstDevicesFromTypes(<br>getLastRemovableMediaDevices());<br>} else {<br>// Get the last connected device of wired except bluetooth a2dp<br>devices2 = availableOutputDevices.getFirstDevicesFromTypes(<br>getLastRemovableMediaDevices(GROUP_WIRED));<br>}<br>}<br>if ((devices2.isEmpty()) && (strategy != STRATEGY_SONIFICATION)) {<br>// no sonification on aux digital (e.g. HDMI)<br>devices2 = availableOutputDevices.getDevicesFromType(AUDIO_DEVICE_OUT_AUX_DIGITAL);<br>}<br>if ((devices2.isEmpty()) &&<br>(getForceUse(AUDIO_POLICY_FORCE_FOR_DOCK) == AUDIO_POLICY_FORCE_ANALOG_DOCK)) {<br>devices2 = availableOutputDevices.getDevicesFromType(<br>AUDIO_DEVICE_OUT_ANLG_DOCK_HEADSET);<br>}<br>if (devices2.isEmpty()) {<br>devices2 = availableOutputDevices.getFirstDevicesFromTypes({<br>AUDIO_DEVICE_OUT_DGTL_DOCK_HEADSET, AUDIO_DEVICE_OUT_SPEAKER});<br>}<br>DeviceVector devices3;<br>if (strategy == STRATEGY_MEDIA) {<br>// ARC, SPDIF and AUX_LINE can co-exist with others.<br>devices3 = availableOutputDevices.getDevicesFromTypes({<br>AUDIO_DEVICE_OUT_HDMI_ARC, AUDIO_DEVICE_OUT_HDMI_EARC,<br>AUDIO_DEVICE_OUT_SPDIF, AUDIO_DEVICE_OUT_AUX_LINE,<br>});<br>}<br><br>devices2.add(devices3);<br>// device is DEVICE_OUT_SPEAKER if we come from case STRATEGY_SONIFICATION or<br>// STRATEGY_ENFORCED_AUDIBLE, AUDIO_DEVICE_NONE otherwise<br>devices.add(devices2);<br><br>// If hdmi system audio mode is on, remove speaker out of output list.<br>if ((strategy == STRATEGY_MEDIA) &&<br>(getForceUse(AUDIO_POLICY_FORCE_FOR_HDMI_SYSTEM_AUDIO) ==<br>AUDIO_POLICY_FORCE_HDMI_SYSTEM_AUDIO_ENFORCED)) {<br>devices.remove(devices.getDevicesFromType(AUDIO_DEVICE_OUT_SPEAKER));<br>}<br><br>bool mediaActiveLocally =<br>outputs.isActiveLocally(toVolumeSource(AUDIO_STREAM_MUSIC),<br>SONIFICATION_RESPECTFUL_AFTER_MUSIC_DELAY)<br>\|\| outputs.isActiveLocally(<br>toVolumeSource(AUDIO_STREAM_ACCESSIBILITY),<br>SONIFICATION_RESPECTFUL_AFTER_MUSIC_DELAY);<br><br>bool ringActiveLocally = outputs.isActiveLocally(toVolumeSource(AUDIO_STREAM_RING), 0);<br>// - for STRATEGY_SONIFICATION and ringtone active:<br>// if SPEAKER was selected, and SPEAKER_SAFE is available, use SPEAKER_SAFE instead<br>// - for STRATEGY_SONIFICATION_RESPECTFUL:<br>// if no media is playing on the device, check for mandatory use of "safe" speaker<br>// when media would have played on speaker, and the safe speaker path is available<br>if (strategy == STRATEGY_SONIFICATION \|\| ringActiveLocally<br>\|\| (strategy == STRATEGY_SONIFICATION_RESPECTFUL && !mediaActiveLocally)) {<br>devices.replaceDevicesByType(<br>AUDIO_DEVICE_OUT_SPEAKER,<br>availableOutputDevices.getDevicesFromType(<br>AUDIO_DEVICE_OUT_SPEAKER_SAFE));<br>}<br>} break;<br><br>......<br>case STRATEGY_NONE:<br>// Happens when internal strategies are processed ("rerouting", "patch"...)<br>break;<br><br>default:<br>ALOGW("%s unknown strategy: %d", __func__, strategy);<br>break;<br>}<br><br>if (devices.isEmpty()) {<br>ALOGV("%s no device found for strategy %d", __func__, strategy);<br>sp<DeviceDescriptor> defaultOutputDevice = getApmObserver()->getDefaultOutputDevice();<br>if (defaultOutputDevice != nullptr) {<br>devices.add(defaultOutputDevice);<br>}<br>ALOGE_IF(devices.isEmpty(),<br>"%s no default device defined", __func__);<br>}<br><br>ALOGVV("%s strategy %d, device %s", __func__,<br>strategy, dumpDeviceTypes(devices.types()).c_str());<br>return devices;<br>}d |
| --- |

**getOutputsForDevices(DeviceVector) : SortedVector<audio_io_handle_t>**

在获取到适合当前设备的策略之后，就需要找到支持这些设备的端口。这里首先通过getOutputsForDevices获取完全支持这些设备和设备编码格式的端口。

| C++SortedVector<audio_io_handle_t> AudioPolicyManager::getOutputsForDevices(<br>const DeviceVector &devices,<br>const SwAudioOutputCollection& openOutputs)<br>{<br>SortedVector<audio_io_handle_t> outputs;<br><br>ALOGVV("%s() devices %s", __func__, devices.toString().c_str());<br>for (size_t i = 0; i < openOutputs.size(); i++) {<br>ALOGVV("output %zu isDuplicated=%d device=%s",<br>i, openOutputs.valueAt(i)->isDuplicated(),<br>openOutputs.valueAt(i)->supportedDevices().toString().c_str());<br>if (openOutputs.valueAt(i)->supportsAllDevices(devices)<br>&& openOutputs.valueAt(i)->devicesSupportEncodedFormats(devices.types())) {<br>ALOGVV("%s() found output %d", __func__, openOutputs.keyAt(i));<br>outputs.add(openOutputs.keyAt(i));<br>}<br>}<br>return outputs;<br>} |
| --- |

**selectOutput ：audio_io_handle_t**

再通过selectOutput，选出一个合适的端口返回。

| C++audio_io_handle_t AudioPolicyManager::selectOutput(const SortedVector<audio_io_handle_t>& outputs,<br>audio_output_flags_t flags,<br>audio_format_t format,<br>audio_channel_mask_t channelMask,<br>uint32_t samplingRate,<br>audio_session_t sessionId)<br>{<br>LOG_ALWAYS_FATAL_IF(!(format == AUDIO_FORMAT_INVALID \|\| audio_is_linear_pcm(format)),<br>"%s called with format %#x", __func__, format);<br><br>// Return the output that haptic-generating attached to when 1) session id is specified,<br>// 2) haptic-generating effect exists for given session id and 3) the output that<br>// haptic-generating effect attached to is in given outputs.<br>if (sessionId != AUDIO_SESSION_NONE) {<br>audio_io_handle_t hapticGeneratingOutput = mEffects.getIoForSession(<br>sessionId, FX_IID_HAPTICGENERATOR);<br>if (outputs.indexOf(hapticGeneratingOutput) >= 0) {<br>return hapticGeneratingOutput;<br>}<br>}<br><br>// Flags disqualifying an output: the match must happen before calling selectOutput()<br>static const audio_output_flags_t kExcludedFlags = (audio_output_flags_t)<br>(AUDIO_OUTPUT_FLAG_HW_AV_SYNC \| AUDIO_OUTPUT_FLAG_MMAP_NOIRQ \| AUDIO_OUTPUT_FLAG_DIRECT);<br><br>// Flags expressing a functional request: must be honored in priority over<br>// other criteria<br>static const audio_output_flags_t kFunctionalFlags = (audio_output_flags_t)<br>(AUDIO_OUTPUT_FLAG_VOIP_RX \| AUDIO_OUTPUT_FLAG_INCALL_MUSIC \|<br>AUDIO_OUTPUT_FLAG_TTS \| AUDIO_OUTPUT_FLAG_DIRECT_PCM \| AUDIO_OUTPUT_FLAG_ULTRASOUND \|<br>AUDIO_OUTPUT_FLAG_SPATIALIZER);<br>// Flags expressing a performance request: have lower priority than serving<br>// requested sampling rate or channel mask<br>static const audio_output_flags_t kPerformanceFlags = (audio_output_flags_t)<br>(AUDIO_OUTPUT_FLAG_FAST \| AUDIO_OUTPUT_FLAG_DEEP_BUFFER \|<br>AUDIO_OUTPUT_FLAG_RAW \| AUDIO_OUTPUT_FLAG_SYNC);<br><br>const audio_output_flags_t functionalFlags =<br>(audio_output_flags_t)(flags & kFunctionalFlags);<br>const audio_output_flags_t performanceFlags =<br>(audio_output_flags_t)(flags & kPerformanceFlags);<br><br>audio_io_handle_t bestOutput = (outputs.size() == 0) ? AUDIO_IO_HANDLE_NONE : outputs[0];<br><br>// select one output among several that provide a path to a particular device or set of<br>// devices (the list was previously build by getOutputsForDevices()).<br>// The priority is as follows:<br>// 1: the output supporting haptic playback when requesting haptic playback<br>// 2: the output with the highest number of requested functional flags<br>//    with tiebreak preferring the minimum number of extra functional flags<br>//    (see b/200293124, the incorrect selection of AUDIO_OUTPUT_FLAG_VOIP_RX).<br>// 3: the output supporting the exact channel mask<br>// 4: the output with a higher channel count than requested<br>// 5: the output with a higher sampling rate than requested<br>// 6: the output with the highest number of requested performance flags<br>// 7: the output with the bit depth the closest to the requested one<br>// 8: the primary output<br>// 9: the first output in the list<br><br>// matching criteria values in priority order for best matching output so far<br>std::vector<uint32_t> bestMatchCriteria(8, 0);<br><br>const uint32_t channelCount = audio_channel_count_from_out_mask(channelMask);<br>const uint32_t hapticChannelCount = audio_channel_count_from_out_mask(<br>channelMask & AUDIO_CHANNEL_HAPTIC_ALL);<br><br>for (audio_io_handle_t output : outputs) {<br>sp<SwAudioOutputDescriptor> outputDesc = mOutputs.valueFor(output);<br>// matching criteria values in priority order for current output<br>std::vector<uint32_t> currentMatchCriteria(8, 0);<br><br>if (outputDesc->isDuplicated()) {<br>continue;<br>}<br>if ((kExcludedFlags & outputDesc->mFlags) != 0) {<br>continue;<br>}<br><br>// If haptic channel is specified, use the haptic output if present.<br>// When using haptic output, same audio format and sample rate are required.<br>const uint32_t outputHapticChannelCount = audio_channel_count_from_out_mask(<br>outputDesc->getChannelMask() & AUDIO_CHANNEL_HAPTIC_ALL);<br>if ((hapticChannelCount == 0) != (outputHapticChannelCount == 0)) {<br>continue;<br>}<br>if (outputHapticChannelCount >= hapticChannelCount<br>&& format == outputDesc->getFormat()<br>&& samplingRate == outputDesc->getSamplingRate()) {<br>currentMatchCriteria[0] = outputHapticChannelCount;<br>}<br><br>// functional flags match<br>const int matchingFunctionalFlags =<br>__builtin_popcount(outputDesc->mFlags & functionalFlags);<br>const int totalFunctionalFlags =<br>__builtin_popcount(outputDesc->mFlags & kFunctionalFlags);<br>// Prefer matching functional flags, but subtract unnecessary functional flags.<br>currentMatchCriteria[1] = 100 * (matchingFunctionalFlags + 1) - totalFunctionalFlags;<br><br>// channel mask and channel count match<br>uint32_t outputChannelCount = audio_channel_count_from_out_mask(<br>outputDesc->getChannelMask());<br>if (channelMask != AUDIO_CHANNEL_NONE && channelCount > 2 &&<br>channelCount <= outputChannelCount) {<br>if ((audio_channel_mask_get_representation(channelMask) ==<br>audio_channel_mask_get_representation(outputDesc->getChannelMask())) &&<br>((channelMask & outputDesc->getChannelMask()) == channelMask)) {<br>currentMatchCriteria[2] = outputChannelCount;<br>}<br>currentMatchCriteria[3] = outputChannelCount;<br>}<br><br>// sampling rate match<br>if (samplingRate > SAMPLE_RATE_HZ_DEFAULT &&<br>samplingRate <= outputDesc->getSamplingRate()) {<br>currentMatchCriteria[4] = outputDesc->getSamplingRate();<br>}<br><br>// performance flags match<br>currentMatchCriteria[5] = popcount(outputDesc->mFlags & performanceFlags);<br><br>// format match<br>if (format != AUDIO_FORMAT_INVALID) {<br>currentMatchCriteria[6] =<br>PolicyAudioPort::kFormatDistanceMax -<br>PolicyAudioPort::formatDistance(format, outputDesc->getFormat());<br>}<br><br>// primary output match<br>currentMatchCriteria[7] = outputDesc->mFlags & AUDIO_OUTPUT_FLAG_PRIMARY;<br><br>// compare match criteria by priority then value<br>if (std::lexicographical_compare(bestMatchCriteria.begin(), bestMatchCriteria.end(),<br>currentMatchCriteria.begin(), currentMatchCriteria.end())) {<br>bestMatchCriteria = currentMatchCriteria;<br>bestOutput = output;<br><br>std::stringstream result;<br>std::copy(bestMatchCriteria.begin(), bestMatchCriteria.end(),<br>std::ostream_iterator<int>(result, " "));<br>ALOGV("%s new bestOutput %d criteria %s",<br>__func__, bestOutput, result.str().c_str());<br>}<br>}<br><br>return bestOutput;<br>} |
| --- |

**MediaServer**

MediaServer进程在mediaserver.rc中声明为服务，并被init进程创建。

| C++service media /system/bin/mediaserver<br>class main<br>user media<br>group audio camera inet net_bt net_bt_admin net_bw_acct drmrpc mediadrm<br>ioprio rt 4<br>task_profiles ProcessCapacityHigh HighPerformance |
| --- |

MediaServer的源码在framworks/av/media/mediaserver/main_mediaserver.cpp中

| C++int main(int argc __unused, char **argv __unused)<br>{<br>signal(SIGPIPE, SIG_IGN);<br><br>sp<ProcessState> proc(ProcessState::self());<br>sp<IServiceManager> sm(defaultServiceManager());<br>ALOGI("ServiceManager: %p", sm.get());<br>MediaPlayerService::instantiate();<br>MediaCodecList::getLocalInstance();<br>ResourceManagerService::instantiate();<br>registerExtensions();<br>::android::hardware::configureRpcThreadpool(16, false);<br>ProcessState::self()->startThreadPool();<br>IPCThreadState::self()->joinThreadPool();<br>::android::hardware::joinRpcThreadpool();<br>} |
| --- |

MediaServer这个服务的工作是创建MediaPlayerService、ResourceManagerService等媒体服务。

**Android IPC**

**AIDL**

**HIDL**

**Messenger**

**Binder**

**WMS模块**

**Android View 体系**

Android 中，你所看见的界面都是由一个个View组成。

**View 的继承关系**

![image](/blog/images/posts/android-notes-wip/014-46271bfb.jpeg)

**View的绘制流程**

当某个View有变化，需要重新绘制时，就会去调用Vew的invalitate()方法。

![image](/blog/images/posts/android-notes-wip/015-0cc57479.png)

在invalidateInternal中会调用其父视图（ViewParent）的invalidateChild

![image](/blog/images/posts/android-notes-wip/016-0218a305.png)

子View的mParent只有两种可能，一种是ViewGroup的实现类，一种是ViewRootImpl实例。当父视图是ViewGroup时，由于目前基本是使用硬件加速，所以会调用onDescendantInvalidated

![image](/blog/images/posts/android-notes-wip/017-4cb9daba.png)

ViewGroup的onDescentdantInvalidated，除了会设置一些标志位以外，只会接着去调用父视图的这个方法，最终会委托到ViewRootImpl的onDescendantInvalidated中，ViewGroup之后会调用自己的invalidate

![image](/blog/images/posts/android-notes-wip/018-e5587554.png)

经过重重险阻，我们终于见到了和View绘制有关的scheduleTraversals（QAQ），在这里面将调用Choreographer的postCallback，传递给它一个保护doTraversal的回调方法，这个方法将在下一帧被调用

![image](/blog/images/posts/android-notes-wip/019-cbe46b60.png)

![image](/blog/images/posts/android-notes-wip/020-a8ec330f.png)

doTraversal在去执行performTraversals，到这里，我们的绘制流程终于正式开始。performTraversals

的内容有点多，这里只简要的看下我们需要关注的。

![image](/blog/images/posts/android-notes-wip/021-99d6cc28.png)

![image](/blog/images/posts/android-notes-wip/022-335de8d8.png)

![image](/blog/images/posts/android-notes-wip/023-2c0672c0.png)

performTraversals会依次去执行测量，布局和绘制三个流程。

在performMessure和performLayout中，他们回去调用View的mesure和layout方法，在调用onMesure和onLayout，如果View是ViewGroup，那是否会去调用子View的mesure和layout由具体实现决定。

在performDraw中，先会调用ViewRootImpl的draw，根据是否开启了硬件绘制，决定不同的流程。这里先只关注软件绘制，在软件绘制中，会获取一个Canvas，给View调用其draw，之后依次绘制背景、内容、子View等。

![image](/blog/images/posts/android-notes-wip/024-ff526f14.png)

**IMS模块**

**Android 开机动画**

开机动画的播放是由frameworks/base/cmds/bootanimation/bootanimation_main.cpp编译出的system/bin/bootanimation程序执行。

当init进程创建SurfaceFlinger，SF在初始化过程中，会创建一个线程去设置service.bootanim.exit、ctl.start系统属性，之后init进程就会去启动bootanimation。

**Android ANR机制**

**Android 恢复出厂设置**

Android 恢复出厂设置最初是在Settings中处理点击恢复出厂设置按钮的逻辑开始。Settings部分还不太熟悉，所以直接从相应Fragment的onClick开始分析。

| Java// MainClearConfirm.java<br>/**<br>* The user has gone through the multiple confirmation, so now we go ahead<br>* and invoke the Checkin Service to reset the device to its factory-default<br>* state (rebooting in the process).<br>*/<br>private Button.OnClickListener mFinalClickListener = new Button.OnClickListener() {<br><br>public void onClick(View v) {<br>if (Utils.isMonkeyRunning()) {<br>return;<br>}<br><br>// pre-flight check hardware support PersistentDataBlockManager<br>if (SystemProperties.get(PERSISTENT_DATA_BLOCK_PROP).equals("")) {<br>return;<br>}<br><br>final PersistentDataBlockManager pdbManager = (PersistentDataBlockManager)<br>getActivity().getSystemService(Context.PERSISTENT_DATA_BLOCK_SERVICE);<br><br>if (shouldWipePersistentDataBlock(pdbManager)) {<br><br>new AsyncTask<Void, Void, Void>() {<br>int mOldOrientation;<br>ProgressDialog mProgressDialog;<br><br>@Override<br>protected Void doInBackground(Void... params) {<br>pdbManager.wipe();<br>return null;<br>}<br><br>@Override<br>protected void onPostExecute(Void aVoid) {<br>mProgressDialog.hide();<br>if (getActivity() != null) {<br>getActivity().setRequestedOrientation(mOldOrientation);<br>doMainClear();<br>}<br>}<br><br>@Override<br>protected void onPreExecute() {<br>mProgressDialog = getProgressDialog();<br>mProgressDialog.show();<br><br>// need to prevent orientation changes as we're about to go into<br>// a long IO request, so we won't be able to access inflate resources on<br>// flash<br>mOldOrientation = getActivity().getRequestedOrientation();<br>getActivity().setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_LOCKED);<br>}<br>}.execute();<br>} else {<br>doMainClear();<br>}<br>} |
| --- |

这部分代码，首先是检查手机是否在跑Monkey，如果是就不处理。之后判PERSISTENT_DATA_BLOCK_PROP这个属性是否存在，这个属性对应的是一个Linux块设备的路径，也是后面进行工厂模式重置中，PersistentDataBlockManager会清除的区域。

接着就是创建一个异步任务去显示进度条、锁定Orientation、清除PersistentDataBlock。并在最后调用doMainClear清除用户数据和缓存

先看下对PersistentDataBlock的清除做了什么

| Java//PersistentDataBlockService.java<br>@Override<br>public void wipe() {<br>enforceOemUnlockWritePermission();<br><br>synchronized (mLock) {<br>int ret = nativeWipe(mDataBlockFile);<br><br>if (ret < 0) {<br>Slog.e(TAG, "failed to wipe persistent partition");<br>} else {<br>mIsWritable = false;<br>Slog.i(TAG, "persistent partition now wiped and unwritable");<br>}<br>}<br>} |
| --- |

在Settings的MainClearConfirm.java中调用的是其pdb的客户端，其通过Binder机制调用服务端的代码。在服务端中，首先是检查权限，之后调用native层的清除方法。

| C++//com_android_server_PersistentDataBlockService.cpp<br>int wipe_block_device(int fd)<br>{<br>uint64_t range[2];<br>int ret;<br>uint64_t len = get_block_device_size(fd);<br><br>range[0] = 0;<br>range[1] = len;<br><br>if (range[1] == 0)<br>return 0;<br><br>ret = ioctl(fd, BLKSECDISCARD, &range);<br>if (ret < 0) {<br>ALOGE("Something went wrong secure discarding block: %s\n", strerror(errno));<br>range[0] = 0;<br>range[1] = len;<br>ret = ioctl(fd, BLKDISCARD, &range);<br>if (ret < 0) {<br>ALOGE("Discard failed: %s\n", strerror(errno));<br>return -1;<br>} else {<br>ALOGE("Wipe via secure discard failed, used non-secure discard instead\n");<br>return 0;<br>}<br><br>}<br><br>return ret;<br>} |
| --- |

在native层中，wipe会首先去打开PERSISTENT_DATA_BLOCK_PROP对应的文件描述符，并在wipe_block_device中，通过ioctl函数向该设备传递BLKSECDISCARD命令。该命令将对这个设备上的数据进行安全清除

补充：PERSISTENT_DATA_BLOCK_PROP所对应的块设备（500KB），其实与FRP功能（Factory Reset Protection）密切相关。这里推测，将这里面的数据清除就是为什么Settings能正常恢复出厂设置而其他方式不能恢复的原因

在完成这个块设备的清除后，就接着调用doMainClear进行双清（data分区和cache分区）。doMainClear的代码是发送一个Intent.ACTION_FACTORY_RESET的广播，这个广播将被[***MasterClearReceiver***](http://10.205.0.38:8080/tran_mtk_t0.mp1.rc_trunk/s?refs=MasterClearReceiver&project=frameworks)接受并处理。

在MasterClearReceiver中，主要工作是判断是否是非系统用户、无头系统用户发送的广播，也即普通用户。如果是普通用户则只清除该用户的数据，反之则创建一个线程调用RecoverySystem的rebootWipeUserData。之后在创建一个WipeDataTask异步任务去清除SD卡的数据。

先看下UserData的清理过程：

| Java// RecoverySystem.java<br>public static void rebootWipeUserData(Context context, boolean shutdown, String reason,<br>boolean force, boolean wipeEuicc) throws IOException {<br>UserManager um = (UserManager) context.getSystemService(Context.USER_SERVICE);<br>if (!force && um.hasUserRestriction(UserManager.DISALLOW_FACTORY_RESET)) {<br>throw new SecurityException("Wiping data is not allowed for this user.");<br>}<br>final ConditionVariable condition = new ConditionVariable();<br><br>Intent intent = new Intent("android.intent.action.MASTER_CLEAR_NOTIFICATION");<br>intent.addFlags(Intent.FLAG_RECEIVER_FOREGROUND<br>\| Intent.FLAG_RECEIVER_INCLUDE_BACKGROUND);<br>context.sendOrderedBroadcastAsUser(intent, UserHandle.SYSTEM,<br>android.Manifest.permission.MASTER_CLEAR,<br>new BroadcastReceiver() {<br>@Override<br>public void onReceive(Context context, Intent intent) {<br>condition.open();<br>}<br>}, null, 0, null, null);<br><br>// Block until the ordered broadcast has completed.<br>condition.block();<br><br>EuiccManager euiccManager = context.getSystemService(EuiccManager.class);<br>if (wipeEuicc) {<br>wipeEuiccData(context, PACKAGE_NAME_EUICC_DATA_MANAGEMENT_CALLBACK);<br>} else {<br>removeEuiccInvisibleSubs(context, euiccManager);<br>}<br><br>String shutdownArg = null;<br>if (shutdown) {<br>shutdownArg = "--shutdown_after";<br>}<br><br>String reasonArg = null;<br>if (!TextUtils.isEmpty(reason)) {<br>String timeStamp = DateFormat.format("yyyy-MM-ddTHH:mm:ssZ", System.currentTimeMillis()).toString();<br>reasonArg = "--reason=" + sanitizeArg(reason + "," + timeStamp);<br>}<br><br>final String localeArg = "--locale=" + Locale.getDefault().toLanguageTag() ;<br>bootCommand(context, shutdownArg, "--wipe_data", reasonArg, localeArg);<br>} |
| --- |

在这个方法里面，关键代码是bootCommand(context, shutdownArg, "--wipe_data", reasonArg, localeArg);其功能是将这些参数写入BCB（Bootloader control block）中，具体位置是/cache/recovery/command。之后进行重启，重启过程中，bootloader会读取到这个参数，并进行相应的数据清除工作（留待bootloader部分继续分析）

现在可以先看下bootCommand是怎么进行写入命令工作的

| Javaprivate static void bootCommand(Context context, String... args) throws IOException {<br>LOG_FILE.delete();<br><br>StringBuilder command = new StringBuilder();<br>for (String arg : args) {<br>if (!TextUtils.isEmpty(arg)) {<br>command.append(arg);<br>command.append("\n");<br>}<br>}<br><br>// Write the command into BCB (bootloader control block) and boot from<br>// there. Will not return unless failed.<br>RecoverySystem rs = (RecoverySystem) context.getSystemService(Context.RECOVERY_SERVICE);<br>rs.rebootRecoveryWithCommand(command.toString());<br><br>throw new IOException("Reboot failed (no permissions?)");<br>} |
| --- |

可以看到，最初的部分是将这些参数构造成一个字符串，之后调用RecoverySystemService.rebootRecoveryWithCommand。

在最后还直接抛出了一个异常。这里之所以会这样写，是因为在调用rebootRecoveryWithCommand的过程中，还会通过PowerManagerService进行关机，自然代码就不会执行到异常抛出。反正如果关机失败，则抛出异常。

| Java//RecoveryManagerService.java<br>@Override // Binder call<br>public void rebootRecoveryWithCommand(String command) {<br>if (DEBUG) Slog.d(TAG, "rebootRecoveryWithCommand: [" + command + "]");<br>synchronized (sRequestLock) {<br>if (!setupOrClearBcb(true, command)) {<br>return;<br>}<br><br>// Having set up the BCB, go ahead and reboot.<br>PowerManager pm = mInjector.getPowerManager();<br>pm.reboot(PowerManager.REBOOT_RECOVERY);<br>}<br>} |
| --- |

在RMS里面，通过setuoOrClearBcb去写入命令

| Javaprivate boolean setupOrClearBcb(boolean isSetup, String command) {<br>mContext.enforceCallingOrSelfPermission(android.Manifest.permission.RECOVERY, null);<br><br>final boolean available = checkAndWaitForUncryptService();<br>if (!available) {<br>Slog.e(TAG, "uncrypt service is unavailable.");<br>return false;<br>}<br><br>if (isSetup) {<br>mInjector.systemPropertiesSet("ctl.start", "setup-bcb");<br>} else {<br>mInjector.systemPropertiesSet("ctl.start", "clear-bcb");<br>}<br><br>// Connect to the uncrypt service socket.<br>UncryptSocket socket = mInjector.connectService();<br>if (socket == null) {<br>Slog.e(TAG, "Failed to connect to uncrypt socket");<br>return false;<br>}<br><br>try {<br>// Send the BCB commands if it's to setup BCB.<br>if (isSetup) {<br>socket.sendCommand(command);<br>}<br><br>// Read the status from the socket.<br>int status = socket.getPercentageUncrypted();<br><br>// Ack receipt of the status code. uncrypt waits for the ack so<br>// the socket won't be destroyed before we receive the code.<br>socket.sendAck();<br><br>if (status == 100) {<br>Slog.i(TAG, "uncrypt " + (isSetup ? "setup" : "clear")<br>+ " bcb successfully finished.");<br>} else {<br>// Error in /system/bin/uncrypt.<br>Slog.e(TAG, "uncrypt failed with status: " + status);<br>return false;<br>}<br>} catch (IOException e) {<br>Slog.e(TAG, "IOException when communicating with uncrypt:", e);<br>return false;<br>} finally {<br>socket.close();<br>}<br><br>return true;<br>} |
| --- |

这里面的主要工作是通过LocalSocket与UncryptService通信，并通过sendCommand，让UncrptService将命令写入到BCB中。之所以要使用这个服务，应该是和Android对分区进行了加密有关，需要通过这个服务进行解密。

**Linux 八种IPC方式：TODO**

**套接字 Socket**

**无名管道 pipe**

**具名管道 fifo**

**内存映射 mapped memeory**

**共享内存 shared memory**

顾名思义，共享内存即为为多个进程之间分配同一块物理内存空间。进程在分配该内存之后，将其映射到进程自己的虚拟内存空间。共享内存函数由shmget、shmat、shmdt、shmctl四个函数组成。

**关键函数**

| shmget(得到一个共享内存标识符或创建一个共享内存对象) |  |  |
| --- | --- | --- |
| 所需头文件 | #include <sys/ipc.h>#include <sys/shm.h> |  |
| 函数说明 | 得到一个共享内存标识符或创建一个共享内存对象并返回共享内存标识符 |  |
| 函数原型 | int shmget(key_t key, size_t size, int shmflg) |  |
| 函数传入值 | key | 0(IPC_PRIVATE)：会建立新共享内存对象 |
| 大于0的32位整数：视参数shmflg来确定操作。通常要求此值来源于ftok返回的IPC键值 |  |  |
| size | 大于0的整数：新建的共享内存大小，以字节为单位（大小需要是getPageSize的整数倍） |  |
| 0：只获取共享内存时指定为0 |  |  |
| shmflg | 0：取共享内存标识符，若不存在则函数会报错 |  |
| IPC_CREAT：当shmflg&IPC_CREAT为真时，如果内核中不存在键值与key相等的共享内存，则新建一个共享内存；如果存在这样的共享内存，返回此共享内存的标识符 |  |  |
| IPC_CREAT\|IPC_EXCL：如果内核中不存在键值 与key相等的共享内存，则新建一个共享内存；如果存在这样的共享内存则报错 |  |  |
| 函数返回值 | 成功：返回共享内存的标识符 |  |
| 出错：-1，错误原因存于errno中 |  |  |
| 附加说明 | 上述shmflg参数为模式标志参数，使用时需要与IPC对象存取权限（如0600）进行\|运算来确定信号量集的存取权限 |  |
| 错误代码 | EINVAL：参数size小于SHMMIN或大于SHMMAXEEXIST：预建立key所指的共享内存，但已经存在EIDRM：参数key所指的共享内存已经删除ENOSPC：超过了系统允许建立的共享内存的最大值(SHMALL)ENOENT：参数key所指的共享内存不存在，而参数shmflg未设IPC_CREAT位EACCES：没有权限ENOMEM：核心内存不足 |  |

| shmat(把共享内存区对象映射到调用进程的地址空间) |  |  |
| --- | --- | --- |
| 所需头文件 | #include <sys/types.h>#include <sys/shm.h> |  |
| 函数说明 | 连接共享内存标识符为shmid的共享内存，连接成功后把共享内存区对象映射到调用进程的地址空间，随后可像本地空间一样访问 |  |
| 函数原型 | void *shmat(int shmid, const void *shmaddr, int shmflg) |  |
| 函数传入值 | shmid | 共享内存标识符 |
| shmaddr | 指定共享内存出现在进程内存地址的什么位置，直接指定为NULL让内核自己决定一个合适的地址位置 |  |
| shmflg | SHM_RDONLY：为只读模式，其他为读写模式 |  |
| 函数返回值 | 成功：附加好的共享内存地址 |  |
| 出错：-1，错误原因存于errno中 |  |  |
| 附加说明 | fork后子进程继承已连接的共享内存地址。exec后该子进程与已连接的共享内存地址自动脱离(detach)。进程结束后，已连接的共享内存地址会自动脱离(detach) |  |
| 错误代码 | EACCES：无权限以指定方式连接共享内存EINVAL：无效的参数shmid或shmaddrENOMEM：核心内存不足 |  |

**信号 signal**

**信号量 semaphore**

**消息队列 message queue**

**文件 file**

**参考文献**

《系统属性 SystemProperty详解》 [https://www.likecs.com/show-306477877.html#sc=15697.791015625](https://www.likecs.com/show-306477877.html#sc=15697.791015625)

《恢复出厂设置流程》[http://www.taodudu.cc/news/show-4572891.html](http://www.taodudu.cc/news/show-4572891.html)

《探索 Android 大杀器——Handler》 [https://zhuanlan.zhihu.com/p/22904405](https://zhuanlan.zhihu.com/p/22904405)
