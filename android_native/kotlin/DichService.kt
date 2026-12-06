package com.dichsongngu.dich_song_ngu

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioPlaybackCaptureConfiguration
import android.media.AudioRecord
import android.media.MediaRecorder
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import com.google.mlkit.nl.translate.Translator
import org.json.JSONObject
import org.vosk.LibVosk
import org.vosk.LogLevel
import org.vosk.Model
import org.vosk.Recognizer
import kotlin.math.sqrt

/** Dịch vụ chạy nền: thu tiếng → Vosk nhận giọng → ML Kit dịch → khung nổi. */
class DichService : Service() {
    companion object {
        // Cấu hình lõi
        const val TAN_SO = 16000
        const val TU_TOI_DA = 30          // câu dài quá số từ này thì tự ngắt (ưu tiên đủ câu hơn nhanh)
        const val IM_KET_CAU = 0.8f       // im lặng bao nhiêu giây thì coi là hết câu
        const val CAU_TOI_DA_GIAY = 15f   // một câu không dài quá bấy nhiêu giây
        const val KY_TU_TOI_DA = 40       // với tiếng Trung/Nhật/Hàn
        const val GIAY_BAO_IM = 8         // im lặng quá lâu thì báo
        private const val KENH = "dich_song_ngu"
        private const val ID = 7

        @Volatile var dangChay = false
        @Volatile var ban: DichService? = null
        var coChu = 18f

        fun bat(ctx: Context, nguon: String, goc: String, vosk: String, dich: String, cachDich: String, co: Float,
                docTo: Boolean, tocDo: Float, cheDoTieng: String, phanTramGoc: Int, amLuongDoc: Float,
                ai: AiDich.CauHinh?, giong: CauHinhGiong, phienDich: Map<String, String>, ma: Int, du: Intent?) {
            val i = Intent(ctx, DichService::class.java).apply {
                putExtra("nguon", nguon); putExtra("goc", goc); putExtra("vosk", vosk); putExtra("dich", dich); putExtra("cachDich", cachDich)
                putExtra("docTo", docTo); putExtra("tocDo", tocDo); putExtra("cheDoTieng", cheDoTieng)
                putExtra("phanTramGoc", phanTramGoc); putExtra("amLuongDoc", amLuongDoc)
                putExtra("gMay", giong.may); putExtra("gNu", giong.giongNu); putExtra("gNam", giong.giongNam)
                putExtra("gKhoaGemini", giong.khoaGemini); putExtra("gModelGemini", giong.modelGemini)
                putExtra("gKhoaEleven", giong.khoaEleven); putExtra("gModelEleven", giong.modelEleven)
                putExtra("gNguDieu", giong.nguDieu); putExtra("gTuDoi", giong.tuDoiGiong)
                phienDich.forEach { (k, v) -> putExtra("pd_$k", v) }      // nghe, khoaGroq, skill, theLoai, xungHo, tuDien
                if (ai != null) { putExtra("aiLoai", ai.loai); putExtra("aiUrl", ai.url); putExtra("aiKhoa", ai.khoa); putExtra("aiModel", ai.model) }
                putExtra("co", co); putExtra("ma", ma); if (du != null) putExtra("du", du)
            }
            if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
        }

        fun tat(ctx: Context) { ctx.stopService(Intent(ctx, DichService::class.java)) }
    }

    private val chinh = Handler(Looper.getMainLooper())
    private var khung: KhungNoi? = null
    private var chieu: MediaProjection? = null
    private var luong: Thread? = null
    private var boDich: Translator? = null
    @Volatile private var dichSanSang = false
    @Volatile private var thu: AudioRecord? = null
    private var luot = 0
    private var goc = "en"; private var dich = "vi"; private var online = true
    private var ai: AiDich.CauHinh? = null
    private val lichSuGoc = ArrayDeque<String>()     // vài câu trước, làm ngữ cảnh cho AI
    private var demAi = 0; private var daBaoLoiAi = false
    private var cheDoTieng = "dung"; private var phanTramGoc = 15; private var amLuongDoc = 1f
    private var giong = CauHinhGiong()
    private val giongNoi = NguDieu.GiongNguoiNoi()   // ước lượng người nói nam/nữ cho câu đang nghe
    @Volatile private var gioiTinhCau: String? = null
    @Volatile private var mucGoc = 0f                 // mức âm tiếng gốc đang thu (cho bộ chỉnh)
    private val amMay by lazy { getSystemService(Context.AUDIO_SERVICE) as android.media.AudioManager }
    private var cauTruoc = ""                       // câu trước, gửi kèm làm ngữ cảnh
    private var gom = GomCau()
    private val hangDich = java.util.concurrent.Executors.newSingleThreadExecutor()
    private var demOnline = 0; private var demOffline = 0
    private var doc: DocDich? = null                // đọc to bản dịch
    private var nguonTieng = "app"
    // Phiên dịch viên (skill) + nghe bằng Whisper
    private var ngheBang = "vosk"; private var khoaGroq = ""
    private var thongDich: ThongDich? = null
    private var heSkill = ""
    private val doanCho = java.util.concurrent.LinkedBlockingDeque<Pair<ShortArray, Long>>()   // (tiếng, lúc cắt ms)
    private var catDoan: NgheWhisper.CatDoan? = null
    private var soThuatNgu: SoThuatNgu? = null
    private var phuDe: LuuPhuDe? = null; private var tepPhuDe: java.io.File? = null
    private var t0 = 0L; private var bdGiu = -1L; private var demLuuSo = 0
    private val vanCho = java.util.concurrent.LinkedBlockingQueue<String>()
    private var luongXuLy: Thread? = null
    @Volatile private var ktVosk = 0L

    override fun onBind(i: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null || dangChay) return START_NOT_STICKY
        val nguon = intent.getStringExtra("nguon") ?: "mic"
        goc = intent.getStringExtra("goc") ?: "en"
        val vosk = intent.getStringExtra("vosk") ?: ""
        dich = intent.getStringExtra("dich") ?: "vi"
        val cach = intent.getStringExtra("cachDich") ?: "online"
        online = cach != "offline"
        ai = if (cach == "ai") AiDich.CauHinh(intent.getStringExtra("aiLoai") ?: "openai", intent.getStringExtra("aiUrl") ?: "",
            intent.getStringExtra("aiKhoa") ?: "", intent.getStringExtra("aiModel") ?: "") else null
        cheDoTieng = intent.getStringExtra("cheDoTieng") ?: "dung"
        phanTramGoc = intent.getIntExtra("phanTramGoc", 15)
        amLuongDoc = intent.getFloatExtra("amLuongDoc", 1f)
        giong = CauHinhGiong(intent.getStringExtra("gMay") ?: "heThong", intent.getStringExtra("gNu") ?: "", intent.getStringExtra("gNam") ?: "",
            intent.getStringExtra("gKhoaGemini") ?: "", intent.getStringExtra("gModelGemini") ?: "",
            intent.getStringExtra("gKhoaEleven") ?: "", intent.getStringExtra("gModelEleven") ?: "",
            intent.getBooleanExtra("gNguDieu", true), intent.getBooleanExtra("gTuDoi", true))
        gom = GomCau(kyTu = goc == "zh" || goc == "ja" || goc == "ko")
        ngheBang = intent.getStringExtra("pd_nghe") ?: "vosk"
        khoaGroq = intent.getStringExtra("pd_khoaGroq") ?: ""
        heSkill = PhienDich.dienSkill(intent.getStringExtra("pd_skill") ?: "", goc, dich, intent.getStringExtra("pd_theLoai") ?: "", intent.getStringExtra("pd_xungHo") ?: "")
        t0 = System.currentTimeMillis(); bdGiu = -1
        soThuatNgu = if (ai != null) SoThuatNgu.doc(this, goc, dich) else null
        thongDich = if (ai != null || ngheBang == "whisper") ThongDich(heSkill, intent.getStringExtra("pd_tuDien") ?: "", coDauCau = ngheBang == "whisper",
            goiAi = if (ai != null) { nd -> goiAiCoSua(nd) } else null, duPhong = { t -> dichDuPhong(t) }, so = soThuatNgu) else null
        if (intent.getStringExtra("pd_luuSrt") != "0") try {
            tepPhuDe = java.io.File(cacheDir, "phude_dang_ghi.srt"); phuDe = LuuPhuDe(tepPhuDe!!)
        } catch (e: Throwable) { NhatKy.loi("Mở file phụ đề", e) }
        nguonTieng = nguon
        coChu = intent.getFloatExtra("co", 18f)
        NhatKy.tt("Service bật nguon=$nguon goc=$goc nghe=$ngheBang dich=$dich cách=$cach ai=${ai?.model} tiếng=$cheDoTieng skill=${heSkill.length} chữ sổ thuật ngữ=${soThuatNgu?.size ?: 0} mục lưu srt=${phuDe != null}")
        try {
            batTruoc(nguon)
            if (nguon == "app" && Build.VERSION.SDK_INT >= 29) {
                @Suppress("DEPRECATION")
                val du: Intent? = if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra("du", Intent::class.java) else intent.getParcelableExtra("du")
                val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
                chieu = (mpm.getMediaProjection(intent.getIntExtra("ma", 0), du!!) ?: throw Exception("Không lấy được quyền thu tiếng")).also {
                    it.registerCallback(object : MediaProjection.Callback() {
                        override fun onStop() { NhatKy.tt("Hệ thống dừng chia sẻ"); chinh.post { stopSelf() } }
                    }, chinh)
                }
            }
            dangChay = true; ban = this
            val docTo = intent.getBooleanExtra("docTo", false)
            khung = KhungNoi(this, khiDong = { stopSelf() }, khiBamLoa = { b -> doc?.datBat(b); NhatKy.tt("Bấm loa: $b") },
                khiTron = { g, d -> datTron(g, d) }, khiMoTron = { mo -> if (mo) capNhatTronLienTuc() })
                .apply { datCo(coChu); trangThai("Đang chuẩn bị…"); hien(); hienLoa(docTo, docTo) }
            if (docTo && goc != dich) {
                doc = taoDoc(intent.getFloatExtra("tocDo", 1.1f))
            }
            if (goc != dich) {
                boDich = MoHinh.taoBoDich(goc, dich).also { bd ->
                    bd.downloadModelIfNeeded().addOnSuccessListener { dichSanSang = true; NhatKy.tt("Bộ dịch sẵn sàng") }
                        .addOnFailureListener { e -> NhatKy.loi("Bộ dịch", e); khung?.trangThai("Bộ dịch lỗi: ${e.message}") }
                }
            }
            luong = Thread({ chay(nguon, goc, vosk) }, "nghe").apply { start() }
            if (thongDich != null) luongXuLy = Thread({ vongXuLy() }, "xu-ly").apply { start() }
        } catch (e: Throwable) {
            NhatKy.loi("Bật service", e)
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun batTruoc(nguon: String) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(NotificationChannel(KENH, "Đang dịch", NotificationManager.IMPORTANCE_LOW))
        val mo = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, KENH) else @Suppress("DEPRECATION") Notification.Builder(this)
        val tb = b.setContentTitle("Nghe Dịch 01 đang chạy").setContentText("Chạm để mở, bấm Dừng để tắt")
            .setSmallIcon(android.R.drawable.ic_btn_speak_now).setContentIntent(mo).setOngoing(true).build()
        if (Build.VERSION.SDK_INT >= 29) {
            val loai = if (nguon == "app") ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION else ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            startForeground(ID, tb, loai)
        } else startForeground(ID, tb)
    }

    @SuppressLint("MissingPermission")
    private fun taoBoThu(nguon: String): AudioRecord {
        val dd = AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT).setSampleRate(TAN_SO).setChannelMask(AudioFormat.CHANNEL_IN_MONO).build()
        val dem = (AudioRecord.getMinBufferSize(TAN_SO, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)).coerceAtLeast(TAN_SO) * 2
        val c = chieu
        if (nguon == "app" && c != null && Build.VERSION.SDK_INT >= 29) {
            val cfg = AudioPlaybackCaptureConfiguration.Builder(c)
                .addMatchingUsage(AudioAttributes.USAGE_MEDIA)
                .addMatchingUsage(AudioAttributes.USAGE_GAME)
                .addMatchingUsage(AudioAttributes.USAGE_UNKNOWN).build()
            return AudioRecord.Builder().setAudioFormat(dd).setBufferSizeInBytes(dem).setAudioPlaybackCaptureConfig(cfg).build()
        }
        return AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, TAN_SO, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, dem)
    }

    private fun lenGiaoDien(f: (KhungNoi) -> Unit) = chinh.post { khung?.let(f) }

    private fun chay(nguon: String, goc: String, vosk: String) {
        var model: Model? = null; var rec: Recognizer? = null
        try {
            LibVosk.setLogLevel(LogLevel.WARNINGS)
            val dungWhisper = ngheBang == "whisper"
            if (!dungWhisper) {
                lenGiaoDien { it.trangThai("Đang nạp bộ nhận giọng…") }
                model = Model(MoHinh.thuMucVosk(this, vosk).absolutePath)
                rec = Recognizer(model, TAN_SO.toFloat())
                try { rec.setEndpointerDelays(5f, IM_KET_CAU, CAU_TOI_DA_GIAY) } catch (e: Throwable) { NhatKy.loi("Không chỉnh được độ nhạy ngắt câu", e) }
            }
            val cat = NgheWhisper.CatDoan(); catDoan = cat
            val t = taoBoThu(nguon); thu = t
            if (t.state != AudioRecord.STATE_INITIALIZED) throw Exception("Không mở được bộ thu tiếng")
            t.startRecording()
            NhatKy.tt("Bắt đầu thu, nguồn=$nguon")
            lenGiaoDien { it.trangThai("Đang nghe…") }
            val buf = ShortArray(TAN_SO / 10)
            var imLang = 0.0; var daBaoIm = false; var cuPartial = ""
            val dangKyTu = goc == "zh" || goc == "ja" || goc == "ko"
            while (dangChay) {
                val n = t.read(buf, 0, buf.size)
                if (n <= 0) { if (n < 0) NhatKy.loi("read=$n"); continue }
                // phát hiện im lặng kéo dài (app chặn thu tiếng → toàn số 0)
                var s = 0.0; for (i in 0 until n) s += buf[i] * buf[i].toDouble()
                if (sqrt(s / n) < 30) imLang += n.toDouble() / TAN_SO else { imLang = 0.0; if (daBaoIm) { daBaoIm = false; lenGiaoDien { it.trangThai("") } } }
                if (imLang > GIAY_BAO_IM && !daBaoIm) {
                    daBaoIm = true; NhatKy.tt("Im lặng ${GIAY_BAO_IM}s")
                    lenGiaoDien { it.trangThai(if (nguon == "app") "Không nghe thấy tiếng. Nếu video đang phát, app đó chặn thu tiếng → chọn nguồn Micro." else "Không nghe thấy tiếng từ micro.") }
                }
                gom.nhip(System.currentTimeMillis())?.let { dichCau(it) }
                if (nguonTieng == "mic" && doc?.dangNoi == true) continue
                if (giong.tuDoiGiong && doc != null) giongNoi.them(NguDieu.caoDo(buf, n, TAN_SO))
                mucGoc = TronAm.mucTuMau(buf, n)
                if (dungWhisper) { cat.them(buf, n)?.let { doanCho.offer(it to (System.currentTimeMillis() - t0)) }; continue }
                val r = rec!!
                if (thongDich != null) {                       // Vosk + AI: AI tự quyết câu đã trọn chưa
                    if (r.acceptWaveForm(buf, n)) {
                        val t = lamSach(JSONObject(r.result).optString("text"), goc)
                        giongNoi.ketQua()?.let { gioiTinhCau = it }; giongNoi.xoa()
                        if (t.isNotBlank()) { vanCho.offer(t); ktVosk = System.currentTimeMillis() - t0 }
                    } else {
                        val p = lamSach(JSONObject(r.partialResult).optString("partial"), goc)
                        if (p.isNotBlank()) { val hien = noi(thongDich?.giu?.conLai ?: "", p); lenGiaoDien { it.goc(hien) } }
                    }
                    continue
                }
                if (r.acceptWaveForm(buf, n)) {
                    xongCau(JSONObject(r.result).optString("text"), goc); cuPartial = ""
                } else {
                    val p = JSONObject(r.partialResult).optString("partial")
                    if (p != cuPartial) {
                        cuPartial = p
                        val dai = if (dangKyTu) p.replace(" ", "").length > KY_TU_TOI_DA else p.split(' ').size > TU_TOI_DA
                        if (dai) { xongCau(JSONObject(r.finalResult).optString("text"), goc); cuPartial = "" }
                        else if (p.isNotBlank()) { val hien = noi(gom.dangCho(), lamSach(p, goc)); lenGiaoDien { it.goc(hien) } }
                    }
                }
            }
        } catch (e: Throwable) {
            NhatKy.loi("Luồng nghe", e)
            lenGiaoDien { it.trangThai("Lỗi: ${e.message}. Mở app → Hộp đen để copy gửi.") }
        } finally {
            try { thu?.stop() } catch (_: Throwable) {}
            thu?.release(); thu = null
            rec?.close(); model?.close()
            NhatKy.tt("Luồng nghe kết thúc")
        }
    }

    // ---------- Phiên dịch viên: chép (Whisper) → dịch theo skill → hiện + đọc ----------
    private fun vongXuLy() {
        var lanGuiCuoi = 0L; var loiLienTiep = 0; var goiY = ""
        val hanMuc = NgheWhisper.HanMuc(batDau = System.currentTimeMillis())
        val td = thongDich ?: return
        while (dangChay) {
            try {
                if (ngheBang == "whisper" && doanCho.isNotEmpty() && hanMuc.duocGui(System.currentTimeMillis())) {
                    val ds0 = ArrayList<Pair<ShortArray, Long>>(); doanCho.drainTo(ds0)   // gộp các đoạn đang chờ (giữ trong hạn mức miễn phí)
                    val ds = ds0.map { it.first }
                    val pcm = ShortArray(ds.sumOf { it.size }).also { var o = 0; ds.forEach { d -> System.arraycopy(d, 0, it, o, d.size); o += d.size } }
                    val kt = ds0.last().second; val bd = kt - pcm.size * 1000L / TAN_SO
                    val gt = if (giong.tuDoiGiong && doc != null) gioiTinhTu(pcm) else null
                    lanGuiCuoi = System.currentTimeMillis(); hanMuc.dung(lanGuiCuoi)
                    val loi = arrayOf(""); val maLoi = intArrayOf(0)
                    val van = NgheWhisper.nghe(khoaGroq, goc, goiY, pcm, loi, maLoi = maLoi)
                    if (van == null) {
                        if (!dangChay) break
                        if (maLoi[0] == 429) hanMuc.phat(System.currentTimeMillis())
                        // lỗi mạng / quá hạn mức: trả đoạn tiếng về hàng chờ để gửi lại (1 lần), không mất câu
                        if (loiLienTiep == 0 && (maLoi[0] == 429 || maLoi[0] == 0 || maLoi[0] >= 500)) doanCho.offerFirst(pcm to kt)
                        loiLienTiep++
                        if (loiLienTiep == 1 || loiLienTiep % 5 == 0) lenGiaoDien { it.trangThai("Nghe (Whisper) lỗi: ${loi[0]}") }
                        continue
                    }
                    if (loiLienTiep > 0) { loiLienTiep = 0; lenGiaoDien { it.trangThai("") } }
                    NhatKy.tt("Whisper ${"%.1f".format(pcm.size / TAN_SO.toFloat())}s → ${van.length} ký tự, ${System.currentTimeMillis() - lanGuiCuoi}ms nền=${catDoan?.mucNen?.toInt()}")
                    if (van.isBlank() || NgheWhisper.laCauBia(van)) continue
                    goiY = "$goiY $van".takeLast(300)
                    val dangNghe = noi(td.giu.conLai, van); lenGiaoDien { it.goc(dangNghe) }
                    if (bdGiu < 0) bdGiu = bd
                    hienKetQua(td.xuLy(van), gt, kt)
                    continue
                }
                val v = vanCho.poll(if (ngheBang == "whisper") 100 else 250, java.util.concurrent.TimeUnit.MILLISECONDS)
                if (v != null) { val kt = ktVosk; if (bdGiu < 0) bdGiu = maxOf(0, kt - 4000); hienKetQua(td.xuLy(v), gioiTinhCau, kt); continue }
                if (td.nenXa() && doanCho.isEmpty()) {                            // câu dở chờ quá lâu → dịch hết
                    NhatKy.tt("Câu dở chờ lâu → dịch hết")
                    hienKetQua(td.xuLy("", het = true), gioiTinhCau, System.currentTimeMillis() - t0)
                }
            } catch (_: InterruptedException) { break
            } catch (e: Throwable) { NhatKy.loi("Xử lý", e) }
        }
        NhatKy.tt("Phiên dịch: AI=${td.demAi} dự phòng=${td.demDuPhong}" + (catDoan?.let { ", cắt ở chỗ nhỏ tiếng nhất ${it.soLanCatCung} lần" } ?: ""))
    }

    private fun hienKetQua(h: ThongDich.Hien?, gt: String?, kt: Long) {
        if (h == null || !dangChay) return
        if (h.boDich == "ai") demAi++ else demOnline++
        phuDe?.them(if (bdGiu >= 0) bdGiu else kt - 4000, kt, h.goc, h.dich)
        bdGiu = if (thongDich?.giu?.conLai?.isNotBlank() == true) kt - 1500 else -1
        if (h.boDich == "ai" && soThuatNgu != null && ++demLuuSo % 10 == 0) luuSo()
        chinh.post { khung?.goc(h.goc); khung?.dich(h.dich); doc?.doc(h.dich, h.camXuc, gt) }
    }

    private fun gioiTinhTu(pcm: ShortArray): String? {
        val g = NguDieu.GiongNguoiNoi(); val k = TAN_SO / 10
        var i = 0; while (i + k <= pcm.size) { g.them(NguDieu.caoDo(pcm.copyOfRange(i, i + k), k, TAN_SO)); i += k }
        return g.ketQua()
    }

    /** Gọi AI theo skill; mô hình bị ngừng thì tự đổi. */
    private fun goiAiCoSua(nd: String): String? {
        val ch = ai ?: return null
        val loi = arrayOf(""); val maLoi = intArrayOf(0)
        var r = AiDich.goiTho(ch, heSkill, nd, loi, maLoi)
        if (r == null && maLoi[0] == 404) AiDich.timThayThe(ch)?.let { moi ->
            ai = ch.copy(model = moi)
            getSharedPreferences("ai_sua", 0).edit().putString("url", ch.url).putString("model", moi).apply()
            chinh.post { khung?.trangThai("Mô hình ${ch.model} đã ngừng, tự chuyển sang $moi") }
            r = AiDich.goiTho(ai!!, heSkill, nd, loi, maLoi)
        }
        if (r == null && !dangChay) return null
        if (r == null && !daBaoLoiAi) { daBaoLoiAi = true; chinh.post { khung?.trangThai("AI lỗi: ${loi[0]}. Tạm dùng bộ dịch dự phòng.") } }
        return r
    }

    /** Dịch dự phòng khi AI lỗi / không dùng AI: Google (online) rồi ML Kit (offline). */
    private fun dichDuPhong(t: String): String? {
        if (!dangChay) return null                     // đang tắt: không dịch thừa bằng bộ dự phòng
        if (online) BoDich.dichOnline(t, cauTruoc, goc, dich)?.let { cauTruoc = t; return it }
        val bd = boDich ?: return null
        if (!dichSanSang) return null
        val xong = java.util.concurrent.CountDownLatch(1); var kq: String? = null
        bd.translate(t).addOnSuccessListener { kq = it; xong.countDown() }.addOnFailureListener { e -> NhatKy.loi("Dịch offline", e); xong.countDown() }
        xong.await(10, java.util.concurrent.TimeUnit.SECONDS)
        return kq
    }

    private fun lamSach(s: String, goc: String) = if (goc == "zh" || goc == "ja") s.replace(" ", "") else s.trim()

    private fun noi(a: String, b: String) = when {
        a.isEmpty() -> b
        goc == "zh" || goc == "ja" -> a + b
        else -> "$a $b"
    }

    /** Một mẩu vừa nghe xong: gom với mẩu trước nếu quá ngắn, đủ thì đem dịch. */
    private fun xongCau(tho: String, goc: String) {
        val cau = lamSach(tho, goc)
        giongNoi.ketQua()?.let { gioiTinhCau = it }; giongNoi.xoa()
        if (cau.isBlank()) return
        val sanSang = gom.them(cau, System.currentTimeMillis())
        if (sanSang == null) { val cho = gom.dangCho(); lenGiaoDien { it.goc(cho) }; return }
        dichCau(sanSang)
    }

    /** Hiện câu dịch (bỏ thẻ cảm xúc) và đọc với ngữ điệu, giọng nam/nữ theo người nói. */
    private fun luuSo() { soThuatNgu?.let { try { SoThuatNgu.luu(this, goc, dich, it) } catch (e: Throwable) { NhatKy.loi("Lưu sổ thuật ngữ", e) } } }

    private fun hienVaDoc(so: Int, kq: String, gt: String?, cau: String = "") {
        val (cx, chu) = NguDieu.tachCamXuc(kq)
        if (cau.isNotBlank()) { val kt = System.currentTimeMillis() - t0; phuDe?.them(kt - 4000, kt, cau, chu) }
        if (so != luot) return
        khung?.dich(chu)
        doc?.doc(chu, cx, gt)
    }

    private fun dichCau(cau: String) {
        val so = ++luot
        val gt = gioiTinhCau
        val truoc = cauTruoc; cauTruoc = cau
        val nguCanh = lichSuGoc.toList(); lichSuGoc.addLast(cau); while (lichSuGoc.size > AiDich.SO_CAU_NGU_CANH) lichSuGoc.removeFirst()
        lenGiaoDien { it.goc(cau); it.dich(if (boDich == null) "" else "…") }
        val bd = boDich ?: return
        hangDich.execute {
            ai?.let { ch ->
                val loi = arrayOf(""); val maLoi = intArrayOf(0)
                var kq = AiDich.dich(ch, cau, nguCanh, goc, dich, loi, maLoi)
                if (kq == null && maLoi[0] == 404) {           // mô hình đã bị nhà cung cấp ngừng → tự đổi
                    AiDich.timThayThe(ch)?.let { moi ->
                        ai = ch.copy(model = moi)
                        getSharedPreferences("ai_sua", 0).edit().putString("url", ch.url).putString("model", moi).apply()
                        chinh.post { khung?.trangThai("Mô hình ${ch.model} đã ngừng, tự chuyển sang $moi") }
                        kq = AiDich.dich(ai!!, cau, nguCanh, goc, dich, loi, maLoi)
                    }
                }
                if (kq != null) {
                    demAi++
                    val k = kq!!
                    chinh.post { hienVaDoc(so, k, gt, cau) }
                    return@execute
                }
                if (!daBaoLoiAi) { daBaoLoiAi = true; chinh.post { khung?.trangThai("AI lỗi: ${loi[0]}. Tạm dùng Google.") } }
            }
            if (online) {
                val kq = BoDich.dichOnline(cau, truoc, goc, dich)
                    ?: if (truoc.isNotBlank()) BoDich.dichOnline(cau, "", goc, dich) else null
                if (kq != null) {
                    demOnline++
                    chinh.post { hienVaDoc(so, kq, gt, cau) }
                    return@execute
                }
            }
            demOffline++
            if (!dichSanSang) { chinh.post { if (so == luot) khung?.dich("(đang chuẩn bị bộ dịch…)") }; return@execute }
            bd.translate(cau)
                .addOnSuccessListener { kq -> hienVaDoc(so, kq, gt, cau) }
                .addOnFailureListener { e -> NhatKy.loi("Dịch offline", e) }
        }
    }

    // ---------- Bộ chỉnh âm thanh: cột 1 = tiếng gốc (luồng nhạc), cột 2 = giọng dịch (luồng báo thức) ----------
    fun layTron(): Map<String, Any> {
        val mN = amMay.getStreamMaxVolume(android.media.AudioManager.STREAM_MUSIC); val mB = amMay.getStreamMaxVolume(android.media.AudioManager.STREAM_ALARM)
        return mapOf(
            "goc" to TronAm.phan(amMay.getStreamVolume(android.media.AudioManager.STREAM_MUSIC), mN).toDouble(),
            "doc" to TronAm.phan(amMay.getStreamVolume(android.media.AudioManager.STREAM_ALARM), mB).toDouble(),
            "mucGoc" to mucGoc.toDouble(), "mucDoc" to (doc?.mucDoc() ?: 0f).toDouble(), "dangNoi" to (doc?.dangNoi == true),
            "nacGoc" to mN, "nacDoc" to mB,
        )
    }

    fun datTron(goc: Float?, docV: Float?) {
        try {
            if (goc != null) amMay.setStreamVolume(android.media.AudioManager.STREAM_MUSIC, TronAm.nac(goc, amMay.getStreamMaxVolume(android.media.AudioManager.STREAM_MUSIC)), 0)
            if (docV != null) amMay.setStreamVolume(android.media.AudioManager.STREAM_ALARM, TronAm.nac(docV, amMay.getStreamMaxVolume(android.media.AudioManager.STREAM_ALARM)), 0)
            // nhớ mức đã kéo cho lần sau (tiếng gốc chỉ nhớ ở chế độ lồng tiếng)
            val e = getSharedPreferences("tron", 0).edit()
            if (docV != null) e.putFloat("doc", docV)
            if (goc != null && cheDoTieng == "long") e.putFloat("goc_long", goc)
            e.apply()
        } catch (e: Throwable) { NhatKy.loi("Bộ chỉnh: không đặt được âm lượng", e) }
    }

    /** Khi bộ chỉnh trên khung nổi đang mở: cập nhật vạch đo 10 lần/giây. */
    private fun capNhatTronLienTuc() {
        val k = khung ?: return
        if (!dangChay || !k.dangMoTron) return
        val t = layTron()
        k.capNhatTron((t["goc"] as Double).toFloat(), (t["doc"] as Double).toFloat(), (t["mucGoc"] as Double).toFloat(), (t["mucDoc"] as Double).toFloat())
        chinh.postDelayed({ capNhatTronLienTuc() }, 100)
    }

    fun datCo(co: Float) { coChu = co; chinh.post { khung?.datCo(co) } }

    fun datDoc(bat: Boolean, tocDo: Float) = chinh.post {
        if (doc == null && bat && goc != dich) doc = taoDoc(tocDo)
        doc?.let { it.tocDo = tocDo; it.datBat(bat); khung?.hienLoa(true, bat) }
    }

    private fun taoDoc(tocDo: Float) = DocDich(this, dich, tocDo, cheDoTieng, phanTramGoc, giong) { s -> khung?.trangThai(s) }.also { it.amLuong = amLuongDoc
    }

    private fun xuatPhuDe() {
        val p = phuDe ?: return; val tam = tepPhuDe ?: return
        phuDe = null; p.dong()
        if (p.soCau == 0) { tam.delete(); return }
        val ten = LuuPhuDe.tenTep()
        luongAnToan("Lưu phụ đề") {                    // chép file không chặn luồng chính
            val cho = LuuPhuDe.xuatRaDownload(applicationContext, tam, ten)
            tam.delete()
            NhatKy.tt(if (cho != null) "Lưu phụ đề: ${p.soCau} câu → $cho" else "Lưu phụ đề lỗi (${p.soCau} câu)")
            if (cho != null) {
                getSharedPreferences("phu_de", 0).edit().putString("cuoi", cho).putInt("soCau", p.soCau).apply()
                chinh.post { try { android.widget.Toast.makeText(applicationContext, "Đã lưu phụ đề song ngữ: $cho", android.widget.Toast.LENGTH_LONG).show() } catch (_: Throwable) {} }
            }
        }.start()
    }

    override fun onDestroy() {
        NhatKy.tt("Service tắt. Câu dịch AI=$demAi, online=$demOnline, offline=$demOffline")
        dangChay = false; ban = null                   // đặt trước khi ngắt luồng: các lỗi "bị ngắt" sau đó không tính là lỗi
        hangDich.shutdownNow()
        luongXuLy?.interrupt()
        doc?.tat(); doc = null
        luuSo(); soThuatNgu?.let { NhatKy.tt("Sổ thuật ngữ: ${it.size} mục") }
        xuatPhuDe()
        try { thu?.stop() } catch (_: Throwable) {}
        luong?.join(1500)
        boDich?.close(); boDich = null
        chieu?.stop(); chieu = null
        khung?.an(); khung = null
        super.onDestroy()
    }
}
