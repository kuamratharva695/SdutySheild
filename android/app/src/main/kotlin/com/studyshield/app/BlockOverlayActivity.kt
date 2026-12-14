package com.studyshield.app

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class BlockOverlayActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(
            android.view.WindowManager.LayoutParams.FLAG_FULLSCREEN or
                android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                android.view.WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
        )
        val appName = intent?.getStringExtra("appName") ?: "This app"
        val reason = intent?.getStringExtra("reason") ?: "Blocked during focus"
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(48, 48, 48, 48)
            setBackgroundColor(0xFF0B0B0C.toInt())
        }
        root.addView(TextView(this).apply {
            text = "Study Lock"
            textSize = 24f
            setTextColor(0xFF7ED957.toInt())
            gravity = Gravity.CENTER
        })
        root.addView(TextView(this).apply {
            text = "$appName is blocked"
            textSize = 26f
            setTextColor(0xFFFFFFFF.toInt())
            gravity = Gravity.CENTER
            setPadding(0, 48, 0, 16)
        })
        root.addView(TextView(this).apply {
            text = reason
            textSize = 16f
            setTextColor(0xFFCCCCCC.toInt())
            gravity = Gravity.CENTER
        })
        val timer = TextView(this).apply {
            text = Store.fmt(Store.remainingSec(this@BlockOverlayActivity))
            textSize = 34f
            setTextColor(0xFFFFFFFF.toInt())
            gravity = Gravity.CENTER
            setPadding(0, 48, 0, 48)
        }
        root.addView(timer)
        root.addView(Button(this).apply {
            text = "Back to Study"
            setTextColor(0xFF06210A.toInt())
            setOnClickListener {
                if (Store.focusOn(this@BlockOverlayActivity) && Store.strict(this@BlockOverlayActivity)) {
                    // Strict mode: never lead the user into our own app/settings, just go to the home screen.
                    startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                } else {
                    startActivity(Intent(this@BlockOverlayActivity, MainActivity::class.java).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                        putExtra("route", "/home")
                    })
                }
                finish()
            }
        })
        setContentView(root)
    }

    override fun onBackPressed() {
        val home = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        startActivity(home)
    }

}
