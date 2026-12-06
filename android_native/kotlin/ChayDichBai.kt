package com.dichsongngu.dich_song_ngu

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.google.android.gms.tasks.Tasks
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/** CHẠY DỊCH CẢ BÀI ở luồng nền (bản 1.6.2; 1.6.4: khu nhiều làn AI). Mỗi lúc chỉ dịch một video (L6); giao diện hỏi tiến độ vài lần mỗi giây.
 *  Phần quyết định (gộp câu: DichCaBai.kt; băm + chia việc cho các làn: ChiaViec.kt) có bài kiểm tra;
 *  file này chỉ lo gọi mạng, ML Kit, luồng, lưu tệp. */
object ChayDichBai {
    const val CHO_MS = 70_000            // lưới an toàn; bộ chia việc tự ngắt lượt quá 60 giây (K10)
    const val TOKEN_TOI_DA = 4000        // miếng ≤ 10 câu

    @Volatile var dang = false; private set
    private val luot = java.util.concurrent.atomic.AtomicInteger()          // 1.6.6: mỗi lần bắt đầu dịch một lượt mới; lượt cũ chỉ ghi trạng thái khi còn là lượt hiện tại
    @Volatile private var bc: ChiaViec.BoChia? = null
    @Volatile private var batDauDich = 0L
    @Volatile private var id = ""
    @Volatile private var goc = ""
    @Volatile private var dichNN = ""
    @Volatile private var bd: DichCaBai.BanDich? = null
    @Volatile private var giaiDoan = ""           // docLuot | dich | xong | dung | loi
    @Volatile private var loi = ""
    @Volatile private var t0 = 0L
    @Volatile private var msXong = 0L
    private val ketNoi = java.util.concurrent.ConcurrentHashMap<String, HttpURLConnection>()   // làn → kết nối đang chờ (để ngắt: K10, K11, K13)

    fun thuMuc(ctx: Context) = File(ctx.filesDir, "dich_bai")

    /** Trả "ok" hoặc "dangChay" (đang dịch đúng video này). 1.6.6: đang dịch video khác thì dừng video đó (phần đã dịch vẫn lưu) rồi dịch video mới. */
    @Synchronized
    fun batDau(ctx: Context, vId: String, vGoc: String, vDich: String, doan: List<PhuDeYoutube.Doan>, nha: List<ChiaViec.Lan>,
               skill: String, skillLuot: String, theLoai: String, xungHo: String, tuDien: String): String {
        if (dang && id == vId) return "dangChay"
        if (dang) { NhatKy.tt("Dịch cả bài $id: chuyển sang video $vId → dừng video cũ, giữ ${bd?.soDaDich ?: 0} câu đã dịch"); bc?.dungNgay() }
        val kyTu = vGoc.substringBefore('-') in setOf("zh", "ja")
        val cau = DichCaBai.gopCau(doan, kyTu)
        val f = File(thuMuc(ctx), DichCaBai.tenTep(vId, vGoc, vDich))
        val b = DichCaBai.doc(f, cau) ?: DichCaBai.BanDich(cau)
        id = vId; goc = vGoc; dichNN = vDich; bd = b; loi = ""; giaiDoan = "docLuot"; t0 = System.currentTimeMillis(); msXong = 0
        nhaCuoi = nha
        dang = true
        NhatKy.tt("Dịch cả bài $vId: ${doan.size} đoạn → ${cau.size} câu, đã có ${b.soDaDich}, khu AI ${nha.size} làn: ${nha.joinToString(", ") { "${it.ten}${if (it.hang >= 2) "(phụ)" else ""}" }.ifEmpty { "chưa có khoá" }} → Google → ML Kit")
        val app = ctx.applicationContext
        val minh = luot.incrementAndGet()
        luongAnToan("Dịch cả bài") { chay(app, f, b, nha, skill, skillLuot, theLoai, xungHo, tuDien, doan.size, minh) }.start()
        return "ok"
    }

    private fun chay(ctx: Context, f: File, b: DichCaBai.BanDich, nha: List<ChiaViec.Lan>, skill: String, skillLuot: String,
                     theLoai: String, xungHo: String, tuDien: String, soDoan: Int, minh: Int) {
        fun laMinh() = minh == luot.get()
        val vId = id
        var ml: Pair<((String) -> String?), () -> Unit>? = null
        var d0: ChiaViec.BoChia? = null
        try {
            ml = taoMlKit(ctx, goc, dichNN)
            // 1.6.7.2 (A): Gemini Flash (không phải Lite) chỉ đọc lướt thuật ngữ, không dịch (2 hộp đen: 0 câu, treo 40–70s, 503)
            val (chiLuot, nhaDich) = nha.partition { laGeminiFlash(it) }
            if (chiLuot.isNotEmpty()) NhatKy.tt("Dịch cả bài $vId: ${chiLuot.joinToString { it.ten }} chỉ đọc lướt, không dịch")
            // 1.6.7.3: BỎ lớp 1 Google (dịch từng câu rời, không ngữ cảnh → lủng củng, cắt cụt). Chỉ hiện bản AI;
            // Google/ML Kit chỉ là đường lui khi mọi làn AI hỏng (đã có sẵn trong BoChia). Câu Google1 cũ → xoá để AI dịch lại.
            if (nha.isNotEmpty()) synchronized(b) { if (b.boLop1() > 0) DichCaBai.ghi(f, b) }
            val d = ChiaViec.BoChia(nhaDich.ifEmpty { nha }, ::goiAi, { ds -> googleCum(ds) }, ml?.first,
                huy = { n -> ketNoi[n.ten]?.let { c -> Thread { try { c.disconnect() } catch (_: Throwable) {} }.start() } })
            d0 = d
            if (laMinh()) bc = d else return
            if (nha.isNotEmpty() && b.soAiDich == 0 && b.thuatNgu.ds().isEmpty()) {          // K15: chỉ đọc lướt lần đầu
                if (chiLuot.isNotEmpty()) {                                                    // A: Gemini Flash đọc lướt, chờ tối đa 15 giây
                    val dl = ChiaViec.BoChia(chiLuot + nhaDich.take(1), ::goiAi, { null }, null, toiDaDocLuotMs = 15_000)
                    try { dl.docLuot(b, DichCaBai.dienSkill(skillLuot, goc, dichNN, "", "")) } finally { dl.dong() }
                } else d.docLuot(b, DichCaBai.dienSkill(skillLuot, goc, dichNN, "", ""))
                DichCaBai.ghi(f, b)
            }
            if (laMinh()) { giaiDoan = "dich"; batDauDich = System.currentTimeMillis() }
            val he = DichCaBai.dienSkill(skill, goc, dichNN, theLoai.ifBlank { b.theLoai }, xungHo.ifBlank { b.xungHo })
            if (!d.dung) d.dich(b, ChiaViec.bam(b.cau, b.chuaDich()), he, tuDien) { DichCaBai.ghi(f, b) }        // K14: lưu sau mỗi miếng
            val ms = System.currentTimeMillis() - t0
            if (laMinh()) { giaiDoan = if (d.dung) "dung" else "xong"; msXong = ms }
            val vuot = b.cau.indices.count { b.dich[it].isNotBlank() && DichCaBai.demTieng(b.dich[it]) * 10 > DichCaBai.soTiengToiDa(b.cau[it].kt - b.cau[it].bd) * 13 }
            NhatKy.tt("Dịch cả bài $vId: ${if (d.dung) "đã dừng" else "xong"} sau ${ms / 1000}s, ${b.soDaDich}/${b.cau.size} câu ($soDoan đoạn), " +
                "theo bộ ${d.soCauTheoBo}, ${b.thuatNgu.ds().size} thuật ngữ, $vuot câu dài hơn thời lượng quá 30%")
        } catch (e: Throwable) {
            if (laMinh()) { giaiDoan = "loi"; loi = e.javaClass.simpleName }; NhatKy.loi("Dịch cả bài $vId", e)
        } finally {
            try { ml?.second?.invoke() } catch (_: Throwable) {}
            try { d0?.dong() } catch (_: Throwable) {}
            if (laMinh()) dang = false
        }
    }

    // ---------- 1.6.7: RÚT GỌN CHO LỒNG TIẾNG ----------
    //  R1 dùng các làn AI của lần dịch gần nhất, thử lần lượt (làn phụ sau)   R2 kết quả phải ngắn hơn, ≤ số tiếng yêu cầu +2, không rỗng
    //  R3 ghi lại vào bản dịch đúng vế (giữ các vế khác, giữ dấu ngắt)       R4 không có làn / AI lỗi → null, lồng tiếng giữ câu cũ
    @Volatile private var nhaCuoi: List<ChiaViec.Lan> = emptyList()

    fun rutGon(cau: String, toiDaYeuCau: Int, goc: String): String? {
        val toiDa = maxOf(toiDaYeuCau, kotlin.math.ceil(DichCaBai.demTieng(cau) * 0.7).toInt())   // 1.6.7.2: cắt tối đa 30%, giữ ý
        val he = "Bạn rút gọn câu phụ đề tiếng Việt để lồng tiếng cho kịp thời gian. Giữ nguyên ý chính, tên riêng, số liệu; bỏ từ đệm, từ thừa; " +
            "văn nói tự nhiên. CHỈ trả về câu đã rút gọn, không giải thích, không ngoặc kép."
        val nd = "Câu gốc tiếng Anh: $goc\nCâu tiếng Việt hiện tại: $cau\nRút gọn còn tối đa $toiDa tiếng (âm tiết)."
        for (n in nhaCuoi.sortedBy { it.hang }.take(2)) {          // 1.6.7.1: tối đa 2 làn, đỡ chờ lâu
            val t = try { goiAi(n, he, nd) } catch (_: Throwable) { continue }
            if (t.ma != 200) continue
            val moi = t.than.trim().trim('"', '“', '”').lineSequence().firstOrNull { it.isNotBlank() }?.trim().orEmpty()
            if (moi.isEmpty() || moi.contains('|')) continue
            if (DichCaBai.demTieng(moi) >= DichCaBai.demTieng(cau) || DichCaBai.demTieng(moi) > toiDa + 2) continue      // R2
            if (DichCaBai.demTieng(moi) * 10 < DichCaBai.demTieng(cau) * 6) continue                               // 1.6.7.2: cắt quá tay → mất ý, bỏ
            NhatKy.tt("Rút gọn (${n.ten}): ${DichCaBai.demTieng(cau)} → ${DichCaBai.demTieng(moi)} tiếng")
            return moi
        }
        return null
    }

    /** R3: thay vế thứ [thu] của câu [i] bằng [moi] trong bản dịch đang mở (nếu đúng video) và ghi tệp. */
    fun thayVe(ctx: Context, vId: String, vGoc: String, vDich: String, i: Int, thu: Int, moi: String) {
        val f = File(thuMuc(ctx), DichCaBai.tenTep(vId, vGoc, vDich))
        val b = bd?.takeIf { id == vId && goc == vGoc && dichNN == vDich } ?: DichCaBai.docTho(f) ?: return
        synchronized(b) {
            val ve = b.dich.getOrNull(i)?.split('|')?.map { it.trim() }?.toMutableList() ?: return
            if (thu !in ve.indices) return
            ve[thu] = moi
            b.dich[i] = ve.joinToString(" | ")
            DichCaBai.ghi(f, b)
        }
    }

    /** A: Gemini Flash bản thường (không phải Lite) qua cổng Google. */
    fun laGeminiFlash(n: ChiaViec.Lan) = n.ch.url.contains("generativelanguage.googleapis.com") && n.ch.model.contains("flash") && !n.ch.model.contains("lite")

    /** C: lớp 1 — Google dịch các câu còn trống (từ chỗ đang xem trước), không ghi đè câu AI đã dịch. */
    private fun lop1(f: File, b: DichCaBai.BanDich, minh: Int) {
        val t0 = System.currentTimeMillis()
        var so = 0
        try {
            val dau = b.cau.indexOfFirst { it.kt > viTriXem }.coerceAtLeast(0)
            val thuTu = (dau until b.cau.size) + (0 until dau)
            for (lo in thuTu.filter { b.dich[it].isBlank() }.chunked(DichCaBai.GOOGLE_MOI_LAN * 2)) {
                if (minh != luot.get() || !dang) break
                val v = googleCum(lo.map { b.cau[it].goc }) ?: break
                synchronized(b) {
                    lo.forEachIndexed { k, i -> val s = v.getOrNull(k)?.trim().orEmpty(); if (s.isNotEmpty() && b.dich[i].isBlank()) { b.dich[i] = s; b.boDich[i] = DichCaBai.LOP1; so++ } }
                    DichCaBai.ghi(f, b)
                }
            }
            NhatKy.tt("Dịch cả bài $id: lớp 1 Google xong $so câu sau ${System.currentTimeMillis() - t0}ms")
        } catch (e: Throwable) { NhatKy.loi("Lớp 1 Google", e) }
    }
    @Volatile private var viTriXem = 0L

    fun dung() { NhatKy.tt("Dịch cả bài $id: bấm Dừng (đang chờ: ${ketNoi.keys.joinToString().ifEmpty { "không" }})"); bc?.dungNgay() }   // K13

    /** K16: người dùng đang xem / vừa tua tới ms → dịch phần đó trước. */
    fun uuTien(vId: String, ms: Long) {
        val b = bd ?: return
        if (!dang || vId != id) return
        viTriXem = ms
        val i = b.cau.indexOfFirst { it.kt > ms }.takeIf { it >= 0 } ?: return
        if (!b.canDich(i) && b.cau.getOrNull(i + 5)?.let { !b.canDich(i + 5) } != false) return          // chỗ đó AI đã dịch
        bc?.uuTien(i)
    }

    fun tienDo(): Map<String, Any?> {
        val b = bd
        return mapOf("dang" to dang, "id" to id, "giaiDoan" to giaiDoan, "xong" to (b?.soDaDich ?: 0), "xongAi" to (b?.soAiDich ?: 0), "tong" to (b?.cau?.size ?: 0),
            "nha" to (bc?.moTa ?: ""), "loi" to loi, "ms" to (if (dang) System.currentTimeMillis() - t0 else msXong),
            "cho" to (if (dang && giaiDoan == "dich" && batDauDich > 0) System.currentTimeMillis() - maxOf(batDauDich, bc?.lanCuoiCoKetQua ?: 0L) else 0L))   // đã bao lâu chưa có câu mới
    }

    /** Bản dịch để hiện: đang dịch video này thì lấy trong bộ nhớ, không thì đọc tệp đã lưu. null = chưa dịch lần nào. */
    fun banDich(ctx: Context, vId: String, vGoc: String, vDich: String): Map<String, Any?>? {
        val b = bd?.takeIf { id == vId && goc == vGoc && dichNN == vDich } ?: DichCaBai.docTho(File(thuMuc(ctx), DichCaBai.tenTep(vId, vGoc, vDich))) ?: return null
        return mapOf("bd" to b.cau.map { it.bd }, "kt" to b.cau.map { it.kt }, "goc" to b.cau.map { it.goc }, "dich" to b.dich.toList(),
            "boDich" to b.boDich.toList(), "xong" to b.soDaDich, "xongAi" to b.soAiDich, "tong" to b.cau.size)
    }

    // ---------- gọi AI (một cụm) ----------
    private fun goiAi(n: ChiaViec.Lan, he: String, nd: String): DichCaBai.TraLoi {
        val y = AiDich.taoYeuCauTho(n.ch, he, nd, TOKEN_TOI_DA)
        var c: HttpURLConnection? = null
        var daGui = false
        return try {
            c = URL(y.url).openConnection() as HttpURLConnection
            ketNoi[n.ten] = c
            c.connectTimeout = 15_000; c.readTimeout = CHO_MS
            y.dau.forEach { (k, v) -> c.setRequestProperty(k, v) }
            c.requestMethod = "POST"; c.doOutput = true; c.outputStream.use { it.write(y.than.toByteArray()) }
            daGui = true
            val ma = c.responseCode
            val s = (if (ma in 200..299) c.inputStream else c.errorStream)?.bufferedReader()?.use { it.readText() } ?: ""
            val dau = c.headerFields.filterKeys { it != null }.mapKeys { it.key.lowercase() }.mapValues { it.value.firstOrNull() ?: "" }
            val con = dau["x-ratelimit-remaining-tokens"]?.toIntOrNull() ?: -1                     // K20
            val hoi = dau["x-ratelimit-reset-tokens"]?.let { AiDich.HanMucAi.thoiGian(it) } ?: 0L
            when {
                ma in 200..299 -> { NhatKy.tt("AI ${n.ten}/${n.ch.model}: ${moTaToken(s)}"); DichCaBai.TraLoi(200, noiDung(n.ch.loai, s), 0, DichCaBai.tokenThat(s), con, hoi) }
                ma == 429 -> DichCaBai.TraLoi(429, s.take(300), choSau429(dau, s), 0, con, hoi)
                AiDich.laLoiMoHinh(ma, s) -> DichCaBai.TraLoi(404, s.take(300))
                else -> DichCaBai.TraLoi(ma, s.take(300))
            }
        } catch (e: Throwable) {
            // A12: đã gửi xong mà chờ trả lời quá giờ → máy chủ có thể vẫn đang dịch (đã tính lượt) → không gửi lại
            DichCaBai.TraLoi(if (daGui && e is java.net.SocketTimeoutException) -1 else 0, e.javaClass.simpleName)
        } finally { c?.let { ketNoi.remove(n.ten, it) }; try { c?.disconnect() } catch (_: Throwable) {} }
    }

    /** Số token vào / ra / nghĩ (R6: để biết AI chậm vì nghĩ lâu hay vì máy chủ). */
    private fun moTaToken(s: String): String = try {
        val u = JSONObject(s).optJSONObject("usage")
        if (u == null) "không có số token" else {
            val nghi = u.optJSONObject("completion_tokens_details")?.optInt("reasoning_tokens", -1) ?: -1
            "token vào ${u.optInt("prompt_tokens", u.optInt("input_tokens"))}, ra ${u.optInt("completion_tokens", u.optInt("output_tokens"))}" + (if (nghi >= 0) ", nghĩ $nghi" else "")
        }
    } catch (_: Throwable) { "" }

    private fun noiDung(loai: String, s: String): String = try {
        val o = JSONObject(s)
        if (loai == "anthropic") o.optJSONArray("content")?.let { a -> (0 until a.length()).map { a.getJSONObject(it) }.filter { it.optString("type") == "text" }.joinToString("") { it.optString("text") } } ?: ""
        else o.optJSONArray("choices")?.optJSONObject(0)?.optJSONObject("message")?.optString("content") ?: ""
    } catch (_: Throwable) { "" }

    /** Máy chủ bảo chờ bao lâu: retry-after (giây), Gemini "retryDelay": "37s", Groq "try again in 7.5s". 0 = không rõ. */
    fun choSau429(dau: Map<String, String>, than: String): Long =
        dau["retry-after"]?.toDoubleOrNull()?.let { (it * 1000).toLong() }
            ?: Regex("\"retryDelay\"\\s*:\\s*\"(\\d+(?:\\.\\d+)?)s\"").find(than)?.groupValues?.get(1)?.toDoubleOrNull()?.let { (it * 1000).toLong() }
            ?: Regex("try again in ((?:\\d+(?:\\.\\d+)?(?:ms|h|m|s))+)").find(than)?.groupValues?.get(1)?.let { AiDich.HanMucAi.thoiGian(it) }
            ?: 0L

    // ---------- Google Dịch: nhiều câu một lần (mỗi câu một dòng), lệch dòng thì dịch từng câu ----------
    private fun googleCum(ds: List<String>): List<String>? {
        val kq = ArrayList<String>()
        for (lo in ds.chunked(DichCaBai.GOOGLE_MOI_LAN)) {
            val gop = BoDich.dichOnline(lo.joinToString("\n"), "", goc.substringBefore('-'), dichNN)?.lines()?.map { it.trim() }?.filter { it.isNotEmpty() }
            if (gop != null && gop.size == lo.size) kq += gop
            else lo.forEach { kq += BoDich.dichOnline(it, "", goc.substringBefore('-'), dichNN) ?: "" }
        }
        return if (kq.all { it.isBlank() }) null else kq
    }

    // ---------- ML Kit (chỉ khi đã tải bộ dịch offline) ----------
    private fun taoMlKit(ctx: Context, g: String, d: String): Pair<((String) -> String?), () -> Unit>? {
        val gg = g.substringBefore('-')
        if (!MoHinh.daCoDich(ctx, gg, d)) return null
        var bdich: com.google.mlkit.nl.translate.Translator? = null
        val xong = CountDownLatch(1)
        Handler(Looper.getMainLooper()).post { try { bdich = MoHinh.taoBoDich(gg, d) } catch (e: Throwable) { NhatKy.loi("Tạo ML Kit", e) } finally { xong.countDown() } }
        xong.await(5, TimeUnit.SECONDS)
        val t = bdich ?: return null
        return ({ s: String -> try { Tasks.await(t.translate(s), 10, TimeUnit.SECONDS) } catch (_: Throwable) { null } }) to { t.close() }
    }
}
