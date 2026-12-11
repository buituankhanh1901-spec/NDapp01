package com.dichsongngu.dich_song_ngu

// 1.7.7 XEM LIVE (phần thuần, kiểm tra trên máy tính được — HlsLiveTest).
// Buổi live phát theo kiểu HLS: một "danh sách đoạn" cập nhật liên tục, mỗi đoạn vài giây, có giờ thật (PROGRAM-DATE-TIME).
// App xem chậm sau trực tiếp DO_TRE_MS; trong lúc đó tự tải TRƯỚC tiếng của các đoạn mới nhất → Whisper → dịch,
// mỗi câu gắn GIỜ THẬT lúc người nói. Trình phát cũng biết giờ thật đang chiếu → hiện đúng câu, khớp từng câu.
//
// LỖI DỰ KIẾN:
//  HL1 danh sách gốc (master) có nhiều mức nét → chọn mức nhẹ nhất có tiếng (chỉ để nghe, đỡ mạng)
//  HL2 đường dẫn đoạn là đường dẫn tương đối → ghép với địa chỉ danh sách
//  HL3 đoạn không có PROGRAM-DATE-TIME → suy từ đoạn trước + độ dài
//  HL4 bắt đầu nghe: lùi lại đủ GIAY_NGHE_LUI giây (để có phụ đề ngay khi trình phát bắt đầu chiếu, vốn chậm 30 giây)
//  HL5 đoạn nhảy cóc (mất mạng lâu, số thứ tự cách quãng) → neo lại đồng hồ theo giờ của đoạn mới
//  HL6 câu hiện thêm GIU_MS sau khi nói xong (đọc kịp), không đè câu kế
//  HL7 tiếng 44,1/48 kHz stereo → 16 kHz mono cho Whisper
object HlsLive {
    const val DO_TRE_MS = 30_000L
    const val GIAY_NGHE_LUI = 32.0
    const val GIU_MS = 1_500L
    const val TAN_SO = 16_000

    data class Doan(val seq: Long, val giay: Double, val url: String, val gioMs: Long?)

    private fun ghep(goc: String, u: String): String = when {                                   // HL2
        u.startsWith("http://") || u.startsWith("https://") -> u
        u.startsWith("/") -> Regex("^(https?://[^/]+)").find(goc)?.value.orEmpty() + u
        else -> goc.substringBeforeLast('/') + "/" + u
    }

    /** HL1: master → địa chỉ danh sách đoạn nhẹ nhất có tiếng. Không phải master → trả lại chính nó. */
    fun chonDanhSach(master: String, url: String): String {
        if (!master.contains("#EXT-X-STREAM-INF")) return url
        val dong = master.lines().map { it.trim() }
        // ưu tiên danh sách chỉ có tiếng (EXT-X-MEDIA TYPE=AUDIO)
        dong.firstOrNull { it.startsWith("#EXT-X-MEDIA") && "TYPE=AUDIO" in it && "URI=\"" in it }?.let {
            return ghep(url, it.substringAfter("URI=\"").substringBefore('"'))
        }
        var tot: Pair<Long, String>? = null
        for (i in dong.indices) {
            val d = dong[i]
            if (!d.startsWith("#EXT-X-STREAM-INF")) continue
            val bw = Regex("[,:]BANDWIDTH=(\\d+)").find(d)?.groupValues?.get(1)?.toLongOrNull() ?: Long.MAX_VALUE
            val codecs = Regex("CODECS=\"([^\"]*)\"").find(d)?.groupValues?.get(1) ?: "mp4a"
            if ("mp4a" !in codecs && "opus" !in codecs) continue
            val u = dong.drop(i + 1).firstOrNull { it.isNotEmpty() && !it.startsWith("#") } ?: continue
            if (tot == null || bw < tot.first) tot = bw to u
        }
        return tot?.let { ghep(url, it.second) } ?: url
    }

    /** "2026-12-10T14:03:21.500+00:00" → mili giây. */
    fun gio(s: String): Long? = try { java.time.OffsetDateTime.parse(s.trim().replace("Z", "+00:00")).toInstant().toEpochMilli() } catch (_: Exception) { null }

    /** Danh sách đoạn. HL3: thiếu giờ thì suy từ đoạn trước. */
    fun docDanhSach(text: String, url: String): List<Doan> {
        var seq = 0L; var giay = 0.0; var gioCho: Long? = null
        var gioTruoc: Long? = null; var giayTruoc = 0.0
        val ra = ArrayList<Doan>()
        for (d0 in text.lines()) {
            val d = d0.trim()
            when {
                d.startsWith("#EXT-X-MEDIA-SEQUENCE:") -> seq = d.substringAfter(':').trim().toLongOrNull() ?: 0L
                d.startsWith("#EXTINF:") -> giay = d.substringAfter(':').substringBefore(',').trim().toDoubleOrNull() ?: 0.0
                d.startsWith("#EXT-X-PROGRAM-DATE-TIME:") -> gioCho = gio(d.substringAfter(':'))
                d.isEmpty() || d.startsWith("#") -> {}
                else -> {
                    val g = gioCho ?: gioTruoc?.let { it + (giayTruoc * 1000).toLong() }
                    ra.add(Doan(seq, giay, ghep(url, d), g))
                    gioTruoc = g; giayTruoc = giay; gioCho = null; seq++
                }
            }
        }
        return ra
    }

    fun ketThuc(text: String) = text.contains("#EXT-X-ENDLIST")

    /** HL4: vị trí bắt đầu nghe = đoạn sao cho từ đó tới cuối đủ GIAY_NGHE_LUI giây. */
    fun viTriBatDau(ds: List<Doan>, lui: Double = GIAY_NGHE_LUI): Int {
        var tong = 0.0
        for (i in ds.indices.reversed()) { tong += ds[i].giay; if (tong >= lui) return i }
        return 0
    }

    /** Đoạn mới chưa tải (theo số thứ tự). */
    fun doanMoi(ds: List<Doan>, daTai: Long): List<Doan> = ds.filter { it.seq > daTai }

    /** Đồng hồ: đếm mẫu tiếng 16 kHz → giờ thật. Neo theo giờ của từng đoạn (HL5). */
    class DongHo {
        private var moc = -1L; private var mau = 0L; private var seqCuoi = -1L
        /** Gọi khi bắt đầu đưa tiếng của đoạn d. */
        fun vaoDoan(d: Doan) {
            val nhay = seqCuoi >= 0 && d.seq != seqCuoi + 1
            if (moc < 0 || nhay) { moc = d.gioMs ?: System.currentTimeMillis(); mau = 0 }
            else if (d.gioMs != null) {                                    // chỉnh trôi dần: theo giờ đoạn nếu lệch > 1 giây
                val du = moc + mau * 1000 / TAN_SO
                if (kotlin.math.abs(du - d.gioMs) > 1000) { moc = d.gioMs; mau = 0 }
            }
            seqCuoi = d.seq
        }
        fun them(n: Int) { mau += n }
        /** Giờ thật của mẫu cuối cùng đã đưa vào. */
        fun bayGio(): Long = moc + mau * 1000 / TAN_SO
    }

    /** HL7: PCM xen kẽ nhiều kênh, tần số bất kỳ → 16 kHz mono (nội suy tuyến tính). */
    fun ve16k(pcm: ShortArray, n: Int, kenh: Int, tanSo: Int): ShortArray {
        val k = kenh.coerceAtLeast(1)
        val soKhung = n / k
        if (soKhung == 0) return ShortArray(0)
        val mono = FloatArray(soKhung) { i -> var s = 0; for (c in 0 until k) s += pcm[i * k + c]; s.toFloat() / k }
        if (tanSo == TAN_SO) return ShortArray(soKhung) { mono[it].toInt().toShort() }
        val ra = ShortArray((soKhung.toLong() * TAN_SO / tanSo).toInt())
        val buoc = tanSo.toDouble() / TAN_SO
        for (i in ra.indices) {
            val x = i * buoc; val a = x.toInt().coerceAtMost(soKhung - 1); val b = (a + 1).coerceAtMost(soKhung - 1)
            val t = (x - a).toFloat()
            ra[i] = (mono[a] * (1 - t) + mono[b] * t).toInt().coerceIn(-32768, 32767).toShort()
        }
        return ra
    }

    data class Cau(val bd: Long, val kt: Long, val goc: String, val dich: String) {
        fun map(): Map<String, Any> = mapOf("bd" to bd, "kt" to kt, "goc" to goc, "dich" to dich)
    }

    /** Kho câu đã dịch, sắp theo giờ. Trình phát hỏi câu đang hiện theo giờ thật đang chiếu. */
    class KhoCau(private val toiDa: Int = 400) {
        private val ds = ArrayList<Cau>()
        var tong = 0L; private set
        @Synchronized fun them(c: Cau) {
            // HL6: câu trước không được kéo dài đè lên câu này
            ds.add(c); ds.sortBy { it.bd }; tong++
            while (ds.size > toiDa) ds.removeAt(0)
        }
        @Synchronized fun tim(gioMs: Long): Cau? {
            for (i in ds.indices.reversed()) {
                val c = ds[i]
                if (c.bd > gioMs) continue
                val sau = ds.getOrNull(i + 1)?.bd ?: Long.MAX_VALUE
                return if (gioMs <= minOf(c.kt + GIU_MS, sau)) c else null
            }
            return null
        }
        @Synchronized fun so() = ds.size
        @Synchronized fun xoa() { ds.clear(); tong = 0 }
        /** Câu mới nhất (chế độ Trực tiếp: phụ đề chạy sau lời nói). */
        @Synchronized fun cuoi(): Cau? = ds.lastOrNull()
    }
}
