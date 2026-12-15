package com.studyshield.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.accessibilityservice.AccessibilityServiceInfo
import android.view.accessibility.AccessibilityManager
import android.net.Uri
import android.provider.Settings
import androidx.work.CoroutineWorker
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkerParameters
import androidx.work.WorkManager

class StudyShieldForegroundService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val loop = object : Runnable {
        override fun run() {
            if (!Store.focusOn(this@StudyShieldForegroundService)) {
                (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).cancel(22)
                stopForeground(true); stopSelf(); return
            }
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).notify(1, build())
            pollFallback()
            checkAccessibility()
            handler.postDelayed(this, 600)
        }
    }

    override fun onBind(i: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (Build.VERSION.SDK_INT >= 26) {
            val ch = NotificationChannel("studyshield_focus", "Focus Timer", NotificationManager.IMPORTANCE_LOW)
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(ch)
        }
        if (Build.VERSION.SDK_INT >= 29) startForeground(1, build(), ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        else startForeground(1, build())
        handler.removeCallbacks(loop)
        handler.post(loop)
        return START_STICKY
    }

    private fun pollFallback() {
        if (!Settings.canDrawOverlays(this)) return
        val pkg = Store.foregroundApp(this)
        if (pkg.isEmpty() || pkg == packageName) return
        val blocked = Store.set(this, "blocked")
        val scheduled = Store.scheduledBlocked(this)
        if ((pkg in blocked || pkg in scheduled) && Store.focusOn(this)) {
            val label = try { packageManager.getApplicationLabel(packageManager.getApplicationInfo(pkg, 0)).toString() } catch (_: Exception) { pkg }
            Store.logBlocked(this, pkg, label, "Fallback UsageStats enforcement")
            val overlay = Intent(this, BlockOverlayActivity::class.java).apply {
                putExtra("appName", label)
                putExtra("pkg", pkg)
                putExtra("reason", "Blocked during focus")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            try { startActivity(overlay) } catch (_: Exception) {}
        }
    }

    private fun checkAccessibility() {
        val secure = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: ""
        val cn = android.content.ComponentName(this, StudyShieldAccessibilityService::class.java)
        val enabled = secure.contains(cn.flattenToString(), true) || secure.contains(cn.flattenToShortString(), true)
        if (enabled || !Store.focusOn(this)) {
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).cancel(22)
            return
        }
        if (!enabled) {
            val channel = NotificationChannel("studyshield_permission", "Permission Alerts", NotificationManager.IMPORTANCE_HIGH)
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(channel)
            val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            val pi = PendingIntent.getActivity(this, 22, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val notification = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, "studyshield_permission") else @Suppress("DEPRECATION") Notification.Builder(this)
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).notify(22,
                notification.setContentTitle("Accessibility protection stopped")
                    .setContentText("Tap to re-enable Study Shield blocker")
                    .setSmallIcon(R.drawable.ic_launcher)
                    .setContentIntent(pi)
                    .setPriority(Notification.PRIORITY_HIGH)
                    .setOngoing(true).build())
        }
    }

    private fun build(): Notification {
        val rem = Store.remainingSec(this)
        val text = if (rem < 0) "Focus Running" else "Focus Running - ${Store.fmt(rem)} Remaining"
        val pi = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, "studyshield_focus") else @Suppress("DEPRECATION") Notification.Builder(this)
        return b.setContentTitle("Study Shield").setContentText(text).setSmallIcon(R.drawable.ic_launcher).setOngoing(true).setOnlyAlertOnce(true).setContentIntent(pi).build()
    }

    override fun onDestroy() {
        handler.removeCallbacks(loop)
        super.onDestroy()
    }
}

class AppMonitorFallbackWorker(
    appContext: android.content.Context,
    params: WorkerParameters
) : CoroutineWorker(appContext, params) {
    override suspend fun doWork(): Result {
        if (!Store.focusOn(applicationContext)) return Result.success()
        val pkg = Store.foregroundApp(applicationContext)
        if (pkg.isNotEmpty() && pkg != applicationContext.packageName &&
            pkg in Store.set(applicationContext, "blocked")) {
            val label = try {
                applicationContext.packageManager.getApplicationLabel(
                    applicationContext.packageManager.getApplicationInfo(pkg, 0)
                ).toString()
            } catch (_: Exception) { pkg }
            val intent = Intent(applicationContext, BlockOverlayActivity::class.java).apply {
                putExtra("appName", label)
                putExtra("pkg", pkg)
                putExtra("reason", "Fallback blocked app detection")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            applicationContext.startActivity(intent)
        }
        return Result.success()
    }
}
