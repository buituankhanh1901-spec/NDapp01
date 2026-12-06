package com.dichsongngu.dich_song_ngu

import org.json.JSONObject
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

/** LỒNG TIẾNG 1.6.7 — PHẦN TÍNH THUẦN (không dùng gì của Android → kiểm được trên máy build).
 *  Ý chính (bàn tròn DeepSeek, ChatGPT, Gemini, Perplexity 29/11): đặt giọng Việt theo GIỜ THẬT TỪNG CHỮ người nói,
 *  không theo giờ cả đoạn phụ đề; đo độ dài giọng thật rồi co giãn nhẹ; mọi khúc neo vào giờ tuyệt đối của video.
 *
 *  LỖI DỰ KIẾN (bài kiểm tra trong TuNoiTest):
 *  T1 json3 có sự kiện aAppend / dòng "\n" / chữ rỗng → bỏ          T2 chữ đầu mỗi sự kiện không có tOffsetMs → giờ = tStartMs
 *  T3 sự kiện chồng giờ (phụ đề cuộn 2 dòng) → sắp lại theo giờ, bỏ chữ trùng giờ trùng chữ
 *  T4 giờ kết thúc một chữ = chữ sau bắt đầu, nhưng trước quãng ngừng thì ước theo độ dài chữ (≤ 900ms)
 *  K1 câu có chữ → khúc bắt đầu đúng chữ đầu, kết thúc ở cuối chữ cuối (không dùng giờ đoạn)
 *  K2 câu không có chữ (phụ đề người làm) → dùng giờ câu
 *  K3 câu nhiều vế " | " → ranh giới vế bám vào quãng ngừng gần chỗ chia theo độ dài chữ nhất
 *  K4 vế luôn tăng dần, không vế nào rỗng hoặc ngắn hơn 300ms     K5 bỏ thẻ cảm xúc "[vui]" và khoảng trắng thừa
 *  S1 giọng ngắn hơn chỗ → tốc độ 1,0 (không kéo chậm)             S2 dài hơn ≤ 1,15 lần → co vừa khít chỗ nói
 *  S3 dài hơn nữa → được tràn tới trước khúc sau 60ms (tối đa 800ms), tốc độ ≤ 1,2
 *  S4 vẫn không vừa → báo cần rút gọn (dịch lại ngắn hơn); tốc độ vẫn chặn ở TOC_TOI_DA
 *  1.6.8.1 (người dùng: "một số câu bị hụt", chọn "cả hai"): tốc độ tối đa 1,3; khúc sau bắt đầu sớm [som] ms → câu trước phải xong trước đó;
 *  C1 khúc sau tới mà câu trước còn ≤ CHO_TOI_DA ms → chờ câu trước đọc xong      C2 vào muộn d ms → đọc nhanh thêm để đuổi kịp (tổng ≤ TOC_TOI_DA) */
object TuNoi {
    data class Tu(val bd: Long, val chu: String)
    data class Khuc(val cau: Int, val thu: Int, val bd: Long, val kt: Long, val vi: String)
    data class TocDo(val toc: Float, val ktDuKien: Long, val canRutGon: Boolean)

    const val TOC_VUA = 1.15f
    const val TOC_TOI_DA = 1.3f
    const val CHO_TOI_DA = 600L
    const val TRAN_TOI_DA = 800L
    const val CACH_KHUC_SAU = 60L

    // ---------- T: đọc json3 ----------
    fun docJson3(s: String): List<Tu> {
        val ev = try { JSONObject(s).optJSONArray("events") } catch (_: Throwable) { null } ?: return emptyList()
        val ds = ArrayList<Tu>()
        for (i in 0 until ev.length()) {
            val e = ev.optJSONObject(i) ?: continue
            if (e.optInt("aAppend") == 1) continue                                     // T1
            val segs = e.optJSONArray("segs") ?: continue
            val t0 = e.optLong("tStartMs")
            for (j in 0 until segs.length()) {
                val g = segs.optJSONObject(j) ?: continue
                val w = g.optString("utf8").trim()
                if (w.isEmpty()) continue
                ds.add(Tu(t0 + g.optLong("tOffsetMs", 0), w))                          // T2
            }
        }
        ds.sortBy { it.bd }                                                             // T3
        return ds.filterIndexed { i, t -> i == 0 || !(t.bd == ds[i - 1].bd && t.chu == ds[i - 1].chu) }
    }

    /** T4: giờ kết thúc của chữ i. */
    fun ketThuc(ds: List<Tu>, i: Int): Long {
        val t = ds[i]
        val uoc = t.bd + min(900L, 160L + 65L * t.chu.length)
        val sau = ds.getOrNull(i + 1)?.bd ?: return uoc
        return min(sau, uoc)
    }

    /** 1.6.7.2: vế kết thúc bằng từ chưa trọn nghĩa ("Tôi là một | người…") → nối sang vế sau. */
    private val TU_DO = setOf("là", "một", "của", "và", "những", "các", "cho", "với", "rằng", "thì", "mà", "để", "đã", "đang", "sẽ", "rất", "không",
        "nhưng", "hay", "hoặc", "vì", "nếu", "khi", "như", "này", "người", "cái", "sự", "việc", "được", "bị", "có", "ở", "từ", "về", "trong", "trên", "dưới")
    fun noiDo(ds: List<String>): List<String> {
        val kq = ArrayList<String>()
        for (v in ds) {
            val cuoi = kq.lastOrNull()?.trim()?.split(Regex("\\s+"))?.last()?.lowercase()
            if (cuoi != null && !Regex("[.?!,;:…\"”)]$").containsMatchIn(cuoi) && cuoi in TU_DO) kq[kq.size - 1] = "${kq.last()} $v" else kq.add(v)
        }
        return kq
    }

    private val THE = Regex("""^\s*\[[^\]]{1,20}]\s*""")
    fun lamSach(s: String) = s.replace(THE, "").replace(Regex("\\s+"), " ").trim()     // K5

    // ---------- K: dựng khúc lồng tiếng ----------
    fun dungKhuc(cau: List<DichCaBai.Cau>, dich: List<String>, tu: List<Tu>): List<Khuc> {
        val kq = ArrayList<Khuc>()
        var p = 0
        for (c in cau.indices) {
            val x = cau[c]
            val raw = dich.getOrNull(c)?.trim().orEmpty()
            if (raw.isEmpty()) continue
            val ve = noiDo(raw.split('|').map { lamSach(it) }.filter { it.isNotEmpty() })
            if (ve.isEmpty()) continue
            // chữ thuộc câu này: bắt đầu trong [bd - 250, kt - 50)
            while (p < tu.size && tu[p].bd < x.bd - 250) p++
            var q = p
            while (q < tu.size && tu[q].bd < x.kt - 50) q++
            val trong = (p until q).toList()
            val s = if (trong.isEmpty()) x.bd else tu[trong.first()].bd                // K1/K2
            val e = if (trong.isEmpty()) x.kt else max(ketThuc(tu, trong.last()), s + 300)
            if (ve.size == 1) { kq.add(Khuc(c, 0, s, e, ve[0])); p = q; continue }
            val ranh = chiaRanh(ve, s, e, trong.map { tu[it] }, trong.indices.map { ketThuc(tu, trong[it]) })
            for (k in ve.indices) kq.add(Khuc(c, k, ranh[k], ranh[k + 1], ve[k]))
            p = q
        }
        return kq
    }

    /** K3/K4: các mốc [s, r1, …, e] chia câu thành vế. */
    fun chiaRanh(ve: List<String>, s: Long, e: Long, tu: List<Tu>, ktTu: List<Long>): List<Long> {
        val tong = ve.sumOf { it.length }.coerceAtLeast(1)
        val ranh = ArrayList<Long>(); ranh.add(s)
        var luy = 0; var jDau = 1
        for (k in 0 until ve.size - 1) {
            luy += ve[k].length
            val dich = s + (e - s) * luy / tong
            var tot = dich; var diem = Long.MAX_VALUE
            for (j in jDau until tu.size) {                                              // chỉ xét chữ sau mốc trước (K4)
                val m = tu[j].bd
                if (m - dich > 1500) break
                if (dich - m > 1500) continue
                val ngung = (m - ktTu[j - 1]).coerceAtLeast(0)
                val d = abs(m - dich) - 2 * ngung
                if (d < diem) { diem = d; tot = m; jDau = j + 1 }
            }
            ranh.add(tot.coerceIn(ranh.last() + 300, e - 300 * (ve.size - 1 - k)))
        }
        ranh.add(e)
        for (i in 1 until ranh.size) if (ranh[i] < ranh[i - 1] + 300) ranh[i] = ranh[i - 1] + 300   // K4: không vế nào quá ngắn
        return ranh
    }

    // ---------- S: tốc độ đọc cho vừa chỗ ----------
    /** dai = độ dài giọng ở tốc độ 1,0; [bd, kt] = chỗ người nói; sau = giờ khúc kế (null = hết). */
    fun tocDo(dai: Long, bd: Long, kt: Long, sau: Long?, som: Long = 0): TocDo {
        val het = (sau ?: Long.MAX_VALUE) - som - CACH_KHUC_SAU                          // 1.6.8.1: khúc sau bắt đầu sớm [som] ms
        val cho = (min(kt, het) - bd).coerceAtLeast(200)
        val toiDa = max(bd + 200, min(kt + TRAN_TOI_DA, het))
        val can = dai.toFloat() / cho
        if (can <= 1f) return TocDo(1f, bd + dai, false)                                // S1
        if (can <= TOC_VUA) return TocDo(can, kt, false)                                // S2
        val cho2 = (toiDa - bd).coerceAtLeast(200)
        val can2 = dai.toFloat() / cho2
        val toc = can2.coerceIn(1f, TOC_TOI_DA)                                         // S3
        return TocDo(toc, bd + (dai / toc).toLong(), can2 > TOC_TOI_DA)                // S4
    }

    /** C1: khúc sau tới giờ, câu trước còn [conMs] → chờ nếu đủ ngắn và khúc sau không trễ quá CHO_TOI_DA + 100. */
    fun nenCho(conMs: Long, treNeuCho: Long): Boolean = conMs in 1..CHO_TOI_DA && treNeuCho <= CHO_TOI_DA + 100

    /** C2: hệ số đọc nhanh thêm khi vào muộn [tre] ms với giọng dài [daiMs] (đã co ở tốc độ [tocDaCo]). */
    fun tocDuoi(daiMs: Long, tre: Long, tocDaCo: Float): Float {
        if (tre <= 0 || daiMs <= 0) return 1f
        val can = daiMs.toFloat() / (daiMs - tre).coerceAtLeast(daiMs / 2)
        return can.coerceIn(1f, maxOf(1f, minOf(1.2f, TOC_TOI_DA / tocDaCo)))
    }

    /** Số tiếng tối đa khi nhờ AI rút gọn một khúc cho vừa chỗ (đọc ~ tiengMoiGiay ở tốc độ 1,15). */
    fun soTiengRutGon(bd: Long, sau: Long?, kt: Long, tiengMoiGiay: Double): Int {
        val cho = min(kt + TRAN_TOI_DA, (sau ?: Long.MAX_VALUE) - CACH_KHUC_SAU) - bd
        return max(3, (cho / 1000.0 * tiengMoiGiay * TOC_VUA).toInt())
    }

    // ---------- P: tới giờ một khúc thì làm gì (L2, L3 của LongTieng) ----------
    enum class Lam { BO_CHUA_CO_GIONG, BO_QUA_MUON, DOC_TU_DAU, DOC_TU_GIUA }
    /** tre = giờ video hiện tại - giờ khúc bắt đầu (ms). daiDuKien = khúc dài bao lâu sau khi co giãn. */
    fun lamGi(tre: Long, coGiong: Boolean, daiDuKien: Long): Lam = when {
        !coGiong -> Lam.BO_CHUA_CO_GIONG
        tre <= 250 -> Lam.DOC_TU_DAU
        tre <= daiDuKien / 2 -> Lam.DOC_TU_GIUA
        else -> Lam.BO_QUA_MUON
    }

    /** L1: vị trí mới khác hẳn vị trí dự đoán theo đồng hồ → người dùng vừa tua. */
    fun vuaTua(truoc: Long, msTroiQua: Long, tocVideo: Float, bayGio: Long) = abs(bayGio - (truoc + (msTroiQua * tocVideo).toLong())) > 700

    /** mm:ss cho hộp đen */
    fun gio(ms: Long): String { val g = ms.coerceAtLeast(0) / 1000; return "%02d:%02d".format(g / 60, g % 60) }

    /** L21 (1.6.10): có tua không — trình phát báo tua, HOẶC vị trí nhảy khác hẳn đồng hồ.
     *  Lúc video đang đệm / tạm dừng thì đồng hồ không chạy (tốc độ coi như 0) — trước đây bỏ qua lúc này nên tua lùi
     *  (YouTube phải đệm lại) không được nhận ra → các câu đã đọc bị coi là "đã qua" → mất giọng. */
    fun coTua(trinhPhatBao: Boolean, truoc: Long, msTroiQua: Long, tocVideo: Float, dangChay: Boolean, bayGio: Long) =
        trinhPhatBao || (truoc >= 0 && vuaTua(truoc, msTroiQua, if (dangChay) tocVideo else 0f, bayGio))
}
