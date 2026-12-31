---
slug: gradle
title: "Gradle"
summary: "Gradle 是一个轻量级的项目工具，类似于Ant、Maven。但其抛弃了传统的XML配置，采用Groovy这种领域特定语言（DSL）进行项…"
date: 2023-02-14
tags: [Gradle, 构建]
dir: android/framework
---
Gradle 是一个轻量级的项目工具，类似于Ant、Maven。但其抛弃了传统的XML配置，采用Groovy这种领域特定语言（DSL）进行项目配置。

## build.gradle

```groovy
//二选一
apply plugin: 'com.android.application'   // 应用程序模块，可单独运行
apply plugin: 'com.android.library'       // 库模块，被别的模块依赖

apply plugin: 'kotlin-android'            // 使用Kotlin开发Android
apply plugin: 'kotlin-android-extensions' // Kotlin Android开发扩展
```
