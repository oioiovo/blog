---
slug: android-stability-guide
title: "Android 稳定性分析手册"
summary: "Native Exception（NE）指在Android应用的Native层（C/C++代码）发生的严重错误，常见形式为SIGSEGV（段…"
date: 2025-06-25
tags: [Android, 稳定性]
dir: android/framework
---
# Android Native Exception（NE）问题分析与调试指南

## 1. 概述

### 1.1 什么是Native Exception？

Native Exception（NE）指在Android应用的Native层（C/C++代码）发生的严重错误，常见形式为`SIGSEGV`（段错误）、`SIGABRT`（异常终止）等信号导致的崩溃。这类问题通常由内存访问越界、空指针解引用、堆栈溢出等引起。

### 1.2 与Java层崩溃的区别

| 特征 | Native崩溃 | Java崩溃 |
| --- | --- | --- |
| 崩溃堆栈 | 需要符号表解析 | 直接显示Java调用堆栈 |
| 错误类型 | SIGSEGV/SIGABRT等Linux信号 | NullPointerException等 |
| 调试工具 | addr2line、NDK工具链、LLDB | Android Studio Logcat |
| 发生位置 | JNI函数或纯Native代码 | Java/Kotlin代码 |

## 2. 常见NE错误类型

### 2.1 致命信号说明

```bash
signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0x0  # 空指针访问
signal 6 (SIGABRT), code -6 (SI_TKILL)                     # 主动abort调用
signal 7 (SIGBUS), code 1 (BUS_ADRALN)                    # 内存对齐错误
```

### 2.2 高频错误场景

1. JNI方法参数错误传递
2. 野指针/悬挂指针访问
3. 堆内存越界（heap buffer overflow）
4. 栈空间耗尽（stack overflow）
5. 多线程竞争访问

## 3. 分析工具与准备

### 3.1 必要配置

```groovy
android {
    buildTypes {
        debug {
            externalNativeBuild {
                cmake {
                    arguments "-DANDROID_TOOLCHAIN=clang", "-DCMAKE_BUILD_TYPE=Debug"
                    cFlags "-g -fnoomit-frame-pointer"
                }
            }
        }
    }
}
```

**注：** 必须保留带调试符号的so文件（通常位于`app/build/intermediates/merged_native_libs`）

### 3.2 工具清单

| 工具名称 | 作用说明 | 使用场景示例 |
| --- | --- | --- |
| ndk-stack | 将tombstone转换为可读堆栈 | `ndk-stack -sym ./obj/ -dump crash.log` |
| addr2line | 地址到源码行号转换 | `aarch64-linux-android-addr2line -e libdemo.so 0x1234` |
| objdump | 反汇编定位问题指令 | `llvm-objdump -dS libdemo.so > disasm.txt` |
| LLDB | 实时Native调试工具 | 配合Android Studio使用 |
| gdb | 调试Native层代码 |  |
| HWASan | 内存错误检测工具 | 检测use-after-free等问题 |

## 4. 分析流程（实战演示）

### 4.1 普通段错误

#### 4.1.1 获取崩溃日志

通过`adb logcat`或设备中的`/data/tombstones/tombstone_00`文件获取原始崩溃信息：

```bash
adb logcat -d > crash.log
adb pull /data/tombstones/tombstone_00 .
```

#### 4.1.2 典型错误日志示例

```plain
pid: 14311, tid: 14324, name: GLThread 123  >>> com.demo.app <<<
signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0x0
    x0  0000000000000000  x1  0000007de0a6c070
    ...
backtrace:
    #00 pc 0000000000001a44  /data/app/~~abc/lib/arm64/libnative.so (offset 0x1000)
    #01 pc 0000000000001d08  /data/app/~~abc/lib/arm64/libnative.so (Java_com_demo_MainActivity_renderFrame+96)
```

#### 4.1.3 符号解析步骤

1. 使用ndk-stack快速解析：

```bash
ndk-stack -sym ./obj/local/arm64-v8a/ -dump tombstone_00
```

2. 手动解析关键地址：

```bash
# 计算真实偏移地址
echo "obase=16; ibase=10; $((0x1a44 - 0x1000))" | bc  # 输出 A44

# 使用addr2line定位
aarch64-linux-android-addr2line -e libnative.so A44
```

### 4.2 内存踩踏

#### 4.2.1 APP 进程

#### 4.2.2 系统进程

##### 使用 HWASan 版本

如需使用 HWASan 构建整个平台，请使用以下命令：

```plain
lunch aosp_walleye-userdebug # (or any other product)
export SANITIZE_TARGET=hwaddress
m -j
```

为方便起见，您可以向产品定义中添加 SANITIZE_TARGET 设置，与 [aosp_coral_hwasan](https://cs.android.com/android/platform/superproject/main/+/main:device/google/coral/aosp_coral_hwasan.mk?hl=zh-cn) 类似。

##### 复现问题

在编译的HWASan版本上复现问题

示例： [http://jira.transsion.com/browse/TOS1501-65668](http://jira.transsion.com/browse/TOS1501-65668)

## 5. 经典案例解析

### 5.1 JNI上下文失效

```cpp
// 错误示例：缓存jobject导致悬挂指针
void Java_com_demo_Camera_startPreview(JNIEnv* env, jobject thiz) {
    g_context = env->NewGlobalRef(thiz); // 正确做法应使用全局引用
}

void onFrameAvailable() {
    env->CallVoidMethod(g_context, updateMethod); // 可能已失效
}
```

**修复方案：** 使用`NewGlobalRef`创建全局引用，及时调用`DeleteGlobalRef`

### 5.2 多线程竞争访问

```cpp
std::map<int, Buffer*> bufferMap; // 多线程读写

void writer() {
    bufferMap[1] = new Buffer(); // 无锁写操作
}

void reader() {
    Buffer* buf = bufferMap[1]; // 可能访问无效内存
}
```

**修复方案：** 使用`std::mutex`保护共享资源或改用并发容器

## 6. 防御性编程建议

### 6.1 代码规范

```cpp
// GOOD: 智能指针自动管理
std::unique_ptr<Data> dataPtr = std::make_unique<Data>();

// BAD: 原始指针易出错
Data* rawPtr = new Data();
```

### 6.2 检测工具整合

```groovy
android {
    packagingOptions {
        doNotStrip '**/*.so' // 保留调试符号
    }
    externalNativeBuild {
        cmake {
            arguments "-DUSE_ASAN=ON" // 启用Address Sanitizer
        }
    }
}
```

### 6.3 调试技巧锦囊

1. 使用GWP-ASan捕获堆破坏问题：

```java
// 在Application中启用
WebView.setWebContentsDebuggingEnabled(true);
```

2. 复现困难时保存完整内存镜像：

```bash
adb shell am dumpheap <pid> /data/local/tmp/heapdump.hprof
```

## 相关内容补充：

### 64位程序内存布局

| **区域** | **虚拟地址范围（48 位）** | **大小** | **权限与用途** |
| --- | --- | --- | --- |
| **用户空间** | `0x0000000000000000` ~ `0x0000FFFFFFFFFFFF` | 128TB | 存放用户程序（代码、数据、堆、栈等），用户进程可直接访问 |
| **内核空间** | `0xFFFF000000000000` ~ `0xFFFFFFFFFFFFFFFE` | 128TB | 存放 Linux 内核（代码、数据、页表、设备映射等），用户进程不可直接访问（需通过系统调用） |

理解内存分布能帮你快速定位崩溃原因：

- 若崩溃地址是 `0x0000000000000000`（空指针）：说明程序试图访问 “空地址”（通常是未初始化的指针，如 `int* p = NULL; *p = 10;`）。
- 若崩溃地址在 `0x0000000000400000` 附近：可能是代码段访问错误（如执行非法指令）。
- 若崩溃地址在 `0x00007FFFFFFFFFFF` 附近：可能是栈溢出（栈越界）或共享库加载错误（如 `libexception.so` 缺失符号）。
- 若崩溃日志中 `pc` 指向 `libexception.so` 的 `0x1c30`：结合内存分布，该地址位于共享库的**代码段**（`r-x` 权限），说明函数执行时触发了段错误（如空指针、非法内存访问）。 
**低地址→高地址**：代码段→数据段→堆→mmap 区→栈→环境变量 / 参数区

## 附录：实用命令速查表

| 操作 | 命令 |
| --- | --- |
| 生成带调试符号的ABI版本 | `ndk-build NDK_DEBUG=1 APP_ABI=arm64-v8a` |
| 动态调试附加进程 | `adb shell lldb-server platform && lldb` |
| 检查JNI引用表泄漏 | `adb shell dumpsys meminfo |
| 捕获ANR+Native崩溃 | `adb shell setprop debug.checkjni 1` |
