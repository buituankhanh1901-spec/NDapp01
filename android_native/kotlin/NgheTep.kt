package com.dichsongngu.dich_song_ngu

// 1.9.0 DỊCH FILE (video trong máy, ổ mạng, Drive, Riêng tư): file không có phụ đề → nghe bằng Whisper (khoá Groq) rồi dịch từng câu.
// Nghe TRƯỚC chỗ đang xem, từng khúc, để phụ đề hiện kịp (khoá Groq miễn phí nghe được ~2 giờ tiếng mỗi giờ → nhanh gấp đôi lúc xem).
// Kết quả ghi đúng dạng bản dịch cả bài (ChayDichBai) → màn phát, lồng tiếng, Lưu phụ đề dùng lại như video trên mạng.
// LỖI DỰ KIẾN (bài kiểm tra: NgheTepTest cho phần thuần):
//  NT1 thiếu khoá Groq → trạng thái "khoa", không làm gì
//  NT2 khúc đầu ngắn (15 giây) để có phụ đề sớm; sau đó khúc 45 giây; cắt ở chỗ lặng nhất trong 3 giây cuối khúc (không cắt giữa chữ)
//  NT3 Groq báo 429 (hết lượt tạm thời) → chờ rồi thử lại; 401/403 → "khoa"
//  NT4 tua tới chỗ chưa nghe → bỏ khúc đang làm, nghe từ chỗ mới; tua tới chỗ đã nghe → nhảy qua phần đã có
//  NT5 hết file mà phần đầu chưa nghe → quay lại nghe phần đầu
//  NT6 câu "bịa" của Whisper (Thanks for watching…) bị bỏ
//  NT7 mở lại file đã dịch dở → dùng lại phần đã có (vùng đã nghe lưu kèm)
//  NT8 file không có tiếng → "khongTieng"

import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.net.Uri
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/** Phần thuần để test. */
object NgheTepThuan {
    data class Cau(val bd: Long, val kt: Long, val chu: String)

    /** NT2: vị trí cắt (số mẫu) — chỗ năng lượng thấp nhất trong 3 giây cuối. */
    fun choCat(pcm: ShortArray, n: Int, tanSo: Int = 16000): Int {
        val khung = tanSo / 50                      // 20 ms
        val tu = maxOf(0, n - 3 * tanSo)
        var tot = n; var nhoNhat = Double.MAX_VALUE
        var i = tu
        while (i + khung <= n) {
            var s = 0.0; for (j in i until i + khung) s += pcm[j].toDouble() * pcm[j]
            if (s < nhoNhat) { nhoNhat = s; tot = i + khung / 2 }
            i += khung
        }
        return tot.coerceIn(1, n)
    }

    /** Đọc verbose_json của Whisper; dời theo [lechMs] (vị trí khúc trong file). NT6 */
    fun docDoan(json: String, lechMs: Long): Pair<List<Cau>, String> {
        val o = JSONObject(json)
        val a = o.optJSONArray("segments") ?: JSONArray()
        val ds = (0 until a.length()).mapNotNull {
            val s = a.getJSONObject(it)
            val chu = s.optString("text").trim()
            if (chu.isEmpty() || NgheWhisper.laCauBia(chu) || s.optDouble("no_speech_prob", 0.0) > 0.85) null
            else Cau(lechMs + (s.optDouble("start") * 1000).toLong(), lechMs + (s.optDouble("end") * 1000).toLong(), chu)
        }
        return ds to o.optString("language")
    }

    /** Vùng đã nghe: gộp các đoạn chồng / sát nhau. */
    fun gopVung(v: List<LongArray>): List<LongArray> {
        val s = v.sortedBy { it[0] }; val kq = ArrayList<LongArray>()
        for (x in s) { val c = kq.lastOrNull(); if (c != null && x[0] <= c[1] + 1500) c[1] = maxOf(c[1], x[1]) else kq += longArrayOf(x[0], x[1]) }
        return kq
    }
    /** NT4: [ms] nằm trong vùng đã nghe → trả điểm cuối vùng đó; không → null. */
    fun cuoiVung(v: List<LongArray>, ms: Long): Long? = v.firstOrNull { ms >= it[0] - 1000 && ms < it[1] }?.get(1)
    /** NT5: chỗ đầu tiên chưa nghe (từ 0). */
    fun choTrong(v: List<LongArray>, tong: Long): Long? {
        var ms = 0L
        for (x in gopVung(v)) { if (x[0] > ms + 1500) return ms; ms = maxOf(ms, x[1]) }
        return if (tong > 0 && ms < tong - 1500) ms else null
    }
}

object NgheTep {
    @Volatile var tt: Map<String, Any?> = mapOf("dang" to false); private set
    @Volatile private var luot = 0
    @Volatile private var uuTienMs = -1L
    private var id = ""

    fun dang(vId: String) = tt["dang"] == true && id == vId
    fun dung() { luot++; tt = tt + ("dang" to false) }
    fun uuTien(vId: String, ms: Long) { if (vId == id) uuTienMs = ms }

    private fun fBan(ctx: Context, vId: String, dich: String) = File(ChayDichBai.thuMuc(ctx), DichCaBai.tenTep(vId, "auto", dich))
    private fun fVung(ctx: Context, vId: String, dich: String) = File(fBan(ctx, vId, dich).path + ".vung")

    fun batDau(ctx: Context, vId: String, link: String, msTu: Long, khoa: String, dich: String) {
        if (khoa.isBlank()) { tt = mapOf("dang" to false, "id" to vId, "loi" to "khoa"); return }       // NT1
        val l = ++luot; id = vId; uuTienMs = -1
        tt = mapOf("dang" to true, "id" to vId, "xongMs" to 0L, "tongMs" to 0L, "loi" to "")
        Thread({ chay(ctx.applicationContext, l, vId, link, msTu, khoa, dich) }, "nghe-tep").start()
    }

    private fun chay(ctx: Context, l: Int, vId: String, link: String, msTu: Long, khoa: String, dich: String) {
        val cau = sortedMapOf<Long, Array<String>>()      // bd → [kt, goc, vi]
        val vung = ArrayList<LongArray>()
        try { DichCaBai.docTho(fBan(ctx, vId, dich))?.let { b -> b.cau.forEachIndexed { i, c -> cau[c.bd] = arrayOf("${c.kt}", c.goc, b.dich[i]) } } } catch (_: Throwable) {}   // NT7
        try { val a = JSONArray(fVung(ctx, vId, dich).readText()); for (i in 0 until a.length()) a.getJSONArray(i).let { vung += longArrayOf(it.getLong(0), it.getLong(1)) } } catch (_: Throwable) {}
        var ngonNgu = ""
        val ex = MediaExtractor()
        try {
            if (link.startsWith("content://") || link.startsWith("file://")) ex.setDataSource(ctx, Uri.parse(link), null) else ex.setDataSource(link)
            val ti = (0 until ex.trackCount).firstOrNull { ex.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true }
                ?: run { tt = tt + mapOf("dang" to false, "loi" to "khongTieng"); return }                // NT8
            ex.selectTrack(ti)
            val fm = ex.getTrackFormat(ti)
            val tong = if (fm.containsKey(MediaFormat.KEY_DURATION)) fm.getLong(MediaFormat.KEY_DURATION) / 1000 else 0L
            var bd = msTu.coerceAtLeast(0)
            var dau = true
            while (l == luot) {
                val g = NgheTepThuan.gopVung(vung); vung.clear(); vung.addAll(g)
                uuTienMs.takeIf { it >= 0 }?.let { bd = it; uuTienMs = -1 }
                NgheTepThuan.cuoiVung(vung, bd)?.let { bd = it }
                if (tong > 0 && bd >= tong - 1000) bd = NgheTepThuan.choTrong(vung, tong) ?: break             // NT5
                tt = tt + mapOf("xongMs" to bd, "tongMs" to tong, "vung" to vung.map { listOf(it[0], it[1]) })
                val (pcm, msThat) = giaiKhuc(ex, fm, bd, if (dau) 15_000 else 45_000) { l != luot || uuTienMs >= 0 }
                if (l != luot) break
                if (uuTienMs >= 0) continue                                                                      // NT4
                if (pcm.isEmpty()) { if (uuTienMs >= 0) continue; vung += longArrayOf(bd, tong.coerceAtLeast(bd + 1)); continue }
                val (chu, ma) = nghe(khoa, pcm)
                if (ma == 429) { tt = tt + ("loi" to "cho"); Thread.sleep(20_000); continue }                     // NT3
                if (ma == 401 || ma == 403) { tt = tt + mapOf("dang" to false, "loi" to "khoa"); return }
                if (chu == null) { tt = tt + ("loi" to "mang"); Thread.sleep(5_000); continue }
                tt = tt + ("loi" to "")
                val (ds, nn) = NgheTepThuan.docDoan(chu, bd)
                if (nn.isNotEmpty()) ngonNgu = nn
                var truoc = cau.headMap(bd).values.lastOrNull()?.get(1) ?: ""
                for (c in ds) {
                    val vi = BoDich.dichOnline(c.chu, truoc, "auto", dich) ?: ""
                    cau[c.bd] = arrayOf("${c.kt}", c.chu, vi); truoc = c.chu
                }
                vung += longArrayOf(bd, msThat); dau = false
                luu(ctx, vId, dich, cau, vung)
                bd = msThat
            }
        } catch (e: Throwable) { NhatKy.loi("Dịch file: nghe", e); tt = tt + ("loi" to "docFile") }
        finally { ex.release() }
        if (l == luot) tt = tt + mapOf("dang" to false, "xong" to true, "ngonNgu" to ngonNgu)
        NhatKy.tt("Dịch file xong ${cau.size} câu (tiếng $ngonNgu)")
    }

    private fun luu(ctx: Context, vId: String, dich: String, cau: Map<Long, Array<String>>, vung: List<LongArray>) {
        val ds = cau.entries.map { DichCaBai.Cau(it.key, it.value[0].toLong(), it.value[1]) }
        val b = DichCaBai.BanDich(ds)
        cau.values.forEachIndexed { i, v -> b.dich[i] = v[2] }
        DichCaBai.ghi(fBan(ctx, vId, dich), b)
        fVung(ctx, vId, dich).writeText(JSONArray().also { a -> vung.forEach { a.put(JSONArray().put(it[0]).put(it[1])) } }.toString())
    }

    /** Giải mã tiếng từ [tuMs], tối đa [daiMs], về 16 kHz mono; cắt ở chỗ lặng. Trả (pcm, ms kết thúc thật). */
    private fun giaiKhuc(ex: MediaExtractor, fm: MediaFormat, tuMs: Long, daiMs: Long, huy: () -> Boolean): Pair<ShortArray, Long> {
        ex.seekTo(tuMs * 1000, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
        val codec = MediaCodec.createDecoderByType(fm.getString(MediaFormat.KEY_MIME)!!).apply { configure(fm, null, null, 0); start() }
        val ra = ShortArray(((daiMs + 4000) * 16).toInt()); var n = 0
        var kenh = fm.getInteger(MediaFormat.KEY_CHANNEL_COUNT); var hz = fm.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        val info = MediaCodec.BufferInfo(); var hetVao = false; var hetRa = false
        var msDau = -1L
        try {
            while (!hetRa && !huy()) {
                if (!hetVao) {
                    val vi = codec.dequeueInputBuffer(5_000)
                    if (vi >= 0) {
                        val sz = ex.readSampleData(codec.getInputBuffer(vi)!!, 0)
                        if (sz < 0) { codec.queueInputBuffer(vi, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM); hetVao = true }
                        else { codec.queueInputBuffer(vi, 0, sz, ex.sampleTime, 0); ex.advance() }
                    }
                }
                val vo = codec.dequeueOutputBuffer(info, 5_000)
                when {
                    vo == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> codec.outputFormat.let { kenh = it.getInteger(MediaFormat.KEY_CHANNEL_COUNT); hz = it.getInteger(MediaFormat.KEY_SAMPLE_RATE) }
                    vo >= 0 -> {
                        val ms = info.presentationTimeUs / 1000
                        if (ms >= tuMs && info.size > 0) {
                            if (msDau < 0) msDau = ms
                            val b = codec.getOutputBuffer(vo)!!.order(java.nio.ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                            val tho = ShortArray(b.remaining()); b.get(tho)
                            val m = HlsLive.ve16k(tho, tho.size, kenh, hz)
                            val chep = minOf(m.size, ra.size - n); System.arraycopy(m, 0, ra, n, chep); n += chep
                        }
                        codec.releaseOutputBuffer(vo, false)
                        if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) hetRa = true
                        if (msDau >= 0 && n >= daiMs * 16) break
                    }
                }
            }
        } finally { try { codec.stop() } catch (_: Throwable) {}; codec.release() }
        if (n == 0) return ShortArray(0) to tuMs
        val cat = if (hetRa) n else NgheTepThuan.choCat(ra, n)
        val bat = if (msDau < 0) tuMs else msDau
        return ra.copyOf(cat) to (bat + cat / 16L)
    }

    private fun nghe(khoa: String, pcm: ShortArray): Pair<String?, Int> = try {
        val ranh = "----NgheTep${System.nanoTime()}"
        val o = ByteArrayOutputStream()
        fun truong(t: String, v: String) { o.write("--$ranh\r\nContent-Disposition: form-data; name=\"$t\"\r\n\r\n$v\r\n".toByteArray()) }
        truong("model", NgheWhisper.MODEL); truong("response_format", "verbose_json"); truong("temperature", "0")
        o.write("--$ranh\r\nContent-Disposition: form-data; name=\"file\"; filename=\"khuc.wav\"\r\nContent-Type: audio/wav\r\n\r\n".toByteArray())
        o.write(NgheWhisper.wav(pcm)); o.write("\r\n--$ranh--\r\n".toByteArray())
        val c = URL(NgheWhisper.URL_GROQ).openConnection() as HttpURLConnection
        c.connectTimeout = 20_000; c.readTimeout = 120_000; c.requestMethod = "POST"; c.doOutput = true
        c.setRequestProperty("Authorization", "Bearer $khoa"); c.setRequestProperty("Content-Type", "multipart/form-data; boundary=$ranh")
        c.outputStream.use { it.write(o.toByteArray()) }
        val ma = c.responseCode
        val s = (if (ma in 200..299) c.inputStream else c.errorStream)?.bufferedReader()?.use { it.readText() } ?: ""
        if (ma !in 200..299) { NhatKy.loi("Dịch file: Whisper ${AiDich.moTaLoi(ma, s)}"); null to ma } else s to ma
    } catch (e: Throwable) { NhatKy.loiMang("Dịch file: Whisper", e); null to 0 }
}
