package com.studyshield.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

class StudyShieldBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return
        // focusOn() also clears an expired session. Lock rules are re-applied automatically
        // because the AccessibilityService reads the same persisted state until endTime.
        if (Store.focusOn(context)) {
            val i = Intent(context, StudyShieldForegroundService::class.java)
            if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(i) else context.startService(i)
        }
    }
}
