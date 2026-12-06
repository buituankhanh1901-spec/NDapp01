package com.dichsongngu.dich_song_ngu

import android.content.ContentValues
import android.content.Context
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** LƯU PHỤ ĐỀ SONG NGỮ (.srt). Mỗi câu GHI NGAY ra file tạm rồi quên → bộ nhớ không tăng dù xem hàng giờ
 *  (1 giờ ≈ 1.000 câu ≈ 300 KB trên máy, 0 KB trong RAM). Khi dừng thì chép sang thư mục Download/DichSongNgu.
 *  Phần ghi là logic thuần, có bài kiểm tra. */
class LuuPhuDe(private val tep: File) {
    private val w = tep.bufferedWriter(Charsets.UTF_8)
    var soCau = 0; private set
    private var ktCuoi = 0L

    fun them(bdMs: Long, ktMs: Long, goc: String, dich: String) {
        if (goc.isBlank() && dich.isBlank()) return
        val bd = maxOf(bdMs, ktCuoi, 0L)                     // không chồng lên câu trước
        val kt = maxOf(ktMs, bd + 1200)                      // mỗi câu hiện ít nhất 1,2 giây
        soCau++; ktCuoi = kt
        try {
            w.write("$soCau\n${gio(bd)} --> ${gio(kt)}\n${goc.trim().replace("\n", " ")}\n${dich.trim().replace("\n", " ")}\n\n"); w.flush()
        } catch (e: Throwable) { NhatKy.loi("Ghi phụ đề", e) }
    }

    fun dong() { try { w.close() } catch (_: Throwable) {} }

    companion object {
        fun gio(ms: Long): String {
            val h = ms / 3600000; val m = ms / 60000 % 60; val s = ms / 1000 % 60; val r = ms % 1000
            return "%02d:%02d:%02d,%03d".format(Locale.US, h, m, s, r)
        }

        fun tenTep(luc: Date = Date()) = "phude-song-ngu-" + SimpleDateFormat("yyyyMMdd-HHmm", Locale.US).format(luc) + ".srt"

        /** Chép file tạm sang Download/DichSongNgu (Android 10+ không cần xin quyền). Trả về chỗ đã lưu, lỗi → null. */
        fun xuatRaDownload(ctx: Context, tam: File, ten: String): String? = try {
            if (Build.VERSION.SDK_INT >= 29) {
                val cv = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, ten)
                    put(MediaStore.MediaColumns.MIME_TYPE, "application/x-subrip")
                    put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/DichSongNgu")
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
                val r = ctx.contentResolver
                val uri = r.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, cv) ?: throw Exception("không tạo được file")
                r.openOutputStream(uri)!!.use { o -> tam.inputStream().use { it.copyTo(o) } }
                cv.clear(); cv.put(MediaStore.MediaColumns.IS_PENDING, 0); r.update(uri, cv, null, null)
                "Download/DichSongNgu/$ten"
            } else {
                val thu = File(ctx.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS), "DichSongNgu").apply { mkdirs() }
                tam.copyTo(File(thu, ten), overwrite = true)
                "Android/data/${ctx.packageName}/files/Download/DichSongNgu/$ten"
            }
        } catch (e: Throwable) { NhatKy.loi("Lưu phụ đề", e); null }
    }
}

/** SỔ THUẬT NGỮ: tên riêng / thuật ngữ AI đã dịch, NHỚ QUA CÁC LẦN XEM (theo cặp ngôn ngữ).
 *  Không phải huấn luyện: lần sau chỉ những mục XUẤT HIỆN trong đoạn đang dịch mới được gửi kèm cho AI làm tham khảo
 *  (tối đa 12 mục/lần) → AI dịch thống nhất ngay từ lần xem kế tiếp, lời gửi không phình ra.
 *  Giới hạn 300 mục (bỏ mục lâu không dùng nhất) → vài chục KB, không lo tràn bộ nhớ. Logic thuần, có bài kiểm tra. */
class SoThuatNgu(private val toiDa: Int = 300) {
    data class Muc(val goc: String, var dich: String, var lan: Int, var dungLuc: Long)
    private val ds = LinkedHashMap<String, Muc>()                 // khoá = gốc viết thường

    fun them(moi: Map<String, String>, bayGio: Long) {
        moi.forEach { (g0, d0) ->
            val g = g0.trim(); val d = d0.trim()
            if (g.length !in 2..50 || d.isEmpty() || d.length > 60) return@forEach
            val k = g.lowercase()
            val m = ds.remove(k)
            ds[k] = if (m == null) Muc(g, d, 1, bayGio) else m.also { it.dich = d; it.lan++; it.dungLuc = bayGio }
        }
        while (ds.size > toiDa) ds.remove(ds.keys.first())
    }

    /** Các mục có trong đoạn đang dịch (khớp cả từ, không phân biệt hoa thường), mục dùng nhiều trước. */
    fun lienQuan(doan: String, toiDaMuc: Int = 12): Map<String, String> {
        if (doan.isBlank() || ds.isEmpty()) return emptyMap()
        val t = doan.lowercase()
        return ds.values.filter { m -> val k = m.goc.lowercase(); var i = t.indexOf(k); var co = false
                while (i >= 0 && !co) { co = (i == 0 || !t[i - 1].isLetterOrDigit()) && (i + k.length >= t.length || !t[i + k.length].isLetterOrDigit()); i = t.indexOf(k, i + 1) }
                co }
            .sortedByDescending { it.lan }.take(toiDaMuc).associate { it.goc to it.dich }
    }

    fun xoa(goc: String) { ds.remove(goc.trim().lowercase()) }
    fun xoaHet() = ds.clear()
    fun tatCa(): List<Muc> = ds.values.reversed()
    val size get() = ds.size

    fun json(): String = org.json.JSONArray().apply { ds.values.forEach { put(org.json.JSONArray().put(it.goc).put(it.dich).put(it.lan).put(it.dungLuc)) } }.toString()

    companion object {
        fun tuJson(s: String?, toiDa: Int = 300): SoThuatNgu {
            val so = SoThuatNgu(toiDa)
            try { val a = org.json.JSONArray(s ?: "[]"); for (i in 0 until a.length()) { val x = a.getJSONArray(i)
                so.ds[x.getString(0).lowercase()] = Muc(x.getString(0), x.getString(1), x.optInt(2, 1), x.optLong(3)) } } catch (_: Throwable) {}
            return so
        }
        private const val TEP = "so_thuat_ngu"
        fun khoa(goc: String, dich: String) = "$goc>$dich"
        fun doc(ctx: Context, goc: String, dich: String) = tuJson(ctx.getSharedPreferences(TEP, 0).getString(khoa(goc, dich), null))
        fun luu(ctx: Context, goc: String, dich: String, so: SoThuatNgu) { ctx.getSharedPreferences(TEP, 0).edit().putString(khoa(goc, dich), so.json()).apply() }
    }
}
