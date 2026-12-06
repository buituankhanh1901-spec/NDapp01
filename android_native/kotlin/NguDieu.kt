package com.dichsongngu.dich_song_ngu

import kotlin.math.abs
import kotlin.math.sqrt

/** NGỮ ĐIỆU: cảm xúc của câu → cách đọc; ước lượng giọng người nói (nam/nữ) từ độ cao giọng.
 *  Logic thuần, không dùng gì của Android → có bài kiểm tra trên máy tính. */
object NguDieu {
    /** Các cảm xúc AI được phép gắn vào đầu câu dịch, ví dụ "[vui] Chào mọi người!". */
    enum class CamXuc(val ma: String, val caoDo: Float, val toc: Float, val amLuong: Float, val loiNhacGiong: String, val onDinh: Float, val kieu: Float) {
        BINH_THUONG("binhthuong", 1.00f, 1.00f, 1.0f, "naturally, in a clear conversational tone", 0.50f, 0.15f),
        VUI("vui", 1.12f, 1.06f, 1.0f, "cheerfully, with a warm smile in the voice", 0.35f, 0.55f),
        BUON("buon", 0.92f, 0.90f, 0.9f, "sadly and softly, a little slower", 0.45f, 0.45f),
        HOI("hoi", 1.08f, 1.00f, 1.0f, "as a genuine question, rising at the end", 0.45f, 0.30f),
        GIAN("gian", 0.96f, 1.10f, 1.0f, "angrily and firmly, with tension", 0.30f, 0.65f),
        NGAC_NHIEN("ngacnhien", 1.18f, 1.05f, 1.0f, "with surprise and amazement", 0.30f, 0.60f),
        THI_THAM("thitham", 0.95f, 0.92f, 0.6f, "in a soft whisper", 0.50f, 0.30f),
        HAO_HUNG("haohung", 1.08f, 1.08f, 1.0f, "excitedly and energetically", 0.30f, 0.65f),
        NGHIEM("nghiem", 0.95f, 0.95f, 1.0f, "seriously and calmly, like a news anchor", 0.65f, 0.10f);

        companion object {
            fun tu(ma: String?) = entries.firstOrNull { it.ma == ma?.lowercase()?.replace(" ", "")?.replace("_", "") } ?: BINH_THUONG
        }
    }

    val DS_MA = CamXuc.entries.joinToString(", ") { it.ma }

    /** Tách thẻ cảm xúc ở đầu câu: "[vui] Xin chào!" → (VUI, "Xin chào!"). Không có thẻ → đoán theo dấu câu. */
    fun tachCamXuc(s: String): Pair<CamXuc, String> {
        val m = Regex("^\\s*\\[([^\\]]{2,15})]\\s*").find(s)
        if (m != null) {
            val cx = CamXuc.tu(m.groupValues[1])
            return cx to s.substring(m.range.last + 1).trim()
        }
        return doanTheoDauCau(s) to s.trim()
    }

    fun doanTheoDauCau(s: String): CamXuc {
        val t = s.trim()
        return when {
            t.endsWith("?") -> CamXuc.HOI
            t.endsWith("!") -> CamXuc.HAO_HUNG
            else -> CamXuc.BINH_THUONG
        }
    }

    // ---------- Độ cao giọng (Hz) bằng tự tương quan, cho 1 khung tiếng ----------
    const val HZ_THAP = 70; const val HZ_CAO = 350
    const val NGUONG_NU = 165f          // cao độ trung vị ≥ ngưỡng này → giọng nữ

    fun caoDo(mau: ShortArray, n: Int, tanSo: Int): Float? {
        if (n < tanSo / 25) return null
        var e = 0.0; for (i in 0 until n) e += mau[i] * mau[i].toDouble()
        if (sqrt(e / n) < 500) return null                       // quá nhỏ → không phải tiếng nói rõ
        val lagMin = tanSo / HZ_CAO; val lagMax = minOf(tanSo / HZ_THAP, n / 2)
        var tot = -1.0; var lagTot = -1
        for (lag in lagMin..lagMax) {
            var s = 0.0; var a = 0.0; var b = 0.0
            var i = 0
            while (i + lag < n) { val x = mau[i].toDouble(); val y = mau[i + lag].toDouble(); s += x * y; a += x * x; b += y * y; i += 2 }
            val r = if (a > 0 && b > 0) s / sqrt(a * b) else 0.0
            if (r > tot) { tot = r; lagTot = lag }
        }
        if (tot < 0.55 || lagTot <= 0) return null                   // không đủ tuần hoàn (nhạc, tiếng ồn, phụ âm)
        return tanSo.toFloat() / lagTot
    }

    /** Gom cao độ của cả câu, trả về "nu"/"nam" hoặc null nếu chưa đủ dữ liệu. */
    class GiongNguoiNoi {
        private val ds = ArrayList<Float>()
        fun them(hz: Float?) { if (hz != null) ds += hz }
        fun ketQua(): String? {
            if (ds.size < 4) return null
            val s = ds.sorted(); val tv = s[s.size / 2]
            return if (tv >= NGUONG_NU) "nu" else "nam"
        }
        fun trungVi(): Float? = if (ds.isEmpty()) null else ds.sorted()[ds.size / 2]
        fun xoa() = ds.clear()
    }

    // ---------- Xếp hạng mô hình AI: mô hình tốt cho dịch lên đầu, bỏ mô hình không dùng để trò chuyện ----------
    private val KHONG_PHAI_CHAT = Regex("whisper|tts|guard|embed|playai|orpheus|moderation|transcri|audio|image|vision-only|prompt-guard|dall|realtime|search-preview|davinci|babbage|-sm$|rerank|ocr", RegexOption.IGNORE_CASE)
    private val NEN_DUNG = listOf("gpt-oss-120b", "qwen3", "kimi", "llama-4", "deepseek-chat", "deepseek-v", "gemini-flash-latest", "gemini-3", "flash", "claude", "gpt-5", "gpt-4.1", "mistral-large", "gemma-3-27b", "gpt-oss-20b")
    private val NHO = Regex("allam|-1b|-2b|-3b|-7b|-8b|1\\.5b|nano|tiny|mini-?instruct|gemma-3-(1|4)b", RegexOption.IGNORE_CASE)

    fun laNho(id: String) = NHO.containsMatchIn(id)
    fun laChat(id: String) = !KHONG_PHAI_CHAT.containsMatchIn(id)
    fun diem(id: String): Int {
        val k = NEN_DUNG.indexOfFirst { id.contains(it, ignoreCase = true) }
        return (if (k >= 0) 100 - k else 0) - (if (laNho(id)) 200 else 0)
    }

    /** Lọc + xếp danh sách: mô hình nên dùng lên đầu. */
    fun xepHang(ds: List<String>): List<String> = ds.filter(::laChat).distinct().sortedWith(compareByDescending<String> { diem(it) }.thenBy { it })

    fun nenDung(id: String) = diem(id) > 0
}

/** Danh sách giọng mạng có sẵn (Gemini). Giới tính để app tự đổi giọng nam/nữ theo người nói. */
object GiongGemini {
    data class Giong(val ten: String, val gioiTinh: String, val tinhCach: String)
    val DS = listOf(
        Giong("Kore", "nu", "chắc, rõ"), Giong("Aoede", "nu", "nhẹ nhàng"), Giong("Leda", "nu", "trẻ trung"), Giong("Zephyr", "nu", "tươi sáng"),
        Giong("Callirrhoe", "nu", "thoải mái"), Giong("Despina", "nu", "mượt"), Giong("Sulafat", "nu", "ấm"), Giong("Vindemiatrix", "nu", "dịu dàng"),
        Giong("Puck", "nam", "vui tươi"), Giong("Charon", "nam", "truyền đạt"), Giong("Fenrir", "nam", "hào hứng"), Giong("Orus", "nam", "chắc"),
        Giong("Iapetus", "nam", "rõ ràng"), Giong("Algieba", "nam", "mượt"), Giong("Sadaltager", "nam", "hiểu biết"), Giong("Achird", "nam", "thân thiện"),
    )
}
