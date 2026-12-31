---
slug: viewrootimpl
title: "ViewRootImpl"
summary: "VRI是Android 应用绘制树的根，所有的测量、布局、绘制流程都从这里开始。这个类简直是一坨屎山，所以我们安装流程分析学习"
date: 2026-03-17
tags: [Android, 显示系统]
dir: android/framework
---
VRI是Android 应用绘制树的根，所有的测量、布局、绘制流程都从这里开始。这个类简直是一坨屎山，所以我们安装流程分析学习

## 前置知识

### MeasureSpec

MeasureSpec封装了从父视图传递给子视图的布局要求。每个MeasureSpec代表对宽度或高度的一种要求。MeasureSpec由尺寸和模式组成。有三种可能的模式：

1. UNSPECIFIED：父视图没有对子视图施加任何约束。子视图可以是任意大小。
2. EXACTLY：父视图已经为子视图确定了一个确切的大小。无论子视图想要多大，都将被赋予这些边界。
3. AT_MOST：子视图最大可以达到指定的大小。

MeasureSpec被实现为整数类型以减少对象分配。提供这个类是为了将<size, mode>元组打包和解包到整数中。

## 视图树的遍历（[performTraversals](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;bpv=1;bpt=1;l=3454?gsn=performTraversals&gs=KYTHE%3A%2F%2Fkythe%3A%2F%2Fandroid.googlesource.com%2Fplatform%2Fsuperproject%2Fmain%2F%2Fmain%3Flang%3Djava%3Fpath%3Dandroid.view.ViewRootImpl%233aa422bf95eb930f8f2e5ca10c126882011ab3643938cac20e7c8ee4a281bd1c)）

这是一个很重要的方法，很多流程都与这个方法相关。这是整个Android视图树绘制的起点，每当执行这个方法，意味着我们的视图树可能需要更新。这个遍历过程有很多地方可以触发，例如：Vsync信号绘制新的一帧、某个View无效，他们都将通过调用[scheduleTraversals](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;bpv=1;bpt=1;l=2980?q=ViewRootImpl&ss=android%2Fplatform%2Fsuperproject%2Fmain&gsn=scheduleTraversals&gs=KYTHE%3A%2F%2Fkythe%3A%2F%2Fandroid.googlesource.com%2Fplatform%2Fsuperproject%2Fmain%2F%2Fmain%3Flang%3Djava%3Fpath%3Dandroid.view.ViewRootImpl%23d7e3de62e85fdfda0c8e9612d84f8b8e3b617db4e8e8059063856cea34dd045a)来向主线程的Looper中提交一个Traversal回调，让主线程一会后执行performTraversals，这个是回调是被设置了barrier的，意味着遍历回调是会优先执行（避免被应用的逻辑抢占，保证绘制的优先级）

```java
private void performTraversals() {
    mLastPerformTraversalsSkipDrawReason = null;

    // cache mView since it is used so much below...
    final View host = mView;
    //......

    mIsInTraversal = true;
    mWillDrawSoon = true;
    boolean cancelDraw = false;
    String cancelReason = null;
    boolean isSyncRequest = false;

    boolean windowSizeMayChange = false;
    WindowManager.LayoutParams lp = mWindowAttributes;

    int desiredWindowWidth;
    int desiredWindowHeight;

    final int viewVisibility = getHostVisibility();
    final String viewVisibilityReason = getHostVisibilityReason();
    final boolean viewVisibilityChanged = !mFirst
            && (mViewVisibility != viewVisibility || mNewSurfaceNeeded
            // Also check for possible double visibility update, which will make current
            // viewVisibility value equal to mViewVisibility and we may miss it.
            || mAppVisibilityChanged);
    mAppVisibilityChanged = false;
    final boolean viewUserVisibilityChanged = !mFirst &&
            ((mViewVisibility == View.VISIBLE) != (viewVisibility == View.VISIBLE));
    final boolean shouldOptimizeMeasure = shouldOptimizeMeasure(lp);

    WindowManager.LayoutParams params = null;
    Rect frame = mWinFrame;
    if (mFirst) {
        mFullRedrawNeeded = true;
        mLayoutRequested = true;

        final Configuration config = getConfiguration();
        if (shouldUseDisplaySize(lp)) {
            // NOTE -- system code, won't try to do compat mode.
            Point size = new Point();
            mDisplay.getRealSize(size);
            desiredWindowWidth = size.x;
            desiredWindowHeight = size.y;
        } else if (lp.width == ViewGroup.LayoutParams.WRAP_CONTENT
                || lp.height == ViewGroup.LayoutParams.WRAP_CONTENT) {
            // For wrap content, we have to remeasure later on anyways. Use size consistent with
            // below so we get best use of the measure cache.
            final Rect bounds = getWindowBoundsInsetSystemBars();
            desiredWindowWidth = bounds.width();
            desiredWindowHeight = bounds.height();
        } else {
            // After addToDisplay, the frame contains the frameHint from window manager, which
            // for most windows is going to be the same size as the result of relayoutWindow.
            // Using this here allows us to avoid remeasuring after relayoutWindow
            desiredWindowWidth = frame.width();
            desiredWindowHeight = frame.height();
        }

        //......
        mAttachInfo.mWindowVisibility = viewVisibility;
        mLastConfigurationFromResources.setTo(config);
        mLastSystemUiVisibility = mAttachInfo.mSystemUiVisibility;
        //......
        mAttachInfo.mTreeObserver.dispatchOnWindowAttachedChange(true);
        dispatchApplyInsets(host);
        //......
    } else {
        desiredWindowWidth = frame.width();
        desiredWindowHeight = frame.height();
        if (desiredWindowWidth != mWidth || desiredWindowHeight != mHeight) {
            if (DEBUG_ORIENTATION) Log.v(mTag, "View " + host + " resized to: " + frame);
            mFullRedrawNeeded = true;
            mLayoutRequested = true;
            windowSizeMayChange = true;
        }
    }

    if (viewVisibilityChanged) {
        mAttachInfo.mWindowVisibility = viewVisibility;
        //......
        if (viewVisibility != View.VISIBLE || mNewSurfaceNeeded) {
            endDragResizing();
            destroyHardwareResources();
        }

        //......
    }
    
    //......

    boolean layoutRequested = mLayoutRequested && (!mStopped || mReportNextDraw);
    if (layoutRequested) {
        if (!mFirst) {
            if (lp.width == ViewGroup.LayoutParams.WRAP_CONTENT
                    || lp.height == ViewGroup.LayoutParams.WRAP_CONTENT) {
                windowSizeMayChange = true;

                if (shouldUseDisplaySize(lp)) {
                    // NOTE -- system code, won't try to do compat mode.
                    Point size = new Point();
                    mDisplay.getRealSize(size);
                    desiredWindowWidth = size.x;
                    desiredWindowHeight = size.y;
                } else {
                    final Rect bounds = getWindowBoundsInsetSystemBars();
                    desiredWindowWidth = bounds.width();
                    desiredWindowHeight = bounds.height();
                }
            }
        }

        // Ask host how big it wants to be
        windowSizeMayChange |= measureHierarchy(host, lp, mView.getContext().getResources(),
                desiredWindowWidth, desiredWindowHeight, shouldOptimizeMeasure);
    }

    if (collectViewAttributes()) {
        params = lp;
    }
    if (mAttachInfo.mForceReportNewAttributes) {
        mAttachInfo.mForceReportNewAttributes = false;
        params = lp;
    }

    if (mFirst || mAttachInfo.mViewVisibilityChanged) {
        mAttachInfo.mViewVisibilityChanged = false;
        int resizeMode = mSoftInputMode & SOFT_INPUT_MASK_ADJUST;
        // If we are in auto resize mode, then we need to determine
        // what mode to use now.
        if (resizeMode == WindowManager.LayoutParams.SOFT_INPUT_ADJUST_UNSPECIFIED) {
            final int N = mAttachInfo.mScrollContainers.size();
            for (int i=0; i<N; i++) {
                if (mAttachInfo.mScrollContainers.get(i).isShown()) {
                    resizeMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE;
                }
            }
            if (resizeMode == 0) {
                resizeMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_PAN;
            }
            if ((lp.softInputMode & SOFT_INPUT_MASK_ADJUST) != resizeMode) {
                lp.softInputMode = (lp.softInputMode & ~SOFT_INPUT_MASK_ADJUST) | resizeMode;
                params = lp;
            }
        }
    }

    if (mApplyInsetsRequested) {
        dispatchApplyInsets(host);
        if (mLayoutRequested) {
            // Short-circuit catching a new layout request here, so
            // we don't need to go through two layout passes when things
            // change due to fitting system windows, which can happen a lot.
            windowSizeMayChange |= measureHierarchy(host, lp,
                    mView.getContext().getResources(), desiredWindowWidth, desiredWindowHeight,
                    shouldOptimizeMeasure);
        }
    }

    if (layoutRequested) {
        // Clear this now, so that if anything requests a layout in the
        // rest of this function we will catch it and re-run a full
        // layout pass.
        mLayoutRequested = false;
    }

    boolean windowShouldResize = layoutRequested && windowSizeMayChange
        && ((mWidth != host.getMeasuredWidth() || mHeight != host.getMeasuredHeight())
            || (lp.width == ViewGroup.LayoutParams.WRAP_CONTENT &&
                    frame.width() < desiredWindowWidth && frame.width() != mWidth)
            || (lp.height == ViewGroup.LayoutParams.WRAP_CONTENT &&
                    frame.height() < desiredWindowHeight && frame.height() != mHeight));
    windowShouldResize |= mDragResizing && mPendingDragResizing;

    // Determine whether to compute insets.
    // If there are no inset listeners remaining then we may still need to compute
    // insets in case the old insets were non-empty and must be reset.
    final boolean computesInternalInsets =
            mAttachInfo.mTreeObserver.hasComputeInternalInsetsListeners()
            || mAttachInfo.mHasNonEmptyGivenInternalInsets;

    boolean insetsPending = false;
    int relayoutResult = 0;
    boolean updatedConfiguration = false;

    final int surfaceGenerationId = mSurface.getGenerationId();

    final boolean isViewVisible = viewVisibility == View.VISIBLE;
    boolean surfaceSizeChanged = false;
    boolean surfaceCreated = false;
    boolean surfaceDestroyed = false;
    // True if surface generation id changes or relayout result is RELAYOUT_RES_SURFACE_CHANGED.
    boolean surfaceReplaced = false;

    final boolean windowAttributesChanged = mWindowAttributesChanged;
    if (windowAttributesChanged) {
        mWindowAttributesChanged = false;
        params = lp;
    }

    //......

    if (mFirst || windowShouldResize || viewVisibilityChanged || params != null
            || mForceNextWindowRelayout) {
        if (Trace.isTagEnabled(Trace.TRACE_TAG_VIEW)) {
            Trace.traceBegin(Trace.TRACE_TAG_VIEW,
                    TextUtils.formatSimple("%s-relayoutWindow#"
                                    + "first=%b/resize=%b/vis=%b/params=%b/force=%b", mTag,
                            mFirst, windowShouldResize, viewVisibilityChanged, params != null,
                            mForceNextWindowRelayout));
        }

        mForceNextWindowRelayout = false;

        // If this window is giving internal insets to the window manager, then we want to first
        // make the provided insets unchanged during layout. This avoids it briefly causing
        // other windows to resize/move based on the raw frame of the window, waiting until we
        // can finish laying out this window and get back to the window manager with the
        // ultimately computed insets.
        insetsPending = computesInternalInsets
                // If this window provides insets via params, its insets source frame can be
                // updated directly without waiting for WindowSession#setInsets.
                && mWindowAttributes.providedInsets == null;

        //......

        boolean hwInitialized = false;
        boolean dispatchApplyInsets = false;
        boolean hadSurface = mSurface.isValid();

        try {
            if (DEBUG_LAYOUT) {
                Log.i(mTag, "host=w:" + host.getMeasuredWidth() + ", h:" +
                        host.getMeasuredHeight() + ", params=" + params);
            }

            if (mFirst || viewVisibilityChanged) {
                mViewFrameInfo.flags |= FrameInfo.FLAG_WINDOW_VISIBILITY_CHANGED;
            }
            relayoutResult = relayoutWindow(params, viewVisibility, insetsPending);
            cancelDraw = (relayoutResult & RELAYOUT_RES_CANCEL_AND_REDRAW)
                    == RELAYOUT_RES_CANCEL_AND_REDRAW;
            cancelReason = "relayout";
            final boolean dragResizing = mPendingDragResizing;
            if (mSyncSeqId > mLastSyncSeqId) {
                mLastSyncSeqId = mSyncSeqId;
                if (DEBUG_BLAST) {
                    Log.d(mTag, "Relayout called with blastSync");
                }
                reportNextDraw("relayout");
                mSyncBuffer = true;
                isSyncRequest = true;
                if (!cancelDraw) {
                    mDrewOnceForSync = false;
                }
            }

            final boolean surfaceControlChanged =
                    (relayoutResult & RELAYOUT_RES_SURFACE_CHANGED)
                            == RELAYOUT_RES_SURFACE_CHANGED;

            if (mSurfaceControl.isValid()) {
                updateOpacity(mWindowAttributes, dragResizing,
                        surfaceControlChanged /*forceUpdate */);
                // No need to updateDisplayDecoration if it's a new SurfaceControl and
                // mDisplayDecorationCached is false, since that's the default for a new
                // SurfaceControl.
                if (surfaceControlChanged && mDisplayDecorationCached) {
                    updateDisplayDecoration();
                }
                if (surfaceControlChanged
                        && mWindowAttributes.type
                        == WindowManager.LayoutParams.TYPE_STATUS_BAR) {
                    mTransaction.setDefaultFrameRateCompatibility(mSurfaceControl,
                        Surface.FRAME_RATE_COMPATIBILITY_NO_VOTE).apply();
                }

                //......
            }

            if (DEBUG_LAYOUT) Log.v(mTag, "relayout: frame=" + frame.toShortString()
                    + " surface=" + mSurface);

            // If the pending {@link MergedConfiguration} handed back from
            // {@link #relayoutWindow} does not match the one last reported,
            // WindowManagerService has reported back a frame from a configuration not yet
            // handled by the client. In this case, we need to accept the configuration so we
            // do not lay out and draw with the wrong configuration.
            boolean shouldPerformConfigurationUpdate =
                    !mPendingMergedConfiguration.equals(mLastReportedMergedConfiguration)
                            || !Objects.equals(mPendingActivityWindowInfo,
                            mLastReportedActivityWindowInfo);
            if (mRelayoutRequested && shouldPerformConfigurationUpdate) {
                if (DEBUG_CONFIGURATION) Log.v(mTag, "Visible with new config: "
                        + mPendingMergedConfiguration.getMergedConfiguration());
                performConfigurationChange(new MergedConfiguration(mPendingMergedConfiguration),
                        !mFirst, INVALID_DISPLAY /* same display */,
                        mPendingActivityWindowInfo != null
                                ? new ActivityWindowInfo(mPendingActivityWindowInfo)
                                : null);
                updatedConfiguration = true;
            }
            final boolean updateSurfaceNeeded = mUpdateSurfaceNeeded;
            mUpdateSurfaceNeeded = false;

            surfaceSizeChanged = false;
            if (!mLastSurfaceSize.equals(mSurfaceSize)) {
                surfaceSizeChanged = true;
                mLastSurfaceSize.set(mSurfaceSize.x, mSurfaceSize.y);
            }
            final boolean alwaysConsumeSystemBarsChanged =
                    mPendingAlwaysConsumeSystemBars != mAttachInfo.mAlwaysConsumeSystemBars;
            //......
            surfaceCreated = !hadSurface && mSurface.isValid();
            surfaceDestroyed = hadSurface && !mSurface.isValid();

            // When using Blast, the surface generation id may not change when there's a new
            // SurfaceControl. In that case, we also check relayout flag
            // RELAYOUT_RES_SURFACE_CHANGED since it should indicate that WMS created a new
            // SurfaceControl.
            surfaceReplaced = (surfaceGenerationId != mSurface.getGenerationId()
                    || surfaceControlChanged) && mSurface.isValid();
            if (surfaceReplaced) {
                mSurfaceReplaced = true;
                mSurfaceSequenceId++;
                mHandler.removeMessages(MSG_SURFACE_REPLACED_TIMEOUT);
                mHandler.sendEmptyMessageDelayed(MSG_SURFACE_REPLACED_TIMEOUT,
                        FRAME_RATE_SURFACE_REPLACED_TIME);
            }
            if (alwaysConsumeSystemBarsChanged) {
                mAttachInfo.mAlwaysConsumeSystemBars = mPendingAlwaysConsumeSystemBars;
                dispatchApplyInsets = true;
            }
            if (dispatchApplyInsets || mLastSystemUiVisibility !=
                    mAttachInfo.mSystemUiVisibility || mApplyInsetsRequested) {
                mLastSystemUiVisibility = mAttachInfo.mSystemUiVisibility;
                dispatchApplyInsets(host);
                // We applied insets so force contentInsetsChanged to ensure the
                // hierarchy is measured below.
                dispatchApplyInsets = true;
            }

            if (surfaceCreated) {
                // If we are creating a new surface, then we need to
                // completely redraw it.
                mFullRedrawNeeded = true;
                mPreviousTransparentRegion.setEmpty();

                // Only initialize up-front if transparent regions are not
                // requested, otherwise defer to see if the entire window
                // will be transparent
                if (mAttachInfo.mThreadedRenderer != null) {
                    try {
                        hwInitialized = mAttachInfo.mThreadedRenderer.initialize(mSurface);
                        if (hwInitialized && (host.mPrivateFlags
                                        & View.PFLAG_REQUEST_TRANSPARENT_REGIONS) == 0) {
                            // Don't pre-allocate if transparent regions
                            // are requested as they may not be needed
                            mAttachInfo.mThreadedRenderer.allocateBuffers();
                        }
                    } catch (OutOfResourcesException e) {
                        handleOutOfResourcesException(e);
                        mLastPerformTraversalsSkipDrawReason = "oom_initialize_renderer";
                        return;
                    }
                }
            } else if (surfaceDestroyed) {
                // If the surface has been removed, then reset the scroll
                // positions.
                if (mLastScrolledFocus != null) {
                    mLastScrolledFocus.clear();
                }
                mScrollY = mCurScrollY = 0;
                //......
                if (mScroller != null) {
                    mScroller.abortAnimation();
                }
                // Our surface is gone
                if (isHardwareEnabled()) {
                    mAttachInfo.mThreadedRenderer.destroy();
                }
            } else if ((surfaceReplaced || surfaceSizeChanged || updateSurfaceNeeded)
                    && mSurfaceHolder == null
                    && mAttachInfo.mThreadedRenderer != null
                    && mSurface.isValid()) {
                mFullRedrawNeeded = true;
                try {
                    // Need to do updateSurface (which leads to CanvasContext::setSurface and
                    // re-create the EGLSurface) if either the Surface changed (as indicated by
                    // generation id), or WindowManager changed the surface size. The latter is
                    // because on some chips, changing the consumer side's BufferQueue size may
                    // not take effect immediately unless we create a new EGLSurface.
                    // Note that frame size change doesn't always imply surface size change (eg.
                    // drag resizing uses fullscreen surface), need to check surfaceSizeChanged
                    // flag from WindowManager.
                    mAttachInfo.mThreadedRenderer.updateSurface(mSurface);
                } catch (OutOfResourcesException e) {
                    handleOutOfResourcesException(e);
                    mLastPerformTraversalsSkipDrawReason = "oom_update_surface";
                    return;
                }
            }

            //......
        } catch (RemoteException e) {
        } finally {
            if (Trace.isTagEnabled(Trace.TRACE_TAG_VIEW)) {
                Trace.traceEnd(Trace.TRACE_TAG_VIEW);
            }
        }

        if (DEBUG_ORIENTATION) Log.v(
                TAG, "Relayout returned: frame=" + frame + ", surface=" + mSurface);

        mAttachInfo.mWindowLeft = frame.left;
        mAttachInfo.mWindowTop = frame.top;

        // !!FIXME!! This next section handles the case where we did not get the
        // window size we asked for. We should avoid this by getting a maximum size from
        // the window session beforehand.
        if (mWidth != frame.width() || mHeight != frame.height()) {
            mWidth = frame.width();
            mHeight = frame.height();
        }

        //......
        final ThreadedRenderer threadedRenderer = mAttachInfo.mThreadedRenderer;
        if (threadedRenderer != null && threadedRenderer.isEnabled()) {
            if (hwInitialized
                    || mWidth != threadedRenderer.getWidth()
                    || mHeight != threadedRenderer.getHeight()
                    || mNeedsRendererSetup) {
                threadedRenderer.setup(mWidth, mHeight, mAttachInfo,
                        mWindowAttributes.surfaceInsets);
                mNeedsRendererSetup = false;
            }
        }

        // TODO: In the CL "ViewRootImpl: Fix issue with early draw report in
        // seamless rotation". We moved processing of RELAYOUT_RES_BLAST_SYNC
        // earlier in the function, potentially triggering a call to
        // reportNextDraw(). That same CL changed this and the next reference
        // to wasReportNextDraw, such that this logic would remain undisturbed
        // (it continues to operate as if the code was never moved). This was
        // done to achieve a more hermetic fix for S, but it's entirely
        // possible that checking the most recent value is actually more
        // correct here.
        if (!mStopped || mReportNextDraw) {
            if (mWidth != host.getMeasuredWidth() || mHeight != host.getMeasuredHeight()
                    || dispatchApplyInsets || updatedConfiguration) {
                int childWidthMeasureSpec = getRootMeasureSpec(mWidth, lp.width,
                        lp.privateFlags);
                int childHeightMeasureSpec = getRootMeasureSpec(mHeight, lp.height,
                        lp.privateFlags);

                if (DEBUG_LAYOUT) Log.v(mTag, "Ooops, something changed!  mWidth="
                        + mWidth + " measuredWidth=" + host.getMeasuredWidth()
                        + " mHeight=" + mHeight
                        + " measuredHeight=" + host.getMeasuredHeight()
                        + " dispatchApplyInsets=" + dispatchApplyInsets);

                 // Ask host how big it wants to be
                performMeasure(childWidthMeasureSpec, childHeightMeasureSpec);

                // Implementation of weights from WindowManager.LayoutParams
                // We just grow the dimensions as needed and re-measure if
                // needs be
                int width = host.getMeasuredWidth();
                int height = host.getMeasuredHeight();
                boolean measureAgain = false;

                if (lp.horizontalWeight > 0.0f) {
                    width += (int) ((mWidth - width) * lp.horizontalWeight);
                    childWidthMeasureSpec = MeasureSpec.makeMeasureSpec(width,
                            MeasureSpec.EXACTLY);
                    measureAgain = true;
                }
                if (lp.verticalWeight > 0.0f) {
                    height += (int) ((mHeight - height) * lp.verticalWeight);
                    childHeightMeasureSpec = MeasureSpec.makeMeasureSpec(height,
                            MeasureSpec.EXACTLY);
                    measureAgain = true;
                }

                if (measureAgain) {
                    if (DEBUG_LAYOUT) Log.v(mTag,
                            "And hey let's measure once more: width=" + width
                            + " height=" + height);
                    performMeasure(childWidthMeasureSpec, childHeightMeasureSpec);
                }

                layoutRequested = true;
            }
        }
    } else {
        // Not the first pass and no window/insets/visibility change but the window
        // may have moved and we need check that and if so to update the left and right
        // in the attach info. We translate only the window frame since on window move
        // the window manager tells us only for the new frame but the insets are the
        // same and we do not want to translate them more than once.
        maybeHandleWindowMove(frame);
    }

    if (mViewMeasureDeferred) {
        // It's time to measure the views since we are going to layout them.
        performMeasure(
                MeasureSpec.makeMeasureSpec(frame.width(), MeasureSpec.EXACTLY),
                MeasureSpec.makeMeasureSpec(frame.height(), MeasureSpec.EXACTLY));
    }

    if (!mRelayoutRequested && mCheckIfCanDraw) {
        // We had a sync previously, but we didn't call IWindowSession#relayout in this
        // traversal. So we don't know if the sync is complete that we can continue to draw.
        // Here invokes cancelDraw to obtain the information.
        try {
            cancelDraw = mWindowSession.cancelDraw(mWindow);
            cancelReason = "wm_sync";
            if (DEBUG_BLAST) {
                Log.d(mTag, "cancelDraw returned " + cancelDraw);
            }
        } catch (RemoteException e) {
        }
    }

    if (surfaceSizeChanged || surfaceReplaced || surfaceCreated ||
        windowAttributesChanged || mChildBoundingInsetsChanged) {
        // If the surface has been replaced, there's a chance the bounds layer is not parented
        // to the new layer. When updating bounds layer, also reparent to the main VRI
        // SurfaceControl to ensure it's correctly placed in the hierarchy.
        //
        // This needs to be done on the client side since WMS won't reparent the children to the
        // new surface if it thinks the app is closing. WMS gets the signal that the app is
        // stopping, but on the client side it doesn't get stopped since it's restarted quick
        // enough. WMS doesn't want to keep around old children since they will leak when the
        // client creates new children.
        prepareSurfaces();
        mChildBoundingInsetsChanged = false;
    }

    final boolean didLayout = layoutRequested && (!mStopped || mReportNextDraw);
    boolean triggerGlobalLayoutListener = didLayout
            || mAttachInfo.mRecomputeGlobalAttributes;
    if (didLayout) {
        performLayout(lp, mWidth, mHeight);

        // By this point all views have been sized and positioned
        // We can compute the transparent area

        if ((host.mPrivateFlags & View.PFLAG_REQUEST_TRANSPARENT_REGIONS) != 0) {
            // start out transparent
            // TODO: AVOID THAT CALL BY CACHING THE RESULT?
            host.getLocationInWindow(mTmpLocation);
            mTransparentRegion.set(mTmpLocation[0], mTmpLocation[1],
                    mTmpLocation[0] + host.mRight - host.mLeft,
                    mTmpLocation[1] + host.mBottom - host.mTop);

            host.gatherTransparentRegion(mTransparentRegion);
            final Rect bounds = mAttachInfo.mTmpInvalRect;
            if (getAccessibilityFocusedRect(bounds)) {
              host.applyDrawableToTransparentRegion(getAccessibilityFocusedDrawable(),
                  mTransparentRegion);
            }
            if (mTranslator != null) {
                mTranslator.translateRegionInWindowToScreen(mTransparentRegion);
            }

            if (!mTransparentRegion.equals(mPreviousTransparentRegion)) {
                mPreviousTransparentRegion.set(mTransparentRegion);
                mFullRedrawNeeded = true;
                // TODO: Ideally we would do this in prepareSurfaces,
                // but prepareSurfaces is currently working under
                // the assumption that we paused the render thread
                // via the WM relayout code path. We probably eventually
                // want to synchronize transparent region hint changes
                // with draws.
                SurfaceControl sc = getSurfaceControl();
                if (sc.isValid()) {
                    mTransaction.setTransparentRegionHint(sc, mTransparentRegion).apply();
                }
            }
        }

        if (DBG) {
            System.out.println("======================================");
            System.out.println("performTraversals -- after setFrame");
            host.debug();
        }
    }

    boolean didUseTransaction = false;
    // These callbacks will trigger SurfaceView SurfaceHolder.Callbacks and must be invoked
    // after the measure pass. If its invoked before the measure pass and the app modifies
    // the view hierarchy in the callbacks, we could leave the views in a broken state.
    if (surfaceCreated) {
        notifySurfaceCreated(mTransaction);
        didUseTransaction = true;
    } else if (surfaceReplaced) {
        notifySurfaceReplaced(mTransaction);
        didUseTransaction = true;
    } else if (surfaceDestroyed)  {
        notifySurfaceDestroyed();
    }

    if (didUseTransaction) {
        applyTransactionOnDraw(mTransaction);
    }

    if (triggerGlobalLayoutListener) {
        mAttachInfo.mRecomputeGlobalAttributes = false;
        mAttachInfo.mTreeObserver.dispatchOnGlobalLayout();
    }

    Rect contentInsets = null;
    Rect visibleInsets = null;
    Region touchableRegion = null;
    int touchableInsetMode = TOUCHABLE_INSETS_REGION;
    boolean computedInternalInsets = false;
    if (computesInternalInsets) {
        final ViewTreeObserver.InternalInsetsInfo insets = mAttachInfo.mGivenInternalInsets;

        // Clear the original insets.
        insets.reset();

        // Compute new insets in place.
        mAttachInfo.mTreeObserver.dispatchOnComputeInternalInsets(insets);
        mAttachInfo.mHasNonEmptyGivenInternalInsets = !insets.isEmpty();

        // Tell the window manager.
        if (insetsPending || !mLastGivenInsets.equals(insets)) {
            mLastGivenInsets.set(insets);

            // Translate insets to screen coordinates if needed.
            if (mTranslator != null) {
                contentInsets = mTranslator.getTranslatedContentInsets(insets.contentInsets);
                visibleInsets = mTranslator.getTranslatedVisibleInsets(insets.visibleInsets);
                touchableRegion = mTranslator.getTranslatedTouchableArea(insets.touchableRegion);
            } else {
                contentInsets = insets.contentInsets;
                visibleInsets = insets.visibleInsets;
                touchableRegion = insets.touchableRegion;
            }
            computedInternalInsets = true;
        }
        touchableInsetMode = insets.mTouchableInsets;
    }
    boolean needsSetInsets = computedInternalInsets;
    needsSetInsets |= !Objects.equals(mPreviousTouchableRegion, mTouchableRegion) &&
        (mTouchableRegion != null);
    if (needsSetInsets) {
        if (mTouchableRegion != null) {
            if (mPreviousTouchableRegion == null) {
                mPreviousTouchableRegion = new Region();
            }
            mPreviousTouchableRegion.set(mTouchableRegion);
            if (touchableInsetMode != TOUCHABLE_INSETS_REGION) {
                Log.e(mTag, "Setting touchableInsetMode to non TOUCHABLE_INSETS_REGION" +
                      " from OnComputeInternalInsets, while also using setTouchableRegion" +
                      " causes setTouchableRegion to be ignored");
            }
        } else {
            mPreviousTouchableRegion = null;
        }
        if (contentInsets == null) contentInsets = new Rect(0,0,0,0);
        if (visibleInsets == null) visibleInsets = new Rect(0,0,0,0);
        if (touchableRegion == null) {
            touchableRegion = mTouchableRegion;
        } else if (touchableRegion != null && mTouchableRegion != null) {
            touchableRegion.op(touchableRegion, mTouchableRegion, Region.Op.UNION);
        }
        try {
            mWindowSession.setInsets(mWindow, touchableInsetMode,
                                     contentInsets, visibleInsets, touchableRegion);
        } catch (RemoteException e) {
            throw e.rethrowFromSystemServer();
        }
    } else if (mTouchableRegion == null && mPreviousTouchableRegion != null) {
        mPreviousTouchableRegion = null;
        try {
            mWindowSession.clearTouchableRegion(mWindow);
        } catch (RemoteException e) {
            throw e.rethrowFromSystemServer();
        }
    }

    if (mFirst) {
        if (sAlwaysAssignFocus || !isInTouchMode()) {
            // handle first focus request
            if (DEBUG_INPUT_RESIZE) {
                Log.v(mTag, "First: mView.hasFocus()=" + mView.hasFocus());
            }
            if (mView != null) {
                if (!mView.hasFocus()) {
                    mView.restoreDefaultFocus();
                    if (DEBUG_INPUT_RESIZE) {
                        Log.v(mTag, "First: requested focused view=" + mView.findFocus());
                    }
                } else {
                    if (DEBUG_INPUT_RESIZE) {
                        Log.v(mTag, "First: existing focused view=" + mView.findFocus());
                    }
                }
            }
        } else {
            // Some views (like ScrollView) won't hand focus to descendants that aren't within
            // their viewport. Before layout, there's a good change these views are size 0
            // which means no children can get focus. After layout, this view now has size, but
            // is not guaranteed to hand-off focus to a focusable child (specifically, the edge-
            // case where the child has a size prior to layout and thus won't trigger
            // focusableViewAvailable).
            View focused = mView.findFocus();
            if (focused instanceof ViewGroup
                    && ((ViewGroup) focused).getDescendantFocusability()
                            == ViewGroup.FOCUS_AFTER_DESCENDANTS) {
                focused.restoreDefaultFocus();
            }
        }

        if (shouldEnableDvrr()) {
            // Boost the frame rate when the ViewRootImpl first becomes available.
            boostFrameRate(FRAME_RATE_BOOST_TIME);
        }
    }

    //......

    mFirst = false;
    mWillDrawSoon = false;
    mNewSurfaceNeeded = false;
    mViewVisibility = viewVisibility;

    //......

    if ((relayoutResult & WindowManagerGlobal.RELAYOUT_RES_FIRST_TIME) != 0) {
        reportNextDraw("first_relayout");
    }

    mCheckIfCanDraw = isSyncRequest || cancelDraw;

    boolean cancelDueToPreDrawListener = mAttachInfo.mTreeObserver.dispatchOnPreDraw();
    boolean cancelAndRedraw = cancelDueToPreDrawListener
             || (cancelDraw && mDrewOnceForSync);

    if (!cancelAndRedraw) {
        // A sync was already requested before the WMS requested sync. This means we need to
        // sync the buffer, regardless if WMS wants to sync the buffer.
        if (mActiveSurfaceSyncGroup != null) {
            mSyncBuffer = true;
        }

        createSyncIfNeeded();
        notifyDrawStarted(isInWMSRequestedSync());
        mDrewOnceForSync = true;

        // If the active SSG is also requesting to sync a buffer, the following needs to happen
        // 1. Ensure we keep track of the number of active syncs to know when to disable RT
        //    RT animations that conflict with syncing a buffer.
        // 2. Add a safeguard SSG to prevent multiple SSG that sync buffers from being submitted
        //    out of order.
        if (mActiveSurfaceSyncGroup != null && mSyncBuffer) {
            updateSyncInProgressCount(mActiveSurfaceSyncGroup);
            safeguardOverlappingSyncs(mActiveSurfaceSyncGroup);
        }
    }

    if (!isViewVisible) {
        if (mLastTraversalWasVisible) {
            logAndTrace("Not drawing due to not visible. Reason=" + viewVisibilityReason);
        }
        mLastPerformTraversalsSkipDrawReason = "view_not_visible";
        if (mPendingTransitions != null && mPendingTransitions.size() > 0) {
            for (int i = 0; i < mPendingTransitions.size(); ++i) {
                mPendingTransitions.get(i).endChangingAnimations();
            }
            mPendingTransitions.clear();
        }

        handleSyncRequestWhenNoAsyncDraw(mActiveSurfaceSyncGroup, mHasPendingTransactions,
                mPendingTransaction, "view not visible");
        mHasPendingTransactions = false;
    } else if (cancelAndRedraw) {
        if (!mWasLastDrawCanceled) {
            logAndTrace("Canceling draw."
                    + " cancelDueToPreDrawListener=" + cancelDueToPreDrawListener
                    + " cancelDueToSync=" + (cancelDraw && mDrewOnceForSync));
        }
        mLastPerformTraversalsSkipDrawReason = cancelDueToPreDrawListener
            ? "predraw_" + mAttachInfo.mTreeObserver.getLastDispatchOnPreDrawCanceledReason()
            : "cancel_" + cancelReason;
        // Try again
        scheduleTraversals();
    } else {
        if (mWasLastDrawCanceled) {
            logAndTrace("Draw frame after cancel");
        }
        if (!mLastTraversalWasVisible) {
            logAndTrace("Start draw after previous draw not visible");
        }
        if (mPendingTransitions != null && mPendingTransitions.size() > 0) {
            for (int i = 0; i < mPendingTransitions.size(); ++i) {
                mPendingTransitions.get(i).startChangingAnimations();
            }
            mPendingTransitions.clear();
        }
        if (!performDraw(mActiveSurfaceSyncGroup)) {
            handleSyncRequestWhenNoAsyncDraw(mActiveSurfaceSyncGroup, mHasPendingTransactions,
                    mPendingTransaction, mLastPerformDrawSkippedReason);
            mHasPendingTransactions = false;
        }
    }
    mWasLastDrawCanceled = cancelAndRedraw;
    mLastTraversalWasVisible = isViewVisible;

    if (mAttachInfo.mContentCaptureEvents != null) {
        notifyContentCaptureEvents();
    }

    mIsInTraversal = false;
    mRelayoutRequested = false;

    if (!cancelAndRedraw) {
        mReportNextDraw = false;
        mLastReportNextDrawReason = null;
        mActiveSurfaceSyncGroup = null;
        if (mHasPendingTransactions) {
            // TODO: We shouldn't ever actually hit this, it means mPendingTransaction wasn't
            // merged with a sync group or BLASTBufferQueue before making it to this point
            // But better a one or two frame flicker than steady-state broken from dropping
            // whatever is in this transaction
            mPendingTransaction.apply();
            mHasPendingTransactions = false;
        }
        mSyncBuffer = false;
        if (isInWMSRequestedSync()) {
            mWmsRequestSyncGroup.markSyncReady();
            mWmsRequestSyncGroup = null;
            mWmsRequestSyncGroupState = WMS_SYNC_NONE;
        }
    }

    //......
}
```

有一说一，这个方法确实是托屎山代码，有很多流程（无障碍、Input、Drag等）都和这个方法有关系。为了减少心智负担，我们简化其代码，只介绍最核心的流程（View、图形、窗口、绘制）。

在分析其流程前，我们先将一些重要的变量给列出来并解释说明。

### 关键变量

| 变量名 | 类型 | 含义 | 赋值时机 |
| --- | --- | --- | --- |
| [mFirst](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=731?q=ViewRootImp&ss=android%2Fplatform%2Fsuperproject%2Fmain) | VRI成员变量 | 是否首次执行traversals | VRI创建时为true。执行一次traversals后为false |
| [viewVisibility](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;bpv=1;bpt=1;l=3495?q=ViewRootImp&ss=android%2Fplatform%2Fsuperproject%2Fmain&gsn=viewVisibility&gs=KYTHE%3A%2F%2Fkythe%3A%2F%2Fandroid.googlesource.com%2Fplatform%2Fsuperproject%2Fmain%2F%2Fmain%3Flang%3Djava%3Fpath%3Dandroid.view.ViewRootImpl%238e8acf6d4fc1c228c922f6631b22d4eae1cc600b0cf7415d858c12be5dc6e025) | 局部变量 | 当前的视图可见性 | 来自[getHostVisibility](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=2914?q=ViewRootImp&ss=android%2Fplatform%2Fsuperproject%2Fmain)方法。其结果于当前VRI的HostView是否存在、系统给的[mAppVisible](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=593?q=ViewRootImp&ss=android%2Fplatform%2Fsuperproject%2Fmain)还有DecorView.setVisibility当前的可见性决定。<br><br>当已经setView以后 |
| [mViewVisibility](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=592?q=ViewRootImp&ss=android%2Fplatform%2Fsuperproject%2Fmain) | VRI成员变量 | 确切来说，这个应该叫上次的视图可见性才对<br>因为这个值在traversals过程中用viewVisbility（当前的视图可见性）赋值。且在赋值前将于viewVisbility比较，来判断是否可见性发生了变化 | VRI构造时为View.GONE<br><br>traversals过程中赋值为viewVisbility的值 |
| [mNewSurfaceNeeded](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;bpv=1;bpt=1;l=781?q=ViewRootImp&ss=android%2Fplatform%2Fsuperproject%2Fmain&gsn=mNewSurfaceNeeded&gs=KYTHE%3A%2F%2Fkythe%3A%2F%2Fandroid.googlesource.com%2Fplatform%2Fsuperproject%2Fmain%2F%2Fmain%3Flang%3Djava%3Fpath%3Dandroid.view.ViewRootImpl%2378987cf5a6336b0399cb054690ceaf958d17d667f4ea081dc21ce462659af734) | VRI成员变量 | 是否需要创建新Surface | 由WMS在某些Surface泄露导致的内存不足场景下赋值，WMS会销毁泄露的Surface并通知应用创建新Surface |
| [mAppVisibilityChanged](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;bpv=1;bpt=1;l=601?gsn=mAppVisibilityChanged&gs=KYTHE%3A%2F%2Fkythe%3A%2F%2Fandroid.googlesource.com%2Fplatform%2Fsuperproject%2Fmain%2F%2Fmain%3Flang%3Djava%3Fpath%3Dandroid.view.ViewRootImpl%23e3c3c4f58222e8213aed555aa4ce3693a09624dcc12f7cb0771462113769b1a8) | VRI成员变量 | 代表着当前视图可见性是否发生过改变（用于避免某些情况下改变两次导致mViewVisibility和viewVisbility相等） |  |
| [viewVisibilityChanged](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;bpv=1;bpt=1;l=3497?q=ViewRootImp&ss=android%2Fplatform%2Fsuperproject%2Fmain&gsn=viewVisibilityChanged&gs=KYTHE%3A%2F%2Fkythe%3A%2F%2Fandroid.googlesource.com%2Fplatform%2Fsuperproject%2Fmain%2F%2Fmain%3Flang%3Djava%3Fpath%3Dandroid.view.ViewRootImpl%2315c6c7184d7a11c6122fd198b3c7539f3c70cc2f0c4f963fa5a53086bd5535eb) | 局部变量 | `!mFirst && (mViewVisibility != viewVisibility \|\| mNewSurfaceNeeded \|\| mAppVisibilityChanged)`<br>在除了首次traversals以外，视图可见性是否发生改变？或者是否需要新建Surface |  |
| [viewUserVisibilityChanged](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;bpv=1;bpt=1;l=3503?q=ViewRootImpl&ss=android%2Fplatform%2Fsuperproject%2Fmain&gsn=viewUserVisibilityChanged&gs=KYTHE%3A%2F%2Fkythe%3A%2F%2Fandroid.googlesource.com%2Fplatform%2Fsuperproject%2Fmain%2F%2Fmain%3Flang%3Djava%3Fpath%3Dandroid.view.ViewRootImpl%236f5241e742567fc141c82e3e76b3297991925bc0a23aa684d2464a890ab45d71) | 局部变量 | `!mFirst && ((mViewVisibility == View.VISIBLE) != (viewVisibility == View.VISIBLE))`<br>在除了首次traversals以外，当前视图对用户的可见性是否发生改变（即，是否从可见变为不可见、不可见变为可见） |  |
| [mWindowAttributes](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=573?q=ViewRootImpl&ss=android%2Fplatform%2Fsuperproject%2Fmain) | VRI成员变量 | 当前的窗口布局属性 |  |
| [params](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;bpv=1;bpt=1;l=3507?q=ViewRootImpl&ss=android%2Fplatform%2Fsuperproject%2Fmain&gsn=params&gs=KYTHE%3A%2F%2Fkythe%3A%2F%2Fandroid.googlesource.com%2Fplatform%2Fsuperproject%2Fmain%2F%2Fmain%3Flang%3Djava%3Fpath%3Dandroid.view.ViewRootImpl%23b474f8c62b4dfd68a1ab080a5d2a75ee40eb5b827af981e6237ce02bd1c71ea2) | 局部变量 | 新的窗口布局属性， | 如果mWindowAttributes发生改变，params将被赋值，并在后续relayoutWindow时传递给WMS，告知系统应该如何放置该窗口 |
| [mWindowAttributesChanged](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=827?q=ViewRootImpl&ss=android%2Fplatform%2Fsuperproject%2Fmain) | VRI成员变量 | 用来标识mWindowAttributes是否发生了改变 |  |
| [windowSizeMayChange](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=3489?q=ViewRootImpl&ss=android%2Fplatform%2Fsuperproject%2Fmain) | 局部变量 | 窗口的大小可能发生了改变 | 来自[measureHierarchy](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=3264?q=ViewRootImpl&ss=android%2Fplatform%2Fsuperproject%2Fmain)测量的结果 |
| [mWinFrame](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;bpv=1;bpt=1;l=861?q=ViewRootImpl&ss=android%2Fplatform%2Fsuperproject%2Fmain&gsn=mWinFrame&gs=KYTHE%3A%2F%2Fkythe%3A%2F%2Fandroid.googlesource.com%2Fplatform%2Fsuperproject%2Fmain%2F%2Fmain%3Flang%3Djava%3Fpath%3Dandroid.view.ViewRootImpl%2353dbaaee8f121d90e01ce1ac29e707988fe1854d4597987de54c74c92a09e1b0) | VRI成员变量 | 计算得出的窗口位置 |  |
| [mLayoutRequested](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=730) | VRI成员变量 | 当前是否请求了布局 | 如果是首次traversals（mFirst为true）则，mLayoutRequested=true。<br>其他情况下，如果期望窗口大小发生改变，或者子View调用了requestLayout会为true |

## mWinFrame

mWinFrame代表了当前窗口的帧的显示位置（Rect）。在VRI中，有三个地方会设置这个属性：一处是[`setView`](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;bpv=1;bpt=1;l=1496?q=ViewRootI&ss=android%2Fplatform%2Fsuperproject%2Fmain&gsn=setView&gs=KYTHE%3A%2F%2Fkythe%3A%2F%2Fandroid.googlesource.com%2Fplatform%2Fsuperproject%2Fmain%2F%2Fmain%3Flang%3Djava%3Fpath%3Dandroid.view.ViewRootImpl%232a13982680c4da036e56ca0984966d6f43787ab34afa3ceaeaebcb65e2b7c17b)方法中调用[`mWindowSession`](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=558?q=ViewRootI&ss=android%2Fplatform%2Fsuperproject%2Fmain).addToDisplayAsUser之后，会首先通过[`mWindowLayout`](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=707?q=ViewRootI&ss=android%2Fplatform%2Fsuperproject%2Fmain).[computeFrames](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/WindowLayout.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=65)来计算一个初始的frame大小；一处是[relayoutWindow](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;bpv=1;bpt=1;l=9367?q=ViewRootI&ss=android%2Fplatform%2Fsuperproject%2Fmain&gsn=relayoutWindow&gs=KYTHE%3A%2F%2Fkythe%3A%2F%2Fandroid.googlesource.com%2Fplatform%2Fsuperproject%2Fmain%2F%2Fmain%3Flang%3Djava%3Fpath%3Dandroid.view.ViewRootImpl%23d375b8377f93eff70eb408cedadf65a91224437cc3ab74e45fcd1e4f50933dcd)末尾会将WMS提供的mTempFrames.frame的值设置给它；还有一处是[`handleResized`](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;bpv=1;bpt=1;l=2248?q=ViewRootI&ss=android%2Fplatform%2Fsuperproject%2Fmain&gsn=handleResized&gs=KYTHE%3A%2F%2Fkythe%3A%2F%2Fandroid.googlesource.com%2Fplatform%2Fsuperproject%2Fmain%2F%2Fmain%3Flang%3Djava%3Fpath%3Dandroid.view.ViewRootImpl%23421b5f37b6d298173fef9fa51f1a85f66c8a6f7417362c4ece6106c8d5b054a2)窗口大小发生改变时；最后一处是[`MSG_WINDOW_MOVED`](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/ViewRootImpl.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=6714?q=ViewRootI&ss=android%2Fplatform%2Fsuperproject%2Fmain)窗口位置发生移动时。这里我们主要探讨前两种情况

### VRI.setView阶段的计算

在setView阶段，一般是应用的界面（多为Activity）变得可见了，会通过WindowManager.addView接口将一个视图根（一般为DecorView）添加到窗口中，此时应用还没有完成第一次测量（mWinFrame是空的）。为了保证后续测量measure能正确进行，会在setView就通过WindowLayout.computeFrames进行一次初步的窗口位置计算

```java
public void setView(View view, WindowManager.LayoutParams attrs, View panelParentView,
            int userId) {
        synchronized (this) {
            if (mView == null) {
                mView = view;

                //......

                try {
                    //......
                    res = mWindowSession.addToDisplayAsUser(mWindow, mWindowAttributes,
                            getHostVisibility(), mDisplay.getDisplayId(), userId,
                            mInsetsController.getRequestedVisibleTypes(), inputChannel, mTempInsets,
                            mTempControls, attachedFrame, compatScale);
                    //......
                    mTmpFrames.attachedFrame = attachedFrame;
                    mTmpFrames.compatScale = compatScale[0];
                    mInvCompatScale = 1f / compatScale[0];
                } catch (RemoteException | RuntimeException e) {
                    //......
                } finally {
                    if (restore) {
                        attrs.restore();
                    }
                }

                //......
                mWindowLayout.computeFrames(mWindowAttributes, state,
                        displayCutoutSafe, winConfig.getBounds(), winConfig.getWindowingMode(),
                        UNSPECIFIED_LENGTH, UNSPECIFIED_LENGTH,
                        mInsetsController.getRequestedVisibleTypes(), 1f /* compactScale */,
                        mTmpFrames);
                setFrame(mTmpFrames.frame, true /* withinRelayout */);
                //......
            }
        }
    }
```

mWindowLayout.computeFrames的计算逻辑，主要是为了确定mTmpFrams中的四个frame：分别是窗口的实际显示界限frame；窗口显示容器界限displayFrame；父容器的界限parentFrame（这可能是attachedFrame、也可能是displayFrame）；挂载的窗口界限attachedFrame

```java
public class ClientWindowFrames implements Parcelable {
    /** The actual window bounds. */
    public final @NonNull Rect frame = new Rect();

    /**
     * The container frame that is usually the same as display size. It may exclude the area of
     * insets if the window layout parameter has specified fit-insets-sides.
     */
    public final @NonNull Rect displayFrame = new Rect();

    /**
     * The frame to be referenced while applying gravity and MATCH_PARENT.
     */
    public final @NonNull Rect parentFrame = new Rect();

    /**
     * The frame this window attaches to. If this is not null, this is the frame of the parent
     * window.
     */
    public @Nullable Rect attachedFrame;
}
```

具体的计算逻辑如下：

1. 根据窗口布局参数（[WindowManager](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/WindowManager.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=168).[LayoutParams](https://cs.android.com/android/platform/superproject/main/+/main:frameworks/base/core/java/android/view/WindowManager.java;drc=61197364367c9e404c7da6900658f1b16c42d0da;l=1991)）的getFitInsetsSides，确定要避免和哪些Insets区域重叠，从而计算出displayFrame
2. 基于是否直接布局于屏幕layoutInScreen以及是否有挂载的窗口，来决定后续计算使用的parentFrame
3. 根据有Cutout区域的异形屏，要调整parentFrame和displayFrame适当预留出一些空间
4. 最总计算出实际的显示范围

```java
public void computeFrames(WindowManager.LayoutParams attrs, InsetsState state,
            Rect displayCutoutSafe, Rect windowBounds, @WindowingMode int windowingMode,
            int requestedWidth, int requestedHeight, @InsetsType int requestedVisibleTypes,
            float compatScale, ClientWindowFrames frames) {
        final int type = attrs.type;
        final int fl = attrs.flags;
        final int pfl = attrs.privateFlags;
        final boolean layoutInScreen = (fl & FLAG_LAYOUT_IN_SCREEN) == FLAG_LAYOUT_IN_SCREEN;
        final Rect attachedWindowFrame = frames.attachedFrame;
        final Rect outDisplayFrame = frames.displayFrame;
        final Rect outParentFrame = frames.parentFrame;
        final Rect outFrame = frames.frame;

        // Compute bounds restricted by insets
        final Insets insets = state.calculateInsets(windowBounds, attrs.getFitInsetsTypes(),
                attrs.isFitInsetsIgnoringVisibility());
        final @WindowInsets.Side.InsetsSide int sides = attrs.getFitInsetsSides();
        final int left = (sides & WindowInsets.Side.LEFT) != 0 ? insets.left : 0;
        final int top = (sides & WindowInsets.Side.TOP) != 0 ? insets.top : 0;
        final int right = (sides & WindowInsets.Side.RIGHT) != 0 ? insets.right : 0;
        final int bottom = (sides & WindowInsets.Side.BOTTOM) != 0 ? insets.bottom : 0;
        outDisplayFrame.set(windowBounds.left + left, windowBounds.top + top,
                windowBounds.right - right, windowBounds.bottom - bottom);

        if (attachedWindowFrame == null) {
            outParentFrame.set(outDisplayFrame);
            if ((pfl & PRIVATE_FLAG_INSET_PARENT_FRAME_BY_IME) != 0) {
                final InsetsSource source = state.peekSource(ID_IME);
                if (source != null) {
                    outParentFrame.inset(source.calculateInsets(
                            outParentFrame, false /* ignoreVisibility */));
                }
            }
        } else {
            outParentFrame.set(!layoutInScreen ? attachedWindowFrame : outDisplayFrame);
        }

        // Compute bounds restricted by display cutout
        final int cutoutMode = attrs.layoutInDisplayCutoutMode;
        final DisplayCutout cutout = state.getDisplayCutout();
        final Rect displayCutoutSafeExceptMaybeBars = mTempDisplayCutoutSafeExceptMaybeBarsRect;
        displayCutoutSafeExceptMaybeBars.set(displayCutoutSafe);
        frames.isParentFrameClippedByDisplayCutout = false;
        if (cutoutMode != LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS && !cutout.isEmpty()) {
            // Ensure that windows with a non-ALWAYS display cutout mode are laid out in
            // the cutout safe zone.
            final Rect displayFrame = state.getDisplayFrame();
            if (cutoutMode == LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES) {
                if (displayFrame.width() < displayFrame.height()) {
                    displayCutoutSafeExceptMaybeBars.top = MIN_Y;
                    displayCutoutSafeExceptMaybeBars.bottom = MAX_Y;
                } else {
                    displayCutoutSafeExceptMaybeBars.left = MIN_X;
                    displayCutoutSafeExceptMaybeBars.right = MAX_X;
                }
            }
            final boolean layoutInsetDecor = (attrs.flags & FLAG_LAYOUT_INSET_DECOR) != 0;
            if (layoutInScreen && layoutInsetDecor
                    && (cutoutMode == LAYOUT_IN_DISPLAY_CUTOUT_MODE_DEFAULT
                    || cutoutMode == LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES)) {
                final Insets systemBarsInsets = state.calculateInsets(
                        displayFrame, systemBars(), requestedVisibleTypes);
                if (systemBarsInsets.left >= cutout.getSafeInsetLeft()) {
                    displayCutoutSafeExceptMaybeBars.left = MIN_X;
                }
                if (systemBarsInsets.top >= cutout.getSafeInsetTop()) {
                    displayCutoutSafeExceptMaybeBars.top = MIN_Y;
                }
                if (systemBarsInsets.right >= cutout.getSafeInsetRight()) {
                    displayCutoutSafeExceptMaybeBars.right = MAX_X;
                }
                if (systemBarsInsets.bottom >= cutout.getSafeInsetBottom()) {
                    displayCutoutSafeExceptMaybeBars.bottom = MAX_Y;
                }
            }
            if (type == TYPE_INPUT_METHOD
                    && displayCutoutSafeExceptMaybeBars.bottom != MAX_Y
                    && state.calculateInsets(displayFrame, navigationBars(), true).bottom > 0) {
                // The IME can always extend under the bottom cutout if the navbar is there.
                displayCutoutSafeExceptMaybeBars.bottom = MAX_Y;
            }
            final boolean attachedInParent = attachedWindowFrame != null && !layoutInScreen;

            // TYPE_BASE_APPLICATION windows are never considered floating here because they don't
            // get cropped / shifted to the displayFrame in WindowState.
            final boolean floatingInScreenWindow = !attrs.isFullscreen() && layoutInScreen
                    && type != TYPE_BASE_APPLICATION;

            // Windows that are attached to a parent and laid out in said parent already avoid
            // the cutout according to that parent and don't need to be further constrained.
            // Floating IN_SCREEN windows get what they ask for and lay out in the full screen.
            // They will later be cropped or shifted using the displayFrame in WindowState,
            // which prevents overlap with the DisplayCutout.
            if (!attachedInParent && !floatingInScreenWindow) {
                mTempRect.set(outParentFrame);
                intersectOrClamp(outParentFrame, displayCutoutSafeExceptMaybeBars);
                frames.isParentFrameClippedByDisplayCutout = !mTempRect.equals(outParentFrame);
            }
            intersectOrClamp(outDisplayFrame, displayCutoutSafeExceptMaybeBars);
        }

        final boolean noLimits = (attrs.flags & FLAG_LAYOUT_NO_LIMITS) != 0;
        final boolean inMultiWindowMode = WindowConfiguration.inMultiWindowMode(windowingMode);

        // TYPE_SYSTEM_ERROR is above the NavigationBar so it can't be allowed to extend over it.
        // Also, we don't allow windows in multi-window mode to extend out of the screen.
        if (noLimits && type != TYPE_SYSTEM_ERROR && !inMultiWindowMode) {
            outDisplayFrame.left = MIN_X;
            outDisplayFrame.top = MIN_Y;
            outDisplayFrame.right = MAX_X;
            outDisplayFrame.bottom = MAX_Y;
        }

        final boolean hasCompatScale = compatScale != 1f;
        final int pw = outParentFrame.width();
        final int ph = outParentFrame.height();
        final boolean extendedByCutout =
                (attrs.privateFlags & PRIVATE_FLAG_LAYOUT_SIZE_EXTENDED_BY_CUTOUT) != 0;
        int rw = requestedWidth;
        int rh = requestedHeight;
        float x, y;
        int w, h;

        // If the view hierarchy hasn't been measured, the requested width and height would be
        // UNSPECIFIED_LENGTH. This can happen in the first layout of a window or in the simulated
        // layout. If extendedByCutout is true, we cannot use the requested lengths. Otherwise,
        // the window frame might be extended again because the requested lengths may come from the
        // window frame.
        if (rw == UNSPECIFIED_LENGTH || extendedByCutout) {
            rw = attrs.width >= 0 ? attrs.width : pw;
        }
        if (rh == UNSPECIFIED_LENGTH || extendedByCutout) {
            rh = attrs.height >= 0 ? attrs.height : ph;
        }

        if ((attrs.flags & FLAG_SCALED) != 0) {
            if (attrs.width < 0) {
                w = pw;
            } else if (hasCompatScale) {
                w = (int) (attrs.width * compatScale + .5f);
            } else {
                w = attrs.width;
            }
            if (attrs.height < 0) {
                h = ph;
            } else if (hasCompatScale) {
                h = (int) (attrs.height * compatScale + .5f);
            } else {
                h = attrs.height;
            }
        } else {
            if (attrs.width == MATCH_PARENT) {
                w = pw;
            } else if (hasCompatScale) {
                w = (int) (rw * compatScale + .5f);
            } else {
                w = rw;
            }
            if (attrs.height == MATCH_PARENT) {
                h = ph;
            } else if (hasCompatScale) {
                h = (int) (rh * compatScale + .5f);
            } else {
                h = rh;
            }
        }

        if (hasCompatScale) {
            x = attrs.x * compatScale;
            y = attrs.y * compatScale;
        } else {
            x = attrs.x;
            y = attrs.y;
        }

        if (inMultiWindowMode
                && (attrs.privateFlags & PRIVATE_FLAG_LAYOUT_CHILD_WINDOW_IN_PARENT_FRAME) == 0) {
            // Make sure window fits in parent frame since it is in a non-fullscreen task as
            // required by {@link Gravity#apply} call.
            w = Math.min(w, pw);
            h = Math.min(h, ph);
        }

        // We need to fit it to the display if either
        // a) The window is in a fullscreen container, or we don't have a task (we assume fullscreen
        // for the taskless windows)
        // b) If it's a secondary app window, we also need to fit it to the display unless
        // FLAG_LAYOUT_NO_LIMITS is set. This is so we place Popups, dialogs, and similar windows on
        // screen, but SurfaceViews want to be always at a specific location so we don't fit it to
        // the display.
        final boolean fitToDisplay = !inMultiWindowMode
                || ((attrs.type != TYPE_BASE_APPLICATION) && !noLimits);

        // Set mFrame
        Gravity.apply(attrs.gravity, w, h, outParentFrame,
                (int) (x + attrs.horizontalMargin * pw),
                (int) (y + attrs.verticalMargin * ph), outFrame);

        // Now make sure the window fits in the overall display frame.
        if (fitToDisplay) {
            Gravity.applyDisplay(attrs.gravity, outDisplayFrame, outFrame);
        }

        if (extendedByCutout) {
            extendFrameByCutout(displayCutoutSafe, outDisplayFrame, outFrame,
                    mTempRect);
        }

        if (DEBUG) Log.d(TAG, "computeFrames " + attrs.getTitle()
                + " frames=" + frames
                + " windowBounds=" + windowBounds.toShortString()
                + " requestedWidth=" + requestedWidth
                + " requestedHeight=" + requestedHeight
                + " compatScale=" + compatScale
                + " windowingMode=" + WindowConfiguration.windowingModeToString(windowingMode)
                + " displayCutoutSafe=" + displayCutoutSafe
                + " attrs=" + attrs
                + " state=" + state
                + " requestedInvisibleTypes=" + WindowInsets.Type.toString(~requestedVisibleTypes));
    }
```
