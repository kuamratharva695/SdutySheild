package com.studyshield.app

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper

/** Fallback blocked screen (used only if the accessibility overlay cannot be drawn). Same design as the overlay. */
class BlockOverlayActivity : Activity() {
    private val handler = Handler(Looper.getMainLooper())
    private var tick: Runnable? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(
            android.view.WindowManager.LayoutParams.FLAG_FULLSCREEN or
                android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                android.view.WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
        )
        val appName = intent?.getStringExtra("appName") ?: "This app"
        val reason = intent?.getStringExtra("reason") ?: "Blocked during focus"
        val pkg = intent?.getStringExtra("pkg") ?: ""
        val built = BlockScreen.blockedApp(this, pkg, appName, reason) {
            if (Store.focusOn(this) && Store.strict(this)) {
                // Strict mode: never lead the user into our own app / settings, just go to the home screen.
                startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            } else {
                startActivity(Intent(this, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    putExtra("route", "/home")
                })
            }
            finish()
        }
        setContentView(built.root)
        tick = object : Runnable {
            override fun run() {
                if ((reason == "Blocked during focus" || reason == "Focus Mode ON" || reason.startsWith("Reels") || reason.startsWith("Scheduled") || reason.startsWith("Daily limit")) && !Store.focusOn(this@BlockOverlayActivity)) { finish(); return }
                built.time.text = Store.fmt(Store.remainingSec(this@BlockOverlayActivity))
                handler.postDelayed(this, 1000)
            }
        }.also { handler.post(it) }
    }

    override fun onDestroy() {
        tick?.let { handler.removeCallbacks(it) }
        super.onDestroy()
    }

    override fun onBackPressed() {
        startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }
}
