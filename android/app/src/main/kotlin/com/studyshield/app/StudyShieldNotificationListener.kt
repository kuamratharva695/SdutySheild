package com.studyshield.app

import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

class StudyShieldNotificationListener : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null || sbn.packageName == packageName) return
        if (!Store.focusOn(this)) return
        val pkg = sbn.packageName
        val hide = (Store.flag(this, "notificationBlock") && pkg in Store.set(this, "notifApps")) ||
            (Store.strict(this) && pkg in Store.set(this, "blocked"))
        if (hide) {
            try { cancelNotification(sbn.key) } catch (_: Exception) {}
        }
    }
}
