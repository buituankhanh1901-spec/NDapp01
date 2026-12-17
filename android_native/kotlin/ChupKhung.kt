package com.dichsongngu.dich_song_ngu

// 1.8.0 CHỤP KHUNG HÌNH (mẫu đã duyệt, màn 5): chép hình đang hiện trên bề mặt vẽ của trình phát → lưu vào Ảnh (Pictures/NgheDich01).
// LỖI DỰ KIẾN:
//  CK1 chưa có hình (đang tải, phát nền chỉ tiếng) → báo "chuaCoHinh", không lưu ảnh đen
//  CK2 PixelCopy lỗi → báo lỗi, ghi hộp đen
//  CK3 lưu dở thì lỗi → xoá bản ghi dở trong thư viện ảnh
//  CK4 ảnh to quá → thu về tối đa 1920 cạnh dài
//  CK5 trả về ảnh nhỏ (JPEG ~160 px) để thẻ "Đã lưu ảnh" hiện được ngay

import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.HandlerThread
import android.provider.MediaStore
import android.view.PixelCopy
import android.view.Surface
import java.io.ByteArrayOutputStream

object ChupKhung {
    private val luong by lazy { HandlerThread("chup-khung").also { it.start() } }

    /** Kích thước ảnh: giữ tỉ lệ, cạnh dài tối đa 1920 (CK4). Tách ra để test. */
    fun coAnh(rong: Int, cao: Int, toiDa: Int = 1920): Pair<Int, Int> {
        if (rong <= 0 || cao <= 0) return 0 to 0
        val dai = maxOf(rong, cao)
        if (dai <= toiDa) return rong to cao
        val h = toiDa.toDouble() / dai
        return maxOf(1, (rong * h).toInt()) to maxOf(1, (cao * h).toInt())
    }

    /** Tên file: NgheDich01_<mã video>_<giây>s.jpg */
    fun tenFile(id: String, ms: Long): String =
        "NgheDich01_" + id.replace(Regex("[^A-Za-z0-9_-]"), "").take(20) + "_" + (ms / 1000) + "s_" + System.currentTimeMillis() % 100000 + ".jpg"

    fun chup(ctx: Context, be: Surface?, rong: Int, cao: Int, id: String, ms: Long, xong: (Map<String, Any?>) -> Unit) {
        val (r, c) = coAnh(rong, cao)
        if (be == null || !be.isValid || r == 0) { xong(mapOf("loi" to "chuaCoHinh")); return }              // CK1
        val bm = Bitmap.createBitmap(r, c, Bitmap.Config.ARGB_8888)
        val tay = Handler(luong.looper)
        try {
            PixelCopy.request(be, bm, { kq ->
                if (kq != PixelCopy.SUCCESS) { NhatKy.loi("Chụp khung hình: PixelCopy $kq"); xong(mapOf("loi" to "pixelCopy$kq")); return@request }   // CK2
                try {
                    val uri = luu(ctx, bm, tenFile(id, ms))
                    val nho = Bitmap.createScaledBitmap(bm, 160, maxOf(1, 160 * c / r), true)
                    val o = ByteArrayOutputStream(); nho.compress(Bitmap.CompressFormat.JPEG, 80, o)   // CK5
                    NhatKy.tt("Chụp khung hình $id ở ${ms / 1000}s: ${r}x$c")
                    xong(mapOf("uri" to uri.toString(), "nho" to o.toByteArray()))
                } catch (e: Throwable) { NhatKy.loi("Lưu ảnh chụp", e); xong(mapOf("loi" to (e.message ?: "luu"))) }
                finally { bm.recycle() }
            }, tay)
        } catch (e: Throwable) { NhatKy.loi("Chụp khung hình", e); xong(mapOf("loi" to (e.message ?: "chup"))) }
    }

    /** 1.9.5 (CK6): PixelCopy báo lỗi (vd 3 = bề mặt không giữ hình, gặp trên Xiaomi Android 15) → app vẽ lại khung
     *  video thành ảnh PNG rồi gửi xuống đây để lưu y như ảnh chụp thường. */
    fun luuTuAnh(ctx: Context, anh: ByteArray, id: String, ms: Long): Map<String, Any?> {
        val goc = android.graphics.BitmapFactory.decodeByteArray(anh, 0, anh.size) ?: return mapOf("loi" to "anhHong")
        val (r, c) = coAnh(goc.width, goc.height)
        val bm = if (r == goc.width && c == goc.height) goc else Bitmap.createScaledBitmap(goc, r, c, true)
        return try {
            val uri = luu(ctx, bm, tenFile(id, ms))
            val nho = Bitmap.createScaledBitmap(bm, 160, maxOf(1, 160 * c / maxOf(1, r)), true)
            val o = ByteArrayOutputStream(); nho.compress(Bitmap.CompressFormat.JPEG, 80, o)
            NhatKy.tt("Chụp khung hình (đường dự phòng) $id ở ${ms / 1000}s: ${r}x$c")
            mapOf("uri" to uri.toString(), "nho" to o.toByteArray())
        } catch (e: Throwable) { NhatKy.loi("Lưu ảnh chụp (dự phòng)", e); mapOf("loi" to (e.message ?: "luu")) }
    }

    private fun luu(ctx: Context, bm: Bitmap, ten: String): Uri {
        val cv = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, ten)
            put(MediaStore.MediaColumns.MIME_TYPE, "image/jpeg")
            if (Build.VERSION.SDK_INT >= 29) {
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/NgheDich01")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
        }
        val r = ctx.contentResolver
        val u = r.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, cv) ?: throw IllegalStateException("không tạo được ảnh")
        try {
            r.openOutputStream(u)?.use { bm.compress(Bitmap.CompressFormat.JPEG, 92, it) } ?: throw IllegalStateException("không ghi được ảnh")
            if (Build.VERSION.SDK_INT >= 29) r.update(u, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
        } catch (e: Throwable) { r.delete(u, null, null); throw e }                                             // CK3
        return u
    }

    fun xem(ctx: Context, uri: String) {
        try {
            ctx.startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(Uri.parse(uri), "image/*")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (e: Throwable) { NhatKy.loi("Xem ảnh chụp", e) }
    }

    fun chiaSe(ctx: Context, uri: String) {
        try {
            val i = Intent(Intent.ACTION_SEND).setType("image/jpeg").putExtra(Intent.EXTRA_STREAM, Uri.parse(uri)).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            ctx.startActivity(Intent.createChooser(i, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (e: Throwable) { NhatKy.loi("Chia sẻ ảnh chụp", e) }
    }
}
