package com.studyshield.app

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.net.Uri
import android.content.SharedPreferences
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class StudyShieldAccessibilityService : AccessibilityService() {
    private val handler = Handler(Looper.getMainLooper())
    private var overlay: View? = null
    private var ticker: Runnable? = null
    private var lastBlock = 0L
    private var curPkg = ""
    private val usageCache = HashMap<String, Pair<Long, Long>>()

    private val settingsPkgs = setOf(
        "com.android.settings", "com.google.android.packageinstaller", "com.android.packageinstaller",
        "com.google.android.permissioncontroller", "com.android.permissioncontroller", "com.samsung.android.settings"
    )
    private val reelsApps = mapOf(
        "com.instagram.android" to "instagram", "com.google.android.youtube" to "youtube",
        "com.snapchat.android" to "snapchat", "com.facebook.katana" to "facebook", "com.facebook.lite" to "facebook"
    )
    private val browsers = setOf(
        "com.android.chrome", "com.chrome.beta", "com.chrome.dev", "com.chrome.canary",
        "org.mozilla.firefox", "org.mozilla.firefox_beta", "com.microsoft.emmx",
        "com.brave.browser", "com.brave.browser_beta", "com.opera.browser",
        "com.opera.browser.beta", "com.sec.android.app.sbrowser", "com.duckduckgo.mobile.android",
        "com.kiwibrowser.browser", "com.vivaldi.browser", "com.mi.globalbrowser",
        "com.miui.browser", "com.vivo.browser", "com.heytap.browser", "com.oppo.browser"
    )
    private val reelKeys = listOf("Reels", "Shorts", "Spotlight")
    private var blockedPackages = HashSet<String>()
    private val prefListener = SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
        if (key == "blocked") blockedPackages = Store.set(this, "blocked").toHashSet()
    }

    init {
        blockedPackages = HashSet()
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        blockedPackages = Store.set(this, "blocked").toHashSet()
        Store.p(this).registerOnSharedPreferenceChangeListener(prefListener)
        if (Store.focusOn(this)) {
            try { startForegroundService(Intent(this, StudyShieldForegroundService::class.java)) } catch (_: Exception) {}
        }
    }

    override fun onAccessibilityEvent(e: AccessibilityEvent?) {
        if (e == null) return
        val pkg = e.packageName?.toString() ?: return
        if (pkg == packageName) return
        curPkg = pkg
        val type = e.eventType
        if (type != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED &&
            type != AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED &&
            type != AccessibilityEvent.TYPE_VIEW_SCROLLED) return
        val stateChanged = type == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED

        val focus = Store.focusOn(this)
        val strict = focus && Store.strict(this)

        // ---- Strict Lock: Settings / App Info / Play Store / Device Admin / Power menu ----
        if (strict) {
            val tamperText = (e.text?.joinToString(" ") ?: "") + " " + (e.contentDescription?.toString() ?: "")
            if (pkg in settingsPkgs || pkg.startsWith("com.samsung.android.lool") ||
                pkg in setOf("com.miui.securitycenter", "com.coloros.safecenter", "com.iqoo.secure") ||
                tamperText.contains("Study Lock", true) && (tamperText.contains("force stop", true) ||
                    tamperText.contains("accessibility", true) || tamperText.contains("device admin", true))) {
                performGlobalAction(GLOBAL_ACTION_BACK)
                return block("Strict Lock: Settings are locked")
            }
            if (pkg == "com.android.vending") return block("Strict Lock: Play Store is locked")
            if (pkg == "com.android.systemui" && stateChanged && looksLikePowerMenu()) {
                performGlobalAction(GLOBAL_ACTION_BACK)
                return block("Strict Lock: Power menu is locked")
            }
        }

        // ---- App blocklist (focus ON) ----
        if (focus && pkg in blockedPackages && confirmForeground(pkg) &&
            pkg != packageName && pkg !in setOf(
                "com.android.launcher", "com.sec.android.app.launcher", "com.miui.home",
                "com.coloros.launcher", "com.vivo.launcher", "com.android.phone",
                "com.google.android.dialer", "com.android.systemui"
            )) return block("Focus Mode ON")

        // ---- Schedules ----
        if (stateChanged && pkg in Store.scheduledBlocked(this) && confirmForeground(pkg)) return block("Scheduled focus time")

        // ---- Daily per-app limit ----
        if (stateChanged) {
            val lim = Store.limits(this)[pkg]
            if (lim != null && lim > 0 && usageMs(pkg) >= lim * 60_000L) return block("Daily limit of $lim min reached")
        }

        // ---- Reels / Shorts / Spotlight ----
        val rk = reelsApps[pkg]
        if (rk != null && Store.flag(this, "reelsBlock") && Store.flag(this, "reels_$rk")) {
            if (scan(rootInActiveWindow, 0) { n -> isReelNode(n) }) {
                performGlobalAction(GLOBAL_ACTION_BACK)
                return block("Reels / Shorts are blocked")
            }
        }

        // ---- Websites ----
        if (pkg in browsers && Store.flag(this, "websiteBlock") && (focus || Store.flag(this, "strictWebsite"))) {
            val domains = Store.set(this, "websites")
            if (domains.isNotEmpty() && scan(rootInActiveWindow, 0) { n -> isUrlNodeWithDomain(n, domains) }) {
                return block("Website is blocked")
            }
        }
    }

    private fun confirmForeground(pkg: String): Boolean {
        val cur = Store.foregroundApp(this)
        return cur.isEmpty() || cur == pkg
    }

    private fun usageMs(pkg: String): Long {
        val now = System.currentTimeMillis()
        val c = usageCache[pkg]
        if (c != null && now - c.first < 10_000) return c.second
        val v = Store.usageTodayMs(this, pkg)
        usageCache[pkg] = Pair(now, v)
        return v
    }

    private fun looksLikePowerMenu(): Boolean =
        scan(rootInActiveWindow, 0) { n ->
            val t = (n.text?.toString() ?: "") + " " + (n.contentDescription?.toString() ?: "")
            t.contains("Power off", true) || t.contains("Restart", true) || t.contains("Emergency", true) && t.contains("Power", true)
        }

    private fun isReelNode(n: AccessibilityNodeInfo): Boolean {
        val txt = (n.text?.toString() ?: "") + " " + (n.contentDescription?.toString() ?: "")
        if (reelKeys.none { txt.contains(it, true) }) {
            val id = n.viewIdResourceName ?: ""
            return id.contains("reel_player", true) || id.contains("shorts_", true) || id.contains("clips_viewer", true)
        }
        val id = n.viewIdResourceName ?: ""
        return n.isSelected || id.contains("reel", true) || id.contains("short", true) || id.contains("clips", true) || id.contains("spotlight", true)
    }

    private fun isUrlNodeWithDomain(n: AccessibilityNodeInfo, domains: Set<String>): Boolean {
        val id = n.viewIdResourceName ?: ""
        val cls = n.className?.toString() ?: ""
        if (!(id.contains("url", true) || cls.contains("EditText"))) return false
        val t = n.text?.toString()?.lowercase() ?: return false
        return domains.any { t.contains(it) }
    }

    private fun scan(node: AccessibilityNodeInfo?, depth: Int, pred: (AccessibilityNodeInfo) -> Boolean): Boolean {
        if (node == null || depth > 28) return false
        if (pred(node)) return true
        for (i in 0 until node.childCount) {
            val ch = node.getChild(i) ?: continue
            if (scan(ch, depth + 1, pred)) return true
        }
        return false
    }

    private fun block(reason: String) {
        val now = System.currentTimeMillis()
        if (now - lastBlock < 1200) return
        lastBlock = now
        val label = labelOf(curPkg)
        Store.logBlocked(this, curPkg, label, reason)
        performGlobalAction(GLOBAL_ACTION_HOME)
        try {
            val overlay = Intent(this, BlockOverlayActivity::class.java).apply {
                putExtra("appName", label)
                putExtra("reason", reason)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            startActivity(overlay)
        } catch (_: Exception) {}
        showOverlay(curPkg, label, reason)
    }

    private fun labelOf(pkg: String): String = try {
        packageManager.getApplicationLabel(packageManager.getApplicationInfo(pkg, 0)).toString()
    } catch (_: Exception) { pkg }

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()

    private fun tv(text: String, size: Float, bold: Boolean = false, color: Int = Color.WHITE) = TextView(this).apply {
        this.text = text; textSize = size; setTextColor(color); gravity = Gravity.CENTER
        if (bold) setTypeface(typeface, android.graphics.Typeface.BOLD)
        setPadding(0, dp(6), 0, dp(6))
    }

    /** "<App> is blocked during focus" screen: mascot logo, app name, "Stay in Focus". */
    private fun showOverlay(pkg: String, label: String, reason: String) {
        handler.post {
            removeOverlay()
            val wm = getSystemService(WINDOW_SERVICE) as WindowManager
            val root = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER
                setBackgroundColor(Color.parseColor("#F20B0B0C")); setPadding(dp(22), dp(40), dp(22), dp(40))
            }
            root.addView(android.widget.ImageView(this).apply {
                setImageResource(R.drawable.logo)
                layoutParams = LinearLayout.LayoutParams(dp(190), dp(190))
            })
            root.addView(tv("Study Lock", 30f, true))
            try {
                root.addView(android.widget.ImageView(this).apply {
                    setImageDrawable(packageManager.getApplicationIcon(pkg))
                    layoutParams = LinearLayout.LayoutParams(dp(64), dp(64)).apply { topMargin = dp(18) }
                })
            } catch (_: Exception) {}
            root.addView(tv("$label is blocked\nduring focus", 24f, true))
            val card = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER
                background = android.graphics.drawable.GradientDrawable().apply { setColor(Color.parseColor("#171818")); cornerRadius = dp(20).toFloat() }
                setPadding(dp(16), dp(22), dp(16), dp(22))
                layoutParams = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply { topMargin = dp(26) }
            }
            if (pkg == "com.google.android.youtube") {
                card.addView(tv("Want to study on YouTube?", 17f))
                card.addView(tv("Block shorts & distracting channels \u203A", 14f, color = Color.parseColor("#8AFF3C")))
            } else {
                card.addView(tv(reason, 15f, color = Color.LTGRAY))
            }
            root.addView(card)
            root.addView(tv("Remaining  ", 13f, color = Color.LTGRAY))
            val time = tv("--:--:--", 30f, true)
            root.addView(time)
            root.addView(Button(this).apply {
                text = "Stay in Focus"; isAllCaps = false; setTextColor(Color.parseColor("#06210A"))
                background = android.graphics.drawable.GradientDrawable().apply { setColor(Color.parseColor("#F6FFF0")); cornerRadius = dp(28).toFloat() }
                layoutParams = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(56)).apply { topMargin = dp(18) }
                setOnClickListener {
                    Store.logBlocked(this@StudyShieldAccessibilityService, pkg, label, reason, "stay_in_focus")
                    removeOverlay(); performGlobalAction(GLOBAL_ACTION_HOME)
                }
            })
            val lp = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
                PixelFormat.TRANSLUCENT
            )
            try { wm.addView(root, lp); overlay = root } catch (_: Exception) {
                // fallback: open the in-app blocked screen
                startActivity(Intent(this, MainActivity::class.java).putExtra("route", "/blocked?app=" + Uri.encode(label)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP))
                return@post
            }
            ticker = object : Runnable {
                override fun run() {
                    if (overlay == null) return
                    time.text = Store.fmt(Store.remainingSec(this@StudyShieldAccessibilityService))
                    handler.postDelayed(this, 1000)
                }
            }.also { handler.post(it) }
        }
    }

    private fun removeOverlay() {
        ticker?.let { handler.removeCallbacks(it) }
        ticker = null
        overlay?.let { try { (getSystemService(WINDOW_SERVICE) as WindowManager).removeView(it) } catch (_: Exception) {} }
        overlay = null
    }

    override fun onInterrupt() { removeOverlay() }
    override fun onDestroy() {
        try { Store.p(this).unregisterOnSharedPreferenceChangeListener(prefListener) } catch (_: Exception) {}
        removeOverlay()
        super.onDestroy()
    }
}
