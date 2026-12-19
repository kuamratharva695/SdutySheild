package com.studyshield.app

import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.VideoView

/**
 * Small floating help window drawn on top of Android Settings (App info, Accessibility, Usage access ...).
 * Shows a muted looping video from res/raw/<video>.mp4 if that file exists, otherwise an animated guide drawn in code (GuideAnimView), plus the exact taps as short steps.
 * The user can drag it by the title bar and close it with the X. It also closes by itself when the user is back in the app.
 */
class GuideOverlayService : Service() {
    private var wm: WindowManager? = null
    private var root: View? = null
    private val handler = Handler(Looper.getMainLooper())
    private val autoClose = Runnable { stopSelf() }
    private var watch: String = ""
    private val watcher = object : Runnable {
        override fun run() {
            if (watch.isNotEmpty() && granted(watch)) { stopSelf(); return } // permission allowed -> video closes by itself
            handler.postDelayed(this, 500)
        }
    }

    /** Same checks as MainActivity, so the video stops the moment Android shows the permission as ON. */
    private fun granted(type: String): Boolean = try {
        when (type) {
            "accessibility" -> {
                val s = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: ""
                val cn = android.content.ComponentName(this, StudyShieldAccessibilityService::class.java)
                s.contains(cn.flattenToString(), true) || s.contains(cn.flattenToShortString(), true)
            }
            "notificationListener" -> (Settings.Secure.getString(contentResolver, "enabled_notification_listeners") ?: "").contains(packageName)
            "restricted" -> if (android.os.Build.VERSION.SDK_INT < 33) true else {
                val ops = getSystemService(Context.APP_OPS_SERVICE) as android.app.AppOpsManager
                ops.unsafeCheckOpNoThrow("android:access_restricted_settings", android.os.Process.myUid(), packageName) == android.app.AppOpsManager.MODE_ALLOWED
            }
            else -> false
        }
    } catch (_: Exception) { false }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!Settings.canDrawOverlays(this)) { stopSelf(); return START_NOT_STICKY }
        val video = intent?.getStringExtra("video") ?: ""
        val title = intent?.getStringExtra("title") ?: "Guide"
        val steps = intent?.getStringArrayListExtra("steps") ?: arrayListOf()
        remove()
        handler.removeCallbacks(watcher)
        watch = when (video) {
            "guide_accessibility" -> "accessibility"
            "guide_notifications" -> "notificationListener"
            "guide_restricted" -> "restricted"
            else -> "" // guide_restricted_a: no way to detect, it closes when the user is back in the app
        }
        if (watch.isNotEmpty()) handler.postDelayed(watcher, 800)
        try { show(video, title, steps) } catch (_: Exception) { stopSelf() }
        handler.removeCallbacks(autoClose)
        handler.postDelayed(autoClose, 4 * 60 * 1000L) // safety: never stays forever
        return START_NOT_STICKY
    }

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()

    private fun show(video: String, title: String, steps: List<String>) {
        val manager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        wm = manager

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#F2121312"))
                cornerRadius = dp(18).toFloat()
                setStroke(dp(1), Color.parseColor("#7ED957"))
            }
            setPadding(dp(10), dp(8), dp(10), dp(10))
        }

        // Title bar (drag handle) + close button
        val bar = FrameLayout(this)
        val t = TextView(this).apply {
            text = title
            setTextColor(Color.parseColor("#7ED957"))
            textSize = 13f
            setTypeface(typeface, Typeface.BOLD)
            gravity = Gravity.CENTER_VERTICAL
        }
        val close = TextView(this).apply {
            text = "✕"
            setTextColor(Color.WHITE)
            textSize = 16f
            setPadding(dp(10), 0, dp(4), 0)
            setOnClickListener { stopSelf() }
        }
        val left = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        left.addView(android.widget.ImageView(this).apply {
            setImageResource(R.drawable.splash) // real Study Shield logo (transparent)
            scaleType = android.widget.ImageView.ScaleType.FIT_CENTER
        }, LinearLayout.LayoutParams(dp(22), dp(22)))
        t.setPadding(dp(6), 0, 0, 0)
        left.addView(t)
        bar.addView(left, FrameLayout.LayoutParams(FrameLayout.LayoutParams.WRAP_CONTENT, dp(28), Gravity.START))
        bar.addView(close, FrameLayout.LayoutParams(FrameLayout.LayoutParams.WRAP_CONTENT, dp(28), Gravity.END))
        card.addView(bar)

        // Video (only when the file exists in res/raw)
        val resId = if (video.isNotEmpty()) resources.getIdentifier(video, "raw", packageName) else 0
        if (resId != 0) {
            val vv = VideoView(this)
            vv.setVideoURI(Uri.parse("android.resource://$packageName/$resId"))
            vv.setOnPreparedListener { mp -> mp.isLooping = true; mp.setVolume(0f, 0f); vv.start() }
            vv.setOnErrorListener { _, _, _ -> vv.visibility = View.GONE; true }
            card.addView(vv, LinearLayout.LayoutParams(dp(190), dp(250)).apply { topMargin = dp(6) })
        } else {
            // No video file: play the small animated guide that is drawn in code (GuideAnimView).
            val scene = GuideScenes.get(video)
            if (scene != null) {
                card.addView(GuideAnimView(this, scene), LinearLayout.LayoutParams(dp(181), dp(250)).apply { topMargin = dp(6); gravity = Gravity.CENTER_HORIZONTAL })
            }
        }

        // Steps
        steps.forEachIndexed { i, s ->
            val tv = TextView(this).apply {
                text = "${i + 1}.  $s"
                setTextColor(Color.WHITE)
                textSize = 12.5f
                setPadding(0, dp(5), 0, 0)
            }
            card.addView(tv, LinearLayout.LayoutParams(dp(190), LinearLayout.LayoutParams.WRAP_CONTENT))
        }

        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT, WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.BOTTOM or Gravity.START
            x = dp(12); y = dp(90) // bottom-left: App info's 3-dots menu is top-right, so it never covers it
        }

        // Drag by the title bar
        var sx = 0f; var sy = 0f; var ox = 0; var oy = 0
        bar.setOnTouchListener { _, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> { sx = e.rawX; sy = e.rawY; ox = lp.x; oy = lp.y; true }
                MotionEvent.ACTION_MOVE -> {
                    lp.x = ox + (e.rawX - sx).toInt()
                    lp.y = oy - (e.rawY - sy).toInt() // gravity is BOTTOM, so y grows upwards
                    root?.let { manager.updateViewLayout(it, lp) }
                    true
                }
                else -> false
            }
        }

        root = card
        manager.addView(card, lp)
    }

    private fun remove() {
        try { root?.let { wm?.removeView(it) } } catch (_: Exception) {}
        root = null
    }

    override fun onDestroy() {
        handler.removeCallbacks(autoClose)
        handler.removeCallbacks(watcher)
        remove()
        super.onDestroy()
    }
}
