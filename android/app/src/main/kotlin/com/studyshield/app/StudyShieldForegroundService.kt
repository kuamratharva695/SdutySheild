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

class StudyShieldForegroundService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val loop = object : Runnable {
        override fun run() {
            if (!Store.focusOn(this@StudyShieldForegroundService)) {
                stopForeground(true); stopSelf(); return
            }
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).notify(1, build())
            handler.postDelayed(this, 1000)
        }
    }

    override fun onBind(i: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (Build.VERSION.SDK_INT >= 26) {
            val ch = NotificationChannel("studyshield_focus", "Focus Timer", NotificationManager.IMPORTANCE_LOW)
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(ch)
        }
        if (Build.VERSION.SDK_INT >= 29) startForeground(1, build(), ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        else startForeground(1, build())
        handler.removeCallbacks(loop)
        handler.post(loop)
        return START_STICKY
    }

    private fun build(): Notification {
        val rem = Store.remainingSec(this)
        val text = if (rem < 0) "Focus Running" else "Focus Running - ${Store.fmt(rem)} Remaining"
        val pi = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, "studyshield_focus") else @Suppress("DEPRECATION") Notification.Builder(this)
        return b.setContentTitle("Study Lock").setContentText(text).setSmallIcon(R.drawable.ic_launcher).setOngoing(true).setOnlyAlertOnce(true).setContentIntent(pi).build()
    }

    override fun onDestroy() {
        handler.removeCallbacks(loop)
        super.onDestroy()
    }
}
