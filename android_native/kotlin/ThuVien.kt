package com.dichsongngu.dich_song_ngu

// 1.9.0 THƯ VIỆN: video trong máy (theo thư mục), file chọn từ Drive, ổ mạng, Riêng tư — tất cả mở bằng cùng trình phát.
// Mỗi file được đặt một mã "tep_<16 ký tự>" (băm từ địa chỉ) để màn phát, lịch sử, bản dịch dùng như mã video.
// LỖI DỰ KIẾN:
//  TV1 chưa cấp quyền đọc video → trả "canQuyen", giao diện xin quyền
//  TV2 file đã bị xoá / mất quyền Drive → mở lỗi rõ ràng, không văng
//  TV3 ảnh nhỏ lấy chậm → lấy dần qua máy chủ nội bộ, nhớ 80 ảnh gần nhất
//  TV4 mã tep cố định cho cùng một file (mở lại từ Lịch sử vẫn ra đúng file, đúng bản dịch)

import android.content.ContentUris
import android.content.Context
import android.graphics.Bitmap
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.LruCache
import android.util.Size
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.security.MessageDigest

object KhoTep {
    data class Tep(val id: String, val uri: String, val ten: String, val nhan: String)

    /** TV4 */
    fun maCua(uri: String): String = "tep_" + MessageDigest.getInstance("SHA-1").digest(uri.toByteArray()).joinToString("") { "%02x".format(it) }.take(16)
    fun laTep(id: String) = id.startsWith("tep_")

    private fun cd(ctx: Context) = ctx.getSharedPreferences("tep", Context.MODE_PRIVATE)
    fun dangKy(ctx: Context, uri: String, ten: String, nhan: String): String {
        val id = maCua(uri)
        cd(ctx).edit().putString(id, JSONObject().put("uri", uri).put("ten", ten).put("nhan", nhan).put("luc", System.currentTimeMillis()).toString()).apply()
        return id
    }

    /** 1.9.1: các file đã mở theo nhãn (vd "Google Drive"), mới nhất trước; bỏ file đã mất quyền. */
    fun dsNhan(ctx: Context, nhan: String): List<Map<String, Any?>> {
        val giu = try { ctx.contentResolver.persistedUriPermissions.map { it.uri.toString() }.toSet() } catch (_: Throwable) { emptySet() }
        return cd(ctx).all.mapNotNull { (k, v) ->
            try {
                val o = JSONObject(v as String)
                if (o.optString("nhan") != nhan || (o.getString("uri").startsWith("content://") && o.getString("uri") !in giu)) null
                else mapOf("id" to k, "uri" to o.getString("uri"), "ten" to o.optString("ten"), "luc" to o.optLong("luc"))
            } catch (_: Throwable) { null }
        }.sortedByDescending { it["luc"] as Long }
    }
    fun lay(ctx: Context, id: String): Tep? = try {
        cd(ctx).getString(id, null)?.let { val o = JSONObject(it); Tep(id, o.getString("uri"), o.optString("ten"), o.optString("nhan")) }
    } catch (_: Throwable) { null }

    /** Địa chỉ cho trình phát trong máy. */
    fun linkPhat(ctx: Context, t: Tep): String = when {
        t.uri.startsWith("content://") || t.uri.startsWith("file://") -> t.uri
        else -> MayChu.dangKy("t/${t.id}") { nguon(ctx, t) }
    }
    /** Địa chỉ cho TV (luôn qua máy chủ nội bộ). */
    fun linkTv(ctx: Context, t: Tep): String = MayChu.choTv(MayChu.dangKy("t/${t.id}") { nguon(ctx, t) })

    fun nguon(ctx: Context, t: Tep): NguonPhat? = when {
        t.uri.startsWith("rieng:") -> KetRieng.nguonVideo(ctx, t.uri.removePrefix("rieng:"))
        t.uri.startsWith("smb://") -> OMang.nguon(t.uri)
        else -> {
            val u = Uri.parse(t.uri)
            val kt = try { ctx.contentResolver.openFileDescriptor(u, "r")?.use { it.statSize } ?: -1 } catch (_: Throwable) { -1L }
            object : NguonPhat {
                override val kichThuoc = kt
                override val mime = ctx.contentResolver.getType(u) ?: KetRieng.mime(t.ten)
                override fun mo(tu: Long) = ctx.contentResolver.openInputStream(u)!!.also { v -> var b = tu; while (b > 0) { val n = v.skip(b); if (n <= 0) break; b -= n } }
            }
        }
    }
}

object ThuVien {
    private val bang = MediaStore.Video.Media.EXTERNAL_CONTENT_URI

    /** TV1 */
    fun coQuyen(ctx: Context): Boolean {
        val q = if (Build.VERSION.SDK_INT >= 33) android.Manifest.permission.READ_MEDIA_VIDEO else android.Manifest.permission.READ_EXTERNAL_STORAGE
        return ctx.checkSelfPermission(q) == android.content.pm.PackageManager.PERMISSION_GRANTED
    }
    fun quyen(): String = if (Build.VERSION.SDK_INT >= 33) android.Manifest.permission.READ_MEDIA_VIDEO else android.Manifest.permission.READ_EXTERNAL_STORAGE

    private fun doc(ctx: Context, chon: String?, thamSo: Array<String>?, xep: String, viec: (android.database.Cursor) -> Unit) {
        ctx.contentResolver.query(bang, arrayOf(MediaStore.Video.Media._ID, MediaStore.Video.Media.DISPLAY_NAME, MediaStore.Video.Media.BUCKET_ID,
            MediaStore.Video.Media.BUCKET_DISPLAY_NAME, MediaStore.Video.Media.SIZE, MediaStore.Video.Media.DURATION, MediaStore.Video.Media.DATE_ADDED,
            MediaStore.Video.Media.WIDTH, MediaStore.Video.Media.HEIGHT), chon, thamSo, xep)?.use { c -> while (c.moveToNext()) viec(c) }
    }

    fun thuMuc(ctx: Context): Map<String, Any?> {
        if (!coQuyen(ctx)) return mapOf("loi" to "canQuyen")
        data class Tm(val id: String, val ten: String, var so: Int = 0, var kt: Long = 0, var anh: Long = 0, var moi: Long = 0)
        val m = LinkedHashMap<String, Tm>(); var tong = 0
        doc(ctx, null, null, "${MediaStore.Video.Media.DATE_ADDED} DESC") { c ->
            val b = c.getString(2) ?: "0"
            val t = m.getOrPut(b) { Tm(b, c.getString(3) ?: "Khác", anh = c.getLong(0), moi = c.getLong(6)) }
            t.so++; t.kt += c.getLong(4); tong++
        }
        return mapOf("tong" to tong, "ds" to m.values.sortedByDescending { it.moi }.map { mapOf("id" to it.id, "ten" to it.ten, "so" to it.so, "kt" to it.kt, "anh" to anh(it.anh)) })
    }

    fun video(ctx: Context, thuMuc: String?): Map<String, Any?> {
        if (!coQuyen(ctx)) return mapOf("loi" to "canQuyen")
        val ds = ArrayList<Map<String, Any?>>()
        doc(ctx, thuMuc?.let { "${MediaStore.Video.Media.BUCKET_ID}=?" }, thuMuc?.let { arrayOf(it) }, "${MediaStore.Video.Media.DATE_ADDED} DESC") { c ->
            val u = ContentUris.withAppendedId(bang, c.getLong(0)).toString()
            val ten = c.getString(1) ?: ""
            ds += mapOf("id" to KhoTep.maCua(u), "uri" to u, "ten" to ten, "kt" to c.getLong(4), "ms" to c.getLong(5), "ngay" to c.getLong(6),
                "rong" to c.getInt(7), "cao" to c.getInt(8), "thuMuc" to (c.getString(3) ?: ""), "anh" to anh(c.getLong(0)))
        }
        return mapOf("ds" to ds)
    }

    // ---------- ảnh nhỏ (TV3) ----------
    private val nho = LruCache<Long, ByteArray>(80)
    fun anh(maMedia: Long): String = MayChu.dangKy("a/$maMedia") { anhNguon(maMedia) }
    private var ctxApp: Context? = null
    fun gan(ctx: Context) { ctxApp = ctx.applicationContext }
    private fun anhNguon(maMedia: Long): NguonPhat? {
        val ctx = ctxApp ?: return null
        val b = nho.get(maMedia) ?: try {
            val u = ContentUris.withAppendedId(bang, maMedia)
            val bm: Bitmap? = if (Build.VERSION.SDK_INT >= 29) ctx.contentResolver.loadThumbnail(u, Size(320, 180), null)
                else @Suppress("DEPRECATION") MediaStore.Video.Thumbnails.getThumbnail(ctx.contentResolver, maMedia, MediaStore.Video.Thumbnails.MINI_KIND, null)
            bm?.let { val o = ByteArrayOutputStream(); it.compress(Bitmap.CompressFormat.JPEG, 80, o); o.toByteArray() }?.also { nho.put(maMedia, it) }
        } catch (_: Throwable) { null } ?: return null
        return object : NguonPhat { override val kichThuoc = b.size.toLong(); override val mime = "image/jpeg"; override fun mo(tu: Long) = b.inputStream().also { it.skip(tu) } }
    }
}
