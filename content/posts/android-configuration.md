---
slug: android-configuration
title: "Configuration"
summary: "Configuration是Android 系统中，当前的设备配置，其可以影响应用的一些行为（例如，资源检索）"
date: 2026-03-23
tags: [Android, Configuration]
dir: android/framework
---
Configuration是Android 系统中，当前的设备配置，其可以影响应用的一些行为（例如，资源检索）

```java
/**
 * This class describes all device configuration information that can
 * impact the resources the application retrieves.  This includes both
 * user-specified configuration options (locale list and scaling) as well
 * as device configurations (such as input modes, screen size and screen orientation).
 * <p>You can acquire this object from {@link Resources}, using {@link
 * Resources#getConfiguration}. Thus, from an activity, you can get it by chaining the request
 * with {@link android.app.Activity#getResources}:</p>
 * <pre>Configuration config = getResources().getConfiguration();</pre>
 */
@RavenwoodKeepWholeClass
public final class Configuration implements Parcelable, Comparable<Configuration> {
    /**
     * Current user preference for the scaling factor for fonts, relative
     * to the base density scaling.
     *
     * <p>Note: Please do not use this to hardcode font size equations. The equation for font
     * scaling is now non-linear; this coefficient is no longer used as a direct multiplier to
     * determine font size. It exists for informational purposes only.
     *
     * <p>Please use {@link android.util.TypedValue#applyDimension(int, float, DisplayMetrics)} or
     * {@link android.util.TypedValue#deriveDimension(int, float, DisplayMetrics)} to convert
     * between scaled font size dimensions and pixels.
     */
    public float fontScale;

    /**
     * IMSI MCC (Mobile Country Code), corresponding to
     * <a href="{@docRoot}guide/topics/resources/providing-resources.html#MccQualifier">mcc</a>
     * resource qualifier.  0 if undefined.
     */
    public int mcc;

    /**
     * IMSI MNC (Mobile Network Code), corresponding to
     * <a href="{@docRoot}guide/topics/resources/providing-resources.html#MccQualifier">mnc</a>
     * resource qualifier.  0 if undefined. Note that the actual MNC may be 0; in order to check
     * for this use the {@link #MNC_ZERO} symbol.
     */
    public int mnc;

    /**
     * Current user preference for the locale, corresponding to
     * <a href="{@docRoot}guide/topics/resources/providing-resources.html#LocaleQualifier">locale</a>
     * resource qualifier.
     *
     * @deprecated Do not set or read this directly. Use {@link #getLocales()} and
     * {@link #setLocales(LocaleList)}. If only the primary locale is needed,
     * <code>getLocales().get(0)</code> is now the preferred accessor.
     */
    private LocaleList mLocaleList;

    /**
     * Current user preference for the grammatical gender.
     */
    private int mGrammaticalGender;

    /**
     * Bit mask of color capabilities of the screen. Currently there are two fields:
     * <p>The {@link #COLOR_MODE_WIDE_COLOR_GAMUT_MASK} bits define the color gamut of
     * the screen. They may be one of
     * {@link #COLOR_MODE_WIDE_COLOR_GAMUT_NO} or {@link #COLOR_MODE_WIDE_COLOR_GAMUT_YES}.</p>
     *
     * <p>The {@link #COLOR_MODE_HDR_MASK} defines the dynamic range of the screen. They may be
     * one of {@link #COLOR_MODE_HDR_NO} or {@link #COLOR_MODE_HDR_YES}.</p>
     *
     * <p>See <a href="{@docRoot}guide/practices/screens_support.html">Supporting
     * Multiple Screens</a> for more information.</p>
     */
    public int colorMode;

    /**
     * Bit mask of overall layout of the screen.  Currently there are four
     * fields:
     * <p>The {@link #SCREENLAYOUT_SIZE_MASK} bits define the overall size
     * of the screen.  They may be one of
     * {@link #SCREENLAYOUT_SIZE_SMALL}, {@link #SCREENLAYOUT_SIZE_NORMAL},
     * {@link #SCREENLAYOUT_SIZE_LARGE}, or {@link #SCREENLAYOUT_SIZE_XLARGE}.</p>
     *
     * <p>The {@link #SCREENLAYOUT_LONG_MASK} defines whether the screen
     * is wider/taller than normal.  They may be one of
     * {@link #SCREENLAYOUT_LONG_NO} or {@link #SCREENLAYOUT_LONG_YES}.</p>
     *
     * <p>The {@link #SCREENLAYOUT_LAYOUTDIR_MASK} defines whether the screen layout
     * is either LTR or RTL.  They may be one of
     * {@link #SCREENLAYOUT_LAYOUTDIR_LTR} or {@link #SCREENLAYOUT_LAYOUTDIR_RTL}.</p>
     *
     * <p>The {@link #SCREENLAYOUT_ROUND_MASK} defines whether the screen has a rounded
     * shape. They may be one of {@link #SCREENLAYOUT_ROUND_NO} or {@link #SCREENLAYOUT_ROUND_YES}.
     * </p>
     *
     * <p>See <a href="{@docRoot}guide/practices/screens_support.html">Supporting
     * Multiple Screens</a> for more information.</p>
     */
    public int screenLayout;

    /**
     * Adjustment in text font weight. Used to reflect the current user preference for increasing
     * font weight.
     *
     * <p> If the text font weight is less than the minimum of 1, 1 will be used. If the font weight
     * exceeds the maximum of 1000, 1000 will be used.
     *
     * @see android.graphics.Typeface#create(Typeface, int, boolean)
     * @see android.graphics.fonts.FontStyle#FONT_WEIGHT_MIN
     * @see android.graphics.fonts.FontStyle#FONT_WEIGHT_MAX
     */
    public int fontWeightAdjustment;

    /**
     * Configuration relating to the windowing state of the object associated with this
     * Configuration. Contents of this field are not intended to affect resources, but need to be
     * communicated and propagated at the same time as the rest of Configuration.
     * @hide
     */
    @TestApi
    public final WindowConfiguration windowConfiguration = new WindowConfiguration();

    /**
     * The kind of touch screen attached to the device.
     * One of: {@link #TOUCHSCREEN_NOTOUCH}, {@link #TOUCHSCREEN_FINGER}.
     */
    public int touchscreen;

    /**
     * The kind of keyboard attached to the device.
     * One of: {@link #KEYBOARD_NOKEYS}, {@link #KEYBOARD_QWERTY},
     * {@link #KEYBOARD_12KEY}.
     */
    public int keyboard;

    /**
     * A flag indicating whether any keyboard is available.  Unlike
     * {@link #hardKeyboardHidden}, this also takes into account a soft
     * keyboard, so if the hard keyboard is hidden but there is soft
     * keyboard available, it will be set to NO.  Value is one of:
     * {@link #KEYBOARDHIDDEN_NO}, {@link #KEYBOARDHIDDEN_YES}.
     */
    public int keyboardHidden;

    /**
     * The kind of navigation method available on the device.
     * One of: {@link #NAVIGATION_NONAV}, {@link #NAVIGATION_DPAD},
     * {@link #NAVIGATION_TRACKBALL}, {@link #NAVIGATION_WHEEL}.
     */
    public int navigation;

    /**
     * A flag indicating whether any 5-way or DPAD navigation available.
     * This will be set on a device with a mechanism to hide the navigation
     * controls from the user, when that mechanism is closed.  One of:
     * {@link #NAVIGATIONHIDDEN_NO}, {@link #NAVIGATIONHIDDEN_YES}.
     */
    public int navigationHidden;

    /**
     * Overall orientation of the screen.  May be one of
     * {@link #ORIENTATION_LANDSCAPE}, {@link #ORIENTATION_PORTRAIT}.
     */
    @Orientation
    public int orientation;

    /**
     * Bit mask of the ui mode.  Currently there are two fields:
     * <p>The {@link #UI_MODE_TYPE_MASK} bits define the overall ui mode of the
     * device. They may be one of {@link #UI_MODE_TYPE_UNDEFINED},
     * {@link #UI_MODE_TYPE_NORMAL}, {@link #UI_MODE_TYPE_DESK},
     * {@link #UI_MODE_TYPE_CAR}, {@link #UI_MODE_TYPE_TELEVISION},
     * {@link #UI_MODE_TYPE_APPLIANCE}, {@link #UI_MODE_TYPE_WATCH},
     * or {@link #UI_MODE_TYPE_VR_HEADSET}.
     *
     * <p>The {@link #UI_MODE_NIGHT_MASK} defines whether the screen
     * is in a special mode. They may be one of {@link #UI_MODE_NIGHT_UNDEFINED},
     * {@link #UI_MODE_NIGHT_NO} or {@link #UI_MODE_NIGHT_YES}.
     */
    public int uiMode;

    /**
     * The width of the available screen space in dp units.
     *
     * <aside class="note"><b>Note:</b> If the app targets
     * {@link android.os.Build.VERSION_CODES#VANILLA_ICE_CREAM}
     * or after, the width measurement reflects the window size without excluding insets.
     * Otherwise, the measurement excludes window insets even when the app is displayed edge to edge
     * using {@link android.view.Window#setDecorFitsSystemWindows(boolean)
     * Window#setDecorFitsSystemWindows(boolean)}.</aside>
     *
     * Use {@link android.view.WindowMetrics#getBounds()} to always obtain the horizontal
     * display area available to an app or embedded activity including the area
     * occupied by window insets. A version of the API is also available for use on older platforms
     * through {@link androidx.window.layout.WindowMetrics}.
     *
     * <p>Corresponds to the
     * <a href="{@docRoot}guide/topics/resources/providing-resources.html#AvailableWidthHeightQualifier">
     * available width</a> resource qualifier. Defaults to
     * {@link #SCREEN_WIDTH_DP_UNDEFINED} if no width is specified.
     *
     * <p>In multi-window mode, equals the width of the available display area
     * of the app window, not the available display area of the device screen
     * (for example, when apps are displayed side by side in split-screen mode
     * in landscape orientation).
     *
     * <p>For embedded activities, equals the width of the individual
     * activities, not the width of the app window or the device screen.
     *
     * <p>In multiple-screen scenarios, the width measurement can span screens.
     * For example, if the app is spanning both screens of a dual-screen device
     * (with the screens side by side), {@code screenWidthDp} represents the
     * width of both screens excluding the area occupied by window insets. When
     * the app is restricted to a single screen in a multiple-screen
     * environment, {@code screenWidthDp} is the width of the screen on which
     * the app is displayed excluding window insets.
     *
     * <p>If the app targets {@link android.os.Build.VERSION_CODES#VANILLA_ICE_CREAM} or after,
     * it is the same as {@link android.view.WindowMetrics}, but is expressed rounded to the nearest
     * dp rather than px.
     *
     * <p>Otherwise, differs from {@link android.view.WindowMetrics} by not including
     * window insets in the width measurement and by expressing the measurement
     * in dp rather than px. Use {@code screenWidthDp} to obtain the width of
     * the display area available to an app or embedded activity excluding the
     * area occupied by window insets.
     */
    public int screenWidthDp;

    /**
     * The height of the available screen space in dp units.
     *
     * <aside class="note"><b>Note:</b> If the app targets
     * {@link android.os.Build.VERSION_CODES#VANILLA_ICE_CREAM}
     * or after, the height measurement reflects the window size without excluding insets.
     * Otherwise, the measurement excludes window insets even when the app is displayed edge to edge
     * using {@link android.view.Window#setDecorFitsSystemWindows(boolean)
     * Window#setDecorFitsSystemWindows(boolean)}.</aside>
     *
     * Use {@link android.view.WindowMetrics#getBounds()} to always obtain the vertical
     * display area available to an app or embedded activity including the area
     * occupied by window insets. A version of the API is also available for use on older platforms
     * through {@link androidx.window.layout.WindowMetrics}.
     *
     * <p>Corresponds to the
     * <a href="{@docRoot}guide/topics/resources/providing-resources.html#AvailableWidthHeightQualifier">
     * available height</a> resource qualifier. Defaults to
     * {@link #SCREEN_HEIGHT_DP_UNDEFINED} if no height is specified.
     *
     * <p>In multi-window mode, equals the height of the available display area
     * of the app window, not the available display area of the device screen
     * (for example, when apps are displayed one above another in split-screen
     * mode in portrait orientation).
     *
     * <p>For embedded activities, equals the height of the individual
     * activities, not the height of the app window or the device screen.
     *
     * <p>In multiple-screen scenarios, the height measurement can span screens.
     * For example, if the app is spanning both screens of a dual-screen device
     * rotated 90 degrees (one screen above the other), {@code screenHeightDp}
     * represents the height of both screens excluding the area occupied by
     * window insets. When the app is restricted to a single screen in a
     * multiple-screen environment, {@code screenHeightDp} is the height of the
     * screen on which the app is displayed excluding window insets.
     *
     * <p>If the app targets {@link android.os.Build.VERSION_CODES#VANILLA_ICE_CREAM} or after,
     * it is the same as {@link android.view.WindowMetrics}, but is expressed rounded to the nearest
     * dp rather than px.
     *
     * <p>Otherwise, differs from {@link android.view.WindowMetrics} by not including
     * window insets in the height measurement and by expressing the measurement
     * in dp rather than px. Use {@code screenHeightDp} to obtain the height of
     * the display area available to an app or embedded activity excluding the
     * area occupied by window insets.
     */
    public int screenHeightDp;

    /**
     * The target screen density being rendered to,
     * corresponding to
     * <a href="{@docRoot}guide/topics/resources/providing-resources.html#DensityQualifier">density</a>
     * resource qualifier.  Set to
     * {@link #DENSITY_DPI_UNDEFINED} if no density is specified.
     */
    public int densityDpi;
}
```

## 配置表

| 配置项 | 含义 |
| --- | --- |
| fontScale | 字体缩放因子 |
| mcc | IMSI 移动国家代码 |
| mnc | IMSI 移动网络代码 |
| mLocaleList | 当前用户的地区配置偏好 |
| mGrammaticalGender | 当前用户对语法性别的偏好。 |
| colorMode | 屏幕色彩相关配置 |
| screenLayout | 屏幕布局相关配置 |
| fontWeightAdjustment | 字体粗细的调整 |
| windowConfiguration | 窗口相关配置 |
| touchscreen | 触摸屏类型 |
| keyboard | 键盘类型 |
| keyboardHidden | （软/硬）键盘是否可用 |
| navigation | 导航类型 |
| navigationHidden | 导航是否可用 |
| orientation | 屏幕的方向 |
| uiMode | UI模式 |
| screenWidthDp | 可用屏幕宽度 |
| screenHeightDp | 可用屏幕高度 |
| densityDpi | 屏幕密度 |

## Configuration的类型

Configuration不仅在APP端存在影响着应用的资源和行为。在系统端也同样存在Configuration，APP端的Configuration其实也是从系统段传递过来的。

### Global Configuration

Android 系统层RootWindowContainer有个全局配置存放在mFullConfiguration中，它是所有Configuration的根配置

### ConfigurationContainer

**Android 的配置是按树状层级（Root -> Display -> Task -> Activity）向下传递并合并的。** 每个层级都可以“覆盖”父层级的某些属性。

#### ConfigurationContainer中的各个Configuration详解

我们可以把这几个变量看作一个**流水线加工过程**：

##### ① `mRequestedOverrideConfiguration` (请求的覆盖配置)

- **定义**：这是当前节点**主动请求**的变更。
- **场景**：比如一个 App 在 Manifest 里声明了 `screenOrientation="landscape"`，或者系统进入了分屏模式，给 Task 分配了一个特定的 Bounds。
- **特点**：它通常是不完整的（只设置了特定位，如 orientation），未设置的部分保持默认。

##### ② `mResolvedOverrideConfiguration` (解析后的覆盖配置)

- **定义**：这是 `mRequestedOverrideConfiguration` 经过**策略约束**后的结果。
- **逻辑**：系统会调用 `resolveOverrideConfiguration()`。它会考虑父容器的限制。例如，虽然你请求全屏，但父容器是分屏窗口，那么最终“解析”出来的覆盖配置会被修正为分屏的大小。
- **关键点**：它是**当前层级真正生效的 Overrides**。

##### ③ `mHasOverrideConfiguration` (标识位)

- **作用**：简单的布尔值，用来快速判断当前节点是否有自定义配置。如果为 `false`，下发配置时直接继承父节点，跳过复杂的合并计算，优化性能。

##### ④ `mFullConfiguration` (全量最终配置)

- **定义**：`Parent.mFullConfiguration`**+**`this.mResolvedOverrideConfiguration`。
- **角色**：这是该节点及其子节点看到的“最终真理”。
- **应用**：当你调用 `context.getResources().getConfiguration()` 时，拿到的基本就是这个玩意。它包含了从最顶层 Global Config 一路合并下来的所有结果。

##### ⑤ `mMergedOverrideConfiguration` (合并的覆盖配置链)

- **定义**：`Parent.mMergedOverrideConfiguration`**+**`this.mResolvedOverrideConfiguration`。
- **区别**：它**不包含**全局（Global）的基本配置。
- **用途**：它只记录从顶级容器向下所有“差异化”的部分。系统用它来快速计算当前 Activity 相对于全局环境到底发生了哪些“非标”改变。

#### 它们之间的数学逻辑（伪代码表示）

在 `ConfigurationContainer.java` 的底层逻辑中，它们的计算关系可以简化为：

![image](/blog/images/posts/android-configuration/001-3df05345.svg)

![image](/blog/images/posts/android-configuration/002-63d39c36.svg)

![image](/blog/images/posts/android-configuration/003-43371cad.svg)

*(注：*![image](/blog/images/posts/android-configuration/004-40acdcad.svg)*表示 Configuration 的合并操作，即*`Configuration.updateFrom()`*)样*

#### 为什么设计得这么复杂？

这种设计解决了几个核心痛点：

1. **多窗口模式 (Multi-Window)**： 
全局配置（Global）可能是竖屏，但由于 `Task` 有自己的 `mRequestedOverrideConfiguration`（定义了分屏的 Bounds），该 Task 下的所有 Activity 拿到的 `mFullConfiguration` 就会自动变成符合分屏区域的配置，而不需要修改全局配置。
2. **性能优化**： 
通过 `mMergedOverrideConfiguration`，系统可以快速通过 `diff()` 计算出哪些配置项是由于窗口层级变动引起的，从而精确触发 `onConfigurationChanged`。
3. **热插拔显示器 (Secondary Displays)**： 
当应用移动到副屏时，只需改变 `DisplayContent` 这一层的 `mRequestedOverrideConfiguration`，其下的所有子节点（Task/Activity）的 `mFullConfiguration` 会自动通过层级传递完成更新。

### App Configuration

## Configuration的更新

```java
**
 * System service for managing activities and their containers (task, displays,... ).
 *
 * {@hide}
 */
public class ActivityTaskManagerService extends IActivityTaskManager.Stub {

boolean updateConfigurationLocked(Configuration values, ActivityRecord starting,
            boolean initLocale) {
        return updateConfigurationLocked(values, starting, initLocale, false /* deferResume */);
    }

    boolean updateConfigurationLocked(Configuration values, ActivityRecord starting,
            boolean initLocale, boolean deferResume) {
        // pass UserHandle.USER_NULL as userId because we don't persist configuration for any user
        return updateConfigurationLocked(values, starting, initLocale, false /* persistent */,
                UserHandle.USER_NULL, deferResume);
    }

    public void updatePersistentConfiguration(Configuration values, @UserIdInt int userId) {
        final long origId = Binder.clearCallingIdentity();
        try {
            synchronized (mGlobalLock) {
                // Window configuration is unrelated to persistent configuration (e.g. font scale,
                // locale). Unset it to avoid affecting the current display configuration.
                values.windowConfiguration.setToDefaults();
                updateConfigurationLocked(values, null, false, true, userId,
                        false /* deferResume */);
            }
        } finally {
            Binder.restoreCallingIdentity(origId);
        }
    }

    /**
     * Do either or both things: (1) change the current configuration, and (2)
     * make sure the given activity is running with the (now) current
     * configuration.  Returns true if the activity has been left running, or
     * false if <var>starting</var> is being destroyed to match the new
     * configuration.
     *
     * @param userId is only used when persistent parameter is set to true to persist configuration
     *               for that particular user
     */
    boolean updateConfigurationLocked(Configuration values, ActivityRecord starting,
            boolean initLocale, boolean persistent, int userId, boolean deferResume) {
        int changes = 0;
        boolean kept = true;

        deferWindowLayout();
        try {
            if (values != null) {
                changes = updateGlobalConfigurationLocked(values, initLocale, persistent, userId);
                mTmpUpdateConfigurationResult.changes = changes;
                mTmpUpdateConfigurationResult.mIsUpdating = true;
            }

            if (!deferResume) {
                kept = ensureConfigAndVisibilityAfterUpdate(starting, changes);
            }
        } finally {
            mTmpUpdateConfigurationResult.mIsUpdating = false;
            continueWindowLayout();
        }
        mTmpUpdateConfigurationResult.activityRelaunched = !kept;
        return kept;
    }

    /**
     * Updates default (global) configuration and notifies listeners about changes.
     *
     * @param values The new configuration. It must always be a new instance from the caller, and
     *               it won't be modified after calling this method.
     */
    int updateGlobalConfigurationLocked(@NonNull Configuration values, boolean initLocale,
            boolean persistent, int userId) {

        mTempConfig.setTo(getGlobalConfiguration());
        final int changes = mTempConfig.updateFrom(values);
        if (changes == 0) {
            return 0;
        }

        Trace.traceBegin(TRACE_TAG_WINDOW_MANAGER, "updateGlobalConfiguration");
        ProtoLog.i(WM_DEBUG_CONFIGURATION, "Updating global configuration "
                + "to: %s", values);
        writeConfigurationChanged(changes);

        // Note: certain tests currently run as platform_app which is not allowed
        // to set debug system properties. To ensure that system properties are set
        // only when allowed, we check the current UID.
        if (Process.myUid() == Process.SYSTEM_UID) {
            if (values.mcc != 0) {
                SystemProperties.set("debug.tracing.mcc", Integer.toString(values.mcc));
            }
            if (values.mnc != 0) {
                SystemProperties.set("debug.tracing.mnc", Integer.toString(values.mnc));
            }
        }

        if (!initLocale && !values.getLocales().isEmpty() && values.userSetLocale) {
            final LocaleList locales = values.getLocales();
            int bestLocaleIndex = 0;
            if (locales.size() > 1) {
                if (mSupportedSystemLocales == null) {
                    mSupportedSystemLocales = Resources.getSystem().getAssets().getLocales();
                }
                bestLocaleIndex = Math.max(0, locales.getFirstMatchIndex(mSupportedSystemLocales));
            }
            SystemProperties.set("persist.sys.locale",
                    locales.get(bestLocaleIndex).toLanguageTag());
            LocaleList.setDefault(locales, bestLocaleIndex);
        }

        mTempConfig.seq = increaseConfigurationSeqLocked();

        Slog.i(TAG, "Config changes=" + Integer.toHexString(changes) + " " + mTempConfig);
        // TODO(multi-display): Update UsageEvents#Event to include displayId.
        mUsageStatsInternal.reportConfigurationChange(mTempConfig, mAmInternal.getCurrentUserId());

        // TODO: If our config changes, should we auto dismiss any currently showing dialogs?
        updateShouldShowDialogsLocked(mTempConfig);

        AttributeCache ac = AttributeCache.instance();
        if (ac != null) {
            ac.updateConfiguration(mTempConfig);
        }

        // Make sure all resources in our process are updated right now, so that anyone who is going
        // to retrieve resource values after we return will be sure to get the new ones. This is
        // especially important during boot, where the first config change needs to guarantee all
        // resources have that config before following boot code is executed.
        mSystemThread.applyConfigurationToResources(mTempConfig);

        SparseArray<WindowProcessController> pidMap = mProcessMap.getPidMap();
        for (int i = pidMap.size() - 1; i >= 0; i--) {
            final int pid = pidMap.keyAt(i);
            final WindowProcessController app = pidMap.get(pid);
            ProtoLog.v(WM_DEBUG_CONFIGURATION, "Update process config of %s to new "
                    + "config %s", app.mName, mTempConfig);
            app.onConfigurationChanged(mTempConfig);
        }

        final Configuration configurationForSettings =
                persistent && Settings.System.hasInterestingConfigurationChanges(changes)
                        ? new Configuration(mTempConfig) : null;
        mH.post(() -> {
            FrameworkStatsLog.write(FrameworkStatsLog.RESOURCE_CONFIGURATION_CHANGED,
                    values.colorMode, values.densityDpi, values.fontScale,
                    values.hardKeyboardHidden, values.keyboard, values.keyboardHidden,
                    values.mcc, values.mnc, values.navigation, values.navigationHidden,
                    values.orientation, values.screenHeightDp, values.screenLayout,
                    values.screenWidthDp, values.smallestScreenWidthDp, values.touchscreen,
                    values.uiMode);
            if ((changes & ActivityInfo.CONFIG_ORIENTATION) != 0) {
                FrameworkStatsLog.write(FrameworkStatsLog.DEVICE_ORIENTATION_CHANGED,
                        values.orientation);
            }
            if (configurationForSettings != null) {
                Settings.System.putConfigurationForUser(mContext.getContentResolver(),
                        configurationForSettings, userId);
            }
            mAmInternal.broadcastGlobalConfigurationChanged(changes, initLocale);
        });

        Trace.traceBegin(TRACE_TAG_WINDOW_MANAGER, "RootConfigChange");
        // Update stored global config and notify everyone about the change.
        mRootWindowContainer.onConfigurationChanged(mTempConfig);
        Trace.traceEnd(TRACE_TAG_WINDOW_MANAGER);

        Trace.traceEnd(TRACE_TAG_WINDOW_MANAGER);
        return changes;
    }
}
```
