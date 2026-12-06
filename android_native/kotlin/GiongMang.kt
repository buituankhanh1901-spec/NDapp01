package com.dichsongngu.dich_song_ngu

import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.Base64

/** GIỌNG ĐỌC QUA MẠNG: Gemini (dùng chung khoá Gemini của cổng AI) và ElevenLabs.
 *  Trả về file âm thanh (wav/mp3) để phát. Lỗi → null, kèm mô tả trong loi[0]. Không ghi khoá/nội dung vào nhật ký. */
object GiongMang {
    const val CHO_MS = 12000
    const val GEMINI_MAC_DINH = "gemini-3.8-flash-lite-tts"
    const val ELEVEN_MAC_DINH = "eleven_flash_v2_5"

    data class AmThanh(val du: ByteArray, val duoi: String)
    data class YeuCau(val url: String, val dau: Map<String, String>, val than: String)

    private val TEN_NN = mapOf("vi" to "Vietnamese", "en" to "English", "zh" to "Chinese", "ja" to "Japanese", "ko" to "Korean", "fr" to "French", "es" to "Spanish", "th" to "Thai")

    // ---------- Gemini ----------
    fun yeuCauGemini(model: String, khoa: String, giong: String, cau: String, cx: NguDieu.CamXuc, ngonNgu: String, kieuMoi: Boolean): YeuCau {
        val loiNhac = "Say ${cx.loiNhacGiong}, in ${TEN_NN[ngonNgu] ?: ngonNgu}: $cau"
        val voice = if (kieuMoi) JSONObject().put("voice", giong)
                    else JSONObject().put("prebuiltVoiceConfig", JSONObject().put("voiceName", giong))
        val than = JSONObject()
            .put("contents", JSONArray().put(JSONObject().put("role", "user").put("parts", JSONArray().put(JSONObject().put("text", loiNhac)))))
            .put("generationConfig", JSONObject().put("responseModalities", JSONArray().put("AUDIO"))
                .put("speechConfig", JSONObject().put("voiceConfig", voice)))
        return YeuCau("https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent",
            mapOf("x-goog-api-key" to khoa, "Content-Type" to "application/json"), than.toString())
    }

    /** Lấy âm thanh từ câu trả lời Gemini: có thể là WAV đầy đủ hoặc PCM thô 24 kHz (thì tự thêm phần đầu WAV). */
    fun docGemini(json: String): AmThanh? {
        val parts = JSONObject(json).optJSONArray("candidates")?.optJSONObject(0)?.optJSONObject("content")?.optJSONArray("parts") ?: return null
        for (i in 0 until parts.length()) {
            val d = parts.optJSONObject(i)?.optJSONObject("inlineData") ?: parts.optJSONObject(i)?.optJSONObject("inline_data") ?: continue
            val b = Base64.getDecoder().decode(d.optString("data"))
            if (b.size > 4 && String(b, 0, 4) == "RIFF") return AmThanh(b, "wav")
            val tanSo = Regex("rate=(\\d+)").find(d.optString("mimeType", d.optString("mime_type")))?.groupValues?.get(1)?.toInt() ?: 24000
            return AmThanh(themDauWav(b, tanSo), "wav")
        }
        return null
    }

    fun themDauWav(pcm: ByteArray, tanSo: Int, kenh: Int = 1, bit: Int = 16): ByteArray {
        val o = ByteArrayOutputStream(pcm.size + 44)
        fun i4(v: Int) { o.write(v and 255); o.write(v shr 8 and 255); o.write(v shr 16 and 255); o.write(v shr 24 and 255) }
        fun i2(v: Int) { o.write(v and 255); o.write(v shr 8 and 255) }
        o.write("RIFF".toByteArray()); i4(36 + pcm.size); o.write("WAVEfmt ".toByteArray()); i4(16); i2(1); i2(kenh)
        i4(tanSo); i4(tanSo * kenh * bit / 8); i2(kenh * bit / 8); i2(bit); o.write("data".toByteArray()); i4(pcm.size); o.write(pcm)
        return o.toByteArray()
    }

    fun gemini(model: String, khoa: String, giong: String, cau: String, cx: NguDieu.CamXuc, ngonNgu: String, loi: Array<String>? = null): AmThanh? {
        if (khoa.isBlank()) { loi?.set(0, "Chưa có khoá Gemini (nhập ở Cổng nối AI)"); return null }
        for (kieuMoi in listOf(false, true)) {                     // thử cách khai báo giọng cũ rồi mới
            val y = yeuCauGemini(model.ifBlank { GEMINI_MAC_DINH }, khoa, giong, cau, cx, ngonNgu, kieuMoi)
            val (ma, s) = try { goi(y) } catch (e: Throwable) { loi?.set(0, "Không kết nối được: ${e.javaClass.simpleName}"); NhatKy.loi("Giọng Gemini", e); return null }
            if (ma in 200..299) return docGemini(String(s)).also { if (it == null) loi?.set(0, "Gemini không trả âm thanh") }
            val mo = AiDich.moTaLoi(ma, String(s))
            NhatKy.loi("Giọng Gemini ${model}: $mo")
            loi?.set(0, mo)
            if (ma != 400) return null
        }
        return null
    }

    // ---------- ElevenLabs ----------
    fun yeuCauEleven(model: String, khoa: String, giong: String, cau: String, cx: NguDieu.CamXuc, ngonNgu: String): YeuCau {
        val than = JSONObject().put("text", cau).put("model_id", model.ifBlank { ELEVEN_MAC_DINH })
            .put("voice_settings", JSONObject().put("stability", cx.onDinh.toDouble()).put("similarity_boost", 0.75).put("style", cx.kieu.toDouble()))
        if (model.ifBlank { ELEVEN_MAC_DINH }.contains("flash") || model.contains("turbo")) than.put("language_code", ngonNgu)
        return YeuCau("https://api.elevenlabs.io/v1/text-to-speech/$giong?output_format=mp3_44100_64",
            mapOf("xi-api-key" to khoa, "Content-Type" to "application/json", "Accept" to "audio/mpeg"), than.toString())
    }

    fun eleven(model: String, khoa: String, giong: String, cau: String, cx: NguDieu.CamXuc, ngonNgu: String, loi: Array<String>? = null): AmThanh? {
        if (khoa.isBlank() || giong.isBlank()) { loi?.set(0, "Chưa có khoá hoặc chưa chọn giọng ElevenLabs"); return null }
        return try {
            val (ma, s) = goi(yeuCauEleven(model, khoa, giong, cau, cx, ngonNgu))
            if (ma in 200..299 && s.size > 100) AmThanh(s, "mp3")
            else { val mo = moTaLoiEleven(ma, String(s)); NhatKy.loi("Giọng ElevenLabs: $mo"); loi?.set(0, mo); null }
        } catch (e: Throwable) { NhatKy.loi("Giọng ElevenLabs", e); loi?.set(0, "Không kết nối được: ${e.javaClass.simpleName}"); null }
    }

    fun moTaLoiEleven(ma: Int, than: String): String {
        val tin = try { JSONObject(than).optJSONObject("detail")?.optString("message") ?: "" } catch (_: Throwable) { "" }
        val g = when (ma) { 401 -> "Khoá ElevenLabs sai"; 402, 429 -> "Hết ký tự miễn phí tháng này / gọi quá nhanh"; 404 -> "Không tìm thấy giọng này"; else -> "Lỗi $ma" }
        return if (tin.isBlank()) g else "$g (${tin.take(120)})"
    }

    /** Danh sách giọng ElevenLabs của tài khoản: id, tên, giới tính ("nu"/"nam"/""). */
    fun dsGiongEleven(khoa: String): Pair<List<Map<String, String>>, String> {
        return try {
            val c = URL("https://api.elevenlabs.io/v1/voices").openConnection() as HttpURLConnection
            c.connectTimeout = CHO_MS; c.readTimeout = CHO_MS; c.setRequestProperty("xi-api-key", khoa)
            val ma = c.responseCode
            val s = (if (ma in 200..299) c.inputStream else c.errorStream)?.bufferedReader()?.use { it.readText() } ?: ""
            if (ma !in 200..299) return emptyList<Map<String, String>>() to moTaLoiEleven(ma, s)
            docDsEleven(s) to ""
        } catch (e: Throwable) { emptyList<Map<String, String>>() to "Không kết nối được: ${e.javaClass.simpleName}" }
    }

    fun docDsEleven(s: String): List<Map<String, String>> {
        val a = JSONObject(s).optJSONArray("voices") ?: return emptyList()
        return (0 until a.length()).mapNotNull { a.optJSONObject(it) }.map { v ->
            val gt = v.optJSONObject("labels")?.optString("gender")?.lowercase() ?: ""
            mapOf("id" to v.optString("voice_id"), "ten" to v.optString("name"),
                "gioiTinh" to when { gt.startsWith("f") -> "nu"; gt.startsWith("m") -> "nam"; else -> "" },
                "moTa" to (v.optJSONObject("labels")?.let { l -> listOf("accent", "age", "descriptive", "description").mapNotNull { k -> l.optString(k).ifBlank { null } }.joinToString(", ") } ?: ""))
        }.filter { it["id"]!!.isNotBlank() }
    }

    private fun goi(y: YeuCau): Pair<Int, ByteArray> {
        val c = URL(y.url).openConnection() as HttpURLConnection
        c.connectTimeout = CHO_MS; c.readTimeout = CHO_MS
        y.dau.forEach { (k, v) -> c.setRequestProperty(k, v) }
        c.requestMethod = "POST"; c.doOutput = true
        c.outputStream.use { it.write(y.than.toByteArray()) }
        val ma = c.responseCode
        val b = (if (ma in 200..299) c.inputStream else c.errorStream)?.use { it.readBytes() } ?: ByteArray(0)
        return ma to b
    }
}
