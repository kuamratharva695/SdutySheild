package com.studyshield.app

import android.app.admin.DeviceAdminReceiver
import android.content.Context
import android.content.Intent

/** Uninstall protection: while this admin is active the app cannot be uninstalled until admin is deactivated (Settings is locked during Strict Lock). */
class StudyShieldDeviceAdmin : DeviceAdminReceiver() {
    override fun onEnabled(context: Context, intent: Intent) {
        Store.p(context).edit().putBoolean("adminEnabled", true).apply()
    }

    override fun onDisabled(context: Context, intent: Intent) {
        Store.p(context).edit().putBoolean("adminEnabled", false).apply()
    }

    override fun onDisableRequested(context: Context, intent: Intent): CharSequence =
        if (Store.focusOn(context) && Store.strict(context)) "Strict Lock is ON. Finish your focus session first."
        else "Disabling removes uninstall protection."
}
