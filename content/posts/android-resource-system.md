---
slug: android-resource-system
title: "Android 资源系统"
summary: "Android 的资源系统是用于管理一系列drawable、layout、string等res系统资源或应用自身资源。负责资源的运行时加载、…"
date: 2024-05-02
tags: [Android, 资源]
dir: android/framework
---
Android 的资源系统是用于管理一系列drawable、layout、string等res系统资源或应用自身资源。负责资源的运行时加载、overlay等功能。资源的编译、打包通常通过appt2这个功能来进行。

## 系统资源

在Android 系统中，应用不仅可以使用其自身在res中定义的应用资源，还可以使用系统提供给一些预定义的资源。

## 应用资源

应用即应用自身定义的一些资源。

### handleBindApplicaiton

应用资源的加载是放在bindApplication阶段

```java
private void handleBindApplication(AppBindData data) {
    synchronized (mResourcesManager) {
    /*
             * Update the system configuration since its preloaded and might not
             * reflect configuration changes. The configuration object passed
             * in AppBindData can be safely assumed to be up to date
             */
    mResourcesManager.applyConfigurationToResources(data.config, data.compatInfo);
    mCurDefaultDisplayDpi = data.config.densityDpi;

    // This calls mResourcesManager so keep it within the synchronized block.
    mConfigurationController.applyCompatConfiguration();
}

    // Instrumentation info affects the class loader, so load it before
    // setting up the app context.
    final InstrumentationInfo ii;
    if (data.instrumentationName != null) {
        ii = prepareInstrumentation(data);
    } else {
        ii = null;
    }
    
    final ContextImpl appContext = ContextImpl.createAppContext(this, data.info);
    
    // Allow disk access during application and provider setup. This could
    // block processing ordered broadcasts, but later processing would
    // probably end up doing the same disk access.
    Application app;
    try {
        // If the app is being launched for full backup or restore, bring it up in
        // a restricted environment with the base application class.
        app = data.info.makeApplicationInner(data.restrictedBackupMode, null);
    
        // ......
    
        mInitialApplication = app;
        final boolean updateHttpProxy;
        synchronized (this) {
            updateHttpProxy = mUpdateHttpProxyOnBind;
            // This synchronized block ensures that any subsequent call to updateHttpProxy()
            // will see a non-null mInitialApplication.
        }
        if (updateHttpProxy) {
            ActivityThread.updateHttpProxy(app);
        }
    
        // don't bring up providers in restricted mode; they may depend on the
        // app's custom Application class
        if (!data.restrictedBackupMode) {
            if (!ArrayUtils.isEmpty(data.providers)) {
                installContentProviders(app, data.providers);
            }
        }
    
        // Do this after providers, since instrumentation tests generally start their
        // test thread at this point, and we don't want that racing.
        try {
            mInstrumentation.onCreate(data.instrumentationArgs);
        }
        catch (Exception e) {
            throw new RuntimeException(
                "Exception thrown in onCreate() of "
                + data.instrumentationName + ": " + e.toString(), e);
        }
        try {
            mInstrumentation.callApplicationOnCreate(app);
        } catch (Exception e) {
            if (!mInstrumentation.onException(app, e)) {
                throw new RuntimeException(
                    "Unable to create application " + app.getClass().getName()
                    + ": " + e.toString(), e);
            }
        }
    } finally {
        // If the app targets < O-MR1, or doesn't change the thread policy
        // during startup, clobber the policy to maintain behavior of b/36951662
        if (data.appInfo.targetSdkVersion < Build.VERSION_CODES.O_MR1
            || StrictMode.getThreadPolicy().equals(writesAllowedPolicy)) {
            StrictMode.setThreadPolicy(savedPolicy);
        }
    }
    
    // Preload fonts resources
    FontsContract.setApplicationContextForResources(appContext);
    if (!Process.isIsolated()) {
    try {
        final ApplicationInfo info =
        getPackageManager().getApplicationInfo(
            data.appInfo.packageName,
            PackageManager.GET_META_DATA /*flags*/,
            UserHandle.myUserId());
        if (info.metaData != null) {
            final int preloadedFontsResource = info.metaData.getInt(
                ApplicationInfo.METADATA_PRELOADED_FONTS, 0);
            if (preloadedFontsResource != 0) {
                data.info.getResources().preloadFonts(preloadedFontsResource);
            }
        }
    } catch (RemoteException e) {
        throw e.rethrowFromSystemServer();
    }
}
}
```

在这里会通过`ContextImpl.createAppContext(this, data.info)`去创建App的上下文，之后通过LoadedApk::getResources()去加载资源（Resources）

```java
static ContextImpl createAppContext(ActivityThread mainThread, LoadedApk packageInfo,
                                    String opPackageName) {
    if (packageInfo == null) throw new IllegalArgumentException("packageInfo");
    ContextImpl context = new ContextImpl(null, mainThread, packageInfo,
                                          ContextParams.EMPTY, null, null, null, null, null, 0, null, opPackageName);
    context.setResources(packageInfo.getResources());
    context.mContextType = isSystemOrSystemUI(context) ? CONTEXT_TYPE_SYSTEM_OR_SYSTEM_UI
    : CONTEXT_TYPE_NON_UI;
    return context;
}
```

### getResouces

获取资源的实际逻辑是通过ResourcesManager::getResources完成，注意这里的ResourcesManager其实并不会发生跨进程调用，这是APP本地的一个资源管理接口。

```java
@UnsupportedAppUsage
public Resources getResources() {
    if (mResources == null) {
        final String[] splitPaths;
        try {
            splitPaths = getSplitPaths(null);
        } catch (NameNotFoundException e) {
            // This should never fail.
            throw new AssertionError("null split not found");
        }

        if (Process.myUid() == mApplicationInfo.uid) {
            ResourcesManager.getInstance().initializeApplicationPaths(mResDir, splitPaths);
        }

        mResources = ResourcesManager.getInstance().getResources(null, mResDir,
                                                                 splitPaths, mLegacyOverlayDirs, mOverlayPaths,
                                                                 mApplicationInfo.sharedLibraryFiles, null, null, getCompatibilityInfo(),
                                                                 getClassLoader(), null);
    }
    return mResources;
}
```

在ResourcesManager::getResources的逻辑中，首先会将应用的各个资源路径（共享库、split资源、overlay资源）等打包到一个ResourcesKey的对象中。并基于这个ResourcesKey创建一个ApkAssetsSupplier，随后再调用`ResoucesManager::createResources`创建Resources对象。而在这其中`createApkAssetsSupplierNotLocked`是一个重要的方法，其实现中就有我们和资源加载相关的逻辑。

```java
@Nullable
public Resources getResources(
    @Nullable IBinder activityToken,
    @Nullable String resDir,
    @Nullable String[] splitResDirs,
    @Nullable String[] legacyOverlayDirs,
    @Nullable String[] overlayPaths,
    @Nullable String[] libDirs,
    @Nullable Integer overrideDisplayId,
    @Nullable Configuration overrideConfig,
    @NonNull CompatibilityInfo compatInfo,
    @Nullable ClassLoader classLoader,
    @Nullable List<ResourcesLoader> loaders) {
    try {
        Trace.traceBegin(Trace.TRACE_TAG_RESOURCES, "ResourcesManager#getResources");
        final ResourcesKey key = new ResourcesKey(
            resDir,
            splitResDirs,
            combinedOverlayPaths(legacyOverlayDirs, overlayPaths),
            libDirs,
            overrideDisplayId != null ? overrideDisplayId : INVALID_DISPLAY,
            overrideConfig,
            compatInfo,
            loaders == null ? null : loaders.toArray(new ResourcesLoader[0]));
        classLoader = classLoader != null ? classLoader : ClassLoader.getSystemClassLoader();

        // Preload the ApkAssets required by the key to prevent performing heavy I/O while the
        // ResourcesManager lock is held.
        final ApkAssetsSupplier assetsSupplier = createApkAssetsSupplierNotLocked(key);

        if (overrideDisplayId != null) {
            rebaseKeyForDisplay(key, overrideDisplayId);
        }

        Resources resources;
        if (activityToken != null) {
            Configuration initialOverrideConfig = new Configuration(key.mOverrideConfiguration);
            rebaseKeyForActivity(activityToken, key, overrideDisplayId != null);
            resources = createResourcesForActivity(activityToken, key, initialOverrideConfig,
                                                   overrideDisplayId, classLoader, assetsSupplier);
        } else {
            resources = createResources(key, classLoader, assetsSupplier);
        }
        return resources;
    } finally {
        Trace.traceEnd(Trace.TRACE_TAG_RESOURCES);
    }
}
```

### createApkAssetsSupplierNotLocked

该方法的主要作用就是用来实现加载、缓存ApkAssets的逻辑。具体实现如下

可以看到在创建ApkAssetsSupplier后，即从ResourcesKey中提取出所有ApkKey，并通过Suplier的load方法加载、缓存相应的资源。

```java
/**
* Creates an {@link ApkAssetsSupplier} and loads all the ApkAssets required by the {@param key}
* into the supplier. This should be done while the lock is not held to prevent performing I/O
* while holding the lock.
*/
private @NonNull ApkAssetsSupplier createApkAssetsSupplierNotLocked(@NonNull ResourcesKey key) {
    Trace.traceBegin(Trace.TRACE_TAG_RESOURCES,
                     "ResourcesManager#createApkAssetsSupplierNotLocked");
    try {
        if (DEBUG && Thread.holdsLock(mLock)) {
            Slog.w(TAG, "Calling thread " + Thread.currentThread().getName()
                   + " is holding mLock", new Throwable());
        }

        final ApkAssetsSupplier supplier = new ApkAssetsSupplier();
        final ArrayList<ApkKey> apkKeys = extractApkKeys(key);
        for (int i = 0, n = apkKeys.size(); i < n; i++) {
            final ApkKey apkKey = apkKeys.get(i);
            try {
                supplier.load(apkKey);
            } catch (IOException e) {
                Log.w(TAG, String.format("failed to preload asset path '%s'", apkKey.path), e);
            }
        }
        return supplier;
    } finally {
        Trace.traceEnd(Trace.TRACE_TAG_RESOURCES);
    }
}
```

ApkAssetsSupplier中有个成员属性mLocalCache用于缓存加载好的ApkAssets，接着便会去调用`ResourcesManager.loadApkAssets`的逻辑

```java
/**
* Loads {@link ApkAssets} and caches them to prevent their garbage collection while the
* instance is alive and reachable.
*/
private class ApkAssetsSupplier {
    final ArrayMap<ApkKey, ApkAssets> mLocalCache = new ArrayMap<>();

    /**
         * Retrieves the {@link ApkAssets} corresponding to the specified key, caches the ApkAssets
         * within this instance, and inserts the loaded ApkAssets into the {@link #mCachedApkAssets}
         * cache.
         */
    ApkAssets load(final ApkKey apkKey) throws IOException {
        ApkAssets apkAssets = mLocalCache.get(apkKey);
        if (apkAssets == null) {
            apkAssets = loadApkAssets(apkKey);
            mLocalCache.put(apkKey, apkAssets);
        }
        return apkAssets;
    }
}
```

继续看ResourcesManager中loadApkAssets的实现。在ResourcesManager中有一个mCachedApkAssets的ApkAssets的弱引用缓存。用于缓存之前通过loadApkAssets加载过的ApkAssets的弱引用。如果当前缓存中，有该对象且是最新的，那么就不用再次加载，直接使用缓存的ApkAssets。

反之则根据ApkKey的具体类型（共享库？Overlay？）调用ApkAssets中相应的加载逻辑。并将加载的ApkAssets加入缓存

这里补充一句，这里的ApkAssets可以理解为一个apk的资源文件的抽象

```java
private @NonNull ApkAssets loadApkAssets(@NonNull final ApkKey key) throws IOException {
    ApkAssets apkAssets;

    // Optimistically check if this ApkAssets exists somewhere else.
    synchronized (mLock) {
        final WeakReference<ApkAssets> apkAssetsRef = mCachedApkAssets.get(key);
        if (apkAssetsRef != null) {
            apkAssets = apkAssetsRef.get();
            if (apkAssets != null && apkAssets.isUpToDate()) {
                return apkAssets;
            } else {
                // Clean up the reference.
                mCachedApkAssets.remove(key);
            }
        }
    }

    int flags = 0;
    if (key.sharedLib) {
        flags |= ApkAssets.PROPERTY_DYNAMIC;
    }
    if (mApplicationOwnedApks.contains(key.path)) {
        flags |= ApkAssets.PROPERTY_DISABLE_INCREMENTAL_HARDENING;
    }
    if (key.overlay) {
        apkAssets = ApkAssets.loadOverlayFromPath(overlayPathToIdmapPath(key.path), flags);
    } else {
        apkAssets = ApkAssets.loadFromPath(key.path, flags);
    }

    synchronized (mLock) {
        mCachedApkAssets.put(key, new WeakReference<>(apkAssets));
    }

    return apkAssets;
}
```

### ApkAssets.java

#### loadFromPath

该方法用于根据path所对应的apk文件，创建ApkAssets。除了Java层的ApkAssets对象，还会在构造函数中通过`nativeLoad`去创建一个native的ApkAssets。native层的ApkAssets才是真正存储了资源文件数据的对象，Java层主要是作为一个接口存在。

```java
public static @NonNull ApkAssets loadFromPath(@NonNull String path, @PropertyFlags int flags,
                                              @Nullable AssetsProvider assets) throws IOException {
    return new ApkAssets(FORMAT_APK, path, flags, assets);
}

private ApkAssets(@FormatType int format, @NonNull String path, @PropertyFlags int flags,
                  @Nullable AssetsProvider assets) throws IOException {
    Objects.requireNonNull(path, "path");
    mFlags = flags;
    mNativePtr = nativeLoad(format, path, flags, assets);
    mStringBlock = new StringBlock(nativeGetStringBlock(mNativePtr), true /*useSparse*/);
    mAssets = assets;
}
```

自nativeLoad开始，就进入native层。Java中每个native修饰词修饰的方法，都在native层中有个对应的JNI方法。这里对应的是android_content_res_ApkAssets.h所定义的NativeLoad函数源码如下

```cpp
static jlong NativeLoad(JNIEnv* env, jclass /*clazz*/, const format_type_t format,
                        jstring java_path, const jint property_flags, jobject assets_provider) {
  ScopedUtfChars path(env, java_path);
  if (path.c_str() == nullptr) {
    return 0;
  }

  ATRACE_NAME(base::StringPrintf("LoadApkAssets(%s)", path.c_str()).c_str());

  auto loader_assets = LoaderAssetsProvider::Create(env, assets_provider);
  AssetManager2::ApkAssetsPtr apk_assets;
  switch (format) {
    case FORMAT_APK: {
        auto assets = MultiAssetsProvider::Create(std::move(loader_assets),
                                                  ZipAssetsProvider::Create(path.c_str(),
                                                                            property_flags));
        apk_assets = ApkAssets::Load(std::move(assets), property_flags);
        break;
    }
    case FORMAT_IDMAP:
      apk_assets = ApkAssets::LoadOverlay(path.c_str(), property_flags);
      break;
    case FORMAT_ARSC:
      apk_assets = ApkAssets::LoadTable(AssetsProvider::CreateAssetFromFile(path.c_str()),
                                        std::move(loader_assets),
                                        property_flags);
      break;
    case FORMAT_DIRECTORY: {
      auto assets = MultiAssetsProvider::Create(std::move(loader_assets),
                                                DirectoryAssetsProvider::Create(path.c_str()));
      apk_assets = ApkAssets::Load(std::move(assets), property_flags);
      break;
    }
    default:
      const std::string error_msg = base::StringPrintf("Unsupported format type %d", format);
      jniThrowException(env, "java/lang/IllegalArgumentException", error_msg.c_str());
      return 0;
  }

  if (apk_assets == nullptr) {
    const std::string error_msg = base::StringPrintf("Failed to load asset path %s", path.c_str());
    jniThrowException(env, "java/io/IOException", error_msg.c_str());
    return 0;
  }
  return CreateGuardedApkAssets(std::move(apk_assets));
}
```

从这里我们可以看到，ApkAssets本身不仅可以是arsc文件，还可以是overlay的idmpa文件或者目录、APK文件等。其根据上层传入的format，来选择对应文件格式的AssetsProvider。这里我们暂时只关注APK格式，对于APK格式，在不指定loader_assets的情况下，默认是使用ZipAssetsProvider来作为ApkAssets的提供者。

## Q&A

- Q1：应用在什么时候加载资源？
    - A：这里要去分系统资源还是应用资源，对于系统资源由于应用进程都是由Zygote进程fork而来，所以在Zygote启动时，其实就已经将系统资源加载进来了，应用天然的”继承“Zygote加载的系统资源。
    - A：但对于应用自身所依赖的资源，则是在bindApplication阶段去加载对应的资源。
