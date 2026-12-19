package com.studyshield.app

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

/**
 * The two full screens we draw natively. Used by the accessibility overlay AND by BlockOverlayActivity,
 * so they always look the same.
 *
 *  - blockedApp():  [Study Shield logo + name]  ...  [real app logo] "YouTube is blocked"  ...  [Back to Study] at the bottom
 *  - strictScreen(): [Study Shield logo + name]  ...  "Uninstall is blocked" + message ...  [Go to home screen] at the bottom
 */
object BlockScreen {
    class Built(val root: View, val time: TextView)

    private fun dp(c: Context, v: Int) = (v * c.resources.displayMetrics.density).toInt()

    private fun tv(c: Context, text: String, size: Float, bold: Boolean = false, color: Int = Color.WHITE) = TextView(c).apply {
        this.text = text; textSize = size; setTextColor(color); gravity = Gravity.CENTER
        if (bold) setTypeface(typeface, Typeface.BOLD)
        setPadding(0, dp(c, 5), 0, dp(c, 5))
    }

    private fun brandRow(c: Context): LinearLayout = LinearLayout(c).apply {
        orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER
        addView(ImageView(c).apply { setImageResource(R.drawable.splash); layoutParams = LinearLayout.LayoutParams(dp(c, 40), dp(c, 40)) })
        addView(TextView(c).apply {
            text = c.getString(R.string.app_name); textSize = 20f; setTextColor(Color.parseColor("#7ED957"))
            setTypeface(typeface, Typeface.BOLD); setPadding(dp(c, 10), 0, 0, 0)
        })
    }

    private fun spacer(c: Context, weight: Float) = View(c).apply { layoutParams = LinearLayout.LayoutParams(1, 0, weight) }

    private fun bottomButton(c: Context, label: String, onClick: () -> Unit) = Button(c).apply {
        text = label; isAllCaps = false; textSize = 17f; setTextColor(Color.parseColor("#06210A")); setTypeface(typeface, Typeface.BOLD)
        background = GradientDrawable().apply { setColor(Color.parseColor("#F6FFF0")); cornerRadius = dp(c, 28).toFloat() }
        layoutParams = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(c, 56)).apply { bottomMargin = dp(c, 16) }
        setOnClickListener { onClick() }
    }

    private fun card(c: Context) = LinearLayout(c).apply {
        orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER
        background = GradientDrawable().apply { setColor(Color.parseColor("#171818")); cornerRadius = dp(c, 20).toFloat() }
        setPadding(dp(c, 16), dp(c, 20), dp(c, 16), dp(c, 20))
        layoutParams = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply { topMargin = dp(c, 22) }
    }

    private fun page(c: Context) = LinearLayout(c).apply {
        orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER_HORIZONTAL
        setBackgroundColor(Color.parseColor("#F20B0B0C")); setPadding(dp(c, 24), dp(c, 48), dp(c, 24), dp(c, 36))
    }

    /** Blocked app: real logo of the app on top, "<App> is blocked", Back to Study at the bottom. */
    fun blockedApp(c: Context, pkg: String, label: String, reason: String, onBack: () -> Unit): Built {
        val root = page(c)
        root.addView(brandRow(c))
        root.addView(spacer(c, 1f))
        try {
            root.addView(ImageView(c).apply { // the REAL icon of the blocked app (YouTube, Instagram ...)
                setImageDrawable(c.packageManager.getApplicationIcon(pkg))
                layoutParams = LinearLayout.LayoutParams(dp(c, 96), dp(c, 96))
            })
        } catch (_: Exception) {}
        root.addView(tv(c, "$label is blocked", 26f, true).apply { setPadding(0, dp(c, 16), 0, dp(c, 4)) })
        val card = card(c)
        if (pkg == "com.google.android.youtube") {
            card.addView(tv(c, "Want to study on YouTube?", 17f))
            card.addView(tv(c, "Block shorts & distracting channels \u203A", 14f, color = Color.parseColor("#8AFF3C")))
        } else {
            card.addView(tv(c, reason, 15f, color = Color.LTGRAY))
        }
        root.addView(card)
        root.addView(tv(c, "Remaining", 13f, color = Color.LTGRAY).apply { setPadding(0, dp(c, 18), 0, 0) })
        val time = tv(c, "--:--:--", 32f, true)
        root.addView(time)
        root.addView(spacer(c, 1.4f))
        root.addView(bottomButton(c, "Back to Study", onBack))
        return Built(root, time)
    }

    /** Strict mode screen. [title] / [message] explain what was blocked. The button only goes to the home screen. */
    fun strictScreen(c: Context, title: String, message: String, onHome: () -> Unit): Built {
        val root = page(c)
        root.addView(brandRow(c))
        root.addView(spacer(c, 1f))
        root.addView(ImageView(c).apply { setImageResource(R.drawable.splash); layoutParams = LinearLayout.LayoutParams(dp(c, 84), dp(c, 84)) })
        root.addView(tv(c, title, 24f, true).apply { setPadding(0, dp(c, 16), 0, dp(c, 4)) })
        val card = card(c)
        card.addView(tv(c, "\uD83D\uDD12  Strict mode ON", 15f, true, Color.parseColor("#7ED957")))
        card.addView(tv(c, message, 16f, color = Color.LTGRAY))
        root.addView(card)
        root.addView(tv(c, "Timer remaining", 13f, color = Color.LTGRAY).apply { setPadding(0, dp(c, 18), 0, 0) })
        val time = tv(c, "--:--:--", 32f, true)
        root.addView(time)
        root.addView(spacer(c, 1.4f))
        root.addView(bottomButton(c, "Go to home screen", onHome))
        return Built(root, time)
    }
}
