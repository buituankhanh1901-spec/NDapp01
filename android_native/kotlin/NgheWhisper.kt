package com.dichsongngu.dich_song_ngu

import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL
import kotlin.math.sqrt

/** NGHE BẰNG WHISPER (qua Groq, miễn phí 20 lần/phút): cắt tiếng thành từng đoạn theo chỗ ngừng nói,
 *  gửi lên chép lại thành chữ CÓ DẤU CÂU. Chính xác hơn nhiều so với Vosk "small" chạy trên máy.
 *  Phần cắt đoạn + đóng gói là logic thuần, có bài kiểm tra. */
object NgheWhisper {
    const val URL_GROQ = "https://api.groq.com/openai/v1/audio/transcriptions"
    const val MODEL = "whisper-large-v3-turbo"
    const val CHO_MS = 20000
    // Groq miễn phí: 20 lần/phút, 7.200 giây tiếng/giờ, mỗi lần gửi TÍNH TỐI THIỂU 10 giây dù đoạn ngắn hơn.
    // → Gửi tối đa 10 lần/phút (cho dồn 3 lần khi vừa ngừng nói): 1 giờ ≤ 603 lần × 10 giây ≈ 6.030 giây < 7.200.
    const val SUC_CHUA = 3
    const val MOI_LUOT_MS = 6000L

    // Câu Whisper hay "bịa" khi gặp nhạc / im lặng → bỏ
    private val CAU_BIA = listOf(Regex("thank(s)? (you )?(so much )?for watching", RegexOption.IGNORE_CASE), Regex("subscribe", RegexOption.IGNORE_CASE),
        Regex("^\\W*$"), Regex("^\\s*[\\[(].*[\\])]\\s*$"), Regex("amara\\.org", RegexOption.IGNORE_CASE), Regex("^\\s*(you|bye|thank you)\\.?\\s*$", RegexOption.IGNORE_CASE),
        Regex("ご視聴ありがとうございました"), Regex("字幕"))
    fun laCauBia(s: String) = CAU_BIA.any { it.containsMatchIn(s.trim()) }

    /** Cắt tiếng theo chỗ ngừng nói. Ưu tiên ĐỦ CÂU nhưng không để phụ đề trễ:
     *  - Tự đo MỨC NỀN của video (nhạc, tiếng ồn): chỗ nhỏ hẳn hơn mức nền mới là chỗ ngừng.
     *    (1.4.0 dùng một ngưỡng cố định → video có nhạc nền không bao giờ "im lặng", đoạn nào cũng chờ đủ 15 giây.)
     *  - Im ≥ 0,7 giây → cắt; đoạn đã dài ≥ 6 giây thì chỉ cần ngừng ngắn 0,3 giây.
     *  - Dài tới 12 giây mà không ngừng → cắt ở chỗ nhỏ tiếng nhất của 4 giây cuối, phần sau giữ cho đoạn kế.
     *  Cắt giữa câu không sao: phiên dịch viên tự ghép câu dở với đoạn sau. */
    class CatDoan(
        private val tanSo: Int = 16000,
        private val imLangCat: Float = 0.7f,
        private val toiThieu: Float = 1.5f,
        private val ngungNganSau: Float = 6f,
        private val ngungNgan: Float = 0.3f,
        private val toiDa: Float = 12f,
        private val nguong: Double = 350.0,      // dưới mức này luôn là im lặng
        private val heSoNen: Double = 1.8,       // to hơn mức nền ≥ 1,8 lần (≈5 dB) mới coi là tiếng nói
    ) {
        private val dem = ShortArrayBuilder()
        private val gan = ArrayDeque<Double>()               // độ to ~8 giây gần nhất (80 khung) để đo mức nền
        private val khung = ArrayList<Pair<Int, Double>>()   // (vị trí cuối khung, độ to) của đoạn đang gom
        private var imLang = 0f; private var coTieng = 0f
        var mucNen = nguong; private set
        var soLanCatCung = 0; private set                    // số lần phải cắt ở chỗ nhỏ tiếng nhất (cho hộp đen)

        fun laTieng(rms: Double) = rms >= maxOf(nguong, mucNen * heSoNen)

        fun them(buf: ShortArray, n: Int): ShortArray? {
            if (n <= 0) return null
            var s = 0.0; for (i in 0 until n) s += buf[i] * buf[i].toDouble()
            val rms = sqrt(s / n)
            // mức nền = mức của 10% khung nhỏ nhất trong ~8 giây gần đây (chỗ ngắt giữa các từ, chỗ chỉ còn nhạc)
            gan.addLast(rms); if (gan.size > 80) gan.removeFirst()
            val xep = gan.sorted()
            mucNen = if (gan.size < 10) nguong else maxOf(nguong / 2, xep[(xep.size - 1) / 10])   // 1 giây đầu chưa đủ để đo: dùng ngưỡng mặc định
            val tieng = laTieng(rms)
            val giay = n.toFloat() / tanSo
            if (!tieng && coTieng == 0f) return null                 // im lặng trước khi nói: bỏ
            dem.them(buf, n); khung += dem.size to rms
            if (tieng) { coTieng += giay; imLang = 0f } else imLang += giay
            val dai = dem.size.toFloat() / tanSo
            if (imLang >= imLangCat && dai >= toiThieu) return xa()
            if (dai >= ngungNganSau && imLang >= ngungNgan) return xa()
            if (dai >= toiDa) return catChoNhoNhat()
            if (imLang >= imLangCat * 4 && coTieng < 0.4f) { boDi(); return null }   // tiếng động ngắn: bỏ
            return null
        }

        /** Cắt ở khung nhỏ tiếng nhất trong 4 giây cuối; phần sau chỗ cắt giữ lại làm đầu đoạn kế. */
        private fun catChoNhoNhat(): ShortArray? {
            soLanCatCung++
            val tu = dem.size - 4 * tanSo
            val chon = khung.filter { it.first >= tu && it.first < dem.size }.minByOrNull { it.second }?.first ?: dem.size
            val tatCa = dem.lay()
            val dau = tatCa.copyOf(chon); val sau = tatCa.copyOfRange(chon, tatCa.size)
            val coTiengCu = coTieng
            boDi()
            if (sau.isNotEmpty()) { dem.them(sau, sau.size); khung += sau.size to mucNen * heSoNen; coTieng = 0.5f }
            return if (coTiengCu >= 0.4f) dau else null
        }

        /** Lấy đoạn đang có (khi dừng hoặc chờ lâu). */
        fun xa(): ShortArray? {
            val d = if (coTieng >= 0.4f) dem.lay() else null
            boDi(); return d
        }

        private fun boDi() { dem.xoa(); khung.clear(); imLang = 0f; coTieng = 0f }
    }

    class ShortArrayBuilder {
        private var a = ShortArray(16000 * 4); var size = 0; private set
        fun them(b: ShortArray, n: Int) { if (size + n > a.size) a = a.copyOf(maxOf(a.size * 2, size + n)); System.arraycopy(b, 0, a, size, n); size += n }
        fun lay(): ShortArray = a.copyOf(size)
        fun xoa() { size = 0 }
    }

    /** Hạn mức gửi kiểu "xô nước": mỗi 6 giây thêm 1 lượt, chứa tối đa 3 lượt. Logic thuần, có bài kiểm tra. */
    class HanMuc(private val sucChua: Int = SUC_CHUA, private val moiLuotMs: Long = MOI_LUOT_MS, batDau: Long = 0) {
        private var luot = sucChua.toDouble(); private var luc = batDau
        private fun nap(bayGio: Long) { if (bayGio > luc) { luot = minOf(sucChua.toDouble(), luot + (bayGio - luc).toDouble() / moiLuotMs); luc = bayGio } }
        fun duocGui(bayGio: Long): Boolean { nap(bayGio); return luot >= 1 }
        fun dung(bayGio: Long) { nap(bayGio); luot -= 1 }
        /** Bị máy chủ báo gọi quá nhiều (429): ngừng gửi một lúc. */
        fun phat(bayGio: Long, choMs: Long = 20000) { luot = 0.0; luc = bayGio + choMs }
    }

    /** PCM 16-bit mono → file WAV. */
    fun wav(pcm: ShortArray, tanSo: Int = 16000): ByteArray {
        val du = ByteArray(pcm.size * 2)
        for (i in pcm.indices) { du[2 * i] = (pcm[i].toInt() and 255).toByte(); du[2 * i + 1] = (pcm[i].toInt() shr 8 and 255).toByte() }
        return GiongMang.themDauWav(du, tanSo)
    }

    /** Dựng yêu cầu multipart gửi Groq (thuần, có bài kiểm tra). */
    fun yeuCau(khoa: String, model: String, ngonNgu: String, goiY: String, pcm: ShortArray): Triple<String, Map<String, String>, ByteArray> {
        val ranh = "----DichSongNgu${System.nanoTime()}"
        val o = ByteArrayOutputStream()
        fun truong(ten: String, giaTri: String) { o.write("--$ranh\r\nContent-Disposition: form-data; name=\"$ten\"\r\n\r\n$giaTri\r\n".toByteArray()) }
        truong("model", model.ifBlank { MODEL })
        truong("language", ngonNgu)
        truong("response_format", "json")
        truong("temperature", "0")
        if (goiY.isNotBlank()) truong("prompt", goiY.takeLast(400))          // câu trước làm gợi ý: giữ mạch, đúng chính tả tên riêng
        o.write("--$ranh\r\nContent-Disposition: form-data; name=\"file\"; filename=\"doan.wav\"\r\nContent-Type: audio/wav\r\n\r\n".toByteArray())
        o.write(wav(pcm)); o.write("\r\n--$ranh--\r\n".toByteArray())
        return Triple(URL_GROQ, mapOf("Authorization" to "Bearer $khoa", "Content-Type" to "multipart/form-data; boundary=$ranh"), o.toByteArray())
    }

    /** Chép một đoạn tiếng thành chữ. Lỗi → null, mô tả trong loi[0]. */
    fun nghe(khoa: String, ngonNgu: String, goiY: String, pcm: ShortArray, loi: Array<String>? = null, url: String = URL_GROQ, model: String = MODEL, maLoi: IntArray? = null): String? {
        if (khoa.isBlank()) { loi?.set(0, "Chưa có khoá Groq"); return null }
        return try {
            val (u, dau, than) = yeuCau(khoa, model, ngonNgu, goiY, pcm)
            val c = URL(if (url != URL_GROQ) url else u).openConnection() as HttpURLConnection
            c.connectTimeout = CHO_MS; c.readTimeout = CHO_MS; c.requestMethod = "POST"; c.doOutput = true
            dau.forEach { (k, v) -> c.setRequestProperty(k, v) }
            c.outputStream.use { it.write(than) }
            val ma = c.responseCode
            val s = (if (ma in 200..299) c.inputStream else c.errorStream)?.bufferedReader()?.use { it.readText() } ?: ""
            if (ma !in 200..299) { val mo = AiDich.moTaLoi(ma, s); loi?.set(0, mo); maLoi?.set(0, ma); NhatKy.loi("Whisper: $mo"); return null }
            JSONObject(s).optString("text").trim()
        } catch (e: Throwable) { loi?.set(0, "Không kết nối được: ${e.javaClass.simpleName}"); NhatKy.loiMang("Whisper", e); null }
    }
}
