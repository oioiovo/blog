---
slug: android-surface
title: "Surface"
summary: "在Android 的图形系统中，App和系统显示模块的关系可以大致理解为一个生产消费者模型。buffer就是他们之间传输数据的一个介质。Su…"
date: 2026-03-09
tags: [Android, 显示系统]
dir: android/framework
---
## Surface

在Android 的图形系统中，App和系统显示模块的关系可以大致理解为一个生产消费者模型。buffer就是他们之间传输数据的一个介质。[Surface](https://developer.android.google.cn/reference/android/view/Surface.html?hl=zh-cn) 是一个接口，供生产方与消耗方交换缓冲区。

![image](/blog/images/posts/android-surface/001-4b15f499.png)

### java 层定义

```java
package android.view;

/**
 * Handle onto a raw buffer that is being managed by the screen compositor.
 *
 * <p>A Surface is generally created by or from a consumer of image buffers (such as a
 * {@link android.graphics.SurfaceTexture}, {@link android.media.MediaRecorder}, or
 * {@link android.renderscript.Allocation}), and is handed to some kind of producer (such as
 * {@link android.opengl.EGL14#eglCreateWindowSurface(android.opengl.EGLDisplay,android.opengl.EGLConfig,java.lang.Object,int[],int) OpenGL},
 * {@link android.media.MediaPlayer#setSurface MediaPlayer}, or
 * {@link android.hardware.camera2.CameraDevice#createCaptureSession CameraDevice}) to draw
 * into.</p>
 *
 * <p><strong>Note:</strong> A Surface acts like a
 * {@link java.lang.ref.WeakReference weak reference} to the consumer it is associated with. By
 * itself it will not keep its parent consumer from being reclaimed.</p>
 */
public class Surface implements Parcelable {
}
```

## SurfaceControl

## SurfaceControl.Transaction

## Layer
