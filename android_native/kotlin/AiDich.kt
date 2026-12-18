package com.dichsongngu.dich_song_ngu

import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/** Cổng nối AI để dịch: kiểu "openai" (Gemini, Groq, OpenRouter, OpenAI, DeepSeek, tự nhập)
 *  và kiểu "anthropic" (Claude). Gửi kèm vài câu trước làm ngữ cảnh để chọn đúng nghĩa.
 *  Không bao giờ ghi khoá hay nội dung câu vào nhật ký. */
object AiDich {
    const val CHO_MS = 8000
    const val SO_CAU_NGU_CANH = 3

    data class CauHinh(val loai: String, val url: String, val khoa: String, val model: String) {
        val coDu get() = url.isNotBlank() && model.isNotBlank() && (khoa.isNotBlank() || laMayNoiBo(url))   // 1.6.14 Q8: theo host, không theo chuỗi
    }

    data class YeuCau(val url: String, val dau: Map<String, String>, val than: String)

    private val TEN = mapOf("vi" to "Vietnamese", "en" to "English", "zh" to "Chinese", "ja" to "Japanese", "ko" to "Korean",
        "fr" to "French", "de" to "German", "es" to "Spanish", "ru" to "Russian", "it" to "Italian", "pt" to "Portuguese",
        "hi" to "Hindi", "th" to "Thai")
    private fun ten(ma: String) = TEN[ma] ?: ma

    fun loiNhac(goc: String, dich: String) =
        "You translate live video subtitles from ${ten(goc)} to ${ten(dich)}. " +
        "The speech-recognition text has no punctuation and may contain small errors. " +
        "Use the previous lines only as context to pick the correct meaning of ambiguous words. " +
        "Reply with ONLY the ${ten(dich)} translation of the CURRENT line: natural, short, no quotes, no notes. " +
        "Use punctuation (? ! … ,) that matches how it should be spoken. " +
        "Start the reply with ONE emotion tag in square brackets chosen from: ${NguDieu.DS_MA}. Example: [vui] Chào mọi người!"

    fun noiDung(cau: String, truoc: List<String>): String {
        val ng = truoc.takeLast(SO_CAU_NGU_CANH).filter { it.isNotBlank() }
        return (if (ng.isEmpty()) "" else "Previous lines:\n" + ng.joinToString("\n") { "- $it" } + "\n\n") + "CURRENT line:\n$cau"
    }

    /** Dựng yêu cầu (thuần, có bài kiểm tra). */
    fun taoYeuCau(ch: CauHinh, cau: String, truoc: List<String>, goc: String, dich: String): YeuCau =
        taoYeuCauTho(ch, loiNhac(goc, dich), noiDung(cau, truoc), 300)

    /** Yêu cầu chung: he = hướng dẫn (skill), nd = nội dung. */
    fun taoYeuCauTho(ch: CauHinh, he: String, nd: String, toiDa: Int): YeuCau {
        return if (ch.loai == "anthropic") {
            val than = JSONObject().put("model", ch.model).put("max_tokens", toiDa).put("temperature", 0.2).put("system", he)
                .put("messages", JSONArray().put(JSONObject().put("role", "user").put("content", nd)))
            YeuCau(ch.url, mapOf("x-api-key" to ch.khoa, "anthropic-version" to "2023-06-01", "content-type" to "application/json"), than.toString())
        } else {
            val than = JSONObject().put("model", ch.model).put("temperature", 0.2).put("max_tokens", toiDa)
                .put("messages", JSONArray()
                    .put(JSONObject().put("role", "system").put("content", he))
                    .put(JSONObject().put("role", "user").put("content", nd)))
            if (ch.url.contains("generativelanguage.googleapis.com") || ch.model.contains("gpt-oss"))
                than.put("reasoning_effort", if (ch.url.contains("generativelanguage") && ch.model.contains("flash") && !ch.model.contains("lite")) "none" else "low")   // 1.6.7.2: Gemini Flash tắt suy nghĩ
            val dau = mutableMapOf("Content-Type" to "application/json")
            if (ch.khoa.isNotBlank()) dau["Authorization"] = "Bearer ${ch.khoa}"
            if (ch.url.contains("openrouter.ai")) { dau["HTTP-Referer"] = "https://github.com/dich-song-ngu"; dau["X-Title"] = "Nghe Dich 01" }
            YeuCau(ch.url, dau, than.toString())
        }
    }

    /** Đọc câu trả lời (thuần, có bài kiểm tra). */
    fun docKetQua(loai: String, json: String): String? {
        val o = JSONObject(json)
        val s = if (loai == "anthropic") {
            val c = o.optJSONArray("content") ?: return null
            (0 until c.length()).map { c.getJSONObject(it) }.filter { it.optString("type") == "text" }.joinToString("") { it.optString("text") }
        } else {
            o.optJSONArray("choices")?.optJSONObject(0)?.optJSONObject("message")?.optString("content") ?: return null
        }
        return lamSach(s)
    }

    /** Bỏ phần "suy nghĩ", dấu ngoặc kép, tiền tố thừa mà một số mô hình hay thêm. */
    fun lamSach(s: String): String? {
        var t = s.replace(Regex("(?s)<think>.*?</think>"), "").trim()
        t = t.replace("**", "").removePrefix("Translation:").removePrefix("CURRENT line:").trim()
        if (t.length >= 2 && (t.first() == '"' && t.last() == '"' || t.first() == '“' && t.last() == '”')) t = t.substring(1, t.length - 1).trim()
        return t.lines().firstOrNull { it.isNotBlank() }?.trim()?.ifEmpty { null }
    }

    private fun goi(url: String, dau: Map<String, String>, than: String?): Pair<Int, String> = goiDayDu(url, dau, than).let { it.first to it.second }

    /** Gọi và lấy cả phần đầu trả về (để đọc hạn mức x-ratelimit-*, retry-after). */
    private fun goiDayDu(url: String, dau: Map<String, String>, than: String?): Triple<Int, String, Map<String, String>> {
        if (HttpLan.dungDuongNay(url)) {                                                                // 1.9.7 C1: AI chạy trên máy trong nhà (http)
            val r = HttpLan.goi(url, if (than != null) "POST" else "GET", dau, than?.toByteArray(), CHO_MS)
            return Triple(r.ma, r.than, r.dau)
        }
        val c = URL(url).openConnection() as HttpURLConnection
        c.connectTimeout = CHO_MS; c.readTimeout = CHO_MS
        dau.forEach { (k, v) -> c.setRequestProperty(k, v) }
        if (than != null) { c.requestMethod = "POST"; c.doOutput = true; c.outputStream.use { it.write(than.toByteArray()) } }
        val ma = c.responseCode
        val s = (if (ma in 200..299) c.inputStream else c.errorStream)?.bufferedReader()?.use { it.readText() } ?: ""
        val h = c.headerFields.filterKeys { it != null }.mapKeys { it.key.lowercase() }.mapValues { it.value.firstOrNull() ?: "" }
        return Triple(ma, s, h)
    }

    /** HẠN MỨC AI (Groq miễn phí gpt-oss-120b: 8.000 token/phút, 30 lần/phút). Đọc từ phần đầu máy chủ trả về,
     *  nếu sắp hết thì CHỜ đến lúc hồi lượt rồi mới gọi, thay vì gọi để bị từ chối (429) rồi phải dùng Google.
     *  Logic thuần, có bài kiểm tra. */
    class HanMucAi {
        var conToken = Int.MAX_VALUE; private set
        var conLuot = Int.MAX_VALUE; private set
        private var hoiTokenLuc = 0L; private var hoiLuotLuc = 0L
        var tokenLanTruoc = 0; private set           // token (không tính phần đệm) lần gọi trước, để ước lượng lần sau

        fun capNhat(dau: Map<String, String>, bayGio: Long) {
            dau["x-ratelimit-remaining-tokens"]?.toIntOrNull()?.let { conToken = it }
            dau["x-ratelimit-remaining-requests"]?.toIntOrNull()?.let { conLuot = it }
            dau["x-ratelimit-reset-tokens"]?.let { thoiGian(it) }?.let { hoiTokenLuc = bayGio + it }
            dau["x-ratelimit-reset-requests"]?.let { thoiGian(it) }?.let { hoiLuotLuc = bayGio + it }
        }
        fun ghiToken(n: Int) { if (n > 0) tokenLanTruoc = n }

        /** Phải chờ bao lâu (ms) trước khi gọi. 0 = gọi ngay. */
        fun cho(bayGio: Long): Long {
            var c = 0L
            val can = (tokenLanTruoc * 1.2).toInt().coerceAtLeast(600)
            if (conToken < can && hoiTokenLuc > bayGio) c = maxOf(c, hoiTokenLuc - bayGio)
            if (conLuot < 1 && hoiLuotLuc > bayGio) c = maxOf(c, hoiLuotLuc - bayGio)
            return c
        }

        /** Bị từ chối 429: chờ theo retry-after hoặc câu "try again in 7.5s" của máy chủ. */
        fun choSau429(dau: Map<String, String>, than: String): Long =
            dau["retry-after"]?.toDoubleOrNull()?.let { (it * 1000).toLong() }
                ?: Regex("try again in ((?:\\d+(?:\\.\\d+)?(?:ms|h|m|s))+)").find(than)?.groupValues?.get(1)?.let { thoiGian(it) }
                ?: 5000L

        companion object {
            /** "7.66s", "2m59.56s", "120ms", "1h2m" → mili giây. */
            fun thoiGian(s: String): Long? {
                val m = Regex("(?:([0-9.]+)h)?(?:([0-9.]+)m(?!s))?(?:([0-9.]+)s)?(?:([0-9.]+)ms)?").matchEntire(s.trim()) ?: return null
                val (h, p, gi, ms) = m.destructured
                if (h + p + gi + ms == "") return null
                return ((h.toDoubleOrNull() ?: 0.0) * 3600000 + (p.toDoubleOrNull() ?: 0.0) * 60000 + (gi.toDoubleOrNull() ?: 0.0) * 1000 + (ms.toDoubleOrNull() ?: 0.0)).toLong()
            }
        }
    }
    val hanMuc = HanMucAi()
    const val CHO_HAN_MUC_TOI_DA = 20000L

    /** Dịch 1 câu. Lỗi → null (để dùng bộ dịch khác). loi[0] nhận mô tả lỗi ngắn để hiện cho người dùng. */
    fun dich(ch: CauHinh, cau: String, truoc: List<String>, goc: String, dich: String, loi: Array<String>? = null, maLoi: IntArray? = null): String? {
        if (!ch.coDu) { loi?.set(0, "Chưa nhập đủ khoá/mô hình"); return null }
        val t0 = System.currentTimeMillis()
        return try {
            val y = taoYeuCau(ch, cau, truoc, goc, dich)
            val (ma, s) = goi(y.url, y.dau, y.than)
            if (ma !in 200..299) {
                val mo = moTaLoi(ma, s); NhatKy.loi("AI ${ch.model}: $mo"); loi?.set(0, mo); maLoi?.set(0, if (laLoiMoHinh(ma, s)) 404 else ma); null
            } else {
                docKetQua(ch.loai, s).also { NhatKy.tt("AI ${ch.model} ${System.currentTimeMillis() - t0}ms ${if (it == null) "rỗng" else "ok"}") }
            }
        } catch (e: Throwable) {
            NhatKy.loiMang("AI ${ch.model}", e); loi?.set(0, loiKetNoi(e)); null
        }
    }

    /** Gửi skill + nội dung, trả về NGUYÊN VĂN câu trả lời (để đọc JSON). Lỗi → null. */
    fun goiTho(ch: CauHinh, he: String, nd: String, loi: Array<String>? = null, maLoi: IntArray? = null, toiDa: Int = 800): String? {
        if (!ch.coDu) { loi?.set(0, "Chưa nhập đủ khoá/mô hình"); return null }
        var t0 = System.currentTimeMillis()
        return try {
            val y = taoYeuCauTho(ch, he, nd, toiDa)
            val cho = hanMuc.cho(t0)
            if (cho > 0) { NhatKy.tt("AI chờ hạn mức ${cho}ms (còn ${hanMuc.conToken} token)"); Thread.sleep(minOf(cho, CHO_HAN_MUC_TOI_DA)); t0 = System.currentTimeMillis() }
            var (ma, s, dau) = goiDayDu(y.url, y.dau, y.than)
            hanMuc.capNhat(dau, System.currentTimeMillis())
            if (ma == 429) {                                  // quá hạn mức: chờ đúng thời gian máy chủ báo rồi thử lại 1 lần
                val doi = hanMuc.choSau429(dau, s)
                if (doi <= CHO_HAN_MUC_TOI_DA) {
                    NhatKy.tt("AI ${ch.model}: quá hạn mức, chờ ${doi}ms rồi thử lại")
                    Thread.sleep(doi); t0 = System.currentTimeMillis()
                    goiDayDu(y.url, y.dau, y.than).let { ma = it.first; s = it.second; dau = it.third }
                    hanMuc.capNhat(dau, System.currentTimeMillis())
                }
            }
            if (ma !in 200..299) {
                val mo = moTaLoi(ma, s); NhatKy.loi("AI ${ch.model}: $mo"); loi?.set(0, mo); maLoi?.set(0, if (laLoiMoHinh(ma, s)) 404 else ma); null
            } else {
                val o = JSONObject(s)
                val t = if (ch.loai == "anthropic") o.optJSONArray("content")?.let { c -> (0 until c.length()).map { c.getJSONObject(it) }.filter { it.optString("type") == "text" }.joinToString("") { it.optString("text") } }
                        else o.optJSONArray("choices")?.optJSONObject(0)?.optJSONObject("message")?.optString("content")
                NhatKy.tt("AI ${ch.model} ${System.currentTimeMillis() - t0}ms ${if (t.isNullOrBlank()) "rỗng" else "ok"}${moTaToken(o)}")
                t
            }
        } catch (e: Throwable) {
            NhatKy.loiMang("AI ${ch.model}", e); loi?.set(0, loiKetNoi(e)); null
        }
    }

    /** Số token đã dùng (để theo dõi hạn mức miễn phí). Phần "đệm" là skill được máy chủ nhớ sẵn, không tính vào hạn mức của Groq. */
    fun moTaToken(o: JSONObject): String {
        val u = o.optJSONObject("usage") ?: return ""
        val vao = u.optInt("prompt_tokens", u.optInt("input_tokens", -1)); val ra = u.optInt("completion_tokens", u.optInt("output_tokens", -1))
        if (vao < 0) return ""
        val dem = u.optJSONObject("prompt_tokens_details")?.optInt("cached_tokens", 0) ?: u.optInt("cache_read_input_tokens", 0)
        hanMuc.ghiToken(vao - dem + maxOf(ra, 0))
        return " token vào=$vao" + (if (dem > 0) " (đệm $dem)" else "") + " ra=$ra" + (if (hanMuc.conToken != Int.MAX_VALUE) " còn=${hanMuc.conToken}" else "")
    }

    /** Mô hình đã ngừng / không tồn tại (để tự đổi sang mô hình khác). */
    fun laLoiMoHinh(ma: Int, than: String) = ma == 404 ||
        (ma == 400 && Regex("model.*(not exist|not found|decommission|deprecat|no longer)|model_not_found|model_decommissioned", RegexOption.IGNORE_CASE).containsMatchIn(than))

    /** Tìm mô hình thay thế tốt nhất đang có (khác mô hình hỏng). */
    fun timThayThe(ch: CauHinh): String? {
        val (ds, loi) = dsMoHinh(ch)
        if (loi.isNotEmpty()) { NhatKy.loi("Tìm mô hình thay thế: $loi"); return null }
        return ds.firstOrNull { it != ch.model && NguDieu.nenDung(it) }?.also { NhatKy.tt("Mô hình ${ch.model} đã ngừng → dùng $it") }
    }

    fun moTaLoi(ma: Int, than: String): String {
        val tin = try { JSONObject(than).let { o -> o.optJSONObject("error")?.optString("message") ?: o.optString("message") } } catch (_: Throwable) { "" }
        val goiY = when (ma) {
            401, 403 -> "Khoá sai hoặc hết hạn"
            404 -> "Sai tên mô hình hoặc địa chỉ"
            429 -> "Hết lượt miễn phí / gọi quá nhanh, đợi một lúc"
            402 -> "Tài khoản hết tiền"
            else -> "Lỗi $ma"
        }
        return if (tin.isBlank()) goiY else "$goiY (${tin.take(120)})"
    }

    /** Lấy danh sách mô hình đang có của nhà cung cấp. */
    fun dsMoHinh(ch: CauHinh): Pair<List<String>, String> {
        return try {
            val url = if (ch.loai == "anthropic") ch.url.replace(Regex("/messages/?$"), "/models")
                      else ch.url.replace(Regex("/chat/completions/?$"), "/models")
            val dau = if (ch.loai == "anthropic") mapOf("x-api-key" to ch.khoa, "anthropic-version" to "2023-06-01")
                      else if (ch.khoa.isNotBlank()) mapOf("Authorization" to "Bearer ${ch.khoa}") else emptyMap()
            val (ma, s) = goi(url, dau, null)
            if (ma !in 200..299) return emptyList<String>() to moTaLoi(ma, s)
            NguDieu.xepHang(docDsMoHinh(s)) to ""
        } catch (e: Throwable) { emptyList<String>() to loiKetNoi(e) }
    }

    fun docDsMoHinh(s: String): List<String> {
        val a = JSONObject(s).optJSONArray("data") ?: JSONObject(s).optJSONArray("models") ?: return emptyList()
        return (0 until a.length()).mapNotNull { a.optJSONObject(it)?.let { o -> o.optString("id").ifEmpty { o.optString("name") } } }
            .map { it.removePrefix("models/") }.filter { it.isNotBlank() }.sorted()
    }
}

/** 1.6.14 Q8: máy chủ AI trong máy / mạng nhà (không cần khoá). Kiểm theo host đã tách, không khớp nhầm "?a=192.168.". */
fun laMayNoiBo(url: String): Boolean {
    val h = try { java.net.URI(url.trim()).host ?: "" } catch (_: Throwable) { "" }
    if (h.isEmpty()) return false
    if (h == "localhost" || h == "127.0.0.1" || h == "10.0.2.2") return true
    val p = h.split('.').mapNotNull { it.toIntOrNull() }
    if (p.size != 4 || h.count { it == '.' } != 3) return false
    return p[0] == 10 || (p[0] == 192 && p[1] == 168) || (p[0] == 172 && p[1] in 16..31)
}

/** 1.6.14 Q8: Android chặn http thường ở bản phát hành (chỉ cho localhost/127.0.0.1 — xem mang_an_toan.xml) → nói rõ lý do. */
fun loiKetNoi(e: Throwable): String =
    if ((e.message ?: "").contains("CLEARTEXT", ignoreCase = true)) "Địa chỉ http bị Android chặn. Dùng https, hoặc chạy AI ngay trên máy này (http://localhost)."
    else "Không kết nối được: ${e.javaClass.simpleName}"
