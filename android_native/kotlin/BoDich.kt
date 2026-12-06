package com.dichsongngu.dich_song_ngu

import org.json.JSONArray
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

/** Dịch online (Google) có kèm câu trước làm ngữ cảnh. Lỗi/mất mạng → trả null để dùng bộ dịch offline. */
object BoDich {
    const val CHO_TOI_DA_MS = 4000          // quá lâu thì bỏ, dùng offline

    fun dichOnline(cau: String, truoc: String, goc: String, dich: String): String? {
        return try {
            val van = if (truoc.isBlank()) cau else "$truoc\n$cau"
            val u = "https://translate.googleapis.com/translate_a/single?client=gtx&sl=$goc&tl=$dich&dt=t&q=" +
                URLEncoder.encode(van, "UTF-8")
            val c = URL(u).openConnection() as HttpURLConnection
            c.connectTimeout = CHO_TOI_DA_MS; c.readTimeout = CHO_TOI_DA_MS
            c.setRequestProperty("User-Agent", "Mozilla/5.0")
            if (c.responseCode != 200) { NhatKy.loi("Dịch online mã ${c.responseCode}"); return null }
            val s = c.inputStream.bufferedReader().use { it.readText() }
            tachPhanCau(s, coNguCanh = truoc.isNotBlank())
        } catch (e: Throwable) {
            NhatKy.loiMang("Dịch online", e); null
        }
    }

    /** Lấy bản dịch của riêng câu hiện tại: bỏ các đoạn thuộc câu ngữ cảnh (đứng trước dấu xuống dòng). */
    fun tachPhanCau(json: String, coNguCanh: Boolean): String? {
        val doan = JSONArray(json).optJSONArray(0) ?: return null
        val ds = (0 until doan.length()).mapNotNull { doan.optJSONArray(it) }
            .filter { !it.isNull(0) && !it.isNull(1) }
            .map { it.getString(0) to it.getString(1) }
        if (ds.isEmpty()) return null
        var batDau = 0
        if (coNguCanh) {
            val k = ds.indexOfFirst { it.second.contains('\n') }
            if (k < 0) return null                       // không tách được → để dịch lại riêng câu
            batDau = k + 1
        }
        val kq = ds.drop(batDau).joinToString("") { it.first }.trim()
        return kq.ifEmpty { null }
    }
}

/** Gom các mẩu câu quá ngắn lại với mẩu sau, để bộ dịch có đủ ngữ cảnh. Logic thuần, có bài kiểm tra. */
class GomCau(private val tuToiThieu: Int = 5, private val choToiDaMs: Long = 2000, private val kyTu: Boolean = false) {
    private var dem = ""
    private var tuLuc = 0L

    private fun du(s: String) = if (kyTu) s.replace(" ", "").length >= tuToiThieu * 2 else s.trim().split(Regex("\\s+")).size >= tuToiThieu

    /** Thêm một mẩu vừa nghe xong; trả về câu đã sẵn sàng để dịch (hoặc null nếu còn chờ). */
    fun them(cau: String, bayGio: Long): String? {
        if (cau.isBlank()) return null
        dem = if (dem.isEmpty()) cau.trim() else (if (kyTu) dem + cau.trim() else "$dem ${cau.trim()}")
        if (tuLuc == 0L) tuLuc = bayGio
        return if (du(dem)) xa() else null
    }

    /** Gọi đều đặn: chờ quá lâu thì dịch luôn phần đang có. */
    fun nhip(bayGio: Long): String? = if (dem.isNotEmpty() && bayGio - tuLuc >= choToiDaMs) xa() else null

    fun dangCho(): String = dem

    private fun xa(): String { val s = dem; dem = ""; tuLuc = 0L; return s }
}
