---
slug: temp-notes
title: "TEMP"
summary: "性能优化（包体积、启动速度等）"
date: 2026-04-01
tags: [随笔]
dir: notes
---
性能优化（包体积、启动速度等）

模块化组件化

MVVM/MVI 架构

布局优化，还要涉及内存泄漏排查（LeakCanary 源码级理解）、**Crash/ANR/卡顿深度分析**。

**启动优化：** 熟悉 Baseline Profiles 和 Startup 库，能显著提升应用的首次加载速度。

ViewModel 配置变更不重建、LiveData 粘性事件

Gradle 构建优化

了解跨平台方案选型，能评估 RN / 罗码 / Taro 等技术适用场景；掌握热修复原理与实践

Tinker 框架

- **etrofit2 + OkHttp3**：网络请求标准组合
    - Retrofit：类型安全 API 声明，配合 Gson/Moshi 完成序列化
    - OkHttp：连接池复用、GZIP 压缩、HTTPS 支持、拦截器链（统一认证、日志、缓存）
    - 异步处理：Kotlin 协程 + Flow/RxJava2/RxJava3 实现响应式编程

### 2. 图片加载

- **Glide**：主流图片加载库，三级缓存机制优化商品图片展示
    - 优化策略：大图加载使用 BitmapRegionDecoder 避免 OOM，LRU 算法管理内存缓存
    - 业务适配：支持圆角、占位图、预加载等电商高频需求

### 3. 数据存储

- **Room**：SQLite 抽象层，管理结构化数据（如订单、收藏）
- **MMKV**：腾讯开源高效键值存储，替代 SharedPreferences，提升性能
- **DiskLruCache**：本地文件缓存，优化商品详情离线访问体验

### 4. 其他核心库

- **RxJava3**：事件流处理，解决复杂异步场景（如支付流程、商品推荐流）
- **Kotlin 协程**：轻量级线程管理，替代传统 AsyncTask，简化异步代码
- **LeakCanary**：内存泄漏检测，定位静态引用 / Handler / 单例持有 Context 问题
