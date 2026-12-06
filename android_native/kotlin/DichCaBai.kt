package com.dichsongngu.dich_song_ngu

import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.math.ceil

/** DỊCH CẢ BÀI (bản 1.6.2): phụ đề có sẵn → gộp thành câu → đọc lướt chốt tên riêng → dịch theo cụm có ngữ cảnh
 *  → nhiều AI nối nhau (Gemini → Groq → OpenRouter) → tầng cuối Google Dịch, ML Kit. Lưu sau mỗi cụm.
 *  Cách làm ghép theo VideoLingo (Apache-2.0, github.com/Huanshere/VideoLingo): gộp câu theo nghĩa,
 *  thuật ngữ chốt trước để cả bài thống nhất, giới hạn độ dài theo thời lượng câu để lồng tiếng kịp.
 *  Phần tính toán ở đây là hàm thuần (gọi mạng được truyền vào) → kiểm được trên máy build (DichCaBaiTest).
 *
 *  LỖI DỰ KIẾN:
 *  G1 nhãn [Music], (applause), ♪, >> → bỏ; đoạn chỉ có nhãn → bỏ hẳn
 *  G2 phụ đề có dấu câu: gộp đến . ? ! (kể cả ngoặc kép đứng sau)
 *  G3 viết tắt Mr. Dr. U.S. e.g. không phải hết câu     G3b "..." là câu còn tiếp
 *  G4 phụ đề tự động không dấu câu → ngắt khi lặng ≥ 0,8 giây, hoặc câu đã 8 giây / 25 từ
 *  G5 có dấu câu nhưng câu quá dài → cắt ở 15 giây / 45 từ, không mất chữ
 *  G6 lặng ≥ 2 giây → luôn ngắt               G7 tiếng Trung/Nhật: nối không dấu cách
 *  G8 số 3.5, giờ 10:30 không làm ngắt câu    G9 rỗng → rỗng
 *  N1 số tiếng tối đa = giây × 4,5 (ít nhất 3) N2 đếm tiếng: chỉ tính chữ có chữ cái/số
 *  T1 ứng viên tên riêng: cụm chữ viết hoa (≥ 2 chữ) hoặc từ viết hoa gặp ≥ 2 lần; bỏ I, OK, So, The…
 *  C1 chia cụm theo số ký tự, không cắt giữa câu, câu không liền nhau → cụm khác
 *  C2 mỗi cụm kèm 3 câu trước đã dịch + thuật ngữ CÓ MẶT trong cụm + từ điển riêng + số tiếng tối đa từng câu
 *  Y1 AI trả {"dich":{"1":…}}, {"1":…}, {"dich":[…]}, có ```json, <think> → đều đọc được
 *  Y2 thiếu / thừa / sai số câu → câu thiếu để trống, không lệch câu    Y3 bản dịch rỗng = thiếu
 *  Y4 không phải JSON → coi như AI trả lời hỏng
 *  (A1–A13, R1–R7, D1–D2 về chọn AI / chạy đua / đọc lướt: từ 1.6.4 nằm ở ChiaViec.kt, mã K…)
 *  L1 lưu sau mỗi miếng, mở lại dịch tiếp phần còn thiếu   L2 tệp hỏng → xoá, dịch lại
 *  L3 câu gốc khác bản đã lưu (đổi cách gộp) → không dùng bản cũ   L4 bấm Dừng → dừng ngay sau lượt gọi đang chạy
 *  L5 tên tệp theo video + tiếng gốc + tiếng dịch, bỏ ký tự lạ
 *  L6 bấm Dịch khi đang dịch → không chạy 2 luồng (ở ChayDichBai) */
object DichCaBai {
    const val KY_TU_MOI_CUM = 2400            // ~30 câu mỗi lần gọi AI: đủ ngữ cảnh, không quá dài để AI bỏ sót
    const val SO_CAU_NGU_CANH = 3
    const val TIENG_MOI_GIAY = 4.5            // tiếng Việt đọc thường ~4–5 tiếng/giây
    const val LANG_NGAT_CO_DAU = 2000L        // G6
    const val LANG_NGAT_TU_DONG = 800L        // G4
    const val GOOGLE_MOI_LAN = 25             // số câu mỗi lần gọi Google Dịch

    data class Cau(val bd: Long, val kt: Long, val goc: String)
    const val LOP1 = "Google1"            // 1.6.7.2: bản Google dịch nhanh lớp 1, AI dịch lại sau

    // ---------- G: gộp đoạn thành câu ----------
    private val NHAN = Regex("""\[[^\]]{0,40}]|\((?:music|applause|laughter|laughs|laughing|cheering|inaudible|nhạc|vỗ tay|cười)[^)]{0,20}\)|[♪♫]+|>>""", RegexOption.IGNORE_CASE)
    private val VIET_TAT = setOf("mr", "mrs", "ms", "dr", "prof", "st", "vs", "etc", "e.g", "i.e", "u.s", "u.k", "jr", "sr", "no", "mt", "inc", "ltd", "co")

    fun lamSach(chu: String) = chu.replace(NHAN, " ").replace(Regex("\\s+"), " ").trim()

    /** Đoạn này kết thúc một câu? (G2, G3, G3b) */
    fun ketCau(chu: String): Boolean {
        val t = chu.trimEnd().trimEnd('"', '\'', '”', '’', ')', ']', '»')
        if (t.isEmpty()) return false
        if (t.endsWith("...") || t.endsWith("…")) return false                       // G3b
        if (t.last() in "。！？") return true
        if (t.last() !in ".!?") return false
        if (t.last() == '.') {
            val tu = t.substringAfterLast(' ').trimStart('"', '\'', '“', '‘', '(').dropLast(1).lowercase()
            if (tu in VIET_TAT) return false                                          // G3
        }
        return true
    }

    private fun soTu(s: String, kyTu: Boolean) = if (kyTu) s.replace(" ", "").length / 2 else s.split(' ').count { it.isNotBlank() }

    fun gopCau(doan: List<PhuDeYoutube.Doan>, kyTu: Boolean = false): List<Cau> {
        val sach = doan.map { it to lamSach(it.chu) }.filter { it.second.isNotEmpty() }      // G1
        if (sach.isEmpty()) return emptyList()                                              // G9
        val coDau = sach.count { ketCau(it.second) } * 10 >= sach.size                       // ≥ 10% đoạn có dấu hết câu
        val lang = if (coDau) LANG_NGAT_CO_DAU else LANG_NGAT_TU_DONG
        val maxMs = if (coDau) 15_000L else 8_000L
        val maxTu = if (coDau) 45 else 25
        val kq = ArrayList<Cau>()
        val sb = StringBuilder(); var bd = 0L; var kt = 0L
        fun xa() { if (sb.isNotBlank()) kq += Cau(bd, kt, sb.toString().trim()); sb.setLength(0) }
        for ((d, chu) in sach) {
            if (sb.isNotEmpty() && (d.bdMs - kt >= lang || d.ktMs - bd > maxMs || soTu(sb.toString(), kyTu) + soTu(chu, kyTu) > maxTu)) xa()   // G4, G5, G6
            if (sb.isEmpty()) bd = d.bdMs else if (!kyTu) sb.append(' ')                     // G7
            sb.append(chu); kt = d.ktMs
            if (coDau && ketCau(chu)) xa()
        }
        xa()
        return kq
    }

    // ---------- N: độ dài ----------
    fun soTiengToiDa(ms: Long) = maxOf(3, ceil(ms / 1000.0 * TIENG_MOI_GIAY).toInt())
    fun demTieng(vi: String) = vi.split(Regex("\\s+")).count { w -> w.any { it.isLetterOrDigit() } }

    // ---------- T: ứng viên tên riêng, thuật ngữ ----------
    private val THUONG = setOf("i", "i'm", "i've", "i'll", "i'd", "ok", "okay", "yeah", "yes", "no", "oh", "so", "the", "a", "an", "and", "but", "or",
        "today", "well", "now", "this", "that", "these", "those", "what", "when", "where", "why", "how", "who", "if", "in", "on", "at", "for", "my",
        "our", "we", "you", "he", "she", "it", "they", "there", "here", "hi", "hello", "also", "then", "just", "because", "after", "before", "as",
        "let's", "it's", "that's", "there's", "we're", "you're", "they're", "don't", "can't", "do", "is", "are", "was", "right", "thank", "thanks", "mr", "mrs", "dr")

    fun ungVienTen(cau: List<Cau>, toiDa: Int = 40): List<String> {
        val dem = LinkedHashMap<String, Int>()
        for (c in cau) {
            val tu = c.goc.split(Regex("\\s+")).map { it.trim('"', '\'', '“', '”', '‘', '’', '(', ')', '[', ']', ',', '.', '!', '?', ';', ':', '-') }
            var i = 0
            while (i < tu.size) {
                if (tu[i].firstOrNull()?.isUpperCase() != true) { i++; continue }
                var j = i
                while (j < tu.size && tu[j].firstOrNull()?.isUpperCase() == true) j++
                val cum = tu.subList(i, j).dropWhile { it.lowercase() in THUONG }        // bỏ chữ đầu câu thông thường
                if (cum.isNotEmpty() && !(cum.size == 1 && cum[0].length < 2)) dem.merge(cum.joinToString(" "), 1, Int::plus)
                i = j
            }
        }
        return dem.filter { (k, n) -> k.contains(' ') || n >= 2 }.entries.sortedWith(compareByDescending<Map.Entry<String, Int>> { it.value }.thenByDescending { it.key.length })
            .map { it.key }.take(toiDa)
    }

    /** Thuật ngữ của cả bài (đọc lướt + AI chốt thêm trong lúc dịch). */
    class ThuatNguBai(private val toiDa: Int = 80) {
        private val m = LinkedHashMap<String, String>()
        @Synchronized fun them(moi: Map<String, String>) {
            moi.forEach { (k, v) -> val kk = k.trim(); val vv = v.trim(); if (kk.isNotEmpty() && vv.isNotEmpty() && kk.length < 60) { m.remove(kk); m[kk] = vv } }
            while (m.size > toiDa) m.remove(m.keys.first())
        }
        @Synchronized fun ds(): Map<String, String> = LinkedHashMap(m)
    }

    /** Bản dịch của một video (song song với danh sách câu). */
    class BanDich(val cau: List<Cau>) {
        val dich = Array(cau.size) { "" }
        val boDich = Array(cau.size) { "" }
        val thuatNgu = ThuatNguBai()
        var xungHo = ""; var theLoai = ""
        val soDaDich get() = dich.count { it.isNotBlank() }
        /** 1.6.7.2 (dịch 2 lớp): câu chỉ mới có bản Google lớp 1 → AI vẫn phải dịch lại. */
        fun canDich(i: Int) = dich[i].isBlank() || boDich[i] == LOP1
        val soAiDich get() = cau.indices.count { !canDich(it) }
        /** 1.6.7.3: xoá các câu lớp 1 Google (bản 1.6.7.2) để AI dịch lại có ngữ cảnh; trả số câu đã xoá. */
        fun boLop1(): Int { var n = 0; for (i in cau.indices) if (boDich[i] == LOP1) { dich[i] = ""; boDich[i] = ""; n++ }; return n }
        fun chuaDich() = cau.indices.filter { canDich(it) }
    }

    // ---------- C: chia cụm + nội dung gửi AI ----------
    fun chiaCum(cau: List<Cau>, idx: List<Int>, kyTuToiDa: Int = KY_TU_MOI_CUM, kyTuCumDau: Int = kyTuToiDa): List<List<Int>> {
        val kq = ArrayList<List<Int>>(); var cur = ArrayList<Int>(); var dai = 0
        for (i in idx) {
            val n = cau[i].goc.length
            val gioiHan = if (kq.isEmpty()) kyTuCumDau else kyTuToiDa                          // R5
            if (cur.isNotEmpty() && (i != cur.last() + 1 || dai + n > gioiHan)) { kq += cur; cur = ArrayList(); dai = 0 }
            cur += i; dai += n
        }
        if (cur.isNotEmpty()) kq += cur
        return kq
    }

    /** nguCanh: câu ngay trước (gốc → đã dịch; chưa dịch thì để ""). sau: câu gốc ngay sau, chỉ để hiểu mạch (1.6.4: miếng dịch song song). */
    fun noiDungCum(cau: List<Cau>, idx: List<Int>, nguCanh: List<Pair<String, String>>, thuatNgu: Map<String, String>, tuDien: String,
                   sau: List<String> = emptyList()): String {
        val van = idx.joinToString(" ") { cau[it].goc }.lowercase()
        val sb = StringBuilder()
        val tn = thuatNgu.filterKeys { van.contains(it.lowercase()) }
        if (tn.isNotEmpty()) sb.append("Thuật ngữ (bắt buộc dùng đúng):\n").append(tn.entries.joinToString("\n") { "${it.key} = ${it.value}" }).append("\n\n")
        val td = tuDien.lines().map { it.trim() }.filter { it.contains("=") }
        if (td.isNotEmpty()) sb.append("Từ điển riêng (bắt buộc):\n").append(td.joinToString("\n")).append("\n\n")
        if (nguCanh.isNotEmpty()) sb.append("Ngữ cảnh (các câu ngay trước):\n").append(nguCanh.joinToString("\n") { if (it.second.isBlank()) "\"${it.first}\"" else "\"${it.first}\" → \"${it.second}\"" }).append("\n\n")
        sb.append("Câu cần dịch:\n")
        idx.forEachIndexed { k, i -> sb.append("${k + 1}. [≤${soTiengToiDa(cau[i].kt - cau[i].bd)}] ${cau[i].goc}\n") }
        if (sau.isNotEmpty()) sb.append("\nCâu kế tiếp (chỉ để hiểu mạch, KHÔNG dịch):\n").append(sau.joinToString("\n") { "\"$it\"" }).append('\n')
        return sb.toString().trimEnd()
    }

    private fun nguCanhTruoc(bd: BanDich, dau: Int): List<Pair<String, String>> {
        val kq = ArrayList<Pair<String, String>>(); var i = dau - 1
        while (i >= 0 && kq.size < SO_CAU_NGU_CANH) { if (bd.dich[i].isNotBlank()) kq.add(0, bd.cau[i].goc to bd.dich[i]); i-- }
        return kq
    }

    // ---------- Y: đọc câu trả lời ----------
    data class KetQuaCum(val dich: Map<Int, String>, val thuatNgu: Map<String, String>)

    internal fun catJson(tho: String): String? {
        val t = tho.replace(Regex("(?s)<think>.*?</think>"), "").replace("```json", "").replace("```", "").trim()
        val a = t.indexOf('{'); val b = t.lastIndexOf('}')
        return if (a >= 0 && b > a) t.substring(a, b + 1) else null
    }

    internal fun thanhMap(o: JSONObject?): Map<String, String> {
        val m = LinkedHashMap<String, String>()
        o?.keys()?.forEach { k -> val v = o.optString(k); if (k.isNotBlank() && v.isNotBlank()) m[k] = v }
        return m
    }

    fun docCum(tho: String, soCau: Int): KetQuaCum? {
        val o = try { JSONObject(catJson(tho) ?: return null) } catch (_: Throwable) { return null }
        val m = LinkedHashMap<Int, String>()
        val dsMang = o.optJSONArray("dich")
        if (dsMang != null) for (k in 0 until dsMang.length()) dsMang.optString(k).trim().takeIf { it.isNotEmpty() && k < soCau }?.let { m[k + 1] = it }
        else {
            val nguon = o.optJSONObject("dich") ?: o
            nguon.keys().forEach { k -> val so = k.trim().toIntOrNull(); val v = nguon.optString(k).trim(); if (so != null && so in 1..soCau && v.isNotEmpty()) m[so] = v }   // Y2, Y3
        }
        if (m.isEmpty()) return null                                                       // Y4
        return KetQuaCum(m, thanhMap(o.optJSONObject("thuat_ngu")))
    }

    // ---------- A: điều phối nhiều AI ----------
    /** ma: mã HTTP (0 = chưa gửi được, thử lại được; -1 = đã gửi nhưng chờ trả lời quá giờ). than: chữ AI trả lời (khi 200) hoặc thân lỗi. choMs: máy chủ bảo chờ bao lâu. */
    /** tok = tổng token thật máy chủ đếm (0 = không rõ); conTok/hoiTokMs = hạn mức máy chủ báo trong phần đầu (-1/0 = không rõ). */
    data class TraLoi(val ma: Int, val than: String, val choMs: Long = 0, val tok: Int = 0, val conTok: Int = -1, val hoiTokMs: Long = 0)
    /** K19: tổng token thật của một lượt (OpenAI/Groq/Mistral: usage.total_tokens; Gemini gốc: usageMetadata.totalTokenCount). 0 = không rõ. */
    fun tokenThat(s: String): Int = try {
        val o = JSONObject(s)
        o.optJSONObject("usage")?.let { u -> u.optInt("total_tokens", 0).takeIf { it > 0 } ?: (u.optInt("prompt_tokens", u.optInt("input_tokens")) + u.optInt("completion_tokens", u.optInt("output_tokens"))) }
            ?: o.optJSONObject("usageMetadata")?.optInt("totalTokenCount", 0) ?: 0
    } catch (_: Throwable) { 0 }

    data class KetQuaLuot(val theLoai: String, val xungHo: String, val soThuatNgu: Int)

    // Điều phối nhiều AI: xem ChiaViec.kt (1.6.4 thay DieuPhoi 1.6.2–1.6.3 bằng khu nhiều làn + băm nhỏ).

    // ---------- Skill ----------
    private val TEN_NN = mapOf("vi" to "tiếng Việt", "en" to "tiếng Anh", "zh" to "tiếng Trung", "ja" to "tiếng Nhật", "ko" to "tiếng Hàn",
        "fr" to "tiếng Pháp", "de" to "tiếng Đức", "es" to "tiếng Tây Ban Nha", "ru" to "tiếng Nga", "it" to "tiếng Ý", "pt" to "tiếng Bồ Đào Nha", "hi" to "tiếng Hindi", "th" to "tiếng Thái")

    fun dienSkill(skill: String, goc: String, dich: String, theLoai: String, xungHo: String): String =
        skill.replace(Regex("(?s)^---.*?---\\s*"), "")
            .replace("{GOC}", TEN_NN[goc.substringBefore('-')] ?: goc).replace("{DICH}", TEN_NN[dich] ?: dich)
            .replace("{THE_LOAI}", theLoai.ifBlank { "chưa rõ" })
            .replace("{XUNG_HO}", xungHo.ifBlank { "tự chọn theo quan hệ người nói; chưa rõ thì tôi/bạn" })

    // ---------- L: lưu bản dịch ----------
    fun tenTep(id: String, goc: String, dich: String) = "${id.replace(Regex("[^A-Za-z0-9_-]"), "")}_${goc.substringBefore('-')}_$dich.json"

    fun ghi(f: File, bd: BanDich) {
        try {
            val ds = JSONArray()
            bd.cau.forEachIndexed { i, c -> ds.put(JSONArray().put(c.bd).put(c.kt).put(c.goc).put(bd.dich[i]).put(bd.boDich[i])) }
            val tn = JSONObject(); bd.thuatNgu.ds().forEach { (k, v) -> tn.put(k, v) }
            f.parentFile?.mkdirs()
            val tam = File(f.path + ".tam")                                                         // ghi tệp tạm rồi đổi tên: tắt app giữa chừng không hỏng tệp
            tam.writeText(JSONObject().put("cau", ds).put("thuatNgu", tn).put("xungHo", bd.xungHo).put("theLoai", bd.theLoai).toString())
            if (!tam.renameTo(f)) { f.delete(); tam.renameTo(f) }
        } catch (e: Throwable) { NhatKy.loi("Lưu bản dịch", e) }
    }

    /** Đọc bản đã lưu nếu khớp đúng danh sách câu (L3). Tệp hỏng → xoá (L2). */
    fun doc(f: File, cau: List<Cau>): BanDich? {
        if (!f.exists()) return null
        return try {
            val o = JSONObject(f.readText()); val ds = o.getJSONArray("cau")
            if (ds.length() != cau.size) return null
            for (i in cau.indices) if (ds.getJSONArray(i).getString(2) != cau[i].goc) return null
            val bd = BanDich(cau)
            for (i in cau.indices) { val a = ds.getJSONArray(i); bd.dich[i] = a.optString(3); bd.boDich[i] = a.optString(4) }
            bd.thuatNgu.them(thanhMap(o.optJSONObject("thuatNgu"))); bd.xungHo = o.optString("xungHo"); bd.theLoai = o.optString("theLoai")
            bd
        } catch (e: Throwable) { NhatKy.loi("Bản dịch đã lưu hỏng, dịch lại", e); f.delete(); null }
    }

    /** Đọc bản đã lưu để HIỆN (lấy luôn danh sách câu trong tệp, không so với phụ đề). */
    fun docTho(f: File): BanDich? {
        if (!f.exists()) return null
        return try {
            val ds = JSONObject(f.readText()).getJSONArray("cau")
            val cau = (0 until ds.length()).map { val a = ds.getJSONArray(it); Cau(a.getLong(0), a.getLong(1), a.getString(2)) }
            if (cau.isEmpty()) null else doc(f, cau)
        } catch (e: Throwable) { NhatKy.loi("Đọc bản dịch đã lưu", e); null }
    }
}
