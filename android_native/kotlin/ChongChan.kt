package com.dichsongngu.dich_song_ngu

// 1.7.4.1 CHỐNG CHẶN "xác minh không phải robot" (hướng A đã chọn).
// Chuyển thể từ NewPipe (app/src/main/java/org/schabi/newpipe/util/potoken/, commit f707a68, 05/12/2026),
// giấy phép GPL-3.0 như dự án này. Thay RxJava bằng CountDownLatch, nanojson bằng org.json, okio bằng java.util.Base64.
//
// Cách chạy: một WebView ẩn (không vào mạng) chạy BotGuard — chính bước kiểm tra ngầm mà trình phát chính thức
// vẫn làm — để lấy "poToken". Thư viện NewPipe Extractor gửi kèm poToken khi lấy luồng video → máy chủ không coi
// là robot nữa.
//  CC1 tạo máy một lần, dùng lại tới khi hết hạn (trừ 10 phút cho chắc)     CC2 lỗi lần đầu → tạo lại từ đầu 1 lần
//  CC3 WebView của máy hỏng / quá 20 giây → trả null, app vẫn chạy như cũ (không văng)
//  CC4 ghi hộp đen từng bước (bản phát hành không ghi gì)

import android.annotation.SuppressLint
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.webkit.ConsoleMessage
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebView
import org.json.JSONArray
import org.json.JSONObject
import org.schabi.newpipe.extractor.NewPipe
import org.schabi.newpipe.extractor.services.youtube.InnertubeClientRequestInfo
import org.schabi.newpipe.extractor.services.youtube.PoTokenProvider
import org.schabi.newpipe.extractor.services.youtube.PoTokenResult
import org.schabi.newpipe.extractor.services.youtube.YoutubeParsingHelper
import java.time.Instant
import java.util.Base64
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class LoiPoToken(m: String) : Exception(m)
class WebViewHong(m: String) : Exception(m)

fun loiTuJs(e: String): Exception = if (e.contains("SyntaxError")) WebViewHong(e) else LoiPoToken(e)

/** Đổi dữ liệu theo đúng cách BotGuard cần (giống JavaScriptUtil.kt của NewPipe). */
object DoiPoToken {
    fun giaiThuThach(tho: String): String {
        val tron = JSONArray(tho)
        val d = if (tron.length() > 1 && tron.opt(1) is String) JSONArray(goRoi(tron.getString(1))) else tron.getJSONArray(0)
        fun chuoiDau(i: Int): Any? = d.optJSONArray(i)?.let { a -> (0 until a.length()).map { a.opt(it) }.firstOrNull { it is String } }
        val js = JSONObject()
            .put("privateDoNotAccessOrElseSafeScriptWrappedValue", chuoiDau(1) ?: JSONObject.NULL)
            .put("privateDoNotAccessOrElseTrustedResourceUrlWrappedValue", chuoiDau(2) ?: JSONObject.NULL)
        return JSONObject()
            .put("messageId", d.getString(0))
            .put("interpreterJavascript", js)
            .put("interpreterHash", d.getString(3))
            .put("program", d.getString(4))
            .put("globalName", d.getString(5))
            .put("clientExperimentsStateBlob", d.getString(7))
            .toString()
    }

    fun giaiMaToanVen(tho: String): Pair<String, Long> {
        val a = JSONArray(tho)
        return mangU8(b64(a.getString(0))) to a.getLong(1)
    }

    fun chuoiSangU8(s: String) = mangU8(s.toByteArray())

    fun u8SangBase64(u8: String): String =
        Base64.getEncoder().encodeToString(u8.split(",").map { it.trim().toInt().toByte() }.toByteArray())
            .replace('+', '-').replace('/', '_')

    private fun goRoi(s: String) = String(b64(s).map { (it + 97).toByte() }.toByteArray())
    private fun mangU8(b: ByteArray) = "new Uint8Array([" + b.joinToString(",") { (it.toInt() and 0xff).toString() } + "])"
    private fun b64(s: String): ByteArray = try {
        Base64.getDecoder().decode(s.replace('-', '+').replace('_', '/').replace('.', '='))
    } catch (e: IllegalArgumentException) { throw LoiPoToken("Không giải được base64") }
}

/** WebView ẩn chạy BotGuard. Mọi thao tác WebView ở luồng chính; hàm gọi từ ngoài chờ bằng CountDownLatch. */
@SuppressLint("SetJavaScriptEnabled")
class MayPoToken private constructor(ctx: Context) {
    private val wv = WebView(ctx)
    private val main = Handler(Looper.getMainLooper())
    @Volatile private var loiKhoiTao: Throwable? = null
    private val xongKhoiTao = CountDownLatch(1)
    private val dangCho = HashMap<String, Pair<CountDownLatch, Array<Any?>>>()
    private lateinit var hetHan: Instant

    init {
        wv.settings.javaScriptEnabled = true
        if (Build.VERSION.SDK_INT >= 26) wv.settings.safeBrowsingEnabled = false
        wv.settings.userAgentString = UA
        wv.settings.blockNetworkLoads = true   // WebView không cần vào mạng, việc mạng do app làm
        wv.addJavascriptInterface(this, JS)
        wv.webChromeClient = object : WebChromeClient() {
            override fun onConsoleMessage(m: ConsoleMessage): Boolean {
                if (m.message().contains("Uncaught")) {
                    val e = WebViewHong("\"${m.message()}\", ${m.sourceId()} (${m.lineNumber()})")
                    loiKhoi(e)
                    xongHet(e)
                }
                return super.onConsoleMessage(m)
            }
        }
    }

    private fun napTrang(ctx: Context) {
        val html = ctx.resources.openRawResource(R.raw.po_token).bufferedReader().use { it.readText() }
        wv.loadDataWithBaseURL("https://www.youtube.com", html.replaceFirst("</script>", "\n$JS.downloadAndRunBotguard()</script>"), "text/html", "utf-8", null)
    }

    @JavascriptInterface
    fun downloadAndRunBotguard() {
        goiMay("https://www.youtube.com/api/jnn/v1/Create", "[ \"$KHOA_YC\" ]") { body ->
            val d = DoiPoToken.giaiThuThach(body)
            wv.evaluateJavascript("""try {
                data = $d
                runBotGuard(data).then(function (result) {
                    this.webPoSignalOutput = result.webPoSignalOutput
                    $JS.onRunBotguardResult(result.botguardResponse)
                }, function (error) { $JS.onJsInitializationError(error + "\n" + error.stack) })
            } catch (error) { $JS.onJsInitializationError(error + "\n" + error.stack) }""", null)
        }
    }

    @JavascriptInterface
    fun onJsInitializationError(e: String) = loiKhoi(loiTuJs(e))

    @JavascriptInterface
    fun onRunBotguardResult(bg: String) {
        goiMay("https://www.youtube.com/api/jnn/v1/GenerateIT", "[ \"$KHOA_YC\", \"$bg\" ]") { body ->
            val (tv, giay) = DoiPoToken.giaiMaToanVen(body)
            hetHan = Instant.now().plusSeconds(giay - 600)
            wv.evaluateJavascript("this.integrityToken = $tv") { xongKhoiTao.countDown() }
        }
    }

    /** Tạo poToken cho [ma] (mã video hoặc visitorData). Gọi ở luồng nền, chờ tối đa 15 giây. */
    fun tao(ma: String): String {
        val l = CountDownLatch(1); val kq = arrayOfNulls<Any>(1)
        synchronized(dangCho) { dangCho[ma] = l to kq }
        val u8 = DoiPoToken.chuoiSangU8(ma)
        main.post {
            wv.evaluateJavascript("""try {
                identifier = "$ma"
                u8Identifier = $u8
                poTokenU8 = obtainPoToken(webPoSignalOutput, integrityToken, u8Identifier)
                poTokenU8String = ""
                for (i = 0; i < poTokenU8.length; i++) { if (i != 0) poTokenU8String += ","; poTokenU8String += poTokenU8[i] }
                $JS.onObtainPoTokenResult(identifier, poTokenU8String)
            } catch (error) { $JS.onObtainPoTokenError(identifier, error + "\n" + error.stack) }""") {}
        }
        if (!l.await(15, TimeUnit.SECONDS)) { synchronized(dangCho) { dangCho.remove(ma) }; throw LoiPoToken("Quá 15 giây tạo poToken") }
        return when (val r = kq[0]) { is String -> r; is Throwable -> throw r; else -> throw LoiPoToken("Không có kết quả") }
    }

    @JavascriptInterface
    fun onObtainPoTokenError(ma: String, e: String) = tra(ma, loiTuJs(e))

    @JavascriptInterface
    fun onObtainPoTokenResult(ma: String, u8: String) = tra(ma, try { DoiPoToken.u8SangBase64(u8) } catch (t: Throwable) { t })

    fun daHetHan() = !::hetHan.isInitialized || Instant.now().isAfter(hetHan)

    private fun tra(ma: String, v: Any) {
        val p = synchronized(dangCho) { dangCho.remove(ma) } ?: return
        p.second[0] = v; p.first.countDown()
    }

    private fun xongHet(e: Throwable) {
        val tat = synchronized(dangCho) { dangCho.toMap().also { dangCho.clear() } }
        tat.values.forEach { it.second[0] = e; it.first.countDown() }
    }

    private fun loiKhoi(e: Throwable) {
        if (loiKhoiTao == null) loiKhoiTao = e
        xongKhoiTao.countDown()
        main.post { dong() }
    }

    /** Gọi máy chủ BotGuard ở luồng nền (qua bộ tải của NewPipe), xử lý kết quả ở luồng chính. */
    private fun goiMay(url: String, data: String, xuLy: (String) -> Unit) {
        luongAnToan("BotGuard: gọi máy chủ") {
            try {
                val r = NewPipe.getDownloader().post(url, mapOf(
                    "User-Agent" to listOf(UA), "Accept" to listOf("application/json"),
                    "Content-Type" to listOf("application/json+protobuf"),
                    "x-goog-api-key" to listOf(KHOA_API), "x-user-agent" to listOf("grpc-web-javascript/0.1")), data.toByteArray())
                if (r.responseCode() != 200) { loiKhoi(LoiPoToken("Mã trả về ${r.responseCode()}")); return@luongAnToan }
                val body = r.responseBody()
                main.post { try { xuLy(body) } catch (e: Throwable) { loiKhoi(e) } }
            } catch (e: Throwable) { loiKhoi(e) }
        }.start()
    }

    fun dong() {
        try {
            wv.clearHistory(); wv.clearCache(true); wv.loadUrl("about:blank")
            wv.onPause(); wv.removeAllViews(); wv.destroy()
        } catch (_: Throwable) {}
    }

    companion object {
        // Khoá công khai và mã yêu cầu của BotGuard (lấy từ NewPipe, vốn lấy từ yêu cầu BotGuard công khai)
        private const val KHOA_API = "AIzaSyDyT5W0Jh49F30Pqqtyfdf7pDLFKLJoAnw" // NOSONAR
        private const val KHOA_YC = "O43z0dpjhgX20SCx4KAo"
        private const val UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.3"
        private const val JS = "PoTokenWebView"

        /** Tạo máy (ở luồng nền), chờ tối đa 20 giây. */
        fun tao(ctx: Context): MayPoToken {
            var m: MayPoToken? = null; var loi: Throwable? = null
            val dung = CountDownLatch(1)
            Handler(Looper.getMainLooper()).post {
                try { m = MayPoToken(ctx).also { it.napTrang(ctx) } } catch (e: Throwable) { loi = e }
                dung.countDown()
            }
            if (!dung.await(5, TimeUnit.SECONDS)) throw LoiPoToken("Không tạo được WebView")
            loi?.let { throw it }
            val may = m!!
            if (!may.xongKhoiTao.await(20, TimeUnit.SECONDS)) { Handler(Looper.getMainLooper()).post { may.dong() }; throw LoiPoToken("Quá 20 giây khởi động BotGuard") }
            may.loiKhoiTao?.let { throw it }
            return may
        }
    }
}

/** Nhà cung cấp poToken cho NewPipe Extractor (giống PoTokenProviderImpl.kt của NewPipe). */
object ChongChan : PoTokenProvider {
    @Volatile var app: Context? = null
    @Volatile private var webViewHong = false
    private val khoa = Any()
    private var visitor: String? = null
    private var potLuong: String? = null
    private var may: MayPoToken? = null

    override fun getWebClientPoToken(videoId: String): PoTokenResult? {
        val c = app ?: return null
        if (webViewHong) return null
        return try {
            lay(c, videoId, false)
        } catch (e: WebViewHong) {
            webViewHong = true; NhatKy.loi("Chống chặn: WebView của máy không chạy được BotGuard", e); null
        } catch (e: Throwable) {
            NhatKy.loi("Chống chặn: không lấy được poToken cho $videoId", e); null   // CC3
        }
    }

    private fun lay(c: Context, videoId: String, taoLai: Boolean): PoTokenResult {
        val t0 = System.currentTimeMillis()
        val (m, v, pl, moiTao) = synchronized(khoa) {
            val canTao = may == null || taoLai || may!!.daHetHan()
            if (canTao) {
                val info = InnertubeClientRequestInfo.ofWebClient()
                info.clientInfo.clientVersion = YoutubeParsingHelper.getClientVersion()
                visitor = YoutubeParsingHelper.getVisitorDataFromInnertube(info, NewPipe.getPreferredLocalization(),
                    NewPipe.getPreferredContentCountry(), YoutubeParsingHelper.getYouTubeHeaders(), YoutubeParsingHelper.YOUTUBEI_V1_URL, null, false)
                may?.let { cu -> Handler(Looper.getMainLooper()).post { cu.dong() } }
                may = MayPoToken.tao(c)
                potLuong = may!!.tao(visitor!!)   // poToken luồng phải tạo đúng 1 lần trước mọi poToken khác
                NhatKy.tt("Chống chặn: khởi động BotGuard ${System.currentTimeMillis() - t0}ms")
            }
            Bon(may!!, visitor!!, potLuong!!, canTao)
        }
        val potPhat = try { m.tao(videoId) } catch (e: Throwable) {
            if (moiTao) throw e
            NhatKy.tt("Chống chặn: tạo poToken lỗi → khởi động lại BotGuard")   // CC2
            return lay(c, videoId, true)
        }
        NhatKy.tt("Chống chặn: có poToken cho $videoId (${System.currentTimeMillis() - t0}ms)")
        return PoTokenResult(v, potPhat, pl)
    }

    private data class Bon(val m: MayPoToken, val v: String, val pl: String, val moi: Boolean)
}
