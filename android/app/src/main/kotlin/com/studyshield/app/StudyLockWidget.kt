package com.studyshield.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/** Home-screen widget: Study Lock logo, today's focus time vs goal and a progress bar. */
class StudyLockWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, build(context))
    }

    companion object {
        fun save(c: Context, todaySec: Long, goalSec: Long) {
            Store.p(c).edit().putLong("widgetToday", todaySec).putLong("widgetGoal", goalSec).apply()
            updateAll(c)
        }

        fun updateAll(c: Context) {
            val m = AppWidgetManager.getInstance(c)
            val ids = m.getAppWidgetIds(ComponentName(c, StudyLockWidget::class.java))
            for (id in ids) m.updateAppWidget(id, build(c))
        }

        private fun hm(sec: Long): String {
            val h = sec / 3600
            val m = (sec % 3600) / 60
            return if (h > 0 && m > 0) "${h}h ${m}m" else if (h > 0) "${h}h" else "${m}m"
        }

        fun build(c: Context): RemoteViews {
            val today = Store.p(c).getLong("widgetToday", 0L)
            val goal = maxOf(60L, Store.p(c).getLong("widgetGoal", 2 * 3600L))
            val pct = ((today * 100) / goal).toInt().coerceIn(0, 100)
            val v = RemoteViews(c.packageName, R.layout.widget_study)
            v.setTextViewText(R.id.w_today, hm(today))
            v.setTextViewText(R.id.w_goal, "of " + hm(goal))
            v.setProgressBar(R.id.w_progress, 100, pct, false)
            v.setTextViewText(R.id.w_msg, when {
                pct >= 100 -> "Goal done!"
                pct >= 50 -> "Halfway!"
                pct > 0 -> "Keep going!"
                else -> "Start studying"
            })
            val pi = PendingIntent.getActivity(c, 7, Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            v.setOnClickPendingIntent(R.id.w_root, pi)
            return v
        }
    }
}
