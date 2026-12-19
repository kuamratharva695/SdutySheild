package com.studyshield.app

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PointF
import android.graphics.RectF
import android.graphics.Typeface
import android.view.View
import android.view.animation.LinearInterpolator

/**
 * A small looping "video" drawn in code (no video file needed): a fake Android Settings screen and a finger that taps the exact thing.
 * Shows the real Study Shield logo (res/drawable-nodpi/splash.png) and the real names Android shows:
 * "Study Shield" in App info and "Study Shield Blocker" for the Accessibility service.
 * Same scenes as lib/core/guide_anim.dart (Flutter, inside the app).
 */
enum class GT { NONE, ROW, TOGGLE, DOTS, MENU, BTN }

data class GRow(val text: String, val sub: String = "", val toggle: Boolean = false, val on: Boolean = false, val logo: Boolean = false)

data class GFrame(
    val header: String,
    val rows: List<GRow> = emptyList(),
    val hit: GT = GT.NONE,
    val idx: Int = 0,
    val dots: Boolean = false,
    val logoHeader: Boolean = false,
    val menu: String? = null,
    val dialogTitle: String? = null,
    val dialogBtn: String? = null,
    val done: String? = null
)

object GuideScenes {
    private const val BRAND = "Study Shield Blocker"
    private val list = listOf(GRow("Accessibility Menu"), GRow("Accessibility button"), GRow("Downloaded apps"))
    private val dl = listOf(GRow(BRAND, "Off", logo = true))
    private val page = listOf(GRow(BRAND, toggle = true), GRow("Shortcut", "Off", toggle = true), GRow("App info"))
    private val pageOn = listOf(GRow(BRAND, toggle = true, on = true), GRow("Shortcut", "Off", toggle = true), GRow("App info"))
    private val appRows = listOf(GRow("Manage notifications"), GRow("Permissions"))

    private fun toPage(): List<GFrame> = listOf(
        GFrame("Accessibility", list, GT.ROW, 2),
        GFrame("Downloaded apps", dl, GT.ROW, 0),
        GFrame(BRAND, page, GT.TOGGLE, 0)
    )

    /** [name] = the guide key sent from Flutter (same names as the optional res/raw/<name>.mp4). */
    fun get(name: String): List<GFrame>? = when (name) {
        "guide_restricted_a" -> toPage() + GFrame(BRAND, page, GT.BTN, 0, dialogTitle = "App was denied access", dialogBtn = "Close")
        "guide_restricted" -> listOf(
            GFrame("App info", appRows, GT.DOTS, 0, dots = true, logoHeader = true),
            GFrame("App info", appRows, GT.MENU, 0, dots = true, logoHeader = true, menu = "Allow restricted settings"),
            GFrame("App info", appRows, GT.NONE, 0, dots = true, logoHeader = true, done = "Restricted settings allowed ✓")
        )
        "guide_accessibility" -> toPage() + listOf(
            GFrame(BRAND, page, GT.BTN, 0, dialogTitle = "Use $BRAND?", dialogBtn = "Allow"),
            GFrame(BRAND, pageOn, GT.NONE, 0, done = "Accessibility is ON ✓")
        )
        "guide_usage" -> listOf(
            GFrame("Usage access", listOf(GRow("Study Shield", logo = true)), GT.ROW, 0),
            GFrame("Study Shield", listOf(GRow("Permit usage access", toggle = true)), GT.TOGGLE, 0),
            GFrame("Study Shield", listOf(GRow("Permit usage access", toggle = true, on = true)), GT.NONE, 0, done = "Usage access allowed ✓")
        )
        "guide_notifications" -> listOf(
            GFrame("Notification access", listOf(GRow("Study Shield", logo = true)), GT.ROW, 0),
            GFrame("Study Shield", listOf(GRow("Allow notification access", toggle = true)), GT.TOGGLE, 0),
            GFrame("Study Shield", listOf(GRow("Allow notification access", toggle = true)), GT.BTN, 0, dialogTitle = "Allow access?", dialogBtn = "Allow"),
            GFrame("Study Shield", listOf(GRow("Allow notification access", toggle = true, on = true)), GT.NONE, 0, done = "Notification access ON ✓")
        )
        else -> null
    }
}

class GuideAnimView(ctx: Context, private val frames: List<GFrame>) : View(ctx) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val text = Paint(Paint.ANTI_ALIAS_FLAG)
    private var anim: ValueAnimator? = null
    private var t = 0f
    private val logo: Bitmap? = try {
        BitmapFactory.decodeResource(resources, R.drawable.splash, BitmapFactory.Options().apply { inSampleSize = 2 })
    } catch (_: Throwable) { null }

    // The screen is drawn in a 210 x 290 box (same numbers as the Flutter version) and scaled to the view size.
    private val gw = 210f
    private val gh = 290f

    private fun dp(v: Float) = v * resources.displayMetrics.density

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        setMeasuredDimension(dp(181f).toInt(), dp(250f).toInt())
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        anim = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = 2800L * frames.size.coerceAtLeast(1)
            repeatCount = ValueAnimator.INFINITE
            interpolator = LinearInterpolator()
            addUpdateListener { t = it.animatedValue as Float; invalidate() }
            start()
        }
    }

    override fun onDetachedFromWindow() {
        anim?.cancel()
        anim = null
        super.onDetachedFromWindow()
    }

    private fun fill(color: Int) { paint.style = Paint.Style.FILL; paint.color = color }
    private fun label(color: Int, size: Float, bold: Boolean, align: Paint.Align = Paint.Align.LEFT) {
        text.color = color; text.textSize = size; text.textAlign = align
        text.typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
    }

    private fun rowTop(f: GFrame, i: Int) = (if (f.logoHeader) 140f else 50f) + i * 46f

    private fun target(f: GFrame): PointF? = when (f.hit) {
        GT.ROW -> PointF(gw / 2, rowTop(f, f.idx) + 21f)
        GT.TOGGLE -> PointF(169f, rowTop(f, f.idx) + 21f)
        GT.DOTS -> PointF(187f, 25f)
        GT.MENU -> PointF(120f, 63f)
        GT.BTN -> PointF(148f, 173f)
        GT.NONE -> null
    }

    override fun onDraw(c: Canvas) {
        val n = frames.size
        if (n == 0) return
        c.save()
        c.scale(width / gw, height / gh)
        c.clipPath(Path().apply { addRoundRect(RectF(0f, 0f, gw, gh), 26f, 26f, Path.Direction.CW) })

        val v = (t * n).coerceIn(0f, n - 0.0001f)
        val fi = v.toInt()
        val p = v - fi
        val f = frames[fi]
        val tapping = p > .5f && p < .72f

        fill(0xFF101112.toInt())
        c.drawRect(0f, 0f, gw, gh, paint)

        // header
        label(Color.WHITE, 15f, true)
        c.drawText("←", 12f, 32f, text)
        label(Color.WHITE, 13.5f, true)
        c.drawText(f.header, 36f, 32f, text)
        if (f.dots) {
            if (f.hit == GT.DOTS && tapping) { fill(0x3DFFFFFF); c.drawCircle(187f, 25f, 13f, paint) }
            fill(Color.WHITE)
            c.drawCircle(187f, 18f, 2.2f, paint); c.drawCircle(187f, 25f, 2.2f, paint); c.drawCircle(187f, 32f, 2.2f, paint)
        }

        // App info header: real logo + real name
        if (f.logoHeader) {
            if (logo != null) c.drawBitmap(logo, null, RectF(78f, 44f, 132f, 98f), paint)
            label(Color.WHITE, 15f, true, Paint.Align.CENTER)
            c.drawText("Study Shield", gw / 2, 116f, text)
            label(0xFF9A9D9B.toInt(), 10f, false, Paint.Align.CENTER)
            c.drawText("Version 1.0.2", gw / 2, 130f, text)
        }

        // rows
        f.rows.forEachIndexed { i, r ->
            val top = rowTop(f, i)
            val hl = f.hit == GT.ROW && f.idx == i && tapping
            fill(if (hl) 0xFF353837.toInt() else 0xFF1B1C1C.toInt())
            c.drawRoundRect(RectF(10f, top, 200f, top + 42f), 12f, 12f, paint)
            var x = 20f
            if (r.logo && logo != null) { c.drawBitmap(logo, null, RectF(20f, top + 9f, 44f, top + 33f), paint); x = 52f }
            label(Color.WHITE, 12.5f, true)
            c.drawText(r.text, x, if (r.sub.isEmpty()) top + 26f else top + 19f, text)
            if (r.sub.isNotEmpty()) { label(0xFF9A9D9B.toInt(), 9.5f, false); c.drawText(r.sub, x, top + 33f, text) }
            if (r.toggle) {
                val on = r.on || (f.hit == GT.TOGGLE && f.idx == i && p > .6f)
                fill(if (on) 0xFF7ED957.toInt() else 0xFF555857.toInt())
                c.drawRoundRect(RectF(150f, top + 11f, 188f, top + 31f), 10f, 10f, paint)
                fill(Color.WHITE)
                c.drawCircle(if (on) 178f else 160f, top + 21f, 8f, paint)
            }
        }

        // 3-dots popup menu
        if (f.menu != null) {
            fill(if (f.hit == GT.MENU && tapping) 0xFF454848.toInt() else 0xFF2F3030.toInt())
            c.drawRoundRect(RectF(40f, 44f, 200f, 82f), 10f, 10f, paint)
            label(Color.WHITE, 11.5f, false)
            c.drawText(f.menu, 52f, 67f, text)
        }

        // system dialog (Restricted setting / Allow)
        if (f.dialogTitle != null) {
            fill(Color.argb(150, 0, 0, 0))
            c.drawRect(0f, 0f, gw, gh, paint)
            fill(0xFF2A2C2B.toInt())
            c.drawRoundRect(RectF(18f, 90f, 192f, 200f), 16f, 16f, paint)
            label(Color.WHITE, 12.5f, true)
            c.drawText(f.dialogTitle, 30f, 116f, text)
            val hot = f.hit == GT.BTN && tapping
            fill(if (hot) 0xFF7ED957.toInt() else 0xFF1F2A1F.toInt())
            c.drawRoundRect(RectF(116f, 158f, 180f, 188f), 15f, 15f, paint)
            label(if (hot) 0xFF0B1A06.toInt() else 0xFF7ED957.toInt(), 12f, true, Paint.Align.CENTER)
            c.drawText(f.dialogBtn ?: "OK", 148f, 177f, text)
        }

        // "done" pill
        if (f.done != null) {
            fill(0xFF2A2C2B.toInt())
            c.drawRoundRect(RectF(14f, 240f, 196f, 270f), 15f, 15f, paint)
            label(0xFFC9F5B3.toInt(), 11.5f, false, Paint.Align.CENTER)
            c.drawText(f.done, gw / 2, 259f, text)
        }

        // the finger
        val tgt = target(f)
        if (tgt != null) {
            val prev = if (fi == 0) PointF(gw / 2, gh - 14f) else (target(frames[fi - 1]) ?: PointF(gw / 2, gh / 2))
            val k = (p / .42f).coerceIn(0f, 1f)
            val mv = k * k * (3f - 2f * k)
            val x = prev.x + (tgt.x - prev.x) * mv
            val y = prev.y + (tgt.y - prev.y) * mv
            val r = if (tapping) 18f * .8f else 18f
            fill(Color.argb(if (tapping) 140 else 80, 255, 255, 255))
            c.drawCircle(x, y, r, paint)
            paint.style = Paint.Style.STROKE; paint.strokeWidth = 2f; paint.color = Color.WHITE
            c.drawCircle(x, y, r, paint)
        }

        // screen border
        paint.style = Paint.Style.STROKE; paint.strokeWidth = 5f; paint.color = 0xFF2A2C2B.toInt()
        c.drawRoundRect(RectF(2.5f, 2.5f, gw - 2.5f, gh - 2.5f), 24f, 24f, paint)
        paint.style = Paint.Style.FILL
        c.restore()
    }
}
