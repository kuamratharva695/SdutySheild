package com.studyshield.app

import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/** Shared native state (SharedPreferences) used by Activity, Services and Receivers. */
object Store {
    fun p(c: Context) = c.getSharedPreferences("studyshield_native", Context.MODE_PRIVATE)

    fun active(c: Context) = p(c).getBoolean("active", false)
    fun endTime(c: Context) = p(c).getLong("endTime", 0L)
    fun strict(c: Context) = p(c).getBoolean("strict", false)

    /** Focus is ON when a session is active and endTime (if any) is in the future. Auto-unlocks after endTime. */
    fun focusOn(c: Context): Boolean {
        if (!active(c)) return false
        val e = endTime(c)
        if (e == 0L || System.currentTimeMillis() < e) return true
        clearSession(c)
        return false
    }

    fun clearSession(c: Context) {
        p(c).edit().putBoolean("active", false).putBoolean("strict", false).putLong("endTime", 0L).apply()
    }

    fun remainingSec(c: Context): Long {
        val e = endTime(c)
        return if (e == 0L) -1 else maxOf(0L, (e - System.currentTimeMillis()) / 1000)
    }

    fun fmt(sec: Long): String {
        if (sec < 0) return "--:--:--"
        return String.format("%02d:%02d:%02d", sec / 3600, (sec % 3600) / 60, sec % 60)
    }

    fun set(c: Context, key: String): Set<String> = p(c).getStringSet(key, emptySet()) ?: emptySet()
    fun flag(c: Context, key: String) = p(c).getBoolean(key, false)

    fun limits(c: Context): Map<String, Int> {
        val o = JSONObject(p(c).getString("limits", "{}") ?: "{}")
        val m = HashMap<String, Int>()
        o.keys().forEach { m[it] = o.optInt(it, 0) }
        return m
    }

    /** Packages blocked right now by an active weekly/daily schedule. */
    fun scheduledBlocked(c: Context): Set<String> {
        val out = HashSet<String>()
        try {
            val arr = JSONArray(p(c).getString("schedules", "[]") ?: "[]")
            val cal = Calendar.getInstance()
            val isoDay = (cal.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1 // Mon=1..Sun=7
            val nowMin = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
            for (i in 0 until arr.length()) {
                val s = arr.getJSONObject(i)
                if (s.optString("repeat") != "daily" && s.optInt("day") != isoDay) continue
                val st = s.optString("startTime").split(":")
                val en = s.optString("endTime").split(":")
                if (st.size < 2 || en.size < 2) continue
                val a = st[0].toInt() * 60 + st[1].toInt()
                val b = en[0].toInt() * 60 + en[1].toInt()
                if (nowMin in a until b) {
                    val apps = s.optJSONArray("blockedApps") ?: continue
                    for (k in 0 until apps.length()) out.add(apps.getString(k))
                }
            }
        } catch (_: Exception) {}
        return out
    }

    /** Foreground package from UsageStatsManager (needs Usage Access). */
    fun foregroundApp(c: Context): String {
        return try {
            val usm = c.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
            val now = System.currentTimeMillis()
            val ev = usm.queryEvents(now - 15000, now)
            val e = UsageEvents.Event()
            var last = ""
            while (ev.hasNextEvent()) {
                ev.getNextEvent(e)
                if (e.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND) last = e.packageName
            }
            last
        } catch (_: Exception) { "" }
    }

    /** Queue of blocked-app events. Events retain an ID until Flutter acknowledges a 2xx upload. */
    fun logBlocked(c: Context, pkg: String, label: String, reason: String, action: String = "blocked") {
        val arr = try { JSONArray(p(c).getString("blockedLog", "[]")) } catch (_: Exception) { JSONArray() }
        val fmt = java.text.SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", java.util.Locale.US).apply { timeZone = java.util.TimeZone.getTimeZone("UTC") }
        val id = java.util.UUID.randomUUID().toString()
        arr.put(JSONObject().put("id", id).put("packageName", pkg).put("appName", label).put("reason", reason).put("action", action).put("at", fmt.format(java.util.Date())))
        val out = JSONArray()
        for (i in maxOf(0, arr.length() - 2000) until arr.length()) out.put(arr.get(i))
        p(c).edit().putString("blockedLog", out.toString()).apply()
    }

    fun peekBlocked(c: Context, limit: Int = 100): String {
        val arr = try { JSONArray(p(c).getString("blockedLog", "[]")) } catch (_: Exception) { JSONArray() }
        val out = JSONArray()
        for (i in 0 until minOf(limit, arr.length())) out.put(arr.getJSONObject(i))
        return out.toString()
    }

    fun ackBlocked(c: Context, ids: List<String>): String {
        val arr = try { JSONArray(p(c).getString("blockedLog", "[]")) } catch (_: Exception) { JSONArray() }
        val ack = ids.toSet()
        val out = JSONArray()
        for (i in 0 until arr.length()) {
            val event = arr.getJSONObject(i)
            if (!ack.contains(event.optString("id"))) out.put(event)
        }
        p(c).edit().putString("blockedLog", out.toString()).apply()
        return out.toString()
    }

    fun usageTodayMs(c: Context, pkg: String): Long {
        return try {
            val usm = c.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
            val cal = Calendar.getInstance().apply { set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0) }
            usm.queryAndAggregateUsageStats(cal.timeInMillis, System.currentTimeMillis())[pkg]?.totalTimeInForeground ?: 0L
        } catch (_: Exception) { 0L }
    }
}
