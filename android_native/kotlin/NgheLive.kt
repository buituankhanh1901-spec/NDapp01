package com.dichsongngu.dich_song_ngu

// 1.7.7 NGHE + DỊCH LIVE (phần chạy trên máy). Phần thuần ở HlsLive.kt.
// Hai luồng:
//  live-tai : đọc danh sách đoạn mỗi ~2 giây → tải đoạn mới → tách tiếng (MediaExtractor + MediaCodec) → 16 kHz
//             → cắt theo chỗ ngừng nói (NgheWhisper.CatDoan) → mỗi đoạn tiếng gắn giờ thật bắt đầu/kết thúc
//  live-dich: Whisper bản LỚN NHẤT (chính xác nhất, không dùng bản "turbo") → phiên dịch viên (ThongDich, AI của người dùng,
//             lỗi thì dự phòng) → KhoCau. Giao diện hỏi câu theo giờ thật đang chiếu.
//
// LỖI DỰ KIẾN:
//  NL1 thiếu khoá Groq → trangThai "khoa", không tải gì
//  NL2 mạng chập chờn: tải đoạn lỗi → thử lại lần đọc danh sách sau; Whisper lỗi 429 → chờ theo HanMuc, trả đoạn về hàng chờ 1 lần
//  NL3 buổi live kết thúc (#EXT-X-ENDLIST) → trangThai "het"
//  NL4 tắt màn live → dung() dừng cả hai luồng, xoá tệp tạm
//  NL5 không ghi khoá, đường dẫn có mã vào hộp đen (chỉ ghi số đoạn, số giây, số ký tự)
import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.speech.tts.TextToSpeech
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.Locale
import java.util.concurrent.LinkedBlockingDeque
import java.util.concurrent.TimeUnit

object NgheLive {
    const val MODEL = "whisper-large-v3"            // chính xác nhất của Groq (bản turbo nhanh hơn nhưng kém hơn)

    @Volatile private var chay = false
    @Volatile var trangThai = "tat"; private set    // tat | nghe | khoa | het | loi
    private var luongTai: Thread? = null
    private var luongDich: Thread? = null
    val kho = HlsLive.KhoCau()
    private val cho = LinkedBlockingDeque<Triple<ShortArray, Long, Long>>()   // tiếng, giờ bắt đầu, giờ kết thúc
    @Volatile var giayDaNghe = 0.0; private set
    private var tts: TextToSpeech? = null

    data class CauHinh(val hls: String, val goc: String, val dich: String, val khoaGroq: String, val ai: AiDich.CauHinh?, val skill: String, val tuDien: String)

    fun batDau(ctx: Context, ch: CauHinh) {
        dung()
        kho.xoa()
        cho.clear(); giayDaNghe = 0.0
        if (ch.khoaGroq.isBlank()) { trangThai = "khoa"; NhatKy.tt("Live: thiếu khoá Groq"); return }   // NL1
        chay = true; trangThai = "nghe"
        val tam = File(ctx.cacheDir, "live").apply { mkdirs(); listFiles()?.forEach { it.delete() } }
        luongTai = Thread({ vongTai(ch, tam) }, "live-tai").apply { start() }
        luongDich = Thread({ vongDich(ch) }, "live-dich").apply { start() }
        NhatKy.tt("Live: bắt đầu nghe, tiếng gốc ${ch.goc}, AI ${ch.ai?.model ?: "không (dự phòng)"}")
    }

    fun dung() {
        if (!chay && trangThai == "tat") return
        chay = false; trangThai = "tat"
        luongTai?.interrupt(); luongDich?.interrupt(); luongTai = null; luongDich = null
        try { tts?.stop() } catch (_: Throwable) {}
        NhatKy.tt("Live: dừng (đã nghe ${"%.0f".format(giayDaNghe)} giây, ${kho.tong} câu)")
    }

    fun moi(): Map<String, Any?> = mapOf("tt" to trangThai, "soCau" to kho.tong, "giay" to giayDaNghe)

    /** Câu tại giờ thật gioMs (null = không có câu). */
    fun cauLuc(gioMs: Long): Map<String, Any>? = kho.tim(gioMs)?.map()
    fun cauMoi(): Map<String, Any>? = kho.cuoi()?.map()

    // ---------- đọc lồng tiếng đơn giản cho live ----------
    fun doc(ctx: Context, cau: String) {
        val t = tts ?: TextToSpeech(ctx.applicationContext) { ok -> if (ok == TextToSpeech.SUCCESS) tts?.language = Locale("vi", "VN") }.also { tts = it }
        try { t.speak(cau, TextToSpeech.QUEUE_FLUSH, null, "live") } catch (_: Throwable) {}
    }
    fun ngungDoc() { try { tts?.stop() } catch (_: Throwable) {} }

    // ---------- live-tai ----------
    private fun taiChu(u: String): String? = taiBytes(u)?.toString(Charsets.UTF_8)
    private fun taiBytes(u: String): ByteArray? {
        val c = URL(u).openConnection() as HttpURLConnection
        return try {
            c.connectTimeout = 10_000; c.readTimeout = 15_000
            c.setRequestProperty("User-Agent", NguonYoutube.UA)
            if (c.responseCode != 200) null else c.inputStream.use { it.readBytes() }
        } catch (_: Exception) { null } finally { c.disconnect() }
    }

    private fun vongTai(ch: CauHinh, tam: File) {
        val cat = NgheWhisper.CatDoan()
        val dongHo = HlsLive.DongHo()
        var dsUrl: String? = null
        var daTai = -1L
        try {
            while (chay) {
                if (dsUrl == null) {
                    val m = taiChu(ch.hls) ?: run { Thread.sleep(2000); null } ?: continue
                    dsUrl = HlsLive.chonDanhSach(m, ch.hls)
                }
                val text = taiChu(dsUrl) ?: run { Thread.sleep(2000); null } ?: continue      // NL2
                val ds = HlsLive.docDanhSach(text, dsUrl)
                if (daTai < 0 && ds.isNotEmpty()) daTai = ds[HlsLive.viTriBatDau(ds)].seq - 1
                for (d in HlsLive.doanMoi(ds, daTai)) {
                    if (!chay) break
                    val b = taiBytes(d.url) ?: break                                            // NL2: đọc lại danh sách lần sau
                    daTai = d.seq
                    val pcm = tachTieng(b, tam) ?: continue
                    dongHo.vaoDoan(d)
                    giayDaNghe += pcm.size.toDouble() / HlsLive.TAN_SO
                    var i = 0
                    while (i < pcm.size) {                                                      // đưa từng khúc 0,1 giây cho bộ cắt
                        val n = minOf(1600, pcm.size - i)
                        val khuc = pcm.copyOfRange(i, i + n)
                        dongHo.them(n)
                        cat.them(khuc, n)?.let { doan ->
                            val kt = dongHo.bayGio()
                            cho.offer(Triple(doan, kt - doan.size * 1000L / HlsLive.TAN_SO, kt))
                        }
                        i += n
                    }
                }
                if (HlsLive.ketThuc(text)) {                                                    // NL3
                    cat.xa()?.let { val kt = dongHo.bayGio(); cho.offer(Triple(it, kt - it.size * 1000L / HlsLive.TAN_SO, kt)) }
                    trangThai = "het"; NhatKy.tt("Live: buổi phát đã kết thúc"); break
                }
                Thread.sleep(2000)
            }
        } catch (_: InterruptedException) {
        } catch (e: Throwable) { NhatKy.loi("Live tải", e); trangThai = "loi" }
        tam.listFiles()?.forEach { it.delete() }
    }

    /** Tách tiếng một đoạn (TS / MP4) → PCM 16 kHz mono. */
    private fun tachTieng(b: ByteArray, tam: File): ShortArray? {
        val f = File(tam, "doan.bin"); f.writeBytes(b)
        val ex = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            ex.setDataSource(f.absolutePath)
            val so = (0 until ex.trackCount).firstOrNull { ex.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true } ?: return null
            ex.selectTrack(so)
            val fm = ex.getTrackFormat(so)
            codec = MediaCodec.createDecoderByType(fm.getString(MediaFormat.KEY_MIME)!!).apply { configure(fm, null, null, 0); start() }
            var kenh = fm.getInteger(MediaFormat.KEY_CHANNEL_COUNT); var hz = fm.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            val ra = NgheWhisper.ShortArrayBuilder()
            val info = MediaCodec.BufferInfo()
            var hetVao = false; var hetRa = false
            while (!hetRa) {
                if (!hetVao) {
                    val vi = codec.dequeueInputBuffer(10_000)
                    if (vi >= 0) {
                        val n = ex.readSampleData(codec.getInputBuffer(vi)!!, 0)
                        if (n < 0) { codec.queueInputBuffer(vi, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM); hetVao = true }
                        else { codec.queueInputBuffer(vi, 0, n, ex.sampleTime, 0); ex.advance() }
                    }
                }
                val vo = codec.dequeueOutputBuffer(info, 10_000)
                when {
                    vo == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> codec.outputFormat.let { kenh = it.getInteger(MediaFormat.KEY_CHANNEL_COUNT); hz = it.getInteger(MediaFormat.KEY_SAMPLE_RATE) }
                    vo >= 0 -> {
                        val buf = codec.getOutputBuffer(vo)!!.order(java.nio.ByteOrder.nativeOrder()).asShortBuffer()
                        val s = ShortArray(buf.remaining()); buf.get(s)
                        val m = HlsLive.ve16k(s, s.size, kenh, hz); ra.them(m, m.size)
                        codec.releaseOutputBuffer(vo, false)
                        if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) hetRa = true
                    }
                }
            }
            return ra.lay()
        } catch (e: Throwable) { NhatKy.loi("Live tách tiếng", e); return null
        } finally { try { codec?.stop(); codec?.release() } catch (_: Throwable) {}; ex.release() }
    }

    // ---------- live-dich ----------
    private fun vongDich(ch: CauHinh) {
        val hanMuc = NgheWhisper.HanMuc(batDau = System.currentTimeMillis())
        var cauTruoc = ""
        val td = ThongDich(PhienDich.dienSkill(ch.skill, ch.goc, ch.dich, "", ""), ch.tuDien, coDauCau = true,
            goiAi = ch.ai?.let { ai -> { nd: String -> AiDich.goiTho(ai, PhienDich.dienSkill(ch.skill, ch.goc, ch.dich, "", ""), nd, arrayOf(""), intArrayOf(0)) } },
            duPhong = { t -> BoDich.dichOnline(t, cauTruoc, ch.goc, ch.dich)?.also { cauTruoc = t } })
        var goiY = ""; var bdGiu = -1L; var daTraLai = false
        try {
            while (chay) {
                if (cho.isEmpty() || !hanMuc.duocGui(System.currentTimeMillis())) {
                    if (td.nenXa() && cho.isEmpty()) td.xuLy("", het = true)?.let { h -> kho.them(HlsLive.Cau(if (bdGiu > 0) bdGiu else System.currentTimeMillis(), System.currentTimeMillis(), h.goc, h.dich)); bdGiu = -1 }
                    Thread.sleep(150); continue
                }
                val ds = ArrayList<Triple<ShortArray, Long, Long>>(); cho.drainTo(ds)               // gộp các đoạn chờ (giữ hạn mức)
                val pcm = ShortArray(ds.sumOf { it.first.size }).also { var o = 0; ds.forEach { d -> System.arraycopy(d.first, 0, it, o, d.first.size); o += d.first.size } }
                val bd = ds.first().second; val kt = ds.last().third
                hanMuc.dung(System.currentTimeMillis())
                val t0 = System.currentTimeMillis()
                val loi = arrayOf(""); val maLoi = intArrayOf(0)
                val van = NgheWhisper.nghe(ch.khoaGroq, ch.goc.takeIf { it != "auto" } ?: "", goiY, pcm, loi, model = MODEL, maLoi = maLoi)
                if (van == null) {                                                                  // NL2
                    if (maLoi[0] == 429) hanMuc.phat(System.currentTimeMillis())
                    if (maLoi[0] == 401) { trangThai = "khoa"; NhatKy.loi("Live: khoá Groq bị từ chối"); return }
                    if (!daTraLai) { daTraLai = true; ds.reversed().forEach { cho.offerFirst(it) } } else daTraLai = false
                    NhatKy.loi("Live Whisper lỗi ${maLoi[0]}: ${loi[0].take(80)}")
                    continue
                }
                daTraLai = false
                NhatKy.tt("Live Whisper ${"%.1f".format(pcm.size / 16000f)}s → ${van.length} ký tự, ${System.currentTimeMillis() - t0}ms")
                if (van.isBlank() || NgheWhisper.laCauBia(van)) continue
                goiY = "$goiY $van".takeLast(300)
                if (bdGiu < 0) bdGiu = bd
                val h = td.xuLy(van) ?: continue
                kho.them(HlsLive.Cau(bdGiu, kt, h.goc, h.dich))
                bdGiu = if (td.giu.conLai.isNotBlank()) kt - 1500 else -1
            }
        } catch (_: InterruptedException) {
        } catch (e: Throwable) { NhatKy.loi("Live dịch", e); trangThai = "loi" }
    }
}
