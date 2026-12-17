package com.dichsongngu.dich_song_ngu

// TẢI VIDEO / ÂM THANH (1.7.3). Theo KE-HOACH-1.7.3.md mục D.
//  D1 "video": hình avc1 (H.264) cao nhất ≤ 720p + tiếng m4a, ghép bằng MediaMuxer → .mp4 (Movies/NgheDich)
//  D2 không có avc1 ≤ 720p → luồng gộp sẵn (mp4), báo đúng độ nét thật
//  D3 "amthanh": m4a (AAC) tốt nhất → Music/NgheDich, không ghép
//  D4 lưu qua MediaStore (không cần quyền bộ nhớ); IS_PENDING = 1 lúc ghi, xong mới = 0
//  D5 tải từng khúc 4 MB bằng tham số &range= (giống NewPipe, tránh bị YouTube bóp tốc độ); lỗi mạng → thử lại khúc đó 3 lần rồi báo lỗi, xoá file dở
//  D6 huỷ → dừng sau khúc đang tải, xoá file tạm + bản ghi MediaStore dở
import android.content.ContentValues
import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaMuxer
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.nio.ByteBuffer
import java.util.concurrent.ConcurrentHashMap

object TaiVideo {
    const val KHUC = 4L * 1024 * 1024

    class Viec(val ma: String, val id: String, val loai: String, val ten: String) {
        @Volatile var phanTram = 0
        @Volatile var xong = false
        @Volatile var loi = ""
        @Volatile var uri = ""
        @Volatile var byte = 0L
        @Volatile var moTa = ""
        @Volatile var huy = false
        fun map(): Map<String, Any?> = mapOf("ma" to ma, "id" to id, "loai" to loai, "ten" to ten, "pt" to phanTram, "xong" to xong,
            "loi" to loi, "uri" to uri, "byte" to byte, "moTa" to moTa)
    }

    private val viec = ConcurrentHashMap<String, Viec>()

    /** Tên file an toàn (bỏ ký tự cấm, tối đa 80 ký tự). */
    fun tenTep(ten: String, id: String): String {
        val sach = ten.replace(Regex("[\\\\/:*?\"<>|\\n\\r\\t]"), " ").replace(Regex("\\s+"), " ").trim().take(80)
        return (if (sach.isEmpty()) "video" else sach) + " [" + id + "]"
    }

    /** Các khúc [đầu, cuối] (cuối tính cả) để tải. tong <= 0 → không biết cỡ → trả rỗng (tải một lượt). */
    fun chiaKhuc(tong: Long, co: Long = KHUC): List<Pair<Long, Long>> {
        if (tong <= 0) return emptyList()
        val ds = ArrayList<Pair<Long, Long>>()
        var a = 0L
        while (a < tong) { val b = minOf(tong, a + co) - 1; ds.add(a to b); a = b + 1 }
        return ds
    }

    fun batDau(ctx: Context, id: String, loai: String, ten: String): Map<String, Any?> {
        if (id.isEmpty()) return mapOf("loi" to "thiếu mã video")
        if (Build.VERSION.SDK_INT < 29) return mapOf("loi" to "Tải về cần Android 10 trở lên")
        viec.values.firstOrNull { it.id == id && it.loai == loai && !it.xong && it.loi.isEmpty() && !it.huy }?.let { return mapOf("ma" to it.ma, "dangTai" to true) }
        val v = Viec("t" + System.nanoTime(), id, loai, ten)
        viec[v.ma] = v
        NhatKy.tt("Tải $loai $id")
        val app = ctx.applicationContext
        Thread { chay(app, v) }.start()
        Thread { baoThongBao(app, v) }.start()
        return mapOf("ma" to v.ma)
    }

    // ---- 1.7.3.8 (15): thông báo tiến độ tải trên thanh thông báo ----
    //  TB1 cập nhật mỗi giây, không kêu   TB2 xong → "Đã tải xong", chạm mở app   TB3 lỗi/huỷ → báo một dòng rồi thôi
    private const val KENH_TAI = "tai_ve"
    private fun baoThongBao(ctx: Context, v: Viec) {
        try {
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
            if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(android.app.NotificationChannel(KENH_TAI, "Tải video", android.app.NotificationManager.IMPORTANCE_LOW))
            val so = (v.ma.hashCode() and 0x7fffffff) % 100000 + 7000
            val mo = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)?.let {
                android.app.PendingIntent.getActivity(ctx, so, it, android.app.PendingIntent.FLAG_IMMUTABLE or android.app.PendingIntent.FLAG_UPDATE_CURRENT)
            }
            fun dung(): android.app.Notification.Builder {
                val b = if (Build.VERSION.SDK_INT >= 26) android.app.Notification.Builder(ctx, KENH_TAI) else @Suppress("DEPRECATION") android.app.Notification.Builder(ctx)
                return b.setContentTitle(v.ten.ifEmpty { v.id }).setContentIntent(mo).setOnlyAlertOnce(true)
            }
            val loaiChu = if (v.loai == "amthanh") "âm thanh" else "video"
            while (!v.xong && v.loi.isEmpty() && !v.huy) {
                nm.notify(so, dung().setSmallIcon(android.R.drawable.stat_sys_download).setContentText("Đang tải $loaiChu · ${v.phanTram}%")
                    .setProgress(100, v.phanTram, v.phanTram <= 0).setOngoing(true).build())
                Thread.sleep(1000)
            }
            val xong = dung().setSmallIcon(if (v.xong) android.R.drawable.stat_sys_download_done else android.R.drawable.stat_notify_error)
                .setContentText(if (v.xong) "Đã tải xong $loaiChu${if (v.moTa.isNotEmpty()) " · ${v.moTa}" else ""} — mở app, Của tôi → Đã tải" else if (v.huy) "Đã huỷ tải" else "Tải lỗi: ${v.loi}")
                .setAutoCancel(true).setOngoing(false)
            nm.notify(so, xong.build())
        } catch (e: Throwable) { NhatKy.loi("Thông báo tải", e) }   // thiếu quyền thông báo → bỏ qua, tiến độ vẫn có trong app
    }

    fun huy(ma: String) { viec[ma]?.let { it.huy = true; NhatKy.tt("Huỷ tải ${it.id}") } }

    fun tienDo(): List<Map<String, Any?>> = viec.values.sortedByDescending { it.ma }.map { it.map() }

    fun xoa(ctx: Context, uri: String): Boolean = try { ctx.contentResolver.delete(Uri.parse(uri), null, null) > 0 } catch (e: Throwable) { NhatKy.loi("Xoá file tải", e); false }

    private fun chay(ctx: Context, v: Viec) {
        val tam = File(ctx.cacheDir, "tai_${v.ma}").apply { mkdirs() }
        var uriDo: Uri? = null
        try {
            val i = NguonYoutube.layInfo(v.id)
            if (v.loai == "amthanh") {
                val t = NguonYoutube.chonTiengTai(i.audioStreams) ?: throw IllegalStateException("video không có tiếng m4a")
                val f = File(tam, "a.m4a")
                taiVe(t.content, t.itagItem?.contentLength ?: -1, f, v, 0, 100, urlMoi(v.id, t.itag, false))
                v.moTa = "${t.averageBitrate} kbps"
                uriDo = luu(ctx, f, tenTep(v.ten.ifEmpty { i.name }, v.id) + ".m4a", "audio/mp4", false)
            } else {
                val h = NguonYoutube.chonHinhTai(i.videoOnlyStreams)
                val t = NguonYoutube.chonTiengTai(i.audioStreams)
                val f = File(tam, "v.mp4")
                if (h != null && t != null) {
                    val fh = File(tam, "h.mp4"); val ft = File(tam, "a.m4a")
                    taiVe(h.content, h.itagItem?.contentLength ?: -1, fh, v, 0, 85, urlMoi(v.id, h.itag, true))
                    taiVe(t.content, t.itagItem?.contentLength ?: -1, ft, v, 85, 97, urlMoi(v.id, t.itag, false))
                    ghep(fh, ft, f)
                    v.moTa = "${h.height}p"
                } else {
                    val g = i.videoStreams.filter { !it.isVideoOnly && it.format == org.schabi.newpipe.extractor.MediaFormat.MPEG_4 }.maxByOrNull { it.height }   // D2
                        ?: throw IllegalStateException("không có luồng mp4 để tải")
                    taiVe(g.content, g.itagItem?.contentLength ?: -1, f, v, 0, 97, null)
                    v.moTa = "${g.height}p (bản gộp sẵn)"
                }
                uriDo = luu(ctx, f, tenTep(v.ten.ifEmpty { i.name }, v.id) + ".mp4", "video/mp4", true)
            }
            v.uri = uriDo.toString(); v.phanTram = 100; v.xong = true
            NhatKy.tt("Tải xong ${v.loai} ${v.id}: ${v.moTa}, ${v.byte / 1024 / 1024} MB")
        } catch (e: Throwable) {
            if (uriDo != null) try { ctx.contentResolver.delete(uriDo, null, null) } catch (_: Throwable) {}
            v.loi = if (v.huy) "đã huỷ" else "${e.javaClass.simpleName}: ${e.message ?: ""}".take(160)
            if (!v.huy) NhatKy.loi("Tải ${v.id}", e)
        } finally {
            tam.deleteRecursively()
        }
    }

    /** 1.9.5 D6: hàm lấy lại đường dẫn mới cùng itag (YouTube trả 403 khi đường dẫn cũ hết hạn — hộp đen 17/12). */
    private fun urlMoi(id: String, itag: Int, chiHinh: Boolean): () -> String? = {
        val i = NguonYoutube.layInfoMoi(id)
        if (chiHinh) i.videoOnlyStreams.firstOrNull { it.itag == itag }?.content else i.audioStreams.firstOrNull { it.itag == itag }?.content
    }

    /** D5: tải url vào file, báo phần trăm trong khoảng [tu, den]. D6: gặp 403 thì lấy đường dẫn mới, tải tiếp từ khúc đang dở. */
    private fun taiVe(urlDau: String, tong: Long, f: File, v: Viec, tu: Int, den: Int, lamMoi: (() -> String?)?) {
        val khuc = chiaKhuc(tong)
        var url = urlDau
        var soLamMoi = 0
        f.outputStream().buffered().use { ra ->
            if (khuc.isEmpty()) { motLuot(url, null, ra, v); return }
            var da = 0L
            for ((a, b) in khuc) {
                if (v.huy) throw InterruptedException("huỷ")
                var lan = 0
                while (true) {
                    try { da += motLuot(url, a to b, ra, v); break }
                    catch (e: java.io.IOException) {
                        if (e.message == "HTTP 403" && lamMoi != null && soLamMoi < 5) {   // D6
                            soLamMoi++
                            NhatKy.tt("Tải ${v.id}: 403 → lấy đường dẫn mới lần $soLamMoi")
                            url = lamMoi() ?: throw e
                            continue
                        }
                        if (++lan >= 3) throw e; Thread.sleep(1500L * lan)
                    }
                }
                v.phanTram = tu + ((den - tu) * da / tong).toInt()
            }
        }
    }

    private fun motLuot(url: String, khoang: Pair<Long, Long>?, ra: java.io.OutputStream, v: Viec): Long {
        val u = if (khoang == null) url else url + (if ('?' in url) "&" else "?") + "range=${khoang.first}-${khoang.second}"
        val c = URL(u).openConnection() as HttpURLConnection
        try {
            c.connectTimeout = 15_000; c.readTimeout = 30_000
            c.setRequestProperty("User-Agent", NguonYoutube.UA)
            val ma = c.responseCode
            if (ma !in 200..299) throw java.io.IOException("HTTP $ma")
            var n = 0L
            val buf = ByteArray(64 * 1024)
            c.inputStream.use { vao -> while (true) { if (v.huy) throw InterruptedException("huỷ"); val r = vao.read(buf); if (r < 0) break; ra.write(buf, 0, r); n += r; v.byte += r } }
            return n
        } finally { c.disconnect() }
    }

    /** D1: ghép hình + tiếng thành mp4. */
    private fun ghep(hinh: File, tieng: File, ra: File) {
        val mx = MediaMuxer(ra.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        val ex = listOf(MediaExtractor().apply { setDataSource(hinh.path) }, MediaExtractor().apply { setDataSource(tieng.path) })
        try {
            val ray = ex.map { e ->
                val k = (0 until e.trackCount).first { val m = e.getTrackFormat(it).getString(android.media.MediaFormat.KEY_MIME) ?: ""; m.startsWith("video/") || m.startsWith("audio/") }
                e.selectTrack(k); mx.addTrack(e.getTrackFormat(k))
            }
            mx.start()
            val buf = ByteBuffer.allocate(4 * 1024 * 1024)
            val info = MediaCodec.BufferInfo()
            ex.forEachIndexed { j, e ->
                while (true) {
                    info.size = e.readSampleData(buf, 0)
                    if (info.size < 0) break
                    info.offset = 0; info.presentationTimeUs = e.sampleTime
                    info.flags = if (e.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC != 0) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0
                    mx.writeSampleData(ray[j], buf, info)
                    e.advance()
                }
            }
            mx.stop()
        } finally {
            ex.forEach { it.release() }
            try { mx.release() } catch (_: Throwable) {}
        }
    }

    /** D4: chép file vào thư viện máy. */
    private fun luu(ctx: Context, f: File, ten: String, mime: String, laVideo: Boolean): Uri {
        val cv = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, ten)
            put(MediaStore.MediaColumns.MIME_TYPE, mime)
            if (Build.VERSION.SDK_INT >= 29) {
                put(MediaStore.MediaColumns.RELATIVE_PATH, (if (laVideo) Environment.DIRECTORY_MOVIES else Environment.DIRECTORY_MUSIC) + "/NgheDich")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
        }
        val bang = if (laVideo) MediaStore.Video.Media.EXTERNAL_CONTENT_URI else MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val u = ctx.contentResolver.insert(bang, cv) ?: throw IllegalStateException("không tạo được file trong thư viện")
        try {
            ctx.contentResolver.openOutputStream(u)?.use { ra -> f.inputStream().use { it.copyTo(ra, 256 * 1024) } } ?: throw IllegalStateException("không ghi được file")
            if (Build.VERSION.SDK_INT >= 29) ctx.contentResolver.update(u, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
        } catch (e: Throwable) { ctx.contentResolver.delete(u, null, null); throw e }
        return u
    }
}
