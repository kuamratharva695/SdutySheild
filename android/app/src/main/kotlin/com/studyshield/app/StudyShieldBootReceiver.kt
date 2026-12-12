package com.studyshield.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.app.ForegroundServiceStartNotAllowedException
import android.app.AlarmManager
import android.app.PendingIntent
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Constraints
import androidx.work.OutOfQuotaPolicy

class StudyShieldBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return
        // focusOn() also clears an expired session. Lock rules are re-applied automatically
        // because the AccessibilityService reads the same persisted state until endTime.
        if (Store.focusOn(context)) {
            val i = Intent(context, StudyShieldForegroundService::class.java)
            try {
                if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(i) else context.startService(i)
            } catch (_: ForegroundServiceStartNotAllowedException) {
                scheduleFallback(context)
            } catch (_: IllegalStateException) {
                scheduleFallback(context)
            } catch (_: Exception) {
                scheduleFallback(context)
            }
        }
    }

    private fun scheduleFallback(context: Context) {
        val request = OneTimeWorkRequestBuilder<AppMonitorFallbackWorker>()
            .setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
            .setConstraints(Constraints.Builder().setRequiresBatteryNotLow(false).build())
            .build()
        WorkManager.getInstance(context).enqueueUniqueWork(
            "studyshield_boot_fallback",
            ExistingWorkPolicy.REPLACE,
            request
        )
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, MainActivity::class.java).apply {
            putExtra("route", "/home")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        val pi = PendingIntent.getActivity(context, 1042, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        try {
            alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + 1000, pi)
        } catch (_: Exception) {
            alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + 1000, pi)
        }
    }
}
