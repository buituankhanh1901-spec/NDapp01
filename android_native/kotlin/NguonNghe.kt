package com.dichsongngu.dich_song_ngu

// 1.7.8 NGUỒN NGHE DỰ PHÒNG cho live (mẫu duyệt: claude.ai/artifact/HKAykMPuvKncK5w95kZTEG, hiển thị A: claude.ai/artifact/5wdk31oSQqbwf7eR3cns1v)
// Người dùng xếp thứ tự 3 nguồn (groq | gemini | may), bật/tắt từng nguồn, chọn nguồn nào cần báo khi chuyển tới.
// Phần thuần, kiểm tra trên máy tính được (NguonNgheTest).
//
// LỖI DỰ KIẾN:
//  NN1 nguồn hết lượt (429) → "het", chuyển nguồn kế tiếp đang bật
//  NN2 thiếu khoá / khoá bị từ chối (401, 403) → "thieu", chuyển nguồn kế
//  NN3 nghe trên máy chưa tải gói → "tai": không tự tải, báo giao diện hỏi người dùng
//  NN4 tất cả nguồn đều không dùng được → dang() = null, live báo như thiếu khoá
//  NN5 "Tự quay về nguồn số 1": nguồn hết lượt được thử lại sau CHU_KY_MS; dùng được → quay về, có sự kiện
//  NN6 đổi thứ tự / bật tắt giữa chừng → tính lại nguồn đang dùng, có sự kiện nếu đổi
object NguonNghe {
    const val CHU_KY_MS = 10 * 60_000L

    data class Nguon(val id: String, val bat: Boolean = true, val bao: Boolean = true)
    data class SuKien(val so: Int, val id: String, val quayVe: Boolean, val bao: Boolean)

    /** "groq:1:0,gemini:1:1,may:1:1" (id:bật:báo) ↔ danh sách. Sai định dạng → mặc định. */
    val MAC_DINH = listOf(Nguon("groq", true, false), Nguon("gemini", true, true), Nguon("may", true, true))
    fun doc(s: String?): List<Nguon> {
        val ds = s.orEmpty().split(',').mapNotNull { m ->
            val p = m.trim().split(':')
            if (p.size == 3 && p[0] in setOf("groq", "gemini", "may")) Nguon(p[0], p[1] == "1", p[2] == "1") else null
        }.distinctBy { it.id }
        return if (ds.isEmpty()) MAC_DINH else ds + MAC_DINH.filter { m -> ds.none { it.id == m.id } }.map { it.copy(bat = false) }
    }
    fun viet(ds: List<Nguon>) = ds.joinToString(",") { "${it.id}:${if (it.bat) 1 else 0}:${if (it.bao) 1 else 0}" }

    class Chuoi(ds: List<Nguon>, var quayVe: Boolean = true) {
        @Volatile var ds: List<Nguon> = ds; private set
        private val tt = HashMap<String, String>()          // id → ok | het | thieu | tai
        private val hetLuc = HashMap<String, Long>()
        private var dangDung: String? = null
        val suKien = ArrayList<SuKien>(); private var soSk = 0

        init { tinhLai(0, quayVe = false) }

        @Synchronized fun trangThai(id: String) = tt[id] ?: "ok"
        @Synchronized fun bangTrangThai(): Map<String, String> = ds.associate { it.id to trangThai(it.id) }
        @Synchronized fun dang(): String? = dangDung

        /** Nguồn tốt nhất hiện có (NN4: null nếu không còn nguồn nào). */
        private fun chon(): String? = ds.firstOrNull { it.bat && trangThai(it.id) == "ok" }?.id

        private fun tinhLai(now: Long, quayVe: Boolean) {
            val moi = chon()
            if (moi != dangDung) {
                dangDung = moi
                if (moi != null) {
                    val n = ds.first { it.id == moi }
                    suKien.add(SuKien(++soSk, moi, quayVe, n.bao || quayVe))
                    while (suKien.size > 20) suKien.removeAt(0)
                }
            }
        }

        /** NN1–NN3: đánh dấu nguồn và chuyển nếu cần. Trả nguồn sẽ dùng tiếp. */
        @Synchronized fun danhDau(id: String, trangThai: String, now: Long): String? {
            tt[id] = trangThai
            if (trangThai == "het") hetLuc[id] = now
            tinhLai(now, quayVe = false)
            return dangDung
        }

        /** Nguồn đã sẵn sàng lại (vd tải xong gói nghe trên máy, nhập khoá). */
        @Synchronized fun sanSang(id: String, now: Long): String? {
            val cu = dangDung
            tt[id] = "ok"; hetLuc.remove(id)
            val viTriCu = ds.indexOfFirst { it.id == cu }
            val viTriMoi = ds.indexOfFirst { it.id == id }
            tinhLai(now, quayVe = cu != null && viTriMoi in 0 until viTriCu)
            return dangDung
        }

        /** NN5: gọi định kỳ. Nguồn hết lượt đủ lâu → cho thử lại (nếu đứng trước nguồn đang dùng). */
        @Synchronized fun nhip(now: Long): String? {
            if (!quayVe) return dangDung
            val viTri = ds.indexOfFirst { it.id == dangDung }.let { if (it < 0) ds.size else it }
            ds.take(viTri).firstOrNull { it.bat && trangThai(it.id) == "het" && now - (hetLuc[it.id] ?: now) >= CHU_KY_MS }?.let {
                tt[it.id] = "ok"; hetLuc.remove(it.id)
                tinhLai(now, quayVe = true)
            }
            return dangDung
        }

        /** NN6 */
        @Synchronized fun doiCauHinh(dsMoi: List<Nguon>, quayVeMoi: Boolean, now: Long): String? {
            ds = dsMoi; quayVe = quayVeMoi
            tinhLai(now, quayVe = false)
            return dangDung
        }

        @Synchronized fun suKienSau(so: Int): List<SuKien> = suKien.filter { it.so > so }
    }

    /** Mã lỗi khi nghe → trạng thái nguồn (null = lỗi tạm, thử lại cùng nguồn).
     *  1.7.8 lỗi 4: Gemini báo khoá sai bằng mã 400 (API_KEY_INVALID) → coi là thiếu khoá; 400 khác vẫn là lỗi tạm. */
    fun theoMaLoi(ma: Int, than: String = ""): String? = when {
        ma == 429 -> "het"
        ma == 401 || ma == 403 -> "thieu"
        ma == 400 && (than.contains("API_KEY_INVALID") || than.contains("API key not valid", ignoreCase = true)) -> "thieu"
        else -> null
    }

    /** 1.7.8 lỗi 3: nghe trên máy (Vosk) trả chữ không dấu câu → không chờ dấu câu để tách câu. */
    fun coDauCau(nguon: String) = nguon != "may"
}
