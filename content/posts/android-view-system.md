---
slug: android-view-system
title: "Android View体系"
summary: "Android 中，你所看见的界面都是有一个个View组成。"
date: 2022-08-25
tags: [Android, View]
dir: android/framework
---
Android 中，你所看见的界面都是有一个个View组成。

## View 的继承关系

![image](/blog/images/posts/android-view-system/001-77c81dab.jpeg)

## View的绘制流程

当某个View有变化，需要重新绘制时，就会去调用invalitate()方法。这个方法被调用后，在之后onDraw就会被调用，来重新绘制View。
