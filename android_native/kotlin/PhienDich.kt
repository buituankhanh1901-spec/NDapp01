package com.dichsongngu.dich_song_ngu

import org.json.JSONObject

/** PHIÊN DỊCH VIÊN: dùng skill (assets/phien_dich_vien.md) làm hướng dẫn cho AI, gửi kèm ngữ cảnh + thuật ngữ,
 *  nhận JSON {dich, camxuc, con_lai, thuat_ngu}. Câu chưa trọn ý được giữ lại (con_lai) để ghép với đoạn sau.
 *  Logic thuần, có bài kiểm tra. */
object PhienDich {
    const val SO_CAU_NGU_CANH = 4
    const val GIU_CAU_DO_TOI_DA_MS = 6000L   // câu dở chờ quá lâu (người nói ngừng hẳn) thì dịch luôn
    const val DOAN_TOI_DA = 400              // giữ câu dở dài quá mức này thì dịch luôn (tránh phụ đề trễ mãi)

    private val TEN = mapOf("vi" to "tiếng Việt", "en" to "tiếng Anh", "zh" to "tiếng Trung", "ja" to "tiếng Nhật", "ko" to "tiếng Hàn",
        "fr" to "tiếng Pháp", "de" to "tiếng Đức", "es" to "tiếng Tây Ban Nha", "ru" to "tiếng Nga", "it" to "tiếng Ý",
        "pt" to "tiếng Bồ Đào Nha", "hi" to "tiếng Hindi", "th" to "tiếng Thái")

    data class KetQua(val dich: String, val camXuc: NguDieu.CamXuc, val conLai: String, val thuatNgu: Map<String, String>)

    /** Điền các chỗ trống trong skill. */
    fun dienSkill(skill: String, goc: String, dich: String, theLoai: String, xungHo: String): String =
        skill.replace(Regex("(?s)^---.*?---\\s*"), "")                 // bỏ phần đầu (name/description)
            .replace("{GOC}", TEN[goc] ?: goc).replace("{DICH}", TEN[dich] ?: dich)
            .replace("{THE_LOAI}", theLoai.ifBlank { "chưa rõ" })
            .replace("{XUNG_HO}", xungHo.ifBlank { "dùng tôi/bạn, lịch sự trung tính" })
            .replace("{DS_CAM_XUC}", NguDieu.DS_MA)

    /** Nội dung gửi kèm mỗi lần dịch. */
    fun noiDung(doan: String, nguCanh: List<Pair<String, String>>, thuatNgu: Map<String, String>, tuDien: String, het: Boolean,
                lanTruoc: Map<String, String> = emptyMap()): String {
        val sb = StringBuilder()
        val nc = nguCanh.takeLast(SO_CAU_NGU_CANH)
        if (nc.isNotEmpty()) sb.append("Ngữ cảnh:\n").append(nc.joinToString("\n") { "\"${it.first}\" → \"${it.second}\"" }).append("\n\n")
        val td = tuDien.lines().map { it.trim() }.filter { it.contains("=") }
        if (td.isNotEmpty()) sb.append("Từ điển riêng:\n").append(td.joinToString("\n")).append("\n\n")
        val cu = lanTruoc.filterKeys { k -> thuatNgu.keys.none { it.equals(k, true) } }
        if (cu.isNotEmpty()) sb.append("Thuật ngữ từ lần xem trước (tham khảo):\n").append(cu.entries.joinToString("\n") { "${it.key} = ${it.value}" }).append("\n\n")
        if (thuatNgu.isNotEmpty()) sb.append("Thuật ngữ đã dùng:\n").append(thuatNgu.entries.joinToString("\n") { "${it.key} = ${it.value}" }).append("\n\n")
        if (het) sb.append("Hết đoạn: có\n")
        sb.append("Đoạn mới:\n").append(doan.trim())
        return sb.toString()
    }

    /** Đọc câu trả lời của AI. Không có JSON → coi cả câu trả lời là bản dịch (vẫn tách thẻ cảm xúc nếu có). */
    fun docKetQua(tho: String): KetQua? {
        val t = tho.replace(Regex("(?s)<think>.*?</think>"), "").replace("```json", "").replace("```", "").trim()
        if (t.isEmpty()) return null
        val a = t.indexOf('{'); val b = t.lastIndexOf('}')
        if (a >= 0 && b > a) {
            try {
                val o = JSONObject(t.substring(a, b + 1))
                if (o.has("dich") || o.has("con_lai")) {
                    val tn = o.optJSONObject("thuat_ngu")
                    val m = LinkedHashMap<String, String>()
                    tn?.keys()?.forEach { k -> val v = tn.optString(k); if (k.isNotBlank() && v.isNotBlank() && k.length < 60) m[k.trim()] = v.trim() }
                    return KetQua(o.optString("dich").trim(), NguDieu.CamXuc.tu(o.optString("camxuc")), o.optString("con_lai").trim(), m)
                }
            } catch (_: Throwable) {}
        }
        val (cx, chu) = NguDieu.tachCamXuc(AiDich.lamSach(t) ?: return null)
        return KetQua(chu, cx, "", emptyMap())
    }

    /** Không dùng AI: tách phần câu đã trọn (kết thúc bằng . ? ! …) và phần dở ở cuối (dựa vào dấu câu của Whisper). */
    fun tachCauTron(van: String): Pair<String, String> {
        val t = van.trim()
        val m = Regex("[.!?…。！？](?=[\"'”’)]*\\s|[\"'”’)]*$)").findAll(t).lastOrNull() ?: return "" to t
        var cuoi = m.range.last + 1
        while (cuoi < t.length && t[cuoi] in "\"'”’)") cuoi++
        return t.substring(0, cuoi).trim() to t.substring(cuoi).trim()
    }

    /** Bộ nhớ thuật ngữ trong một lần xem: tối đa 40 cặp, cặp mới đẩy cặp cũ nhất ra. */
    class ThuatNgu(private val toiDa: Int = 40) {
        private val m = LinkedHashMap<String, String>()
        fun them(moi: Map<String, String>) { moi.forEach { (k, v) -> m.remove(k); m[k] = v }; while (m.size > toiDa) m.remove(m.keys.first()) }
        fun ds(): Map<String, String> = LinkedHashMap(m)
    }

    /** Giữ câu dở giữa các lần dịch. */
    class GiuCau {
        var conLai = ""; private set
        private var tuLuc = -1L                 // lúc có tiếng mới gần nhất trong khi đang giữ câu dở
        /** Ghép câu dở lần trước với văn bản mới. */
        fun ghep(moi: String): String = listOf(conLai, moi.trim()).filter { it.isNotBlank() }.joinToString(" ")
        fun datConLai(s: String, bayGio: Long) { conLai = s.trim(); tuLuc = if (conLai.isBlank()) -1 else bayGio }
        fun xoa() { conLai = ""; tuLuc = -1 }
        /** Câu dở đã chờ quá lâu → nên dịch luôn. */
        fun quaLau(bayGio: Long, toiDa: Long = GIU_CAU_DO_TOI_DA_MS) = conLai.isNotBlank() && tuLuc >= 0 && bayGio - tuLuc >= toiDa
    }
}

/** ĐIỀU PHỐI DỊCH cho từng đoạn nghe được: ghép câu dở → gửi AI theo skill → giữ phần chưa trọn ý → nhớ thuật ngữ.
 *  AI lỗi thì dùng bộ dịch dự phòng (Google / ML Kit) với phần câu đã trọn (theo dấu câu nếu có).
 *  Thuần (các hàm gọi mạng được truyền vào) → có bài kiểm tra. */
class ThongDich(
    private val he: String,                              // skill đã điền
    private val tuDien: String,                          // từ điển riêng của người dùng
    private val coDauCau: Boolean,                       // văn bản có dấu câu (Whisper) hay không (Vosk)
    private val goiAi: ((String) -> String?)?,           // nd → câu trả lời thô (null = lỗi). null = không dùng AI
    private val duPhong: (String) -> String?,            // dịch dự phòng
    private val bayGio: () -> Long = { System.currentTimeMillis() },
    val so: SoThuatNgu? = null,                          // sổ thuật ngữ nhớ qua các lần xem
) {
    data class Hien(val goc: String, val dich: String, val camXuc: NguDieu.CamXuc, val boDich: String)

    val giu = PhienDich.GiuCau()
    val thuatNgu = PhienDich.ThuatNgu()
    private val nguCanh = ArrayDeque<Pair<String, String>>()
    var demAi = 0; private set
    var demDuPhong = 0; private set
    var loiAiCuoi = ""; private set

    fun nenXa() = giu.quaLau(bayGio())

    /** van = văn bản mới nghe được; het = dịch hết (người nói đã ngừng lâu). */
    fun xuLy(van: String, het: Boolean = false, dauCau: Boolean = coDauCau): Hien? {   // dauCau: theo nguồn nghe của đoạn này (1.7.8)
        val doan = giu.ghep(van)
        if (doan.isBlank()) return null
        val hetDoan = het || doan.length > PhienDich.DOAN_TOI_DA
        goiAi?.let { ai ->
            val tho = ai(PhienDich.noiDung(doan, nguCanh.toList(), thuatNgu.ds(), tuDien, hetDoan, so?.lienQuan(doan) ?: emptyMap()))
            val kq = tho?.let { PhienDich.docKetQua(it) }
            if (kq != null) {
                demAi++
                val conLai = if (hetDoan) "" else kq.conLai.takeIf { it.isNotBlank() && doan.contains(it) } ?: ""
                giu.datConLai(conLai, bayGio())
                thuatNgu.them(kq.thuatNgu); so?.them(kq.thuatNgu, bayGio())
                if (kq.dich.isBlank()) return null
                val phanGoc = if (conLai.isNotBlank()) doan.substring(0, doan.lastIndexOf(conLai)).trim() else doan
                ghiNho(phanGoc, kq.dich)
                return Hien(phanGoc, kq.dich, kq.camXuc, "ai")
            }
            loiAiCuoi = "AI không trả lời được"
        }
        // Dự phòng: chỉ dịch phần đã trọn câu (nếu biết dấu câu), phần dở giữ lại
        val (tron, conLai) = if (dauCau && !hetDoan) PhienDich.tachCauTron(doan) else doan to ""
        if (tron.isBlank()) { giu.datConLai(conLai, bayGio()); return null }
        val d = duPhong(tron) ?: run { giu.datConLai(conLai, bayGio()); return null }
        demDuPhong++
        giu.datConLai(conLai, bayGio())
        ghiNho(tron, d)
        val (cx, chu) = NguDieu.tachCamXuc(d)
        return Hien(tron, chu, cx, "duPhong")
    }

    private fun ghiNho(g: String, d: String) { nguCanh.addLast(g to d); while (nguCanh.size > PhienDich.SO_CAU_NGU_CANH) nguCanh.removeFirst() }
}
