package com.dichsongngu.dich_song_ngu

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.util.TypedValue
import android.view.MotionEvent
import android.view.View

/** Một cột của bộ chỉnh âm thanh trên khung nổi: vạch đo mức âm (xanh→vàng→đỏ) + nấc kéo âm lượng. */
class CotAmThanh(ctx: Context, private val nhan: String, private val khiDoi: (Float) -> Unit) : View(ctx) {
    // Màu của cột
    private val mauNen = Color.argb(90, 255, 255, 255)
    private val mauXanh = Color.rgb(48, 190, 120)
    private val mauVang = Color.rgb(255, 194, 51)
    private val mauDo = Color.rgb(235, 80, 85)
    private val mauNac = Color.WHITE

    private fun dp(v: Float) = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, resources.displayMetrics)
    private val but = Paint(Paint.ANTI_ALIAS_FLAG)
    private val chu = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE; textSize = dp(11f); textAlign = Paint.Align.CENTER }
    private val r = RectF()

    var giaTri = 1f; private set      // âm lượng 0..1
    var muc = 0f; private set         // mức âm đang phát 0..1

    fun datGiaTri(v: Float) { giaTri = v.coerceIn(0f, 1f); invalidate() }
    fun datMuc(v: Float) { muc = TronAm.muot(muc, v.coerceIn(0f, 1f)); invalidate() }

    override fun onMeasure(w: Int, h: Int) = setMeasuredDimension(dp(56f).toInt(), dp(130f).toInt())

    override fun onDraw(c: Canvas) {
        val tren = dp(16f); val duoi = height - dp(16f); val giua = width / 2f
        val rongVach = dp(10f)
        // nền vạch đo
        r.set(giua - rongVach / 2, tren, giua + rongVach / 2, duoi)
        but.color = mauNen; c.drawRoundRect(r, rongVach / 2, rongVach / 2, but)
        // mức âm (cao tới đâu tô tới đó, đổi màu theo độ to)
        val caoMuc = (duoi - tren) * muc
        if (caoMuc > 1) {
            r.set(giua - rongVach / 2, duoi - caoMuc, giua + rongVach / 2, duoi)
            but.color = if (muc > 0.9f) mauDo else if (muc > 0.7f) mauVang else mauXanh
            c.drawRoundRect(r, rongVach / 2, rongVach / 2, but)
        }
        // nấc kéo âm lượng
        val y = duoi - (duoi - tren) * giaTri
        but.color = mauNac; r.set(giua - dp(16f), y - dp(3f), giua + dp(16f), y + dp(3f))
        c.drawRoundRect(r, dp(3f), dp(3f), but)
        c.drawText("${(giaTri * 100).toInt()}%", giua, tren - dp(4f), chu)
        c.drawText(nhan, giua, height - dp(3f), chu)
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(e: MotionEvent): Boolean {
        if (e.action == MotionEvent.ACTION_DOWN || e.action == MotionEvent.ACTION_MOVE || e.action == MotionEvent.ACTION_UP) {
            parent?.requestDisallowInterceptTouchEvent(true)
            val tren = dp(16f); val duoi = height - dp(16f)
            datGiaTri((duoi - e.y) / (duoi - tren))
            if (e.action == MotionEvent.ACTION_UP || e.action == MotionEvent.ACTION_MOVE) khiDoi(giaTri)
            return true
        }
        return super.onTouchEvent(e)
    }
}
