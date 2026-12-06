package com.dichsongngu.dich_song_ngu

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView

/** Khung phụ đề nổi trên mọi app. Kéo để di chuyển, chạm × để tắt. */
class KhungNoi(
    private val ctx: Context,
    private val khiDong: () -> Unit,
    private val khiBamLoa: (Boolean) -> Unit = {},
    private val khiTron: (goc: Float?, doc: Float?) -> Unit = { _, _ -> },
    private val khiMoTron: (Boolean) -> Unit = {},
) {
    // Màu và kích thước của khung nổi
    private val mauNen = Color.argb(200, 0, 0, 0)
    private val mauGoc = Color.WHITE
    private val mauDich = Color.rgb(255, 194, 51)
    private val mauPhu = Color.rgb(170, 170, 170)

    private val wm = ctx.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val dm = ctx.resources.displayMetrics
    private fun dp(v: Float) = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, dm).toInt()

    private val tvTrangThai = TextView(ctx).apply { setTextColor(mauPhu); textSize = 11f; gravity = Gravity.CENTER_VERTICAL; maxLines = 2 }
    private val tvGoc = TextView(ctx).apply { setTextColor(mauGoc); gravity = Gravity.CENTER }
    private val tvDich = TextView(ctx).apply { setTextColor(mauDich); gravity = Gravity.CENTER; setTypeface(typeface, Typeface.BOLD) }
    private var loaBat = false
    private val nutLoa = TextView(ctx).apply {
        textSize = 16f; gravity = Gravity.CENTER; visibility = View.GONE
        setOnClickListener { loaBat = !loaBat; text = if (loaBat) "🔊" else "🔇"; khiBamLoa(loaBat) }
    }
    // Bộ chỉnh âm thanh 2 cột (ẩn, chạm 🎚 để mở)
    private val cotGoc = CotAmThanh(ctx, "Tiếng gốc") { v -> khiTron(v, null) }
    private val cotDoc = CotAmThanh(ctx, "Giọng dịch") { v -> khiTron(null, v) }
    private val boTron = LinearLayout(ctx).apply {
        orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER; visibility = View.GONE
        setPadding(0, dp(6f), 0, 0)
        addView(cotGoc); addView(View(ctx), LinearLayout.LayoutParams(dp(24f), 1)); addView(cotDoc)
    }
    private val nutTron = TextView(ctx).apply {
        text = "🎚"; textSize = 16f; gravity = Gravity.CENTER
        setOnClickListener { val mo = boTron.visibility != View.VISIBLE; boTron.visibility = if (mo) View.VISIBLE else View.GONE; NhatKy.tt("Bộ chỉnh trên khung nổi: $mo"); khiMoTron(mo) }
    }
    val dangMoTron get() = boTron.visibility == View.VISIBLE
    private val goc: FrameLayout
    private val tham: WindowManager.LayoutParams
    private var dangHien = false

    init {
        val nutDong = TextView(ctx).apply {
            text = "✕"; setTextColor(Color.WHITE); textSize = 16f; gravity = Gravity.CENTER
            setOnClickListener { NhatKy.tt("Bấm × trên khung nổi"); khiDong() }
        }
        // Hàng nút riêng ở trên cùng: nút không bao giờ đè lên chữ phụ đề (1.5.0 nút 🔊 🎚 ✕ nổi đè lên dòng gốc/dòng dịch)
        val hangNut = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
            addView(nutLoa, LinearLayout.LayoutParams(dp(40f), dp(32f)))
            addView(nutTron, LinearLayout.LayoutParams(dp(40f), dp(32f)))
            addView(tvTrangThai, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply { leftMargin = dp(4f); rightMargin = dp(4f) })
            addView(nutDong, LinearLayout.LayoutParams(dp(40f), dp(32f)))
        }
        val cot = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(8f), dp(2f), dp(8f), dp(10f))
            background = GradientDrawable().apply { setColor(mauNen); cornerRadius = dp(14f).toFloat() }
            addView(hangNut); addView(tvGoc); addView(tvDich); addView(boTron)
        }
        goc = FrameLayout(ctx).apply { addView(cot) }
        val loai = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE
        tham = WindowManager.LayoutParams(
            (dm.widthPixels * 0.94).toInt(), WindowManager.LayoutParams.WRAP_CONTENT, loai,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = (dm.widthPixels * 0.03).toInt()
            y = dm.heightPixels - dp(230f)      // nằm trên thanh điều hướng
        }
        keoTha()
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun keoTha() {
        var y0 = 0; var x0 = 0; var cham0X = 0f; var cham0Y = 0f
        goc.setOnTouchListener { _, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> { x0 = tham.x; y0 = tham.y; cham0X = e.rawX; cham0Y = e.rawY; true }
                MotionEvent.ACTION_MOVE -> {
                    val cao = goc.height.coerceAtLeast(dp(60f))
                    tham.y = (y0 + (e.rawY - cham0Y)).toInt().coerceIn(0, (dm.heightPixels - cao).coerceAtLeast(0))
                    tham.x = (x0 + (e.rawX - cham0X)).toInt().coerceIn(-tham.width / 2, dm.widthPixels - tham.width / 2)
                    if (dangHien) wm.updateViewLayout(goc, tham)
                    true
                }
                else -> false
            }
        }
    }

    /** Hiện nút loa (bật/tắt đọc to) khi có tính năng đọc. */
    fun hienLoa(co: Boolean, bat: Boolean) {
        nutLoa.visibility = if (co) View.VISIBLE else View.GONE
        loaBat = bat; nutLoa.text = if (bat) "🔊" else "🔇"
    }

    fun datCo(co: Float) {
        tvDich.textSize = co
        tvGoc.textSize = co * 0.8f
    }

    fun hien() {
        if (dangHien) return
        wm.addView(goc, tham); dangHien = true
        NhatKy.tt("Hiện khung nổi")
    }

    fun an() {
        if (!dangHien) return
        try { wm.removeView(goc) } catch (e: Throwable) { NhatKy.loi("Gỡ khung", e) }
        dangHien = false
    }

    /** Cập nhật 2 cột: âm lượng (0..1) và mức âm đang phát (0..1). */
    fun capNhatTron(goc: Float, doc: Float, mucGoc: Float, mucDoc: Float) {
        cotGoc.datGiaTri(goc); cotDoc.datGiaTri(doc); cotGoc.datMuc(mucGoc); cotDoc.datMuc(mucDoc)
    }

    fun trangThai(s: String) { tvTrangThai.text = s; tvTrangThai.visibility = if (s.isEmpty()) View.INVISIBLE else View.VISIBLE }   // INVISIBLE: giữ chỗ để nút ✕ luôn ở góc phải
    fun goc(s: String) { tvGoc.text = s }
    fun dich(s: String) { tvDich.text = s }
}
