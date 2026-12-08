package com.dichsongngu.dich_song_ngu

// 1.7.6 ĐĂNG NHẬP GOOGLE: màn toàn cửa sổ (Dialog) chứa trang đăng nhập thật của Google trong WebView.
// Cookie đăng nhập ở lại CookieManager của app → trình phát chính thức (cũng là WebView) và TaiTrang dùng chung.
//
// LỖI DỰ KIẾN:
//  DN1 Google chặn trang đăng nhập trong app ("trình duyệt không an toàn", disallowed_useragent) → hiện màn
//      "Google không cho đăng nhập ở đây" + Thử lại; không văng
//  DN2 người dùng bấm X / nút Quay lại → kết quả 'huy'
//  DN3 đăng nhập xong = đã về youtube.com và có SAPISID → đóng, lấy tên + email ở luồng nền
//  DN4 lấy tên/email lỗi → vẫn coi là đã đăng nhập, tên "Tài khoản Google"
//  DN5 không bao giờ ghi cookie hay địa chỉ trang có mã vào hộp đen (chỉ ghi tên máy chủ)
import android.annotation.SuppressLint
import android.app.Activity
import android.app.Dialog
import android.graphics.Color
import android.graphics.Typeface
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.webkit.CookieManager
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import java.net.HttpURLConnection
import java.net.URL

object DangNhapGoogle {
    private const val TRANG = "https://accounts.google.com/ServiceLogin?service=youtube&uilel=3&passive=true&hl=vi" +
        "&continue=https%3A%2F%2Fwww.youtube.com%2Fsignin%3Faction_handle_signin%3Dtrue%26app%3Dm%26hl%3Dvi%26next%3Dhttps%253A%252F%252Fm.youtube.com%252F"
    // Trình duyệt Chrome trên điện thoại (bỏ dấu "wv" của WebView — Google hay chặn dấu này)
    private const val UA = "Mozilla/5.0 (Linux; Android 15; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Mobile Safari/537.36"
    private const val NEN = 0xFF141416.toInt()
    private const val CHU = 0xFFF2F2F2.toInt()
    private const val PHU = 0xFFB8B8BE.toInt()
    private const val VIEN = 0xFF2A2A2E.toInt()

    fun banh(): String? = try { CookieManager.getInstance().getCookie(TaiKhoanYt.GOC) } catch (_: Throwable) { null }

    fun dangXuat() {
        try {
            CookieManager.getInstance().removeAllCookies(null)
            CookieManager.getInstance().flush()
        } catch (_: Throwable) {}
        NhatKy.tt("Tài khoản: đã đăng xuất")
    }

    /** Lấy tên + email (gọi ở luồng nền). */
    fun layThongTin(): Map<String, Any?> {
        val b = banh()
        if (!TaiKhoanYt.coDangNhap(b)) return mapOf("ok" to false)
        val j = goiApi("account/accounts_list", TaiKhoanYt.than(), b)
        val (ten, email) = if (j != null) TaiKhoanYt.docTaiKhoan(j) else ("" to "")
        NhatKy.tt("Tài khoản: lấy thông tin ${if (ten.isNotEmpty()) "được" else "không được (vẫn đăng nhập)"}")   // DN4
        return mapOf("ok" to true, "ten" to ten, "email" to email)
    }

    /** Danh sách kênh theo dõi (luồng nền). */
    fun layKenh(): List<Map<String, String>> {
        val j = goiApi("browse", TaiKhoanYt.than("\"browseId\":\"FEchannels\""), banh()) ?: return emptyList()
        val ds = TaiKhoanYt.docKenh(j)
        NhatKy.tt("Tài khoản: đọc được ${ds.size} kênh theo dõi")
        return ds.map { mapOf("id" to it.id, "ten" to it.ten, "anh" to it.anh) }
    }

    private fun goiApi(duong: String, than: String, b: String?): String? {
        val url = "${TaiKhoanYt.GOC}/youtubei/v1/$duong?prettyPrint=false"
        val c = URL(url).openConnection() as HttpURLConnection
        return try {
            c.connectTimeout = 15_000; c.readTimeout = 20_000
            c.requestMethod = "POST"; c.doOutput = true
            c.setRequestProperty("Content-Type", "application/json")
            c.setRequestProperty("User-Agent", NguonYoutube.UA)
            TaiKhoanYt.dauThem(url, b, batBuoc = true).forEach { (k, v) -> c.setRequestProperty(k, v) }
            c.outputStream.use { it.write(than.toByteArray()) }
            val ma = c.responseCode
            if (ma != 200) { NhatKy.loi("Tài khoản: $duong trả mã $ma"); null }
            else c.inputStream.bufferedReader().use { it.readText() }
        } catch (e: Exception) { NhatKy.loi("Tài khoản: $duong lỗi ${e.javaClass.simpleName}"); null }
        finally { c.disconnect() }
    }

    private fun dp(a: Activity, v: Int) = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v.toFloat(), a.resources.displayMetrics).toInt()

    /** Mở màn đăng nhập. xong(kết quả): 'ok' | 'huy' | 'chan'. */
    @SuppressLint("SetJavaScriptEnabled")
    fun mo(a: Activity, xong: (String) -> Unit) {
        var daBao = false
        fun bao(kq: String) { if (!daBao) { daBao = true; NhatKy.tt("Tài khoản: đăng nhập → $kq"); xong(kq) } }

        val d = Dialog(a, android.R.style.Theme_DeviceDefault_NoActionBar)
        val goc = LinearLayout(a).apply { orientation = LinearLayout.VERTICAL; setBackgroundColor(NEN); fitsSystemWindows = true }

        // thanh trên: X · khoá · tên máy chủ
        val dau = LinearLayout(a).apply { gravity = Gravity.CENTER_VERTICAL; setPadding(dp(a, 4), 0, dp(a, 12), 0) }
        val dong = ImageButton(a).apply {
            setImageResource(android.R.drawable.ic_menu_close_clear_cancel); setColorFilter(CHU)
            background = null; contentDescription = "Đóng"
            layoutParams = LinearLayout.LayoutParams(dp(a, 48), dp(a, 48))
        }
        val tenMay = TextView(a).apply { setTextColor(CHU); textSize = 16f; typeface = Typeface.DEFAULT_BOLD; text = "accounts.google.com"; maxLines = 1 }
        dau.addView(dong); dau.addView(tenMay)
        val tienDo = ProgressBar(a, null, android.R.attr.progressBarStyleHorizontal).apply {
            isIndeterminate = true; layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(a, 3))
        }
        val vach = View(a).apply { setBackgroundColor(VIEN); layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 1) }

        val khung = FrameLayout(a).apply { layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f) }
        val web = WebView(a)
        // màn DN1: Google chặn
        val chan = LinearLayout(a).apply {
            orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER; visibility = View.GONE; setPadding(dp(a, 24), 0, dp(a, 24), 0)
            addView(TextView(a).apply { setTextColor(CHU); textSize = 17f; gravity = Gravity.CENTER; text = "Google không cho đăng nhập ở đây" })
            addView(Button(a).apply {
                text = "Thử lại"; setTextColor(CHU); isAllCaps = false; textSize = 15f
                setBackgroundColor(Color.TRANSPARENT)
                layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, dp(a, 48)).apply { topMargin = dp(a, 16) }
                setOnClickListener { web.visibility = View.VISIBLE; (parent as View).visibility = View.GONE; tenMay.text = "accounts.google.com"; web.loadUrl(TRANG) }
            })
        }
        khung.addView(web, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        khung.addView(chan, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        goc.addView(dau, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(a, 52)))
        goc.addView(tienDo); goc.addView(vach); goc.addView(khung)

        val cm = CookieManager.getInstance()
        cm.setAcceptCookie(true); cm.setAcceptThirdPartyCookies(web, true)
        web.settings.apply {
            javaScriptEnabled = true; domStorageEnabled = true; userAgentString = UA
            setSupportMultipleWindows(false)
        }
        // bỏ header X-Requested-With (dấu hiệu WebView) nếu máy hỗ trợ
        try {
            if (androidx.webkit.WebViewFeature.isFeatureSupported(androidx.webkit.WebViewFeature.REQUESTED_WITH_HEADER_ALLOW_LIST))
                androidx.webkit.WebSettingsCompat.setRequestedWithHeaderOriginAllowList(web.settings, emptySet())
        } catch (_: Throwable) {}

        fun hienChan() { web.visibility = View.GONE; chan.visibility = View.VISIBLE; tienDo.visibility = View.GONE; tenMay.text = "Đăng nhập"; NhatKy.loi("Tài khoản: Google chặn trang đăng nhập trong app") }
        fun kiem(url: String?): Boolean {
            val u = url ?: return false
            val host = try { URL(u).host } catch (_: Exception) { "" }
            if ("disallowed_useragent" in u || "/signin/rejected" in u || "deniedsigninrejected" in u.lowercase()) { hienChan(); return true }   // DN1
            if (host.endsWith("youtube.com") && TaiKhoanYt.coDangNhap(banh())) {                                                    // DN3
                cm.flush(); d.dismiss(); bao("ok"); return true
            }
            return false
        }
        web.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(v: WebView, r: WebResourceRequest) = kiem(r.url.toString())
            override fun onPageStarted(v: WebView, url: String?, f: android.graphics.Bitmap?) {
                tienDo.visibility = View.VISIBLE
                try { tenMay.text = URL(url).host } catch (_: Exception) {}
                kiem(url)
            }
            override fun onPageFinished(v: WebView, url: String?) {
                tienDo.visibility = View.GONE
                if (kiem(url)) return
                // trang báo "trình duyệt không an toàn" không đổi địa chỉ → đọc chữ trên trang
                v.evaluateJavascript("(document.body&&document.body.innerText||'').slice(0,4000)") { s ->
                    val t = s.lowercase()
                    if ("may not be secure" in t || "không an toàn" in t || "disallowed_useragent" in t) hienChan()
                }
            }
        }
        dong.setOnClickListener { d.dismiss() }
        d.setOnDismissListener {
            try { web.stopLoading(); web.destroy() } catch (_: Throwable) {}
            Handler(Looper.getMainLooper()).post { bao("huy") }   // DN2 (ok đã báo trước đó thì bỏ qua)
        }
        d.setContentView(goc)
        d.window?.apply {
            setLayout(WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT)
            setBackgroundDrawableResource(android.R.color.transparent)
            statusBarColor = NEN; navigationBarColor = NEN
        }
        NhatKy.tt("Tài khoản: mở trang đăng nhập")
        d.show()
        web.loadUrl(TRANG)
    }
}
