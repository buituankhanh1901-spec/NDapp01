package com.dichsongngu.dich_song_ngu

import org.json.JSONObject
import java.util.concurrent.Executors
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/** KHU AI + BĂM NHỎ (bản 1.6.4, ý tưởng của người dùng): phụ đề băm thành miếng 6–10 câu, nhiều "làn" AI miễn phí
 *  (mỗi làn = một mô hình của một nhà, vì hạn mức miễn phí tính riêng từng mô hình) cùng nhận miếng mà dịch song song.
 *  Một luồng điều phối giữ toàn bộ trạng thái; mỗi lượt gọi AI chạy ở luồng phụ, trả kết quả qua hàng đợi.
 *  Hàm thuần + gọi mạng truyền vào → kiểm được trên máy build (ChiaViecTest).
 *
 *  LỖI DỰ KIẾN:
 *  K1 băm: miếng câu liền nhau, ≤ 10 câu và ≤ 900 ký tự, miếng đầu ≤ 6 câu (thấy câu dịch đầu sớm); câu dài hơn giới hạn đứng riêng
 *  K2 ngân sách từng làn (lượt/phút, token/phút, lượt/ngày): hết thì KHÔNG gửi (tránh 429), nhường làn khác hoặc chờ
 *  K3 kiểm hàng từng câu: rỗng, còn nguyên tiếng gốc, dài gấp 3 giới hạn → không nhận, câu đó giao làn khác
 *  K4 nhiều làn chạy song song, mỗi làn một lượt một lúc
 *  K5 làn yếu (hạng 2) chỉ nhận miếng khi các làn mạnh đều bận / đang nghỉ / hết ngân sách
 *  K6 429 → làn nghỉ theo máy chủ báo (không rõ: 60 giây), miếng quay lại đầu hàng cho làn khác, không mất câu
 *  K7 401/402/403/404 → bỏ làn cho cả bài (khoá sai, hết tiền, mô hình không có)
 *  K8 AI trả thiếu câu → phần thiếu thành miếng nhỏ quay lại hàng, làn vừa làm không nhận lại miếng đó
 *  K9 trả lời sai dạng / lỗi máy chủ 5xx / lỗi mạng → làn nghỉ, miếng sang làn khác
 *  K10 một lượt quá 60 giây → ngắt (không đợi), làn đó nghỉ 30 giây, miếng sang làn khác
 *  K11 hàng trống mà còn miếng đang chạy ≥ 15 giây → làn rảnh làm song song miếng đó, ai xong trước thắng, lượt kia bị ngắt
 *  K12 miếng đã thử 4 lượt, hoặc không còn làn nào nhận được (hết làn / nghỉ quá 65 giây / không có khoá) → Google Dịch, rồi ML Kit
 *  K13 bấm Dừng → ngắt mọi lượt ngay, không dùng Google
 *  K14 lưu tệp sau mỗi miếng xong (gọi daXongMieng)
 *  K15 đọc lướt: gửi 2 làn mạnh nhất CÙNG LÚC, ai trả lời đúng trước dùng; quá 30 giây bỏ qua
 *  K16 ưu tiên chỗ đang xem: uuTien(i) đưa miếng chứa câu i (và sau nó) lên đầu hàng
 *  K19 (1.6.5) số token ước được thay bằng số thật máy chủ đếm; hệ số sửa dần cho các lượt sau (ước cao quá làm làn ngồi chờ không cần)
 *  K20 (1.6.5) máy chủ báo còn ít token (x-ratelimit-remaining-tokens) → chờ đúng tới lúc hồi (x-ratelimit-reset-tokens)
 *  K21 (1.6.5) 500/502/503/504 = quá tải chốc lát → nghỉ 15 giây (trước là 60)
 *  K22 (1.6.6) mỗi làn có hạn chờ riêng = 5 × trung vị thời gian các lượt xong gần đây (15s..60s); chưa rõ thì 40s
 *      (hộp đen 1.6.5: Gemini giữ miếng 20–60s rồi mới báo 503 → treo cả hàng)
 *  K23 (1.6.6) quá tải nhiều lần liền → nghỉ dài dần 15 → 30 → 60s; xong được một lượt thì về lại 15s
 *  K17 lượt bị ngắt (đua thua, quá giờ, Dừng) không bị tính lỗi cho làn; ngắt ghi nhận ngay lúc gửi (không trượt)
 *  K18 thuật ngữ AI chốt thêm được dùng cho các miếng gửi sau; miếng kèm 2 câu trước + 1 câu sau làm ngữ cảnh */
object ChiaViec {
    const val CAU_MOI_MIENG = 10
    const val KY_TU_MIENG = 900
    const val CAU_MIENG_DAU = 6
    const val TOI_DA_LUOT_MS = 60_000L        // K10
    const val NGHI_CHAM_MS = 30_000L          // K10
    const val NGHI_MAC_DINH = 60_000L         // K6, K9
    const val NGHI_QUA_TAI_MS = 15_000L       // K21: 500/502/503/504 = máy chủ đang quá tải, chốc lát là hết
    const val NGHI_QUA_TAI_TOI_DA = 60_000L    // K23: quá tải liên tiếp → nghỉ 15 → 30 → 60s
    const val HAN_TOI_THIEU_MS = 15_000L       // K22: hạn chờ mỗi làn = 5 × thời gian thường ngày của nó, không dưới 15s
    const val HAN_CHUA_RO_MS = 40_000L         // K22: làn chưa có lượt nào xong thì chờ tối đa 40s

    /** K22: hạn chờ một lượt của làn, theo thời gian các lượt xong gần đây. */
    fun hanCho(gioXong: Collection<Long>, toiDa: Long = TOI_DA_LUOT_MS): Long {
        if (gioXong.size < 2) return minOf(HAN_CHUA_RO_MS, toiDa)
        val tv = gioXong.sorted()[gioXong.size / 2]
        return (tv * 5).coerceIn(minOf(HAN_TOI_THIEU_MS, toiDa), toiDa)
    }

    /** K23: quá tải lần thứ n liền → nghỉ 15, 30, 60, 60… giây. */
    fun nghiQuaTai(n: Int): Long = minOf(NGHI_QUA_TAI_MS shl (n - 1).coerceIn(0, 4), NGHI_QUA_TAI_TOI_DA)
    const val DUA_SAU_MS = 15_000L            // K11
    const val TOI_DA_THU = 4                  // K12
    const val CHO_TOI_DA = 65_000L            // K12
    const val TOI_DA_DOC_LUOT_MS = 30_000L    // K15

    /** Một làn: một mô hình của một nhà. hang 1 = mạnh, 2 = yếu (K5). rpm/tpm/rpd = 0 là không giới hạn đã biết. */
    data class Lan(val ten: String, val ch: AiDich.CauHinh, val hang: Int = 1, val rpm: Int = 0, val tpm: Int = 0, val rpd: Int = 0)

    // ---------- K1: băm ----------
    fun bam(cau: List<DichCaBai.Cau>, idx: List<Int>, cauMoi: Int = CAU_MOI_MIENG, kyTu: Int = KY_TU_MIENG, cauDau: Int = CAU_MIENG_DAU): List<List<Int>> {
        val kq = ArrayList<List<Int>>(); var cur = ArrayList<Int>(); var dai = 0
        for (i in idx) {
            val n = cau[i].goc.length
            val toiDa = if (kq.isEmpty()) cauDau else cauMoi
            if (cur.isNotEmpty() && (i != cur.last() + 1 || cur.size >= toiDa || dai + n > kyTu)) { kq += cur; cur = ArrayList(); dai = 0 }
            cur += i; dai += n
        }
        if (cur.isNotEmpty()) kq += cur
        return kq
    }

    /** Ước số token một lượt (vào + ra), đủ để chia ngân sách; số thật do máy chủ đếm. */
    fun uocToken(kyTuVao: Int, kyTuGoc: Int) = kyTuVao / 3 + kyTuGoc * 2 / 3 + 300

    // ---------- K2: ngân sách mỗi làn ----------
    class NganSach(private val rpm: Int, private val tpm: Int, private val rpd: Int) {
        private class Luot(val luc: Long, var tok: Int, var that: Boolean = false)
        private val phut = ArrayDeque<Luot>()               // các lượt gửi trong 60 giây gần nhất
        private var ngay = 0; private var ngayBd = -1L
        /** K19: hệ số sửa số ước theo số token thật máy chủ đếm (ước 1000 mà thật 400 → 0,4). */
        var heSo = 1.0; private set
        private var conTok = -1; private var hoiLuc = 0L    // K20: máy chủ báo còn bao nhiêu token, tới lúc nào hồi lại
        private fun uoc(tok: Int) = maxOf(1, (tok * heSo).toInt())
        /** 0 = gửi được ngay; > 0 = phải chờ bấy nhiêu ms; Long.MAX = hết lượt hôm nay. */
        fun choPhep(now: Long, tok: Int): Long {
            while (phut.isNotEmpty() && now - phut.first().luc >= 60_000) phut.removeFirst()
            if (ngayBd < 0 || now - ngayBd >= 86_400_000) { ngayBd = now; ngay = 0 }
            if (rpd > 0 && ngay >= rpd) return Long.MAX_VALUE
            val t = uoc(tok)
            var cho = 0L
            if (rpm > 0 && phut.size >= rpm) cho = maxOf(cho, phut.elementAt(phut.size - rpm).luc + 60_000 - now)
            if (tpm > 0 && phut.isNotEmpty()) {
                var tong = phut.sumOf { it.tok }
                if (tong + t > tpm) {                                      // chờ tới khi đủ lượt cũ trôi qua (một lượt to hơn tpm: chờ hết sạch)
                    for (p in phut) { tong -= p.tok; if (tong + t <= tpm || tong == 0) { cho = maxOf(cho, p.luc + 60_000 - now); break } }
                }
            }
            if (conTok >= 0 && hoiLuc > now && t > conTok) cho = maxOf(cho, hoiLuc - now)   // K20
            return maxOf(0L, cho)
        }
        fun ghi(now: Long, tok: Int) { if (ngayBd < 0) ngayBd = now; phut.addLast(Luot(now, uoc(tok))); ngay++ }
        /** Sau khi máy chủ trả lời: thay số ước của lượt gửi lúc [luc] bằng số thật, nhớ hạn mức máy chủ báo (K19, K20). */
        fun capNhat(luc: Long, uocGoc: Int, that: Int, con: Int, hoiMs: Long, now: Long) {
            if (that > 0) {
                phut.firstOrNull { it.luc == luc && !it.that }?.let { it.tok = that; it.that = true }
                if (uocGoc > 0) heSo = (heSo * 0.5 + (that.toDouble() / uocGoc) * 0.5).coerceIn(0.3, 2.0)
            }
            if (con >= 0) { conTok = con; hoiLuc = if (hoiMs > 0) now + hoiMs else 0L }
        }
    }

    // ---------- K3: kiểm hàng ----------
    private val TU_LATIN = Regex("^[A-Za-z'’-]+$")
    /** null = đạt; khác null = lý do không nhận. */
    fun kiemCau(goc: String, vi: String, ms: Long): String? {
        val v = vi.trim()
        if (v.isEmpty()) return "rỗng"
        val tuGoc = goc.split(Regex("\\s+")).count { it.any(Char::isLetter) }
        val coTuThuong = goc.split(Regex("\\s+")).any { w -> w.length >= 3 && w.first().isLowerCase() }      // câu toàn tên riêng giữ nguyên là đúng
        if (tuGoc >= 3 && coTuThuong && v.equals(goc.trim(), ignoreCase = true)) return "chưa dịch (giống câu gốc)"
        val tuVi = v.split(Regex("\\s+")).map { it.trim('.', ',', '!', '?', '"', '“', '”', ':', ';', '(', ')') }.filter { it.isNotEmpty() }
        if (coTuThuong && tuVi.size >= 5 && tuVi.count { TU_LATIN.matches(it) } * 10 >= tuVi.size * 8 && !v.any { it in "ăâđêôơưàáạảãèéẹẻẽìíịỉĩòóọỏõùúụủũỳýỵỷỹ" }) return "còn tiếng gốc"
        if (DichCaBai.demTieng(v) > DichCaBai.soTiengToiDa(ms) * 3 + 6) return "dài bất thường"
        return null
    }

    // ---------- bộ chia việc ----------
    class BoChia(
        lan: List<Lan>,
        private val goi: (Lan, String, String) -> DichCaBai.TraLoi,       // chạy ở luồng phụ
        private val google: (List<String>) -> List<String>?,
        private val mlkit: ((String) -> String?)? = null,
        private val bayGio: () -> Long = { System.currentTimeMillis() },
        private val ghi: (String) -> Unit = { NhatKy.tt(it) },
        private val huy: (Lan) -> Unit = {},                               // ngắt kết nối đang chờ của làn
        private val toiDaLuotMs: Long = TOI_DA_LUOT_MS,
        private val duaSauMs: Long = DUA_SAU_MS,
        private val choToiDa: Long = CHO_TOI_DA,
        private val toiDaDocLuotMs: Long = TOI_DA_DOC_LUOT_MS,
    ) {
        inner class TT(val lan: Lan) {
            val ns = NganSach(lan.rpm, lan.tpm, lan.rpd)
            var nghiDen = 0L; var boHan = false; var dangLam: Viec? = null
            var soCau = 0; var soLuot = 0; var tongMs = 0L; var soLoi = 0
            var lienQuaTai = 0                                                // K23
            var soTreo = 0                                                    // 1.6.7.2: cầu dao
            val gioXong = ArrayDeque<Long>()                                  // K22: 10 lượt xong gần nhất
            fun ranh(now: Long) = !boHan && dangLam == null && nghiDen <= now
            fun hanCho(): Long = ChiaViec.hanCho(gioXong, toiDaLuotMs)          // K22
        }
        class Viec(val mieng: List<Int>, val tt: Any, val batDau: Long, val co: AtomicBoolean = AtomicBoolean(false), val tok: Int = 0)
        private data class KetQua(val viec: Viec, val tl: DichCaBai.TraLoi?)

        private val lanDs = lan.map { TT(it) }
        private val pool = Executors.newCachedThreadPool { r -> Thread(r, "khu-ai").apply { isDaemon = true } }
        private val ketQua = LinkedBlockingQueue<KetQua>()
        private val hang = ArrayDeque<List<Int>>()
        private val dangChay = ArrayList<Viec>()
        private val daThu = HashMap<Int, MutableSet<String>>()            // câu đầu miếng → các làn đã thử miếng đó
        private val soThu = HashMap<Int, Int>()
        private val choGoogle = ArrayList<Int>()
        @Volatile var dung = false
        @Volatile private var uuTienCau = -1
        @Volatile var moTa = ""; private set                               // "3 làn: Groq·120b, Gemini, Mistral"
        @Volatile var lanCuoiCoKetQua = 0L; private set
        val soCauTheoBo = LinkedHashMap<String, Int>()

        fun dungNgay() { dung = true; synchronized(dangChay) { dangChay.toList() }.forEach { ngat(it) } }
        fun uuTien(cau: Int) { uuTienCau = cau }

        private fun TT.ten() = lan.ten
        /** Ngắt một lượt: bỏ khỏi danh sách đang chạy ngay (không đợi luồng cũ trả về), làn vẫn bận tới khi luồng cũ xong. */
        private fun ngat(v: Viec) {
            if (!v.co.getAndSet(true)) try { huy((v.tt as TT).lan) } catch (_: Throwable) {}
            synchronized(dangChay) { dangChay.remove(v) }
        }

        private fun gui(tt: TT, mieng: List<Int>, he: String, nd: String, now: Long, tok: Int = 0) {
            val v = Viec(mieng, tt, now, tok = tok)                                       // K17: cờ ngắt có ngay lúc gửi
            tt.dangLam = v; synchronized(dangChay) { dangChay += v }
            daThu.getOrPut(mieng.first()) { HashSet() } += tt.ten()
            soThu.merge(mieng.first(), 1, Int::plus)
            ghi("Miếng ${mieng.first() + 1}–${mieng.last() + 1} → ${tt.ten()}: gửi ${nd.length} ký tự")
            pool.execute {
                val tl = if (v.co.get()) null else try { goi(tt.lan, he, nd) } catch (e: Throwable) { DichCaBai.TraLoi(0, e.javaClass.simpleName) }
                ketQua.offer(KetQua(v, tl))      // 1.6.7.1: offer không ném InterruptedException khi khu AI đã đóng
            }
            capNhatMoTa()
        }

        private fun capNhatMoTa() {
            val ds = synchronized(dangChay) { dangChay.map { (it.tt as TT).ten() }.distinct() }
            moTa = if (ds.isEmpty()) "" else "${ds.size} làn: ${ds.joinToString(", ")}"
        }

        private fun ndMieng(bd: DichCaBai.BanDich, m: List<Int>, tuDien: String): String {
            val truoc = (maxOf(0, m.first() - 2) until m.first()).map { bd.cau[it].goc to bd.dich[it] }
            val sau = listOfNotNull(bd.cau.getOrNull(m.last() + 1)?.goc)
            return DichCaBai.noiDungCum(bd.cau, m, truoc, bd.thuatNgu.ds(), tuDien, sau)                  // K18
        }

        /** K16: đưa miếng có câu ≥ uuTienCau lên đầu hàng (giữ thứ tự). */
        private fun sapHang() {
            val u = uuTienCau; if (u < 0) return
            uuTienCau = -1
            val sau = hang.filter { it.last() >= u }; val truoc = hang.filter { it.last() < u }
            hang.clear(); hang.addAll(sau); hang.addAll(truoc)
            ghi("Ưu tiên chỗ đang xem: câu ${u + 1}")
        }

        /** Phát miếng cho làn rảnh: làn mạnh trước; làn yếu chỉ nhận phần còn lại (K5). Trả về số lượt đã gửi. */
        private fun phat(bd: DichCaBai.BanDich, he: String, tuDien: String): Int {
            val now = bayGio(); var n = 0
            for (hangLan in listOf(1, 2)) for (tt in lanDs) {
                if (hang.isEmpty()) return n
                if (tt.lan.hang.coerceIn(1, 2) != hangLan || !tt.ranh(now)) continue
                val m = hang.firstOrNull { tt.ten() !in (daThu[it.first()] ?: emptySet<String>()) } ?: continue
                val nd = ndMieng(bd, m, tuDien)
                val tok = uocToken(he.length + nd.length, m.sumOf { bd.cau[it].goc.length })
                val cho = tt.ns.choPhep(now, tok)
                if (cho == Long.MAX_VALUE) { tt.boHan = true; ghi("${tt.ten()}: hết lượt hôm nay → bỏ làn"); continue }
                if (cho > 0) continue                                                                       // K2
                hang.remove(m); tt.ns.ghi(now, tok); gui(tt, m, he, nd, now, tok); n++
            }
            return n
        }

        /** K11: hàng trống → làn rảnh làm song song miếng đang chạy lâu nhất. */
        private fun dua(bd: DichCaBai.BanDich, he: String, tuDien: String) {
            if (hang.isNotEmpty()) return
            val now = bayGio()
            val lau = synchronized(dangChay) { dangChay.filter { now - it.batDau >= duaSauMs && !it.co.get() } }
                .groupBy { it.mieng.first() }.filter { it.value.size == 1 }.values.map { it.first() }.minByOrNull { it.batDau } ?: return
            val m = lau.mieng.filter { bd.canDich(it) }.ifEmpty { return }
            for (hangLan in listOf(1, 2)) for (tt in lanDs) {
                if (tt.lan.hang.coerceIn(1, 2) != hangLan || !tt.ranh(now) || tt.ten() in (daThu[lau.mieng.first()] ?: emptySet<String>())) continue
                val nd = ndMieng(bd, m, tuDien); val tok = uocToken(he.length + nd.length, m.sumOf { bd.cau[it].goc.length })
                if (tt.ns.choPhep(now, tok) != 0L) continue
                ghi("Miếng ${m.first() + 1}: ${(lau.tt as TT).ten()} chưa xong sau ${(now - lau.batDau) / 1000}s → ${tt.ten()} làm song song")
                tt.ns.ghi(now, tok); gui(tt, m, he, nd, now, tok); return
            }
        }

        private fun traVeHang(m: List<Int>, bd: DichCaBai.BanDich, lamTruoc: Boolean = true) {
            val con = m.filter { bd.canDich(it) }; if (con.isEmpty()) return
            if (synchronized(dangChay) { dangChay.any { v -> !v.co.get() && v.mieng.any { it in con } } }) return      // đang có làn khác làm
            if ((soThu[m.first()] ?: 0) >= TOI_DA_THU) { ghi("Miếng ${m.first() + 1}: đã thử $TOI_DA_THU lượt → để dự phòng"); choGoogle += con; return }   // K12
            if (con.first() != m.first()) { daThu[con.first()] = HashSet(daThu[m.first()] ?: emptySet()); soThu[con.first()] = soThu[m.first()] ?: 0 }
            if (lamTruoc) hang.addFirst(con) else hang.addLast(con)
        }

        private fun xuLy(k: KetQua, bd: DichCaBai.BanDich, daXongMieng: () -> Unit) {
            val v = k.viec; val tt = v.tt as TT
            synchronized(dangChay) { dangChay.remove(v) }
            if (tt.dangLam === v) tt.dangLam = null
            val now = bayGio(); val ms = now - v.batDau
            tt.soLuot++; tt.tongMs += ms
            capNhatMoTa()
            if (v.co.get() || k.tl == null) { ghi("Miếng ${v.mieng.first() + 1} ${tt.ten()}: đã ngắt sau ${ms}ms"); traVeHang(v.mieng, bd); return }   // K17
            val tl = k.tl
            tt.ns.capNhat(v.batDau, v.tok, tl.tok, tl.conTok, tl.hoiTokMs, now)                                         // K19, K20
            val nhan = "Miếng ${v.mieng.first() + 1}–${v.mieng.last() + 1} ${tt.ten()}"
            if (tl.ma in 200..299) {
                val kq = DichCaBai.docCum(tl.than, v.mieng.size)
                if (kq == null) { tt.soLoi++; tt.nghiDen = now + 20_000; ghi("$nhan: trả lời sai dạng sau ${ms}ms (${tl.than.take(50).replace('\n', ' ')}) → nghỉ 20s"); traVeHang(v.mieng, bd); return }  // K9
                var nhanDuoc = 0; val bo = ArrayList<String>()
                kq.dich.forEach { (so, vi) ->
                    val i = v.mieng[so - 1]
                    if (!bd.canDich(i)) return@forEach
                    val loi = kiemCau(bd.cau[i].goc, vi, bd.cau[i].kt - bd.cau[i].bd)                                 // K3
                    if (loi == null) { synchronized(bd) { bd.dich[i] = vi.trim(); bd.boDich[i] = tt.ten() }; nhanDuoc++ } else bo += "câu ${i + 1} $loi"   // 1.6.7.2: khoá chung với lớp 1 Google (DeepSeek soát)
                }
                bd.thuatNgu.them(kq.thuatNgu)
                tt.soCau += nhanDuoc; if (nhanDuoc > 0) { soCauTheoBo.merge(tt.ten(), nhanDuoc, Int::plus); lanCuoiCoKetQua = now }
                tt.lienQuaTai = 0; tt.gioXong.addLast(ms); if (tt.gioXong.size > 10) tt.gioXong.removeFirst()                // K22, K23
                val thieu = v.mieng.count { bd.canDich(it) }
                ghi("$nhan: $nhanDuoc/${v.mieng.size} câu sau ${ms}ms" + (if (bo.isNotEmpty()) ", không nhận: ${bo.joinToString("; ")}" else "") +
                    (if (thieu > 0) ", còn $thieu câu → làn khác" else ""))
                synchronized(dangChay) { dangChay.filter { o -> o.mieng.first() == v.mieng.first() || o.mieng.all { !bd.canDich(it) } }.toList() }.forEach { ngat(it) }   // K11: thắng đua → ngắt lượt kia
                if (thieu > 0) traVeHang(v.mieng, bd) else daXongMieng()                                                // K8, K14
                if (thieu > 0 && nhanDuoc > 0) daXongMieng()
                return
            }
            tt.soLoi++
            when (tl.ma) {
                401, 402, 403, 404 -> { tt.boHan = true; ghi("$nhan: mã ${tl.ma} → bỏ làn ${tt.ten()} cả bài (${tl.than.take(80)})") }          // K7
                429 -> { val c = if (tl.choMs > 0) maxOf(tl.choMs, 3_000) else NGHI_MAC_DINH; tt.nghiDen = now + c; ghi("$nhan: hết lượt → nghỉ ${c / 1000}s") }   // K6
                -1 -> { tt.nghiDen = now + NGHI_CHAM_MS; ghi("$nhan: gửi rồi mà chờ quá lâu (${ms}ms) → nghỉ ${NGHI_CHAM_MS / 1000}s") }
                0 -> { tt.nghiDen = now + 5_000; ghi("$nhan: lỗi mạng (${tl.than.take(50)}) → nghỉ 5s") }
                500, 502, 503, 504 -> {                                                                                   // K21, K23
                    tt.lienQuaTai++
                    val c = nghiQuaTai(tt.lienQuaTai)
                    tt.nghiDen = now + c; ghi("$nhan: máy chủ quá tải (mã ${tl.ma}, lần ${tt.lienQuaTai} liền) → nghỉ ${c / 1000}s")
                    cauDao(tt)
                }
                else -> { tt.nghiDen = now + NGHI_MAC_DINH; ghi("$nhan: mã ${tl.ma} sau ${ms}ms (${tl.than.take(60).replace('\n', ' ')}) → nghỉ ${NGHI_MAC_DINH / 1000}s") }  // K9
            }
            if (tl.ma == 429) daThu[v.mieng.first()]?.remove(tt.ten())                                                   // hết lượt không phải lỗi của miếng
            traVeHang(v.mieng, bd)
        }

        /** 1.6.7.2 (A): làn treo / quá tải lần thứ 2 trong cùng video → nghỉ đến hết video (cầu dao). */
        private fun cauDao(tt: TT) {
            tt.soTreo++
            if (tt.soTreo >= 2 && !tt.boHan) { tt.boHan = true; ghi("Cầu dao: ${tt.ten()} treo/quá tải ${tt.soTreo} lần → nghỉ đến hết video") }
        }

        /** Còn làn nào sẽ nhận được miếng trong hàng không, và phải chờ bao lâu (null = không bao giờ). */
        private fun choLanKe(bd: DichCaBai.BanDich, he: String): Long? {
            val now = bayGio(); var it0 = Long.MAX_VALUE
            for (m in hang) for (tt in lanDs) {
                if (tt.boHan || tt.ten() in (daThu[m.first()] ?: emptySet<String>())) continue
                if (tt.dangLam != null) return 0L                                                                     // sắp rảnh
                val tok = uocToken(he.length + 400, m.sumOf { i -> bd.cau[i].goc.length })
                val c = maxOf(tt.nghiDen - now, tt.ns.choPhep(now, tok), 0L)
                if (c < it0) it0 = c
            }
            return if (it0 == Long.MAX_VALUE) null else it0
        }

        /** Dịch mọi miếng. daXongMieng: gọi sau mỗi miếng có câu mới (để lưu tệp). Trả về số câu dịch được. */
        fun dich(bd: DichCaBai.BanDich, mieng: List<List<Int>>, he: String, tuDien: String, daXongMieng: () -> Unit = {}): Int {
            val truoc = bd.soAiDich
            mieng.map { m -> m.filter { bd.canDich(it) } }.filter { it.isNotEmpty() }.forEach { hang.addLast(it) }
            if (lanDs.isEmpty()) { choGoogle += hang.flatten(); hang.clear() }                                         // K12: không có khoá
            ghi("Khu AI: ${hang.size} miếng, ${lanDs.size} làn (${lanDs.joinToString { "${it.ten()}${if (it.lan.hang >= 2) "(phụ)" else ""}" }})")
            var batDauCho = 0L
            while (!dung) {
                sapHang()
                phat(bd, he, tuDien)
                dua(bd, he, tuDien)
                val dangCo = synchronized(dangChay) { dangChay.isNotEmpty() }
                if (hang.isEmpty() && !dangCo) break
                if (!dangCo && hang.isNotEmpty()) {                                                                      // không ai đang làm, hàng còn
                    val c = choLanKe(bd, he)
                    val now = bayGio()
                    if (c == null || c > choToiDa) { ghi("Khu AI: không làn nào nhận được ${hang.size} miếng còn lại${if (c != null) " (phải chờ ${c / 1000}s)" else ""} → dự phòng"); choGoogle += hang.flatten(); hang.clear(); break }
                    if (batDauCho == 0L) { batDauCho = now; ghi("Khu AI: mọi làn đang nghỉ, chờ ${(c + 999) / 1000}s") }
                    if (now - batDauCho > choToiDa) { choGoogle += hang.flatten(); hang.clear(); break }
                } else batDauCho = 0L
                val k = ketQua.poll(150, TimeUnit.MILLISECONDS)
                if (k != null) xuLy(k, bd, daXongMieng)
                val now = bayGio()                                                                                       // K10: quá giờ → ngắt
                synchronized(dangChay) { dangChay.filter { now - it.batDau > (it.tt as TT).hanCho() && !it.co.get() }.toList() }.forEach { v ->   // K22
                    val tt = v.tt as TT
                    ghi("Miếng ${v.mieng.first() + 1} ${tt.ten()}: quá ${tt.hanCho() / 1000}s → ngắt, làn nghỉ ${NGHI_CHAM_MS / 1000}s, miếng sang làn khác")
                    tt.nghiDen = now + NGHI_CHAM_MS; tt.soLoi++; ngat(v); cauDao(tt)
                    synchronized(dangChay) { dangChay.remove(v) }; traVeHang(v.mieng, bd); capNhatMoTa()                  // không đợi luồng cũ trả về
                }
            }
            if (dung) { dungNgay(); ghi("Khu AI: đã dừng"); return bd.soAiDich - truoc }                                       // K13
            val con = (choGoogle + bd.chuaDich()).distinct().sorted().filter { bd.dich[it].isBlank() }
            if (con.isNotEmpty()) duPhong(bd, con)
            daXongMieng()
            ghi("Khu AI: xong. " + lanDs.joinToString("; ") { "${it.ten()} ${it.soCau} câu/${it.soLuot} lượt" +
                (if (it.soLuot > 0) " ~${it.tongMs / it.soLuot}ms" else "") + (if (it.soLoi > 0) ", ${it.soLoi} lỗi" else "") + (if (it.boHan) ", đã bỏ" else "") })
            return bd.soAiDich - truoc
        }

        private fun duPhong(bd: DichCaBai.BanDich, con: List<Int>) {                                                    // K12
            moTa = "Google"
            val g = try { google(con.map { bd.cau[it].goc }) } catch (_: Throwable) { null }
            var soG = 0; var soM = 0
            con.forEachIndexed { k, i ->
                val v = g?.getOrNull(k)?.trim().orEmpty()
                if (v.isNotEmpty()) { bd.dich[i] = v; bd.boDich[i] = "Google"; soG++ }
                else mlkit?.let { m -> (try { m(bd.cau[i].goc) } catch (_: Throwable) { null })?.trim()?.takeIf { it.isNotEmpty() }?.let { bd.dich[i] = it; bd.boDich[i] = "ML Kit"; soM++ } }
            }
            if (soG > 0) soCauTheoBo.merge("Google", soG, Int::plus)
            if (soM > 0) soCauTheoBo.merge("ML Kit", soM, Int::plus)
            ghi("Dự phòng: Google $soG, ML Kit $soM, còn trống ${con.size - soG - soM}")
        }

        /** K15: đọc lướt — gửi 2 làn mạnh nhất cùng lúc, ai trả lời đúng trước dùng; quá 30 giây bỏ qua. */
        fun docLuot(bd: DichCaBai.BanDich, he: String): DichCaBai.KetQuaLuot? {
            val ung = DichCaBai.ungVienTen(bd.cau)
            val dau = StringBuilder()
            for (c in bd.cau) { if (dau.length > 1500) break; dau.append(c.goc).append(' ') }
            val nd = (if (ung.isNotEmpty()) "Tên riêng, thuật ngữ xuất hiện trong video:\n${ung.joinToString("\n")}\n\n" else "") + "Đoạn mở đầu video:\n${dau.toString().trim()}"
            val now = bayGio()
            val chon = lanDs.filter { it.ranh(now) && it.ns.choPhep(now, uocToken(he.length + nd.length, 0)) == 0L }.sortedBy { it.lan.hang }.take(2)
            if (chon.isEmpty()) return null
            val q = LinkedBlockingQueue<Pair<TT, DichCaBai.TraLoi?>>()
            val viec = chon.map { tt -> val v = Viec(emptyList(), tt, now); tt.dangLam = v; tt.ns.ghi(now, uocToken(he.length + nd.length, 0))
                ghi("Đọc lướt → ${tt.ten()}: gửi ${nd.length} ký tự")
                pool.execute { q.offer(tt to (if (v.co.get()) null else try { goi(tt.lan, he, nd) } catch (e: Throwable) { null })) }; v }
            synchronized(dangChay) { dangChay += viec }
            try {
                var con = chon.size
                while (con > 0 && !dung && bayGio() - now < toiDaDocLuotMs) {
                    val (tt, tl) = q.poll(150, TimeUnit.MILLISECONDS) ?: continue
                    con--; tt.dangLam = null
                    val ms = bayGio() - now
                    if (tl == null || tl.ma !in 200..299) {
                        if (tl?.ma == 429) tt.nghiDen = bayGio() + (if (tl.choMs > 0) maxOf(tl.choMs, 3_000) else NGHI_MAC_DINH)
                        if (tl?.ma in setOf(401, 402, 403, 404)) tt.boHan = true
                        ghi("Đọc lướt ${tt.ten()}: ${if (tl == null) "lỗi" else "mã ${tl.ma}"} sau ${ms}ms"); continue
                    }
                    val o = try { JSONObject(DichCaBai.catJson(tl.than) ?: "") } catch (_: Throwable) { null }
                    if (o == null || !o.has("thuat_ngu")) { ghi("Đọc lướt ${tt.ten()}: trả lời sai dạng"); continue }
                    val tn = DichCaBai.thanhMap(o.optJSONObject("thuat_ngu"))
                    bd.thuatNgu.them(tn)
                    bd.theLoai = o.optString("the_loai").trim().take(40); bd.xungHo = o.optString("xung_ho").trim().take(40)
                    ghi("Đọc lướt ${tt.ten()} sau ${ms}ms: ${ung.size} ứng viên → chốt ${tn.size} thuật ngữ, thể loại \"${bd.theLoai}\", xưng hô \"${bd.xungHo}\"")
                    return DichCaBai.KetQuaLuot(bd.theLoai, bd.xungHo, tn.size)
                }
                ghi("Đọc lướt: không làn nào trả lời kịp ${toiDaDocLuotMs / 1000}s → bỏ qua, dịch luôn")
                return null
            } finally {
                viec.forEach { v -> (v.tt as TT).let { if (it.dangLam === v) it.dangLam = null }; ngat(v) }
                synchronized(dangChay) { dangChay.removeAll(viec.toSet()) }
            }
        }

        fun dong() { pool.shutdownNow() }
    }
}
