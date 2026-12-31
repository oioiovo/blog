---
slug: blastbufferqueue
title: "BLASTBufferQueue"
summary: "BLASTBufferQueue是一个完全运行在APP进程（生产端和消费端都在RenderThread）的一个特殊的BufferQueue（…"
date: 2026-03-13
tags: [Android, 显示系统]
dir: android/framework
---
BLASTBufferQueue是一个完全运行在APP进程（生产端和消费端都在RenderThread）的一个特殊的BufferQueue（关于BufferQueue参见[BufferQueue](https://www.yuque.com/chenshili-acmw6/xmv20z/cax186x5ml6eawgw)）。本质上是对BufferQueue的封装。

和我最初的猜想不同，APP进程和SF进程之间，传输帧数据并不是直接通过BufferQueue（生产端是APP，消费端是SF）这样进行。似乎是为解决死锁问题，Google解耦了帧提交的流程。现在buffer的提交到sf，实际是通过SurfaceControl::Transaction直接提交的

## App BBQ的创建

当应用relayoutWindow时，会在WMS端创建SurfaceControl，并返回给APP端

```java
 SurfaceControl createSurfaceLocked() {
        final WindowState w = mWin;

        if (mSurfaceControl != null) {
            return mSurfaceControl;
        }

        w.setHasSurface(false);

        ProtoLog.i(WM_DEBUG_ANIM, "createSurface %s: mDrawState=DRAW_PENDING", this);

        //......

        // Set up surface control with initial size.
        try {

            // This can be removed once we move all Buffer Layers to use BLAST.
            final boolean isHwAccelerated = (attrs.flags & FLAG_HARDWARE_ACCELERATED) != 0;
            final int format = isHwAccelerated ? PixelFormat.TRANSLUCENT : attrs.format;

            mTitle = attrs.getTitle().toString();
            Trace.traceBegin(TRACE_TAG_WINDOW_MANAGER, "new SurfaceControl");
            mSurfaceControl = mWin.makeSurface()
                    .setParent(mWin.mSurfaceControl)
                    .setName(mTitle)
                    .setFormat(format)
                    .setFlags(flags)
                    .setMetadata(METADATA_WINDOW_TYPE, attrs.type)
                    .setMetadata(METADATA_OWNER_UID, mSession.mUid)
                    .setMetadata(METADATA_OWNER_PID, mSession.mPid)
                    .setCallsite("WindowSurfaceController")
                    .setBLASTLayer().build();
            Trace.traceEnd(TRACE_TAG_WINDOW_MANAGER);

            if (!setScPropertiesInClient()) {
                setColorSpaceAgnosticLocked(
                        (attrs.privateFlags & LayoutParams.PRIVATE_FLAG_COLOR_SPACE_AGNOSTIC) != 0);
            }

            w.setHasSurface(true);
            // The surface instance is changed. Make sure the input info can be applied to the
            // new surface, e.g. relaunch activity.
            w.mInputWindowHandle.forceChange();

            ProtoLog.i(WM_SHOW_SURFACE_ALLOC,
                    "  CREATE SURFACE %s: pid=%d format=%d flags=0x%x / %s",
                    mSurfaceControl, mSession.mPid, attrs.format, flags, this);
        } catch (OutOfResourcesException e) {
            Slog.w(TAG, "OutOfResourcesException creating surface");
            mService.mRoot.reclaimSomeSurfaceMemory(this, "create", true);
            mDrawState = NO_SURFACE;
            return null;
        } catch (Exception e) {
            Slog.e(TAG, "Exception creating surface (parent dead?)", e);
            mDrawState = NO_SURFACE;
            return null;
        }

        if (DEBUG) {
            Slog.v(TAG, "Got surface: " + mSurfaceControl
                    + ", set left=" + w.getFrame().left + " top=" + w.getFrame().top);
        }

        if (SHOW_LIGHT_TRANSACTIONS) {
            Slog.i(TAG, ">>> OPEN TRANSACTION createSurfaceLocked");
            WindowManagerService.logSurface(w, "CREATE pos=("
                    + w.getFrame().left + "," + w.getFrame().top + ") HIDE", false);
        }

        mLastHidden = true;

        if (DEBUG) Slog.v(TAG, "Created surface " + this);
        return mSurfaceControl;
    }
```

随后通过[updateBlastSurfaceIfNeeded](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;bpv=1;bpt=1;l=2755?gsn=updateBlastSurfaceIfNeeded&gs=KYTHE%3A%2F%2Fkythe%3A%2F%2Fandroid.googlesource.com%2Fplatform%2Fsuperproject%2Fmain%2F%2Fmain%3Flang%3Djava%3Fpath%3Dandroid.view.ViewRootImpl%23c805a4b2632dbb1bc1f8fecbe3e3ff9e8df9960532f757b7375e53f0b1a80b59)方法，使用WMS创建的SurfaceControl，来在App进程中创建BLASTBufferQueue和Surface

```java
    void updateBlastSurfaceIfNeeded() {
        if (!mSurfaceControl.isValid()) {
            return;
        }

        //......
        mBlastBufferQueue = new BLASTBufferQueue(mTag, mSurfaceControl,
                mSurfaceSize.x, mSurfaceSize.y, mWindowAttributes.format);
        mBlastBufferQueue.setTransactionHangCallback(sTransactionHangCallback);
        // If we create and destroy BBQ without recreating the SurfaceControl, we can end up
        // queuing buffers on multiple apply tokens causing out of order buffer submissions. We
        // fix this by setting the same apply token on all BBQs created by this VRI.
        mBlastBufferQueue.setApplyToken(mBbqApplyToken);
        Surface blastSurface;
        if (addSchandleToVriSurface()) {
            blastSurface = mBlastBufferQueue.createSurfaceWithHandle();
        } else {
            blastSurface = mBlastBufferQueue.createSurface();
        }
        // Only call transferFrom if the surface has changed to prevent inc the generation ID and
        // causing EGL resources to be recreated.
        mSurface.transferFrom(blastSurface);

        //......
    }
```

和BufferQueue一样，BLASTBufferQueue的java类也只是一个包装层，其实现还是在native层的

```java
package android.graphics;

public final class BLASTBufferQueue {
    public long mNativeObject; // BLASTBufferQueue*

    private static native long nativeCreate(String name, boolean updateDestinationFrame);
    private static native void nativeDestroy(long ptr);
    private static native Surface nativeGetSurface(long ptr, boolean includeSurfaceControlHandle);
    private static native boolean nativeSyncNextTransaction(long ptr,
                                                            Consumer<SurfaceControl.Transaction> callback, boolean acquireSingleBuffer);
    //......
    private static native void nativeUpdate(long ptr, long surfaceControl, long width, long height,
                                            int format);
    //......
    private static native void nativeApplyPendingTransactions(long ptr, long frameNumber);
    //......
    private static native void nativeSetApplyToken(long ptr, IBinder applyToken);

    public BLASTBufferQueue(String name, SurfaceControl sc, int width, int height,
                            @PixelFormat.Format int format) {
        this(name, true /* updateDestinationFrame */);
        update(sc, width, height, format);
    }

    /**
     * Updates {@link SurfaceControl}, size, and format for a particular BLASTBufferQueue
     * @param sc The new SurfaceControl that this BLASTBufferQueue will update
     * @param width The new width for the buffer.
     * @param height The new height for the buffer.
     * @param format The new format for the buffer.
     */
    public void update(SurfaceControl sc, int width, int height, @PixelFormat.Format int format) {
        nativeUpdate(mNativeObject, sc.mNativeObject, width, height, format);
    }

}
```

## BLASTBufferQueue

首先看BLASTBufferQueue的声明

```cpp
class BLASTBufferQueue : public ConsumerBase::FrameAvailableListener {
    void onFrameReplaced(const BufferItem& item) override;
    void onFrameAvailable(const BufferItem& item) override;
    void onFrameDequeued(const uint64_t) override;
    void onFrameCancelled(const uint64_t) override;

     void update(const sp<SurfaceControl>& surface, uint32_t width, uint32_t height, int32_t format);
}
```
