package com.dichsongngu.dich_song_ngu

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.PlaybackParams
import android.media.audiofx.Visualizer
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.view.KeyEvent
import java.io.File
import java.util.Locale
import java.util.concurrent.Executors

/** Cấu hình giọng đọc: máy đọc ("heThong" | "gemini" | "eleven"), 2 ô giọng (nữ, nam), khoá, ngữ điệu. */
data class CauHinhGiong(
    val may: String = "heThong",
    val giongNu: String = "", val giongNam: String = "",
    val khoaGemini: String = "", val modelGemini: String = "",
    val khoaEleven: String = "", val modelEleven: String = "",
    val nguDieu: Boolean = true, val tuDoiGiong: Boolean = true,
) {
    /** Chọn giọng theo giới tính người nói (nếu bật tự đổi), không rõ thì dùng giọng nữ (ô chính). */
    fun chonGiong(gioiTinh: String?): String =
        if (tuDoiGiong && gioiTinh == "nam" && giongNam.isNotBlank()) giongNam
        else if (tuDoiGiong && gioiTinh == "nu" && giongNu.isNotBlank()) giongNu
        else giongNu.ifBlank { giongNam }
}

/** Đọc to bản dịch. Ba cách xử lý tiếng video gốc:
 *  - "dung":  tạm dừng video khi đọc rồi phát lại (nghe rõ nhất)
 *  - "long":  lồng tiếng – tiếng video nhỏ hẳn, giọng đọc đi luồng âm "báo thức" có âm lượng riêng
 *  - "giam":  chỉ giảm nhẹ tiếng video khi đọc
 *  Giọng đọc không thuộc loại "media/game" nên bộ thu tiếng app khác không thu lại. */
class DocDich(
    private val ctx: Context,
    private val ngonNgu: String,
    @Volatile var tocDo: Float,
    val cheDo: String,
    private val phanTramGoc: Int,
    private val giong: CauHinhGiong,
    private val baoTrangThai: (String) -> Unit,
) {
    data class Muc(val cau: String, val camXuc: NguDieu.CamXuc, val gioiTinh: String?, val den: Long = SystemClock.elapsedRealtime())

    companion object {
        const val GOOGLE_TTS = "com.google.android.tts"
        const val NHANH_HON = 1.25f
        const val CHO_TRA_TIENG_MS = 700L
        const val CHO_PHAT_LAI_MS = 350L
        const val CANH_GAC_MS = 30_000L
        const val AM_BAO_THUC_TOI_THIEU = 0.5f

        /** Giọng dịch luôn đi luồng "báo thức": âm lượng riêng (cột 2 bộ chỉnh), không bị thu lại, không bị hạ theo video. */
        @Suppress("UNUSED_PARAMETER")
        fun thuocTinh(cheDo: String): AudioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()

        fun coGoogleTts(ctx: Context) = try { ctx.packageManager.getPackageInfo(GOOGLE_TTS, 0); true } catch (_: Exception) { false }

        fun taoTts(ctx: Context, xong: (TextToSpeech?, Int) -> Unit): TextToSpeech {
            var t: TextToSpeech? = null
            val nghe = TextToSpeech.OnInitListener { st -> xong(t, st) }
            t = if (coGoogleTts(ctx)) TextToSpeech(ctx.applicationContext, nghe, GOOGLE_TTS) else TextToSpeech(ctx.applicationContext, nghe)
            return t
        }

        fun khoiPhucNeuCan(ctx: Context) {
            val p = ctx.getSharedPreferences("am_luong", 0)
            val nhac = p.getInt("nhac", -1); val bao = p.getInt("bao", -1)
            if (nhac < 0 && bao < 0) return
            val am = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            try {
                if (nhac >= 0) am.setStreamVolume(AudioManager.STREAM_MUSIC, nhac, 0)
                if (bao >= 0) am.setStreamVolume(AudioManager.STREAM_ALARM, bao, 0)
                NhatKy.tt("Khôi phục âm lượng nhạc=$nhac báo thức=$bao")
            } catch (e: Throwable) { NhatKy.loi("Khôi phục âm lượng", e) }
            p.edit().clear().apply()
        }

        /** Đặt giọng hệ thống theo tên (nếu có) + ngữ điệu. Dùng chung cho đọc thật và nghe thử. */
        fun apGiongHeThong(t: TextToSpeech, ngonNgu: String, ten: String, cx: NguDieu.CamXuc, nguDieu: Boolean, tocDo: Float) {
            val v = if (ten.isBlank()) null else try { t.voices?.firstOrNull { it.name == ten } } catch (_: Throwable) { null }
            if (v != null) t.voice = v else t.language = Locale.forLanguageTag(ngonNgu)
            t.setPitch(if (nguDieu) cx.caoDo else 1f)
            t.setSpeechRate(tocDo * (if (nguDieu) cx.toc else 1f))
        }

        /** Phát file âm thanh (giọng mạng) với loại âm thanh đã chọn, tốc độ, âm lượng. */
        fun phatFile(f: File, tt: AudioAttributes, toc: Float, am: Float, khiTao: (MediaPlayer) -> Unit = {}, xong: () -> Unit): MediaPlayer? = try {
            MediaPlayer().apply {
                khiTao(this)
                setAudioAttributes(tt)
                setDataSource(f.absolutePath)
                setVolume(am, am)
                setOnPreparedListener { mp ->
                    try { mp.playbackParams = PlaybackParams().setSpeed(toc.coerceIn(0.5f, 2.5f)) } catch (_: Throwable) {}
                    mp.start()
                }
                setOnCompletionListener { it.release(); xong() }
                setOnErrorListener { mp, w, e -> NhatKy.loi("Phát giọng lỗi $w/$e"); mp.release(); xong(); true }
                prepareAsync()
            }
        } catch (e: Throwable) { NhatKy.loi("Phát giọng", e); xong(); null }

        /** Lấy âm thanh giọng mạng (gọi ở luồng phụ). */
        fun tongHopMang(g: CauHinhGiong, ten: String, cau: String, cx: NguDieu.CamXuc, ngonNgu: String, loi: Array<String>): GiongMang.AmThanh? {
            val c = if (g.nguDieu) cx else NguDieu.CamXuc.BINH_THUONG
            return when (g.may) {
                "gemini" -> GiongMang.gemini(g.modelGemini, g.khoaGemini, ten.ifBlank { "Kore" }, cau, c, ngonNgu, loi)
                "eleven" -> GiongMang.eleven(g.modelEleven, g.khoaEleven, ten, cau, c, ngonNgu, loi)
                else -> null
            }
        }
    }

    private val chinh = Handler(Looper.getMainLooper())
    private val am = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val hang = HangDoc<Muc>()
    private val tt = thuocTinh(cheDo)
    private val mang = Executors.newSingleThreadExecutor()
    private var so = 0
    private var dangGiu = false
    private var daDungVideo = false
    private var daBaoLoiMang = false
    private var mp: MediaPlayer? = null
    private val luot = LuotDoc()                 // 1.6.1: tắt loa → huỷ câu đang tạo giọng của lượt cũ
    private val luotHeThong = HashMap<String, Int>()
    private var vis: Visualizer? = null        // đo mức âm giọng dịch cho bộ chỉnh
    @Volatile private var mucGanNhat = 0f
    private val yeuCau: AudioFocusRequest? = if (cheDo != "long")
        AudioFocusRequest.Builder(if (cheDo == "dung") AudioManager.AUDIOFOCUS_GAIN_TRANSIENT else AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(tt).build() else null

    @Volatile var sanSang = false; private set
    @Volatile var dangNoi = false; private set
    @Volatile var bat = true; private set
    @Volatile var amLuong = 1f
    private val tts: TextToSpeech

    init {
        luuVaChuanBiAmLuong()
        tts = taoTts(ctx) { t, st -> chinh.post { khoiDong(t, st) } }
        NhatKy.tt("Giọng đọc: máy đọc=${giong.may} ngữ điệu=${giong.nguDieu} tự đổi nam/nữ=${giong.tuDoiGiong}")
    }

    /** Lưu âm lượng hiện tại (trả lại khi dừng), giọng dịch tối thiểu 50%, chế độ lồng tiếng thì hạ tiếng gốc. */
    private fun luuVaChuanBiAmLuong() {
        try {
            val nhac = am.getStreamVolume(AudioManager.STREAM_MUSIC); val bao = am.getStreamVolume(AudioManager.STREAM_ALARM)
            ctx.getSharedPreferences("am_luong", 0).edit().putInt("nhac", nhac).putInt("bao", bao).apply()
            val maxBao = am.getStreamMaxVolume(AudioManager.STREAM_ALARM); val maxNhac = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
            // Mức người dùng đã kéo trên bộ chỉnh lần trước (nếu có)
            val tron = ctx.getSharedPreferences("tron", 0)
            val docDaLuu = tron.getFloat("doc", -1f); val gocDaLuu = tron.getFloat("goc_long", -1f)
            if (docDaLuu >= 0) am.setStreamVolume(AudioManager.STREAM_ALARM, TronAm.nac(docDaLuu, maxBao), 0)
            else if (bao < maxBao * AM_BAO_THUC_TOI_THIEU) am.setStreamVolume(AudioManager.STREAM_ALARM, (maxBao * AM_BAO_THUC_TOI_THIEU).toInt(), 0)
            if (cheDo == "long") {
                val moiNhac = if (gocDaLuu >= 0) TronAm.nac(gocDaLuu, maxNhac)
                              else (nhac * phanTramGoc / 100f).toInt().coerceAtLeast(if (phanTramGoc > 0 && nhac > 0) 1 else 0)
                am.setStreamVolume(AudioManager.STREAM_MUSIC, moiNhac, 0)
                NhatKy.tt("Lồng tiếng: nhạc $nhac→$moiNhac${if (gocDaLuu >= 0) " (mức đã nhớ)" else ""}")
            }
            NhatKy.tt("Âm lượng lúc bắt đầu: nhạc $nhac, giọng dịch $bao/$maxBao")
        } catch (e: Throwable) {
            NhatKy.loi("Không chỉnh được âm lượng", e)
            baoTrangThai("Máy không cho chỉnh âm lượng. Hãy tự vặn bằng phím âm lượng.")
        }
    }

    /** Mức âm giọng dịch đang phát (0..1) cho vạch đo. */
    fun mucDoc(): Float {
        val v = vis ?: return 0f
        return try {
            val m = Visualizer.MeasurementPeakRms(); v.getMeasurementPeakRms(m)
            TronAm.mucTuMilliBel(m.mRms).also { mucGanNhat = it }
        } catch (_: Throwable) { 0f }
    }

    private fun ganDoMuc(p: MediaPlayer) {
        try { vis?.release() } catch (_: Throwable) {}
        vis = try {
            Visualizer(p.audioSessionId).apply { measurementMode = Visualizer.MEASUREMENT_MODE_PEAK_RMS; enabled = true }
        } catch (e: Throwable) { NhatKy.loi("Không đo được mức giọng dịch", e); null }
    }

    private fun boDoMuc() { try { vis?.release() } catch (_: Throwable) {}; vis = null }

    private fun khoiDong(t: TextToSpeech?, st: Int) {
        if (t == null || st != TextToSpeech.SUCCESS) { NhatKy.loi("Giọng máy không khởi động được: $st"); if (giong.may == "heThong") baoTrangThai("Máy chưa có giọng đọc"); return }
        val r = t.setLanguage(Locale.forLanguageTag(ngonNgu))
        NhatKy.tt("Giọng máy: ${t.defaultEngine} ngôn ngữ=$ngonNgu kết quả=$r chế độ=$cheDo")
        if ((r == TextToSpeech.LANG_MISSING_DATA || r == TextToSpeech.LANG_NOT_SUPPORTED) && giong.may == "heThong") {
            baoTrangThai("Máy chưa có giọng đọc ${Locale.forLanguageTag(ngonNgu).displayLanguage}. Vào app → Thư viện giọng đọc.")
            return
        }
        t.setAudioAttributes(tt)
        t.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(id: String?) {}
            override fun onDone(id: String?) {
                chinh.post { if (id != null && id.startsWith("s")) phatFileHeThong(id) else docTiep() }
            }
            @Deprecated("Deprecated in Java")
            override fun onError(id: String?) {
                NhatKy.loi("Lỗi đọc $id")
                chinh.post {
                    if (id != null && id.startsWith("s")) {
                        val ve = luotHeThong.remove(id); val m = choHeThong.remove(id); fileHeThong.remove(id)
                        if (ve != null && !luot.conHieuLuc(ve)) return@post                       // câu của lượt cũ: bỏ
                        if (m != null) noiTrucTiep(m) else docTiep()
                    } else docTiep()
                }
            }
        })
        sanSang = true
    }

    /** Gọi trên luồng chính khi có câu dịch mới. */
    fun doc(cau: String, camXuc: NguDieu.CamXuc = NguDieu.CamXuc.BINH_THUONG, gioiTinh: String? = null) {
        if (!bat || cau.isBlank()) return
        if (!sanSang && giong.may == "heThong") return
        hang.them(Muc(cau, camXuc, gioiTinh))?.let { noi(it, nhanh = false) }
    }

    private fun noi(m: Muc, nhanh: Boolean) {
        giuTieng()
        dangNoi = true
        NhatKy.tt("Đọc: câu chờ ${SystemClock.elapsedRealtime() - m.den}ms, ${m.cau.length} chữ${if (nhanh) ", đọc nhanh để đuổi kịp" else ""}")
        val ten = giong.chonGiong(m.gioiTinh)
        val toc = tocDo * (if (nhanh) NHANH_HON else 1f)
        val ve = luot.hienTai
        if (giong.may == "heThong") { noiHeThong(m, ten, toc, ve); hen(ve); return }
        val lan = ++so
        mang.execute {
            val loi = arrayOf("")
            val t0 = SystemClock.elapsedRealtime()
            val a = tongHopMang(giong, ten, m.cau, m.camXuc, ngonNgu, loi)
            chinh.post {
                if (!luot.conHieuLuc(ve)) { NhatKy.tt("Bỏ câu đã tạo giọng của lượt cũ (đã tắt loa)"); return@post }
                if (lan != so || !bat) return@post
                NhatKy.tt("Giọng mạng tạo xong sau ${SystemClock.elapsedRealtime() - t0}ms")
                if (a == null) {
                    if (!daBaoLoiMang) { daBaoLoiMang = true; baoTrangThai("Giọng mạng lỗi: ${loi[0]}. Tạm dùng giọng máy.") }
                    if (sanSang) noiHeThong(m, "", toc, ve) else docTiep()
                    return@post
                }
                val f = File(ctx.cacheDir, "doc_${lan % 4}.${a.duoi}").apply { writeBytes(a.du) }
                phatMot(f, toc, amLuong * m.camXuc.amLuong, ve)
            }
        }
    }

    // Giọng của máy: tạo file trước rồi phát (để đo được mức âm cho bộ chỉnh). Tạo file lỗi thì đọc thẳng.
    private val choHeThong = HashMap<String, Muc>()
    private val fileHeThong = HashMap<String, File>()
    private var amHeThong = 1f

    private fun noiHeThong(m: Muc, ten: String, toc: Float, ve: Int) {
        apGiongHeThong(tts, ngonNgu, ten, m.camXuc, giong.nguDieu, toc)
        amHeThong = amLuong * (if (giong.nguDieu) m.camXuc.amLuong else 1f)
        val id = "s${++so}"
        val f = File(ctx.cacheDir, "he_${so % 4}.wav")
        choHeThong[id] = m; fileHeThong[id] = f; luotHeThong[id] = ve
        if (tts.synthesizeToFile(m.cau, Bundle(), f, id) != TextToSpeech.SUCCESS) { choHeThong.remove(id); fileHeThong.remove(id); noiTrucTiep(m) }
    }

    private fun phatFileHeThong(id: String) {
        choHeThong.remove(id); val ve = luotHeThong.remove(id)
        val f = fileHeThong.remove(id)
        if (ve == null || !luot.conHieuLuc(ve)) { NhatKy.tt("Bỏ câu giọng máy của lượt cũ (đã tắt loa)"); return }   // không gọi docTiep: lượt mới đang đọc
        if (f == null) return docTiep()
        if (!bat) return
        phatMot(f, 1f, amHeThong, ve)
    }

    /** Chỉ một trình phát tại một thời điểm: câu mới phát thì dừng hẳn trình phát cũ (nếu còn). */
    private fun phatMot(f: File, toc: Float, am: Float, ve: Int) {
        if (!luot.conHieuLuc(ve)) return                                    // lượt cũ: không được đụng trình phát của lượt mới
        mp?.let { cu -> NhatKy.tt("Dừng trình phát cũ còn đang chạy để không đọc chồng"); try { cu.stop() } catch (_: Throwable) {}; try { cu.release() } catch (_: Throwable) {} }
        var cuaNo: MediaPlayer? = null
        cuaNo = phatFile(f, tt, toc, am, ::ganDoMuc) {
            chinh.post { if (luot.conHieuLuc(ve) && (mp == null || mp === cuaNo)) { mp = null; boDoMuc(); docTiep() } }
        }
        mp = cuaNo
    }

    /** Canh gác: máy đọc của máy im luôn (không báo xong, không báo lỗi) thì sau một lúc tự đọc câu kế, không kẹt. */
    private fun hen(ve: Int) {
        val lanNay = so
        chinh.postDelayed({
            if (luot.conHieuLuc(ve) && dangNoi && so == lanNay && mp == null && !tts.isSpeaking) {
                NhatKy.loi("Máy đọc im lặng quá ${CANH_GAC_MS / 1000}s không báo xong, đọc câu kế")
                choHeThong.clear(); fileHeThong.clear(); luotHeThong.clear()
                docTiep()
            }
        }, CANH_GAC_MS)
    }

    private fun noiTrucTiep(m: Muc) {
        val ts = Bundle().apply { putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, amHeThong) }
        tts.speak(m.cau, TextToSpeech.QUEUE_FLUSH, ts, "c${++so}")
    }

    private fun docTiep() {
        val tiep = hang.xong()
        if (tiep != null) { noi(tiep, nhanh = true); return }
        dangNoi = false
        chinh.postDelayed({ if (!dangNoi) traTieng() }, CHO_TRA_TIENG_MS)
    }

    private fun giuTieng() {
        if (dangGiu || yeuCau == null) return
        val videoDangPhat = am.isMusicActive
        dangGiu = am.requestAudioFocus(yeuCau) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        if (dangGiu && cheDo == "dung") daDungVideo = videoDangPhat || daDungVideo
    }

    private fun traTieng() {
        if (!dangGiu || yeuCau == null) return
        am.abandonAudioFocusRequest(yeuCau); dangGiu = false
        if (cheDo == "dung" && daDungVideo) {
            daDungVideo = false
            chinh.postDelayed({ if (!dangNoi && !am.isMusicActive) bamPhat() }, CHO_PHAT_LAI_MS)
        }
    }

    private fun bamPhat() {
        val t = SystemClock.uptimeMillis()
        am.dispatchMediaKeyEvent(KeyEvent(t, t, KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_MEDIA_PLAY, 0))
        am.dispatchMediaKeyEvent(KeyEvent(t, t, KeyEvent.ACTION_UP, KeyEvent.KEYCODE_MEDIA_PLAY, 0))
        NhatKy.tt("Bấm phát lại video")
    }

    fun datBat(b: Boolean) {
        bat = b
        if (!b) { luot.huy(); choHeThong.clear(); fileHeThong.clear(); luotHeThong.clear(); tts.stop(); try { mp?.stop(); mp?.release() } catch (_: Throwable) {}; mp = null; boDoMuc(); hang.xoa(); dangNoi = false; traTieng() }
    }

    fun tat() {
        NhatKy.tt("Tắt giọng đọc, bỏ qua ${hang.daBo} câu để theo kịp video")
        try { tts.stop(); tts.shutdown() } catch (_: Throwable) {}
        try { mp?.release() } catch (_: Throwable) {}
        boDoMuc()
        mang.shutdownNow()
        traTieng()
        khoiPhucNeuCan(ctx)      // trả lại âm lượng nhạc / giọng như lúc bắt đầu
    }
}
