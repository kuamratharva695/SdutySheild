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
    private var pill: View? = null
    private var pillText: TextView? = null
    private var pillTicker: Runnable? = null
    private val pillIgnore = setOf("com.android.systemui", "com.google.android.inputmethod.latin", "com.samsung.android.honeyboard", "com.touchtype.swiftkey", "com.android.inputmethod.latin")
    private var lastBlock = 0L
    private var curPkg = ""
    private var lastScan = 0L
    private var lastLongPressAt = 0L
    private var lastLongPressText = ""
    private var launcherCache: Set<String> = emptySet()
    private var launcherAt = 0L
    // names the phone may show for this app (label + old name): used to find "Uninstall <app>?" screens
    private val appNames: Set<String> by lazy {
        val n = HashSet<String>()
        try { n.add(packageManager.getApplicationLabel(applicationInfo).toString().lowercase()) } catch (_: Exception) {}
        n.addAll(listOf("study shield", "study lock", "studyshield"))
        n
    }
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

    private fun launchers(): Set<String> {
        val now = System.currentTimeMillis()
        if (launcherCache.isNotEmpty() && now - launcherAt < 60_000) return launcherCache
        val out = HashSet<String>()
        try {
            val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
            packageManager.queryIntentActivities(home, 0).forEach { out.add(it.activityInfo.packageName) }
        } catch (_: Exception) {}
        out.addAll(listOf("com.android.launcher", "com.android.launcher3", "com.google.android.apps.nexuslauncher", "com.sec.android.app.launcher",
            "com.miui.home", "com.coloros.launcher", "com.oppo.launcher", "com.oplus.launcher", "com.vivo.launcher", "com.realme.launcher", "net.oneplus.launcher", "com.nothing.launcher"))
        launcherCache = out; launcherAt = now
        return out
    }

    /** Visible text of the windows that belong to [pkg] (dialogs and popup menus are often separate windows), lowercase, capped.
     *  Only that package is read, so our own app's text behind a pulled-down shade can never trigger a block. */
    private fun screenText(pkg: String): String {
        val sb = StringBuilder()
        var found = false
        fun add(root: AccessibilityNodeInfo?) {
            if (root == null || sb.length > 8000) return
            if (root.packageName?.toString() != pkg) return
            found = true
            scan(root, 0) { n ->
                n.text?.let { sb.append(it).append(' ') }
                n.contentDescription?.let { sb.append(it).append(' ') }
                sb.length > 8000
            }
        }
        try { windows?.forEach { add(it.root) } } catch (_: Exception) {}
        if (!found) add(rootInActiveWindow)
        return sb.toString().lowercase()
    }

    private fun mentionsUs(t: String) = appNames.any { t.contains(it) }

    override fun onAccessibilityEvent(e: AccessibilityEvent?) {
        if (e == null) return
        val pkg = e.packageName?.toString() ?: return
        if (pkg == packageName) {
            // our own screens: hide the floating pill inside the app and on the blocked screens
            val cn = e.className?.toString() ?: ""
            if (e.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED &&
                (cn.contains("MainActivity") || cn.contains("FlutterActivity") || cn.contains("BlockOverlayActivity"))) removePill()
            return
        }
        curPkg = pkg
        val type = e.eventType

        // The icon that was long-pressed on the home screen (the popup menu itself does not show the app name).
        if (type == AccessibilityEvent.TYPE_VIEW_LONG_CLICKED) {
            if (pkg in launchers()) {
                val src = try { e.source } catch (_: Exception) { null }
                lastLongPressText = ((e.text?.joinToString(" ") ?: "") + " " + (e.contentDescription ?: "") + " " + (src?.text ?: "") + " " + (src?.contentDescription ?: "")).lowercase().trim()
                lastLongPressAt = System.currentTimeMillis()
            }
            return
        }
        if (type != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED &&
            type != AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED &&
            type != AccessibilityEvent.TYPE_VIEW_SCROLLED) return
        val stateChanged = type == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED

        val focus = Store.focusOn(this)
        val strict = focus && Store.strict(this)
        val isLauncher = pkg in launchers()

        // ---- Floating green timer pill: only over other (non-blocked, non-home) apps ----
        if (isLauncher) { if (stateChanged) removePill() }
        else if (stateChanged && focus && overlay == null && pkg !in pillIgnore && !pkg.contains("inputmethod", true) && !pkg.contains("keyboard", true) &&
            pkg !in blockedPackages && pkg !in Store.scheduledBlocked(this)) showPill()

        // ---- Strict mode: uninstall (home-screen menu, "Uninstall?" dialog, App info, Settings > Apps, Play Store), Accessibility off, force stop, clear data ----
        if (strict) {
            val now = System.currentTimeMillis()
            val isSettings = pkg in settingsPkgs || pkg.startsWith("com.samsung.android.lool") ||
                pkg in setOf("com.miui.securitycenter", "com.coloros.safecenter", "com.iqoo.secure", "com.oplus.battery", "com.coloros.phonemanager")
            val isStore = pkg == "com.android.vending"

            // Only pages about OUR app are blocked. Other apps (their uninstall, their Settings pages) work normally.
            // 1) Settings / installer / OEM security apps: our App info (Uninstall, Force stop, Clear data), our Accessibility service, uninstall dialog naming us
            if (isSettings) {
                val t = screenText(pkg)
                if (mentionsUs(t)) {
                    val uninstall = t.contains("uninstall") || t.contains("remove app") || (e.className?.toString() ?: "").contains("Uninstall", true)
                    val protectedPage = t.contains("force stop") || t.contains("clear data") || t.contains("clear storage") ||
                        t.contains("accessibility") || t.contains("blocker") || t.contains("device admin")
                    if (uninstall || protectedPage) {
                        performGlobalAction(GLOBAL_ACTION_BACK)
                        return strictBlock(if (uninstall) 2 else 1)
                    }
                }
            }
            // 2) Play Store page of our app with an Uninstall button
            if (isStore) {
                val t = screenText(pkg)
                if (mentionsUs(t) && t.contains("uninstall")) { performGlobalAction(GLOBAL_ACTION_BACK); return strictBlock(2) }
            }
            // 3) Power menu
            if (pkg == "com.android.systemui" && stateChanged && looksLikePowerMenu()) {
                performGlobalAction(GLOBAL_ACTION_BACK)
                return strictBlock(3)
            }
            // 4) Home screen: the "Uninstall <app>?" dialog / drag-to-uninstall that names us, or the long-press menu of OUR icon.
            //    The long-press menu itself does not show an app name, so the pressed icon is remembered (typeViewLongClicked).
            //    If the phone does not tell which icon was pressed, the menu is left alone: the "Uninstall Study Shield?" dialog that follows is blocked.
            if ((isLauncher || stateChanged) && now - lastScan > 250) {
                lastScan = now
                val t = screenText(pkg)
                if (t.contains("uninstall")) {
                    val pressedUs = now - lastLongPressAt < 8000 && mentionsUs(lastLongPressText)
                    if (mentionsUs(t) || (isLauncher && pressedUs)) {
                        performGlobalAction(GLOBAL_ACTION_BACK)
                        return strictBlock(2)
                    }
                }
                // notification shade shortcut to our App info / notification controls
                if (pkg == "com.android.systemui" && mentionsUs(t) && (t.contains("app info") || t.contains("turn off notifications"))) {
                    performGlobalAction(GLOBAL_ACTION_BACK)
                    return strictBlock(1)
                }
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
        if (focus && stateChanged && pkg in Store.scheduledBlocked(this) && confirmForeground(pkg)) return block("Scheduled focus time")

        // ---- Daily per-app limit ----
        if (focus && stateChanged) {
            val lim = Store.limits(this)[pkg]
            if (lim != null && lim > 0 && usageMs(pkg) >= lim * 60_000L) return block("Daily limit of $lim min reached")
        }

        // ---- Reels / Shorts / Spotlight ----
        val rk = reelsApps[pkg]
        if (rk != null && focus && Store.flag(this, "reelsBlock") && Store.flag(this, "reels_$rk")) {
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
        removePill()
        performGlobalAction(GLOBAL_ACTION_HOME)
        showOverlay(curPkg, label, reason)
    }

    private fun labelOf(pkg: String): String = try {
        packageManager.getApplicationLabel(packageManager.getApplicationInfo(pkg, 0)).toString()
    } catch (_: Exception) { pkg }

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()

    private fun overlayParams() = WindowManager.LayoutParams(
        WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT,
        WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
        WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
        PixelFormat.TRANSLUCENT
    )

    /** "<App> is blocked" screen: real app logo on top, Back to Study at the bottom. */
    private fun showOverlay(pkg: String, label: String, reason: String) {
        handler.post {
            removeOverlay()
            removePill()
            val wm = getSystemService(WINDOW_SERVICE) as WindowManager
            val built = BlockScreen.blockedApp(this, pkg, label, reason) {
                Store.logBlocked(this, pkg, label, reason, "stay_in_focus")
                removeOverlay()
                if (Store.focusOn(this) && Store.strict(this)) performGlobalAction(GLOBAL_ACTION_HOME) // never lead into our own app during Strict mode
                else try { startActivity(Intent(this, MainActivity::class.java).putExtra("route", "/home").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)) } catch (_: Exception) { performGlobalAction(GLOBAL_ACTION_HOME) }
            }
            try { wm.addView(built.root, overlayParams()); overlay = built.root } catch (_: Exception) {
                // could not draw the overlay: open the same screen as an activity
                try {
                    startActivity(Intent(this, BlockOverlayActivity::class.java).apply {
                        putExtra("appName", label); putExtra("reason", reason); putExtra("pkg", pkg)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    })
                } catch (_: Exception) {}
                return@post
            }
            ticker = object : Runnable {
                override fun run() {
                    if (overlay == null) return
                    // timer-based blocks (apps / Reels) disappear the moment the timer ends
                    val timerReason = reason == "Focus Mode ON" || reason.startsWith("Reels") || reason.startsWith("Scheduled") || reason.startsWith("Daily limit")
                    if (timerReason && !Store.focusOn(this@StudyShieldAccessibilityService)) { removeOverlay(); return }
                    built.time.text = Store.fmt(Store.remainingSec(this@StudyShieldAccessibilityService))
                    handler.postDelayed(this, 1000)
                }
            }.also { handler.post(it) }
        }
    }

    // ---------------- Strict mode screen (our logo + name, never opens the app) ----------------
    /** kind 1 = settings locked, 2 = uninstall attempt, 3 = power menu */
    private fun strictBlock(kind: Int) {
        val now = System.currentTimeMillis()
        if (now - lastBlock < 1200) return
        lastBlock = now
        Store.logBlocked(this, curPkg, getString(R.string.app_name), if (kind == 2) "Uninstall attempt blocked (Strict mode)" else "Settings locked (Strict mode)")
        removePill()
        performGlobalAction(GLOBAL_ACTION_HOME)
        showStrictOverlay(kind)
    }

    private fun showStrictOverlay(kind: Int) {
        handler.post {
            removeOverlay()
            val name = getString(R.string.app_name)
            val title = when (kind) { 2 -> "Uninstall is blocked"; 3 -> "Power menu is locked"; else -> "This page is locked" }
            val msg = when (kind) {
                2 -> "You can't uninstall $name right now.\nYour focus timer is running and Strict mode is on."
                3 -> "Your focus timer is running and Strict mode is on.\nThis opens again when the timer ends."
                else -> "Your focus timer is running and Strict mode is on.\nThis page opens again when the timer ends."
            }
            val wm = getSystemService(WINDOW_SERVICE) as WindowManager
            val built = BlockScreen.strictScreen(this, title, msg) { removeOverlay(); performGlobalAction(GLOBAL_ACTION_HOME) } // only closes the screen, never opens the app
            try { wm.addView(built.root, overlayParams()); overlay = built.root } catch (_: Exception) { return@post }
            ticker = object : Runnable {
                override fun run() {
                    if (overlay == null) return
                    if (!Store.focusOn(this@StudyShieldAccessibilityService)) { removeOverlay(); return } // timer over: the screen goes away by itself
                    built.time.text = Store.fmt(Store.remainingSec(this@StudyShieldAccessibilityService))
                    handler.postDelayed(this, 1000)
                }
            }.also { handler.post(it) }
        }
    }

    // ---------------- Floating green timer pill ----------------
    private fun pillTime(): String {
        val r = Store.remainingSec(this)
        if (r < 0) return "Focus"
        val h = r / 3600
        return if (h > 0) String.format("%d:%02d:%02d", h, (r % 3600) / 60, r % 60) else String.format("%02d:%02d", r / 60, r % 60)
    }

    private fun showPill() {
        handler.post {
            if (pill != null || overlay != null || !Store.focusOn(this)) return@post
            val wm = getSystemService(WINDOW_SERVICE) as WindowManager
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
                background = android.graphics.drawable.GradientDrawable().apply { setColor(Color.parseColor("#7ED957")); cornerRadius = dp(26).toFloat() }
                setPadding(dp(8), dp(6), dp(16), dp(6))
            }
            row.addView(android.widget.ImageView(this).apply {
                setImageResource(R.drawable.logo)
                layoutParams = LinearLayout.LayoutParams(dp(28), dp(28))
            })
            val t = TextView(this).apply {
                text = pillTime(); textSize = 16f; setTextColor(Color.parseColor("#0B1A06"))
                setTypeface(typeface, android.graphics.Typeface.BOLD); setPadding(dp(8), 0, 0, 0)
            }
            row.addView(t)
            val lp = WindowManager.LayoutParams(
                WindowManager.LayoutParams.WRAP_CONTENT, WindowManager.LayoutParams.WRAP_CONTENT,
                WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
                PixelFormat.TRANSLUCENT
            ).apply {
                gravity = Gravity.TOP or Gravity.START
                x = resources.displayMetrics.widthPixels - dp(150); y = dp(70)
            }
            var sx = 0f; var sy = 0f; var ox = 0; var oy = 0; var moved = false
            row.setOnTouchListener { _, ev ->
                when (ev.action) {
                    android.view.MotionEvent.ACTION_DOWN -> { sx = ev.rawX; sy = ev.rawY; ox = lp.x; oy = lp.y; moved = false }
                    android.view.MotionEvent.ACTION_MOVE -> {
                        val dx = (ev.rawX - sx).toInt(); val dy = (ev.rawY - sy).toInt()
                        if (Math.abs(dx) > dp(6) || Math.abs(dy) > dp(6)) moved = true
                        if (moved) { lp.x = ox + dx; lp.y = oy + dy; try { wm.updateViewLayout(row, lp) } catch (_: Exception) {} }
                    }
                    android.view.MotionEvent.ACTION_UP -> if (!moved) {
                        try { startActivity(Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)) } catch (_: Exception) {}
                    }
                }
                true
            }
            try { wm.addView(row, lp) } catch (_: Exception) { return@post }
            pill = row; pillText = t
            pillTicker = object : Runnable {
                override fun run() {
                    if (pill == null) return
                    if (!Store.focusOn(this@StudyShieldAccessibilityService)) { removePill(); return }
                    pillText?.text = pillTime()
                    handler.postDelayed(this, 1000)
                }
            }.also { handler.postDelayed(it, 1000) }
        }
    }

    private fun removePill() {
        handler.post {
            pillTicker?.let { handler.removeCallbacks(it) }
            pillTicker = null
            pill?.let { try { (getSystemService(WINDOW_SERVICE) as WindowManager).removeView(it) } catch (_: Exception) {} }
            pill = null; pillText = null
        }
    }

    private fun removeOverlay() {
        ticker?.let { handler.removeCallbacks(it) }
        ticker = null
        overlay?.let { try { (getSystemService(WINDOW_SERVICE) as WindowManager).removeView(it) } catch (_: Exception) {} }
        overlay = null
    }

    override fun onInterrupt() { removeOverlay(); removePill() }
    override fun onDestroy() {
        try { Store.p(this).unregisterOnSharedPreferenceChangeListener(prefListener) } catch (_: Exception) {}
        removeOverlay()
        removePill()
        super.onDestroy()
    }
}
