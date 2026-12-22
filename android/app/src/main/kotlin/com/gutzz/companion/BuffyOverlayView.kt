package com.gutzz.companion

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils
import android.view.Choreographer
import android.view.View
import kotlin.math.min
import kotlin.math.sin

/**
 * Transparent full-screen view that draws Buffy (pixel art, same map as the
 * Flutter mascot) at a fixed spot the user picked, with a large bold speech
 * bubble above her.
 *
 * She does not walk. Only a small idle bob and a blink keep her alive. All
 * touches pass through; a separate small window handles taps and drags.
 */
class BuffyOverlayView(context: Context) : View(context), Choreographer.FrameCallback {
    private val density = resources.displayMetrics.density
    private val unit = 5.0f * density
    private val mascotW = 20 * unit
    private val mascotH = 19 * unit

    private val pixelPaint = Paint().apply { isAntiAlias = false }
    private val bubbleFill = Paint().apply {
        isAntiAlias = true
        color = Color.parseColor("#F2131A12")
    }
    private val bubbleEdge = Paint().apply {
        isAntiAlias = true
        style = Paint.Style.STROKE
        strokeWidth = 3f * density
        strokeJoin = Paint.Join.ROUND
        color = Color.parseColor("#74B955")
    }
    private val bubbleTail = Paint().apply {
        isAntiAlias = true
        color = Color.parseColor("#F2131A12")
    }
    private val bubbleTailEdge = Paint().apply {
        isAntiAlias = true
        style = Paint.Style.STROKE
        strokeWidth = 3f * density
        color = Color.parseColor("#74B955")
    }
    private val textPaint = TextPaint().apply {
        isAntiAlias = true
        color = Color.parseColor("#F6FFF0")
        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        textSize = 22f * density
        setShadowLayer(2f * density, 0f, density, Color.parseColor("#B0000000"))
    }

    private var screenW = 0
    private var screenH = 0
    private var clockStart = 0L
    private var phase = 0f
    private var bubbleText: String? = null
    private var bubbleUntil = 0L
    private var blinkUntil = 0L
    private var nextBlink = 0L
    private var lastDrawNs = 0L
    private var looping = false

    /** Base body colour, chosen by the user. */
    private var baseColor = Color.parseColor("#74B955")

    /** Where the mascot stands. The touch window uses these numbers too. */
    var anchorX = 0f
        private set
    var anchorY = 0f
        private set

    fun configure(width: Int, height: Int, xPercent: Float = 0.5f, yPercent: Float = 0.88f) {
        screenW = width
        screenH = height
        placeAt(
            (xPercent * width).coerceIn(minX(), maxX()),
            (yPercent * height).coerceIn(minY(), maxY()),
        )
        clockStart = System.currentTimeMillis()
        nextBlink = clockStart + 2_400L
    }

    /** Moves the mascot. Keeps her fully on the screen. */
    fun placeAt(x: Float, y: Float) {
        if (screenW <= 0 || screenH <= 0) {
            anchorX = x
            anchorY = y
            return
        }
        anchorX = x.coerceIn(minX(), maxX())
        anchorY = y.coerceIn(minY(), maxY())
        invalidate()
    }

    fun setBodyColor(color: Int) {
        baseColor = color
        bubbleEdge.color = color
        bubbleTailEdge.color = color
        invalidate()
    }

    private fun minX() = mascotW / 2 + 8 * density
    private fun maxX() = (screenW - mascotW / 2 - 8 * density).coerceAtLeast(minX())
    private fun minY() = 110 * density + mascotH / 2
    private fun maxY() = (screenH - 40 * density - mascotH / 2).coerceAtLeast(minY())

    fun setBubble(text: String, seconds: Int) {
        bubbleText = text.trim().take(200)
        bubbleUntil = System.currentTimeMillis() + seconds * 1000L
        invalidate()
    }

    fun clearBubble() {
        bubbleText = null
        invalidate()
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        if (!looping) {
            looping = true
            lastDrawNs = 0L
            Choreographer.getInstance().postFrameCallback(this)
        }
    }

    override fun onDetachedFromWindow() {
        looping = false
        Choreographer.getInstance().removeFrameCallback(this)
        super.onDetachedFromWindow()
    }

    override fun doFrame(frameTimeNanos: Long) {
        if (!looping) return
        val now = System.currentTimeMillis()
        if (bubbleText != null && now > bubbleUntil) bubbleText = null

        // Idle only: a slow bob and an occasional blink. No walking.
        phase = ((now - clockStart) / 1000f) * 1.8f
        if (now > nextBlink) {
            blinkUntil = now + 160L
            nextBlink = now + 2_400L + (Math.random() * 2_600L).toLong()
        }

        if (frameTimeNanos - lastDrawNs >= 32_000_000L) {
            lastDrawNs = frameTimeNanos
            invalidate()
        }
        Choreographer.getInstance().postFrameCallback(this)
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        if (screenW <= 0) return
        val bob = sin(phase) * 1.6f * density
        val blinking = System.currentTimeMillis() < blinkUntil
        val outline = shade(baseColor, Color.BLACK, 0.45f)
        val bodyDark = shade(baseColor, Color.BLACK, 0.2f)
        val pale = shade(baseColor, Color.WHITE, 0.55f)

        canvas.save()
        canvas.translate(anchorX, anchorY + bob)
        val left = -mascotW / 2f
        val top = -mascotH / 2f
        for (y in rows.indices) {
            val row = rows[y]
            for (x in row.indices) {
                val ch = row[x]
                // The two eye rows use K. Skip them while blinking.
                if (blinking && ch == 'K' && y in 6..7) continue
                val color = when (ch) {
                    'O' -> outline
                    'G' -> baseColor
                    'D' -> bodyDark
                    'L' -> pale
                    'K' -> INK
                    'B' -> BOARD
                    else -> null
                } ?: continue
                pixelPaint.color = color
                canvas.drawRect(
                    left + x * unit,
                    top + y * unit,
                    left + (x + 1) * unit + 0.5f,
                    top + (y + 1) * unit + 0.5f,
                    pixelPaint
                )
            }
        }
        canvas.restore()

        drawBubble(canvas)
    }

    private fun drawBubble(canvas: Canvas) {
        val text = bubbleText ?: return
        val padH = 20 * density
        val padV = 16 * density
        val maxBubble = min(screenW - 32 * density, 420 * density)
        val maxText = (maxBubble - 2 * padH).toInt().coerceAtLeast(80)
        // Hug short lines, wrap long ones: no wide empty bar for "Hi!".
        val layoutWidth = min(textPaint.measureText(text).toInt() + 2, maxText)
            .coerceAtLeast(40)
        val layout = StaticLayout.Builder
            .obtain(text, 0, text.length, textPaint, layoutWidth)
            .setAlignment(Layout.Alignment.ALIGN_CENTER)
            .setMaxLines(5)
            .setLineSpacing(2 * density, 1f)
            .setEllipsize(TextUtils.TruncateAt.END)
            .build()
        val bw = layout.width + 2 * padH
        val bh = layout.height + 2 * padV
        var bx = anchorX - bw / 2f
        val margin = 12 * density
        val maxBx = (screenW - bw - margin).coerceAtLeast(margin)
        bx = bx.coerceIn(margin, maxBx)
        var by = anchorY - mascotH / 2f - bh - 14 * density
        if (by < 40 * density) by = anchorY + mascotH / 2f + 14 * density

        val rect = RectF(bx, by, bx + bw, by + bh)
        val radius = 18 * density
        canvas.drawRoundRect(rect, radius, radius, bubbleFill)
        canvas.drawRoundRect(rect, radius, radius, bubbleEdge)

        // Small tail from the bubble toward the mascot.
        if (by + bh <= anchorY - mascotH / 2f) {
            val lo = bx + radius
            val hi = bx + bw - radius
            // Short lines make the bubble narrow: keep the tail in the middle.
            val cx = if (hi > lo) anchorX.coerceIn(lo, hi) else bx + bw / 2f
            val tail = android.graphics.Path()
            tail.moveTo(cx - 9 * density, by + bh - 1)
            tail.lineTo(cx, by + bh + 12 * density)
            tail.lineTo(cx + 9 * density, by + bh - 1)
            tail.close()
            canvas.drawPath(tail, bubbleTail)
            canvas.drawPath(tail, bubbleTailEdge)
        }

        canvas.save()
        canvas.translate(bx + padH, by + padV)
        layout.draw(canvas)
        canvas.restore()
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        setMeasuredDimension(
            View.MeasureSpec.getSize(widthMeasureSpec),
            View.MeasureSpec.getSize(heightMeasureSpec)
        )
    }

    companion object {
        private val INK = Color.parseColor("#141414")
        private val BOARD = Color.parseColor("#8E8E8E")

        /** Blends [color] toward [target] by [fraction] (0..1). */
        private fun shade(color: Int, target: Int, fraction: Float): Int {
            val r = (Color.red(color) + (Color.red(target) - Color.red(color)) * fraction)
            val g = (Color.green(color) + (Color.green(target) - Color.green(color)) * fraction)
            val b = (Color.blue(color) + (Color.blue(target) - Color.blue(color)) * fraction)
            return Color.rgb(r.toInt(), g.toInt(), b.toInt())
        }

        private val rows = listOf(
            "....OOOOOOOOOOOO....",
            "...OGGGGGGGGGGGGO...",
            "..OGGGGGGGGGGGGGGO..",
            "..OLLLLLLLLLLLLLLO..",
            "..OGGGGGGGGGGGGGGO..",
            "..OGGLLLLGGGLLLLGO..",
            "..OGGLKKLGGGLKKLGO..",
            "..OGGLKKLGGGLKKLGO..",
            "..OGGLLLLGGGLLLLGO..",
            "..OGGGGGGGDDGGGGGO..",
            "..OGGGGGGGGGGGGGGO..",
            "...OGGGGGGGGGGGGO...",
            "....LLOGGGGGGGGOLL..",
            "...LLLOGGGGGGGGOLLL.",
            "....LLOGGGGGGGGOLL..",
            "......OGGGGGGGGO....",
            ".......LLL..LLL.....",
            ".BBBBBBBBBBBBBBBBBB.",
            "..BB............BB..",
        )
    }
}
