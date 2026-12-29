---
slug: android-animation-system
title: "Android 动画系统"
summary: "Android的动画系统，其实现于一个叫做Choreographer的东西紧密相关，这个Choreographer的作用，主要是用于在底层出…"
date: 2023-12-02
tags: [Android, 动画]
dir: android/framework
---
## 概览

Android的动画系统，其实现于一个叫做Choreographer的东西紧密相关，这个Choreographer的作用，主要是用于在底层出现Vsync信号时，触发SystemSever或者App的一系列的回调，来实现每一帧具体的动画、布局测量、绘制、Input输入等功能，具体内容请看Choreographer章节的介绍。

在了解Android的动画系统前需要先了解下WMS的WindowContainer的层级结构以及其含义

![image](/blog/images/posts/android-animation-system/001-9b24b3f9.webp)

### 动画的分类

针对动画的不同操作目标，动画的具体实现也有所不同。从Surface的角度看，动画可以分为窗口动画、过渡动画等。

| 目标WindowContainer | 名称 | 举例 |
| --- | --- | --- |
| WindowState | 窗口动画 | Toast的弹出动画、PopupWindow的弹出动画 |
| AppWindowToken | 过渡动画 | App从桌面启动的动画 |
| Task | Task动画 | Recents的动画，PIP动画 |
| DisplayContent | 全屏动画 | 转屏动画 |

## 窗口动画

窗口动画实现了包括窗口打开、窗口关闭等动画效果，其操作的Surface是WindowState的Surface。当系统开始relayoutWindow、显示Keyguard等操作时，会通过WindowSurfacePlacer工具类，去调用RootWindowContainer.performSurfacePlacement()。然后RootWindowContainer会调用其下的所有DisplayContent的applySurfaceChangeTransaction()，当然一般来说，我们手机只有一个DisplayContent（因为只有一块屏幕）。

而DisplayContent又会对其下的所有WindowState，即每一个wms窗口执行其DisplayContent.mApplySurfaceChangesTransaction()。在这里面会去更新每个窗口的Obscured（是否被其他窗口遮盖）、是否需要去持有亮屏锁、获取窗口首选的刷新率等。

```java
private final Consumer<WindowState> mApplySurfaceChangesTransaction = w -> {
    final WindowSurfacePlacer surfacePlacer = mWmService.mWindowPlacerLocked;
    final boolean obscuredChanged = w.mObscured !=
    mTmpApplySurfaceChangesTransactionState.obscured;
    final RootWindowContainer root = mWmService.mRoot;

    // Update effect.
    w.mObscured = mTmpApplySurfaceChangesTransactionState.obscured;

    if (!mTmpApplySurfaceChangesTransactionState.obscured) {
        final boolean isDisplayed = w.isDisplayed();

        if (isDisplayed && w.isObscuringDisplay()) {
            // This window completely covers everything behind it, so we want to leave all
            // of them as undimmed (for performance reasons).
            mObscuringWindow = w;
            mTmpApplySurfaceChangesTransactionState.obscured = true;
        }

        final boolean displayHasContent = root.handleNotObscuredLocked(w,
                                                                       mTmpApplySurfaceChangesTransactionState.obscured,
                                                                       mTmpApplySurfaceChangesTransactionState.syswin);

        if (!mTmpApplySurfaceChangesTransactionState.displayHasContent
            && !getDisplayPolicy().isWindowExcludedFromContent(w)) {
            mTmpApplySurfaceChangesTransactionState.displayHasContent |= displayHasContent;
        }

        if (w.mHasSurface && isDisplayed) {
            if ((w.mAttrs.flags & FLAG_KEEP_SCREEN_ON) != 0) {
                //是否需要后续触发亮屏
                mTmpHoldScreenWindow = w;
            } else if (w == mLastWakeLockHoldingWindow) {
                ProtoLog.d(WM_DEBUG_KEEP_SCREEN_ON,
                           "handleNotObscuredLocked: %s was holding screen wakelock but no longer "
                           + "has FLAG_KEEP_SCREEN_ON!!! called by%s",
                           w, Debug.getCallers(10));
            }

            final int type = w.mAttrs.type;
            if (type == TYPE_SYSTEM_DIALOG
                || type == TYPE_SYSTEM_ERROR
                || (type == TYPE_NOTIFICATION_SHADE
                    &&  mWmService.mPolicy.isKeyguardShowing())) {
                mTmpApplySurfaceChangesTransactionState.syswin = true;
            }

            //刷新率相关
            .....
        }
    }

    if (obscuredChanged && w.isVisible() && mWallpaperController.isWallpaperTarget(w)) {
        //更新壁纸可见性
        mWallpaperController.updateWallpaperVisibility();
    }

    w.handleWindowMovedIfNeeded();

    final WindowStateAnimator winAnimator = w.mWinAnimator;

    //Slog.i(TAG, "Window " + this + " clearing mContentChanged - done placing");
    w.resetContentChanged();

    // Moved from updateWindowsAndWallpaperLocked().
    if (w.mHasSurface) {
        // Take care of the window being ready to display.
        final boolean committed = winAnimator.commitFinishDrawingLocked();
        if (isDefaultDisplay && committed) {
            if (w.hasWallpaper()) {
                ProtoLog.v(WM_DEBUG_WALLPAPER,
                           "First draw done in potential wallpaper target %s", w);
                mWallpaperMayChange = true;
                pendingLayoutChanges |= FINISH_LAYOUT_REDO_WALLPAPER;
                if (DEBUG_LAYOUT_REPEATS) {
                    surfacePlacer.debugLayoutRepeats(
                        "wallpaper and commitFinishDrawingLocked true",
                        pendingLayoutChanges);
                }
            }
        }
    }

    final ActivityRecord activity = w.mActivityRecord;
    if (activity != null && activity.isVisibleRequested()) {
        activity.updateLetterboxSurface(w);
        final boolean updateAllDrawn = activity.updateDrawnWindowStates(w);
        if (updateAllDrawn && !mTmpUpdateAllDrawn.contains(activity)) {
            mTmpUpdateAllDrawn.add(activity);
        }
    }

    w.updateResizingWindowIfNeeded();
};
```

如果此时当前WindowState是有对应的Surface（即已经relayoutWindow），那么就会调用WindowStateAnimator.commitFinishDrawingLocked()改变当前窗口的DrawState为READY_TO_SHOW，之后，如果该WindowState是某个ActivityRecord的窗口，且ActivityRecord.canShowWindow为真，那么会通过执行WindowState.performShowLocked()将DrawState状态切换为HAS_DRAWN，并触发相应的进入动画。

```java
// This must be called while inside a transaction.
boolean commitFinishDrawingLocked() {
    if (DEBUG_STARTING_WINDOW_VERBOSE &&
        mWin.mAttrs.type == WindowManager.LayoutParams.TYPE_APPLICATION_STARTING) {
        Slog.i(TAG, "commitFinishDrawingLocked: " + mWin + " cur mDrawState="
               + drawStateToString());
    }
    if (mDrawState != COMMIT_DRAW_PENDING && mDrawState != READY_TO_SHOW) {
        return false;
    }
    ProtoLog.i(WM_DEBUG_ANIM, "commitFinishDrawingLocked: mDrawState=READY_TO_SHOW %s",
               mSurfaceController);
    mDrawState = READY_TO_SHOW;
    boolean result = false;
    final ActivityRecord activity = mWin.mActivityRecord;
    if (activity == null || activity.canShowWindows()
        || mWin.mAttrs.type == TYPE_APPLICATION_STARTING) {
        result = mWin.performShowLocked();
    }
    return result;
}
```

在WindowState.performShowLocked中会调用ActivityRecord相关回调，随后如果需要会通过WMS打开屏幕。随后才是我们这里的正题，WindowStateAnimator.applyEnterAnimationLocked()和scheduleAnimationLocked()。

```java
// This must be called while inside a transaction.
boolean performShowLocked() {
    ......

    logPerformShow("Showing ");

    mWmService.enableScreenIfNeededLocked();
    mWinAnimator.applyEnterAnimationLocked();

    // Force the show in the next prepareSurfaceLocked() call.
    mWinAnimator.mLastAlpha = -1;
    ProtoLog.v(WM_DEBUG_ANIM, "performShowLocked: mDrawState=HAS_DRAWN in %s", this);
    mWinAnimator.mDrawState = HAS_DRAWN;
    mWmService.scheduleAnimationLocked();

    //更新其子WindowState
    ......

    return true;
}
```

在applyEnterAnimationLocked()中，会更加mEnterAnimationPending是否为true，传入applyAnimationLocked()一个transit的参数，这个参数在addWindow或者relayoutWindow时可能会变为true，其含义是窗口的变化类型（打开、退出、显示、隐藏）。这里我们假设是进入动画。

```java
void applyEnterAnimationLocked() {
    ......

    final int transit;
    if (mEnterAnimationPending) {
        mEnterAnimationPending = false;
        transit = WindowManagerPolicy.TRANSIT_ENTER;
    } else {
        transit = WindowManagerPolicy.TRANSIT_SHOW;
    }

    // We don't apply animation for application main window here since this window type
    // should be controlled by ActivityRecord in general. Wallpaper is also excluded because
    // WallpaperController should handle it.
    if (mAttrType != TYPE_BASE_APPLICATION && !mIsWallpaper) {
        applyAnimationLocked(transit, true);
    }

    ......
}
```

随后如果当前WindowState的WindowToken如果可以去做动画，那么首先会尝试通过DisplayPolicy.selectAnimation()去加载对应的系统动画资源ID，但这个主要是用于加载一些系统窗口的动画资源，例如状态栏、导航栏等。而其他的窗口，则会根据其transit类型，对应到合适的attr。随后通过AppTransition加载该属性对应的真正的动画对象，并在之后通过WindowState.startAnimation去启动该动画。

```java
boolean applyAnimationLocked(int transit, boolean isEntrance) {
    ......

    // Only apply an animation if the display isn't frozen.  If it is
    // frozen, there is no reason to animate and it can cause strange
    // artifacts when we unfreeze the display if some different animation
    // is running.
    if (mWin.mToken.okToAnimate()) {
        int anim = mWin.getDisplayContent().getDisplayPolicy().selectAnimation(mWin, transit);
        int attr = -1;
        Animation a = null;
        if (anim != DisplayPolicy.ANIMATION_STYLEABLE) {
            if (anim != DisplayPolicy.ANIMATION_NONE) {
                Trace.traceBegin(Trace.TRACE_TAG_WINDOW_MANAGER, "WSA#loadAnimation");
                a = AnimationUtils.loadAnimation(mContext, anim);
                Trace.traceEnd(Trace.TRACE_TAG_WINDOW_MANAGER);
            }
        } else {
            switch (transit) {
                case WindowManagerPolicy.TRANSIT_ENTER:
                    attr = com.android.internal.R.styleable.WindowAnimation_windowEnterAnimation;
                    break;
                case WindowManagerPolicy.TRANSIT_EXIT:
                    attr = com.android.internal.R.styleable.WindowAnimation_windowExitAnimation;
                    break;
                case WindowManagerPolicy.TRANSIT_SHOW:
                    attr = com.android.internal.R.styleable.WindowAnimation_windowShowAnimation;
                    break;
                case WindowManagerPolicy.TRANSIT_HIDE:
                    attr = com.android.internal.R.styleable.WindowAnimation_windowHideAnimation;
                    break;
            }
            if (attr >= 0) {
                a = mWin.getDisplayContent().mAppTransition.loadAnimationAttr(
                    mWin.mAttrs, attr, TRANSIT_OLD_NONE);
            }
        }
        if (ProtoLogImpl.isEnabled(WM_DEBUG_ANIM)) {
            ProtoLog.v(WM_DEBUG_ANIM, "applyAnimation: win=%s"
                       + " anim=%d attr=0x%x a=%s transit=%d type=%d isEntrance=%b Callers %s",
                       this, anim, attr, a, transit, mAttrType, isEntrance, Debug.getCallers(20));
        }
        if (a != null) {
            Trace.traceBegin(Trace.TRACE_TAG_WINDOW_MANAGER, "WSA#startAnimation");
            mWin.startAnimation(a);
            Trace.traceEnd(Trace.TRACE_TAG_WINDOW_MANAGER);
            mAnimationIsEntrance = isEntrance;
        }
    } else {
        mWin.cancelAnimation();
    }

    return mWin.isAnimating(0 /* flags */, ANIMATION_TYPE_WINDOW_ANIMATION);
}
```

WindowState.startAnimation()中首先是对Animation进行初始化，随后将其封装为一个WindowAnimationSpec，该对象继承自AnimationSpec，可以理解为是用于描述LocalAnimationAdapter该如何应用动画的接口。之后构建一个LocalAnimationAdapter。该适配器会在后续被SurfaceAnimator调用，用于启动动画。

```java
void startAnimation(Animation anim) {
    	......

        final DisplayInfo displayInfo = getDisplayInfo();
        anim.initialize(mWindowFrames.mFrame.width(), mWindowFrames.mFrame.height(),
                displayInfo.appWidth, displayInfo.appHeight);
        anim.restrictDuration(MAX_ANIMATION_DURATION);
        anim.scaleCurrentDuration(mWmService.getWindowAnimationScaleLocked());
        final AnimationAdapter adapter = new LocalAnimationAdapter(
                new WindowAnimationSpec(anim, mSurfacePosition, false /* canSkipFirstFrame */,
                        0 /* windowCornerRadius */),
                mWmService.mSurfaceAnimationRunner);
        startAnimation(getPendingTransaction(), adapter);
        commitPendingTransaction();
    }
```

随后，会通过getPendingTransaction()获取一个Transaction（我的理解是上层操作SurfaceFlinger的一组事务接口）。SurfaceAnimator，再借此来创建一个AnimationLesh（皮带，是一个没有Buffer的Surface，根据官方的描述，应该是用于捆住和动画相关的Surface。并在动画结束后重新将这些Surface挂载(reparent)到其原本的父节点上）。之后会触发WindowState相关的回调，并接着调用AnimationAdapter.startAnimation()启动动画。

```java
/**
     * Starts an animation.
     *
     * @param anim The object that bridges the controller, {@link SurfaceAnimator}, with the
     *             component responsible for running the animation. It runs the animation with
     *             {@link AnimationAdapter#startAnimation} once the hierarchy with
     *             the Leash has been set up.
     * @param hidden Whether the container holding the child surfaces is currently visible or not.
     *               This is important as it will start with the leash hidden or visible before
     *               handing it to the component that is responsible to run the animation.
     * @param animationFinishedCallback The callback being triggered when the animation finishes.
     * @param animationCancelledCallback The callback is triggered after the SurfaceAnimator sends a
     *                                   cancel call to the underlying AnimationAdapter.
     * @param snapshotAnim The animation to run for the snapshot. {@code null} if there is no
     *                     snapshot.
     */
void startAnimation(Transaction t, AnimationAdapter anim, boolean hidden,
                    @AnimationType int type,
                    @Nullable OnAnimationFinishedCallback animationFinishedCallback,
                    @Nullable Runnable animationCancelledCallback,
                    @Nullable AnimationAdapter snapshotAnim, @Nullable SurfaceFreezer freezer) {
    cancelAnimation(t, true /* restarting */, true /* forwardCancel */);
    mAnimation = anim;
    mAnimationType = type;
    mSurfaceAnimationFinishedCallback = animationFinishedCallback;
    mAnimationCancelledCallback = animationCancelledCallback;
    final SurfaceControl surface = mAnimatable.getSurfaceControl();
    if (surface == null) {
        Slog.w(TAG, "Unable to start animation, surface is null or no children.");
        cancelAnimation();
        return;
    }
    mLeash = freezer != null ? freezer.takeLeashForAnimation() : null;
    if (mLeash == null) {
        mLeash = createAnimationLeash(mAnimatable, surface, t, type,
                                      mAnimatable.getSurfaceWidth(), mAnimatable.getSurfaceHeight(), 0 /* x */,
                                      0 /* y */, hidden, mService.mTransactionFactory);
        mAnimatable.onAnimationLeashCreated(t, mLeash);
    }
    mAnimatable.onLeashAnimationStarting(t, mLeash);
    if (mAnimationStartDelayed) {
        ProtoLog.i(WM_DEBUG_ANIM, "Animation start delayed for %s", mAnimatable);
        return;
    }
    mAnimation.startAnimation(mLeash, t, type, mInnerAnimationFinishedCallback);
    if (ProtoLogImpl.isEnabled(WM_DEBUG_ANIM)) {
        StringWriter sw = new StringWriter();
        PrintWriter pw = new PrintWriter(sw);
        mAnimation.dump(pw, "");
        ProtoLog.d(WM_DEBUG_ANIM, "Animation start for %s, anim=%s", mAnimatable, sw);
    }
        ......
}
```

在LocalAnimationAdapter中，其实是借助SurfaceAnimationRunner将需要执行的动画，放入PendingAnimations，提交给Choreographer相应的帧回调，来实现动画。

![image](/blog/images/posts/android-animation-system/002-f3a99cf5.png)

需要补充的一点，这里SurfaceAnimationRunner是WMS的一个成员变量，专门用于执行Surface动画，且不需要持有WMS大锁。每一个窗口都可以通过startAnimation将需要执行的动画放入PendingsAnimations，以待后续执行。随后，SurfaceAnimationRunner将向Choreographer提交一个startAnimations的回调，当下一帧到来时，Choreographer会调用该回调启动动画。

```java
void startAnimation(AnimationSpec a, SurfaceControl animationLeash, Transaction t,
                    Runnable finishCallback) {
    synchronized (mLock) {
        final RunningAnimation runningAnim = new RunningAnimation(a, animationLeash,
                                                                  finishCallback);
        boolean requiresEdgeExtension = requiresEdgeExtension(a);

        if (requiresEdgeExtension) {
            ......

            // We must wait for t to be committed since otherwise the leash doesn't have the
            // windows we want to screenshot and extend as children.
            t.addTransactionCommittedListener(mEdgeExtensionExecutor, () -> {
                ......

                synchronized (mLock) {
                    // only run if animation is not yet canceled by this point
                    if (mPreProcessingAnimations.get(animationLeash) == runningAnim) {
                        ......

                        mPendingAnimations.put(animationLeash, runningAnim);
                        if (!mAnimationStartDeferred && mPreProcessingAnimations.isEmpty()) {
                            mChoreographer.postFrameCallback(this::startAnimations);
                        }
                    }
                }
            });
        }

        if (!requiresEdgeExtension) {
            mPendingAnimations.put(animationLeash, runningAnim);
            if (!mAnimationStartDeferred && mPreProcessingAnimations.isEmpty()) {
                mChoreographer.postFrameCallback(this::startAnimations);
            }

            // Some animations (e.g. move animations) require the initial transform to be
            // applied immediately.
            applyTransformation(runningAnim, t, 0 /* currentPlayTime */);
        }
    }
}
```

startAnimations()这个回调的功能就是从之前mPendingsAnimations中取出一个动画，并创建一个ValueAnimator。并通过ValueAnimator来真正的其实动画（applyTransformation、注册下一个动画帧等操作）。补充一点，ValueAnimator是Android的一个公共API，应用也可以通过它来实现一些应用内部的动画效果，其原理本质上也是通过向Choreographer提交动画帧回调，并在Vsync信号到来时，执行该回调，处理相关的动画逻辑。

```java
@GuardedBy("mLock")
private void startAnimationLocked(RunningAnimation a) {
    final ValueAnimator anim = mAnimatorFactory.makeAnimator();

    // Animation length is already expected to be scaled.
    anim.overrideDurationScale(1.0f);
    anim.setDuration(a.mAnimSpec.getDuration());
    anim.addUpdateListener(animation -> {
        synchronized (mCancelLock) {
            if (!a.mCancelled) {
                final long duration = anim.getDuration();
                long currentPlayTime = anim.getCurrentPlayTime();
                if (currentPlayTime > duration) {
                    currentPlayTime = duration;
                }
                applyTransformation(a, mFrameTransaction, currentPlayTime);
            }
        }

        // Transaction will be applied in the commit phase.
        scheduleApplyTransaction();
    });

    anim.addListener(new AnimatorListenerAdapter() {
        @Override
        public void onAnimationStart(Animator animation) {
            synchronized (mCancelLock) {
                if (!a.mCancelled) {
                    // TODO: change this back to use show instead of alpha when b/138459974 is
                    // fixed.
                    mFrameTransaction.setAlpha(a.mLeash, 1);
                }
            }
        }

        @Override
        public void onAnimationEnd(Animator animation) {
            synchronized (mLock) {
                mRunningAnimations.remove(a.mLeash);
                synchronized (mCancelLock) {
                    if (!a.mCancelled) {

                        // Post on other thread that we can push final state without jank.
                        mAnimationThreadHandler.post(a.mFinishCallback);
                    }
                }
            }
        }
    });
    a.mAnim = anim;
    mRunningAnimations.put(a.mLeash, a);

    anim.start();
    if (a.mAnimSpec.canSkipFirstFrame()) {
        // If we can skip the first frame, we start one frame later.
        anim.setCurrentPlayTime(mChoreographer.getFrameIntervalNanos() / NANOS_PER_MS);
    }

    // Immediately start the animation by manually applying an animation frame. Otherwise, the
    // start time would only be set in the next frame, leading to a delay.
    anim.doAnimationFrame(mChoreographer.getFrameTime());
}3
```

至此大致就是窗口动画的原理，其余过渡动画、远程过渡动画、旋转动画，原理类似，不在此赘述，留待后面流程完全梳理清以后补充。至于ValueAnimator的实现，就在后面Choreographer再分析。
