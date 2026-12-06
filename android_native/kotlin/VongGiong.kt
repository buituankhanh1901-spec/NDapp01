package com.dichsongngu.dich_song_ngu

/** 1.6.8 — CHỌN GIỌNG LỒNG TIẾNG + TỰ ĐỘNG ỔN ĐỊNH (thuần, có test: VongGiongTest).
 *  Mã giọng: "may:<số thứ tự>" = giọng Google trong máy (theo danh sách giọng tiếng Việt đã lọc, xếp theo tên),
 *            "gem:<Tên>"       = giọng Gemini qua mạng (Kore, Puck…).
 *  V1 vòng = [giọng chọn] + (tự động: 2 giọng Gemini cùng giới + giọng máy). Giọng máy luôn ở cuối → không bao giờ mất giọng.
 *     Tắt tự động → chỉ giọng chọn.
 *  V2 giọng mạng lỗi → "bận" theo bậc 30s / 2 phút / 10 phút / 30 phút; thành công → hết bận, về bậc 0.
 *  V3 khúc sắp tới giờ (< SAT_GIO ms) mà đang tự động → bỏ qua giọng mạng (chậm), đọc bằng giọng máy cho kịp.
 *  V4 không có khoá Gemini → mọi giọng Gemini coi như bận.
 *  1.6.9 (mockup duyệt 29/11): V5 người dùng tự sắp thứ tự → dùng đúng thứ tự đó (lọc mã sai, bỏ trùng, luôn có ≥1 giọng máy, cắt sau giọng máy đầu tiên)
 *  V6 một giọng Gemini báo hết lượt (429) → cả khoá hết lượt → mọi giọng Gemini cùng bận (không thử lần lượt từng giọng nữa) */
object VongGiong {
    const val SAT_GIO = 6_000L
    val BAC_BAN = longArrayOf(30_000, 120_000, 600_000, 1_800_000)

    data class GiongGem(val ten: String, val gt: String)
    val GEM = listOf(
        GiongGem("Kore", "nu"), GiongGem("Aoede", "nu"), GiongGem("Leda", "nu"), GiongGem("Zephyr", "nu"),
        GiongGem("Callirrhoe", "nu"), GiongGem("Despina", "nu"), GiongGem("Sulafat", "nu"), GiongGem("Vindemiatrix", "nu"),
        GiongGem("Puck", "nam"), GiongGem("Charon", "nam"), GiongGem("Fenrir", "nam"), GiongGem("Orus", "nam"),
        GiongGem("Iapetus", "nam"), GiongGem("Algieba", "nam"), GiongGem("Sadaltager", "nam"), GiongGem("Achird", "nam"),
        GiongGem("Autonoe", "nu"), GiongGem("Erinome", "nu"), GiongGem("Laomedeia", "nu"), GiongGem("Achernar", "nu"),
        GiongGem("Gacrux", "nu"), GiongGem("Pulcherrima", "nu"), GiongGem("Enceladus", "nam"), GiongGem("Umbriel", "nam"),
        GiongGem("Algenib", "nam"), GiongGem("Rasalgethi", "nam"), GiongGem("Alnilam", "nam"), GiongGem("Schedar", "nam"),
        GiongGem("Zubenelgenubi", "nam"), GiongGem("Sadachbia", "nam"),
    )
    const val CA_KHOA = "gem:*"

    /** V5 */
    fun vongTuDat(ds: List<String>, soGiongMay: Int): List<String> {
        val n = maxOf(1, soGiongMay)
        val sach = ds.filter { ma -> (laMang(ma) && GEM.any { it.ten == ten(ma) }) || (ma.startsWith("may:") && soMay(ma) in 0 until n) }.distinct()
        val dau = sach.indexOfFirst { !laMang(it) }
        return if (dau < 0) sach + "may:0" else sach.take(dau + 1)
    }

    fun laMang(ma: String) = ma.startsWith("gem:")
    fun ten(ma: String) = ma.substringAfter(':')
    fun soMay(ma: String) = if (ma.startsWith("may:")) ten(ma).toIntOrNull() ?: 0 else -1

    /** V1 */
    fun vong(chon: String, soGiongMay: Int, tuDong: Boolean): List<String> {
        val c = if (laMang(chon) || chon.startsWith("may:")) chon else "may:0"
        if (!tuDong) return listOf(c)
        val kq = mutableListOf(c)
        if (laMang(c)) {
            val gt = GEM.firstOrNull { it.ten == ten(c) }?.gt ?: "nu"
            GEM.filter { it.gt == gt && it.ten != ten(c) }.take(2).forEach { kq += "gem:${it.ten}" }
        }
        val may = (0 until maxOf(1, soGiongMay)).map { "may:$it" }.filter { it !in kq }
        val dau = if (laMang(c)) 0 else soMay(c)
        // giọng máy kế bên giọng đang chọn (vòng tròn), luôn có ít nhất một giọng máy
        val sx = may.sortedBy { (soMay(it) - dau + 100) % maxOf(1, soGiongMay) }
        if (laMang(c)) kq += sx.firstOrNull() ?: "may:0" else sx.firstOrNull()?.let { kq += it }
        return kq.distinct()
    }

    /** V2: theo dõi giọng mạng đang bận. [gio] = đồng hồ (ms), truyền vào để test được. */
    class TheoDoiBan {
        private val den = HashMap<String, Long>()
        private val bac = HashMap<String, Int>()
        @Synchronized fun ban(ma: String, gio: Long) {
            val b = bac[ma] ?: 0
            den[ma] = gio + BAC_BAN[minOf(b, BAC_BAN.size - 1)]
            bac[ma] = b + 1
        }
        @Synchronized fun ok(ma: String) { den.remove(ma); bac.remove(ma); if (laMang(ma)) { den.remove(CA_KHOA); bac.remove(CA_KHOA) } }
        @Synchronized fun dangBan(ma: String, gio: Long) = (den[ma] ?: 0L) > gio || (laMang(ma) && (den[CA_KHOA] ?: 0L) > gio)
        @Synchronized fun xoa() { den.clear(); bac.clear() }
    }

    /** V3 + V4: các giọng sẽ thử cho một khúc, theo thứ tự. */
    fun thuLanLuot(vong: List<String>, ban: TheoDoiBan, gio: Long, conMs: Long, tuDong: Boolean, coKhoa: Boolean): List<String> =
        vong.filter { ma ->
            if (!laMang(ma)) true
            else coKhoa && !ban.dangBan(ma, gio) && !(tuDong && conMs < SAT_GIO)
        }
}
