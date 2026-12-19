package com.studyshield.app

import android.app.AppOpsManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.util.Base64
import android.Manifest
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private val channelName = "com.studyshield.app/blocker"
    private val permissionChannelName = "com.studyshield.app/permissions"
    private var channel: MethodChannel? = null
    private var permissionChannel: MethodChannel? = null
    private var notificationRequestPending: MethodChannel.Result? = null
    private var pendingRoute: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        permissionChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, permissionChannelName)
        permissionChannel!!.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "checkPermission" -> result.success(checkPermission(call.argument<String>("type") ?: ""))
                    "openPermission" -> { openPermission(call.argument<String>("type") ?: "", result); }
                    "setOemAutostartEnabled" -> {
                        Store.p(this).edit().putBoolean("oemAutostartEnabled", call.argument<Boolean>("enabled") == true).apply()
                        result.success(true)
                    }
                    "isSideloaded" -> result.success(isSideloaded())
                    else -> result.notImplemented()
                }
            } catch (e: Exception) { result.error("PERMISSION_ERROR", e.message, null) }
        }
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel!!.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "getInstalledApps" -> loadApps(result)
                    "startBlocking" -> {
                        val end = (call.argument<Number>("endTime") ?: 0).toLong()
                        val strict = call.argument<Boolean>("strict") ?: false
                        Store.p(this).edit().putBoolean("active", true).putLong("endTime", end).putBoolean("strict", strict).apply()
                        val i = Intent(this, StudyShieldForegroundService::class.java)
                        if (Build.VERSION.SDK_INT >= 26) startForegroundService(i) else startService(i)
                        result.success(true)
                    }
                    "stopBlocking" -> {
                        val force = call.argument<Boolean>("force") ?: false
                        if (!force && Store.strict(this) && Store.focusOn(this)) {
                            result.success(false)
                        } else {
                            Store.clearSession(this)
                            stopService(Intent(this, StudyShieldForegroundService::class.java))
                            result.success(true)
                        }
                    }
                    "isBlockingActive" -> result.success(Store.focusOn(this))
                    "getForegroundApp" -> result.success(Store.foregroundApp(this))
                    "keepScreenOn" -> {
                        if (call.argument<Boolean>("on") == true) {
                            window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(null)
                    }
                    "setStrictLock" -> {
                        Store.p(this).edit().putBoolean("strict", call.argument<Boolean>("on") ?: false).apply()
                        result.success(true)
                    }
                    "isStrictLockOn" -> result.success(Store.focusOn(this) && Store.strict(this))
                    "checkPermission" -> result.success(check(call.argument<String>("type") ?: ""))
                    "openPermission" -> { openPermission(call.argument<String>("type") ?: ""); result.success(true) }
                    "showGuide" -> {
                        if (!Settings.canDrawOverlays(this)) {
                            result.success(false)
                        } else {
                            val gi = Intent(this, GuideOverlayService::class.java)
                                .putExtra("video", call.argument<String>("video") ?: "")
                                .putExtra("title", call.argument<String>("title") ?: "Guide")
                                .putStringArrayListExtra("steps", ArrayList(call.argument<List<String>>("steps") ?: emptyList()))
                            startService(gi)
                            result.success(true)
                        }
                    }
                    "hideGuide" -> { stopService(Intent(this, GuideOverlayService::class.java)); result.success(true) }
                    "isSideloaded" -> result.success(isSideloaded())
                    "getUsageToday" -> {
                        val out = HashMap<String, Long>()
                        call.argument<Map<String, Any?>>("packages")?.keys?.forEach { pkg -> out[pkg] = Store.usageTodayMs(this, pkg) }
                        result.success(out)
                    }
                    "saveConfig" -> { saveConfig(call); result.success(true) }
                    "saveSchedules" -> {
                        Store.p(this).edit().putString("schedules", call.argument<String>("json") ?: "[]").apply()
                        result.success(true)
                    }
                    "shareInstagramStory" -> {
                        val file = java.io.File(call.argument<String>("path") ?: "")
                        val appId = call.argument<String>("appId") ?: ""
                        val intent = Intent("com.instagram.share.ADD_TO_STORY")
                        if (appId.isEmpty() || !file.exists()) {
                            result.success(false)
                        } else {
                            val uri = androidx.core.content.FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
                            intent.putExtra("source_application", appId)
                            intent.type = "image/*"
                            intent.putExtra("interactive_asset_uri", uri)
                            intent.putExtra("top_background_color", "#0B3D12")
                            intent.putExtra("bottom_background_color", "#010A04")
                            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            grantUriPermission("com.instagram.android", uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            if (intent.resolveActivity(packageManager) != null) { startActivity(intent); result.success(true) } else result.success(false)
                        }
                    }
                    "peekBlockedLog" -> result.success(Store.peekBlocked(this, (call.argument<Number>("limit") ?: 100).toInt()))
                    "ackBlockedLog" -> result.success(Store.ackBlocked(this, call.argument<List<String>>("ids") ?: emptyList()))
                    "updateWidget" -> {
                        StudyLockWidget.save(this, (call.argument<Number>("today") ?: 0).toLong(), (call.argument<Number>("goal") ?: 7200).toLong())
                        result.success(true)
                    }
                    "addWidget" -> {
                        val wm = android.appwidget.AppWidgetManager.getInstance(this)
                        val ok = Build.VERSION.SDK_INT >= 26 && wm.isRequestPinAppWidgetSupported &&
                            wm.requestPinAppWidget(ComponentName(this, StudyLockWidget::class.java), null, null)
                        result.success(ok)
                    }
                    // Stable id of this phone + this app signing key. It survives uninstall / reinstall, so a guest account is found again.
                    // Opens upi:// , intent:// or any app link outside the WebView (the payment page uses it to open GPay / PhonePe / Paytm).
                    "openExternal" -> {
                        val url = call.argument<String>("url") ?: ""
                        val ok = try {
                            val i = if (url.startsWith("intent:")) Intent.parseUri(url, Intent.URI_INTENT_SCHEME) else Intent(Intent.ACTION_VIEW, Uri.parse(url))
                            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            i.addCategory(Intent.CATEGORY_BROWSABLE)
                            i.component = null
                            i.selector = null
                            startActivity(i)
                            true
                        } catch (_: Exception) { false }
                        result.success(ok)
                    }
                    "getDeviceId" -> result.success(Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID) ?: "")
                    "getLaunchRoute" -> { result.success(pendingRoute); pendingRoute = null }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("NATIVE_ERROR", e.message, null)
            }
        }
        handleIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        stopService(Intent(this, GuideOverlayService::class.java))
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(i: Intent?) {
        val r = i?.getStringExtra("route") ?: return
        pendingRoute = r
        channel?.invokeMethod("openRoute", r)
    }

    private fun saveConfig(call: io.flutter.plugin.common.MethodCall) {
        val e = Store.p(this).edit()
        e.putStringSet("blocked", (call.argument<List<String>>("blocked") ?: emptyList()).toSet())
        e.putStringSet("notifApps", (call.argument<List<String>>("notifApps") ?: emptyList()).toSet())
        e.putStringSet("websites", (call.argument<List<String>>("websites") ?: emptyList()).toSet())
        e.putBoolean("notificationBlock", call.argument<Boolean>("notificationBlock") ?: false)
        e.putBoolean("reelsBlock", call.argument<Boolean>("reelsBlock") ?: false)
        e.putBoolean("websiteBlock", call.argument<Boolean>("websiteBlock") ?: false)
        e.putBoolean("strictWebsite", call.argument<Boolean>("strictWebsite") ?: false)
        val reels = call.argument<Map<String, Any?>>("reels") ?: emptyMap()
        for (k in listOf("instagram", "youtube", "snapchat", "facebook")) e.putBoolean("reels_$k", reels[k] == true)
        val limits = call.argument<Map<String, Any?>>("limits") ?: emptyMap()
        val jo = JSONObject()
        limits.forEach { (k, v) -> jo.put(k, (v as? Number)?.toInt() ?: 0) }
        e.putString("limits", jo.toString())
        e.apply()
    }

    private fun check(type: String): Boolean = when (type) {
        "notifications" -> Build.VERSION.SDK_INT < 33 ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == android.content.pm.PackageManager.PERMISSION_GRANTED
        "oemAutostart" -> Store.p(this).getBoolean("oemAutostartEnabled", false)
        "usage" -> {
            val ops = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            val mode = if (Build.VERSION.SDK_INT >= 29) ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, android.os.Process.myUid(), packageName)
            else @Suppress("DEPRECATION") ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, android.os.Process.myUid(), packageName)
            mode == AppOpsManager.MODE_ALLOWED
        }
        "overlay" -> Settings.canDrawOverlays(this)
        "accessibility" -> {
            val s = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: ""
            val cn = ComponentName(this, StudyShieldAccessibilityService::class.java)
            s.contains(cn.flattenToString(), true) || s.contains(cn.flattenToShortString(), true)
        }
        "notificationListener" -> (Settings.Secure.getString(contentResolver, "enabled_notification_listeners") ?: "").contains(packageName)
        "battery" -> (getSystemService(Context.POWER_SERVICE) as PowerManager).isIgnoringBatteryOptimizations(packageName)
        else -> false
    }

    private fun openPermission(type: String) {
        val i = when (type) {
            "usage" -> Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
            "overlay" -> Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))
            "accessibility" -> Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
            "notificationListener" -> Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
            "battery" -> Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
            else -> return
        }
        startActivity(i)
    }

    /** True when Android lets this app use restricted settings (Accessibility, notification access). Android 12 and older: always true. */
    private fun restrictedAllowed(): Boolean {
        if (Build.VERSION.SDK_INT < 33) return true
        return try {
            val ops = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            val mode = ops.unsafeCheckOpNoThrow("android:access_restricted_settings", android.os.Process.myUid(), packageName)
            mode == AppOpsManager.MODE_ALLOWED
        } catch (_: Exception) { true }
    }

    private fun checkPermission(type: String): Boolean = when (type) {
        "restricted" -> restrictedAllowed()
        "notifications" -> Build.VERSION.SDK_INT < 33 ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == android.content.pm.PackageManager.PERMISSION_GRANTED
        "usage" -> {
            val ops = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            val mode = if (Build.VERSION.SDK_INT >= 29) ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, android.os.Process.myUid(), packageName)
            else @Suppress("DEPRECATION") ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, android.os.Process.myUid(), packageName)
            mode == AppOpsManager.MODE_ALLOWED
        }
        "overlay" -> Settings.canDrawOverlays(this)
        "accessibility" -> check(type)
        "notificationListener" -> check(type)
        "battery" -> check(type)
        "oemAutostart" -> Store.p(this).getBoolean("oemAutostartEnabled", false)
        "appInfo" -> true
        else -> false
    }

    private fun openPermission(type: String, result: MethodChannel.Result) {
        try {
            if (type == "notifications" && Build.VERSION.SDK_INT >= 33 &&
                ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
                notificationRequestPending = result
                ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.POST_NOTIFICATIONS), 10421)
                return
            }
            val intent = when (type) {
                "usage" -> Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply { data = Uri.parse("package:$packageName") }
                "overlay" -> Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))
                "accessibility" -> Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                "notificationListener" -> Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                "battery" -> Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
                "appInfo" -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                "oemAutostart" -> oemAutoStartIntent()
                else -> null
            }
            if (intent != null) {
                try { startActivity(intent) } catch (_: Exception) {
                    if (type == "usage") startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                    else if (type == "battery") startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                    else startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                }
            }
            result.success(true)
        } catch (_: Exception) { result.success(false) }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 10421) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == android.content.pm.PackageManager.PERMISSION_GRANTED
            notificationRequestPending?.success(granted)
            notificationRequestPending = null
        }
    }

    private fun isSideloaded(): Boolean {
        return try {
            val installing = if (Build.VERSION.SDK_INT >= 30) packageManager.getInstallSourceInfo(packageName).installingPackageName else
                @Suppress("DEPRECATION") packageManager.getInstallerPackageName(packageName)
            installing.isNullOrBlank()
        } catch (_: Exception) { true }
    }

    private fun oemAutoStartIntent(): Intent {
        val brand = (Build.MANUFACTURER + " " + Build.BRAND).lowercase()
        val candidates = when {
            brand.contains("xiaomi") || brand.contains("redmi") || brand.contains("poco") -> listOf(
                "com.miui.securitycenter/com.miui.permcenter.autostart.AutoStartManagementActivity",
                "com.miui.securitycenter/com.miui.securityscan.MainActivity"
            )
            brand.contains("oppo") || brand.contains("realme") -> listOf(
                "com.coloros.phonemanager/com.coloros.phonemanager.StartupAppGuideActivity",
                "com.coloros.safecenter/com.coloros.safecenter.permission.startup.StartupAppListActivity"
            )
            brand.contains("vivo") || brand.contains("iqoo") -> listOf(
                "com.iqoo.secure/com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity",
                "com.vivo.permissionmanager/com.vivo.permissionmanager.activity.BgStartUpManagerActivity"
            )
            brand.contains("oneplus") -> listOf(
                "com.oneplus.security/com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity",
                "com.oneplus.security/com.oneplus.security.autoboot.AutoBootAppActivity"
            )
            brand.contains("samsung") -> listOf(
                "com.samsung.android.lool/com.samsung.android.sm.ui.battery.BatteryActivity",
                "com.samsung.android.sm_cn/com.samsung.android.sm.ui.battery.BatteryActivity"
            )
            brand.contains("huawei") || brand.contains("honor") -> listOf(
                "com.huawei.systemmanager/com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
                "com.huawei.systemmanager/com.huawei.systemmanager.optimize.process.ProtectActivity"
            )
            else -> emptyList()
        }
        for (candidate in candidates) {
            val parts = candidate.split("/")
            val intent = Intent().setComponent(ComponentName(parts[0], parts[1])).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (intent.resolveActivity(packageManager) != null) return intent
        }
        return Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }

    private fun loadApps(result: MethodChannel.Result) {
        Thread {
            val out = ArrayList<Map<String, String>>()
            try {
                val pm = packageManager
                val q = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                val seen = HashSet<String>()
                for (ri in pm.queryIntentActivities(q, 0)) {
                    val pkg = ri.activityInfo.packageName
                    if (pkg == packageName || !seen.add(pkg)) continue
                    val label = ri.loadLabel(pm).toString()
                    var icon = ""
                    try {
                        val d = ri.loadIcon(pm)
                        val bmp = Bitmap.createBitmap(64, 64, Bitmap.Config.ARGB_8888)
                        val c = Canvas(bmp)
                        d.setBounds(0, 0, 64, 64)
                        d.draw(c)
                        val bo = ByteArrayOutputStream()
                        bmp.compress(Bitmap.CompressFormat.PNG, 90, bo)
                        icon = Base64.encodeToString(bo.toByteArray(), Base64.NO_WRAP)
                    } catch (_: Exception) {}
                    out.add(mapOf("packageName" to pkg, "name" to label, "icon" to icon))
                }
                out.sortBy { it["name"]?.lowercase() }
            } catch (_: Exception) {}
            Handler(Looper.getMainLooper()).post { result.success(out) }
        }.start()
    }
}
