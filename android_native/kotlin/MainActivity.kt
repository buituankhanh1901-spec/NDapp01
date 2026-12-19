package com.dichsongngu.dich_song_ngu

import android.Manifest
import android.content.Intent
import kotlin.math.roundToInt
import android.content.pm.PackageManager
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Cầu nối với giao diện Flutter: xin quyền, xin phép thu tiếng, bật/tắt dịch vụ. */
class MainActivity : FlutterActivity() {
    private var luotMoPg = -1   // 1.9.9 L12: lượt của lệnh pgMo gần nhất (lệnh đóng của lượt cũ tới muộn bị bỏ qua)
    private val maChup = 41
    private val maQuyen = 42
    private var choKetQua: MethodChannel.Result? = null
    private var choThamSo: MethodCall? = null
    private val cauTv by lazy { CauThuVien(this) }   // 1.9.0: thư viện, Riêng tư, ổ mạng, TV

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ChongChan.app = applicationContext   // 1.7.4.1: WebView ẩn chạy BotGuard cần Context
        // 1.7.6 tài khoản: luồng nền đọc cookie đã nhớ (CookieManager chỉ đọc trên luồng chính, xem lamMoiBanh)
        TaiKhoanYt.layBanh = { banhNho }
        nhipBanh.run()
        NhatKy.datBatCrash()   // 1.6.14 Q1: ghi hộp đen rồi để Android đóng app như thường (không đứng hình)
        NhatKy.raLogcat = (applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0   // Q4
        kenh = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dich_song_ngu/dong_co")
        nhanChiaSe(intent, baoGiaoDien = false)
        kenh!!.setMethodCallHandler { call, r ->
            try {
                if (cauTv.xu(call, r)) return@setMethodCallHandler
                when (call.method) {
                    "batDau" -> batDau(call, r)
                    "dung" -> { DichService.tat(this); r.success(null) }
                    "dangChay" -> r.success(DichService.dangChay)
                    "datCoChu" -> { DichService.ban?.datCo((call.argument<Double>("coChu") ?: 18.0).toFloat()); r.success(null) }
                    "trangThaiMoHinh" -> r.success(MoHinh.trangThai(this, call.argument("vosk")!!, call.argument("goc")!!, call.argument("dich")!!))
                    "taiMoHinh" -> { MoHinh.tai(this, call.argument("vosk")!!, call.argument("goc")!!, call.argument("dich")!!); r.success(null) }
                    "thongTinMay" -> r.success(thongTinMay())
                    "datDoc" -> { DichService.ban?.datDoc(call.argument<Boolean>("docTo") ?: false, (call.argument<Double>("tocDo") ?: 1.1).toFloat()); r.success(null) }
                    "thuAi" -> chayNen(r) {
                        val loi = arrayOf(""); val maLoi = intArrayOf(0)
                        var ch = aiTu(call); var moHinhMoi: String? = null
                        val cau = call.argument("cau") ?: ""; val nc = listOf(call.argument<String>("nguCanh") ?: "")
                        val goc = call.argument("goc") ?: "en"; val dich = call.argument("dich") ?: "vi"
                        val t0 = System.currentTimeMillis()
                        var kq = AiDich.dich(ch, cau, nc, goc, dich, loi, maLoi)
                        if (kq == null && maLoi[0] == 404) AiDich.timThayThe(ch)?.let { moi ->
                            moHinhMoi = moi; ch = ch.copy(model = moi); kq = AiDich.dich(ch, cau, nc, goc, dich, loi, maLoi)
                        }
                        val (cx, chu) = if (kq != null) NguDieu.tachCamXuc(kq!!) else NguDieu.CamXuc.BINH_THUONG to ""
                        mapOf("ok" to (kq != null), "kq" to (if (kq != null) chu else loi[0]), "camXuc" to cx.ma,
                            "ms" to (System.currentTimeMillis() - t0), "moHinhMoi" to moHinhMoi, "nho" to NguDieu.laNho(ch.model))
                    }
                    "layTron" -> r.success(DichService.ban?.layTron())
                    "datTron" -> { DichService.ban?.datTron(call.argument<Double>("goc")?.toFloat(), call.argument<Double>("doc")?.toFloat()); r.success(null) }
                    "thuPhienDich" -> chayNen(r) {
                        val ch0 = aiTu(call); var ch = ch0; var moHinhMoi: String? = null
                        val he = PhienDich.dienSkill(call.argument("pd_skill") ?: "", "en", call.argument("dich") ?: "vi", call.argument("pd_theLoai") ?: "", call.argument("pd_xungHo") ?: "")
                        val nd = PhienDich.noiDung(call.argument("cau") ?: "", emptyList(), emptyMap(), call.argument("pd_tuDien") ?: "", false)
                        val loi = arrayOf(""); val maLoi = intArrayOf(0); val t0 = System.currentTimeMillis()
                        var tho = AiDich.goiTho(ch, he, nd, loi, maLoi)
                        if (tho == null && maLoi[0] == 404) AiDich.timThayThe(ch)?.let { moi -> moHinhMoi = moi; ch = ch.copy(model = moi); tho = AiDich.goiTho(ch, he, nd, loi, maLoi) }
                        val kq = tho?.let { PhienDich.docKetQua(it) }
                        mapOf("ok" to (kq != null), "dich" to (kq?.dich ?: loi[0].ifBlank { "AI trả lời không đúng dạng" }), "conLai" to (kq?.conLai ?: ""),
                            "camXuc" to (kq?.camXuc?.ma ?: ""), "ms" to (System.currentTimeMillis() - t0), "moHinhMoi" to moHinhMoi, "nho" to NguDieu.laNho(ch.model))
                    }
                    "soThuatNgu" -> {
                        val so = SoThuatNgu.doc(this, call.argument("goc") ?: "en", call.argument("dich") ?: "vi")
                        r.success(so.tatCa().map { mapOf("goc" to it.goc, "dich" to it.dich, "lan" to it.lan) })
                    }
                    "xoaThuatNgu" -> {
                        val g = call.argument<String>("goc") ?: "en"; val d = call.argument<String>("dich") ?: "vi"
                        val so = SoThuatNgu.doc(this, g, d); val muc = call.argument<String>("muc")
                        if (muc == null) so.xoaHet() else so.xoa(muc)
                        SoThuatNgu.luu(this, g, d, so); NhatKy.tt("Xoá thuật ngữ: ${if (muc == null) "tất cả" else "1 mục"}, còn ${so.size}")
                        r.success(so.size)
                    }
                    "phuDeCuoi" -> {
                        val p = getSharedPreferences("phu_de", 0)
                        r.success(p.getString("cuoi", null)?.let { mapOf("cho" to it, "soCau" to p.getInt("soCau", 0)) })
                    }
                    "thuWhisper" -> chayNen(r) {
                        // thử khoá Groq cho phần nghe: gửi 1 giây im lặng, chỉ cần máy chủ nhận khoá
                        val loi = arrayOf(""); val van = NgheWhisper.nghe(call.argument("khoa") ?: "", "en", "", ShortArray(16000), loi)
                        mapOf("ok" to (van != null), "loi" to loi[0])
                    }
                    "moHinhDaSua" -> {
                        val p = getSharedPreferences("ai_sua", 0)
                        r.success(if (p.contains("model")) mapOf("url" to p.getString("url", ""), "model" to p.getString("model", "")).also { p.edit().clear().apply() } else null)
                    }
                    "dsGiongMay" -> dsGiongMay(call.argument("ngonNgu") ?: "vi", r)
                    "dsGiongEleven" -> chayNen(r) { val (ds, loi) = GiongMang.dsGiongEleven(call.argument("khoa") ?: ""); mapOf("ds" to ds, "loi" to loi) }
                    "ngheThuGiong" -> ngheThuGiong(call, r)
                    "dsMoHinhAi" -> chayNen(r) { val (ds, loi) = AiDich.dsMoHinh(aiTu(call)); mapOf("ds" to ds, "loi" to loi) }
                    "moLink" -> { try { startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(call.argument<String>("url")))) } catch (e: Exception) { NhatKy.loi("Mở link", e) }; r.success(null) }
                    "thuGiongDoc" -> thuGiongDoc(call.argument("ngonNgu") ?: "vi", (call.argument<Double>("tocDo") ?: 1.1).toFloat(), r)
                    "caiGiongDoc" -> { caiGiongDoc(); r.success(null) }
                    "nhatKy" -> r.success(NhatKy.noiDung())
                    "layPhuDeYoutube" -> chayNen(r) {
                        PhuDeYoutube.choGiaoDien(PhuDeYoutube.lay(call.argument("link") ?: "", call.argument("goc") ?: "en", java.io.File(cacheDir, "phude_yt")))
                    }
                    "linkChiaSe" -> { r.success(linkCho); linkCho = null }
                    // 1.6.2: dịch cả bài
                    "batDauDichBai" -> chayNen(r) {
                        val bd = call.argument<List<Number>>("bd") ?: emptyList(); val kt = call.argument<List<Number>>("kt") ?: emptyList()
                        val chu = call.argument<List<String>>("chu") ?: emptyList()
                        val doan = (0 until minOf(bd.size, kt.size, chu.size)).map { PhuDeYoutube.Doan(bd[it].toLong(), kt[it].toLong(), chu[it]) }
                        val nha = (call.argument<List<Map<String, Any?>>>("nha") ?: emptyList()).map {     // 1.6.4: mỗi phần tử là một làn của khu AI
                            fun so(k: String) = (it[k] as? Number)?.toInt() ?: 0
                            ChiaViec.Lan(it["ten"] as? String ?: "AI", AiDich.CauHinh(it["loai"] as? String ?: "openai", it["url"] as? String ?: "",
                                it["khoa"] as? String ?: "", it["model"] as? String ?: ""), so("hang").coerceIn(1, 2), so("rpm"), so("tpm"), so("rpd"))
                        }.filter { it.ch.coDu }.distinctBy { it.ten }
                        ChayDichBai.batDau(this, call.argument("id") ?: "", call.argument("goc") ?: "en", call.argument("dich") ?: "vi", doan, nha,
                            call.argument("skill") ?: "", call.argument("skillLuot") ?: "", call.argument("theLoai") ?: "", call.argument("xungHo") ?: "", call.argument("tuDien") ?: "")
                    }
                    "tienDoDichBai" -> r.success(ChayDichBai.tienDo())
                    "layBanDich" -> chayNen(r) { ChayDichBai.banDich(this, call.argument("id") ?: "", call.argument("goc") ?: "en", call.argument("dich") ?: "vi") }
                    "dungDichBai" -> { ChayDichBai.dung(); r.success(null) }
                    "uuTienDichBai" -> { ChayDichBai.uuTien(call.argument("id") ?: "", (call.argument<Number>("ms") ?: 0).toLong()); r.success(null) }
                    // ---- 1.6.5: YouTube trong app (NewPipe Extractor) + trình phát không quảng cáo ----
                    "ytTimLoc" -> chayNenLoi(r, ten = "ytTimLoc", viec = { NguonYoutube.timLoc(call.argument("q") ?: "", call.argument<Map<String, Any?>>("loc"), call.argument("trang")) })
                    "ytAnhTua" -> chayNenLoi(r, ten = "ytAnhTua", viec = { NguonYoutube.anhTua(call.argument("id") ?: "") })
                    "ngheGiong" -> ngheGiong(r)
                    "chonTepChu" -> chonTepChu(r)
                    // 1.9.11: tải phụ đề video đang xem ra tệp .srt trong Download/NgheDich01
                    "luuSrtTep" -> chayNenLoi(r, ten = "luuSrtTep") {
                        val ten = (call.argument<String>("ten") ?: "phu-de").replace(Regex("[\\\\/:*?\"<>|]"), " ").trim().take(80).ifEmpty { "phu-de" } + ".srt"
                        val tam = java.io.File(cacheDir, "xuat_phude.srt"); tam.writeText(call.argument<String>("noiDung") ?: "")
                        val noi = LuuPhuDe.xuatRaDownload(this, tam, ten); tam.delete()
                        if (noi == null) mapOf("loi" to "khongLuu") else mapOf("noi" to noi)
                    }
                    "xinThongBao" -> { if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 4471); r.success(null) }
                    "ytTim" -> chayNenLoi(r, ten = "ytTim", viec = { NguonYoutube.timKiem(call.argument("q") ?: "", call.argument("trang")).let { t -> mapOf("muc" to t.muc.map { it.map() }, "tiep" to t.tiep) } })
                    "ytThinhHanh" -> chayNenLoi(r, ten = "ytThinhHanh", viec = { NguonYoutube.thinhHanh(call.argument("trang")).let { t -> mapOf("muc" to t.muc.map { it.map() }, "tiep" to t.tiep) } })
                    "ytGoiY" -> chayNenLoi(r) { mapOf("ds" to NguonYoutube.goiY(call.argument("q") ?: "").take(8)) }
                    // 1.7.3.9 "Chuẩn bị trước": khởi động thư viện video trong lúc màn chờ; tải sẵn thông tin video kế tiếp (nằm trong bộ nhớ đệm 30 phút)
                    // 1.7.3.10: thời gian từ lúc bấm biểu tượng (tiến trình bắt đầu) tới bây giờ, để hộp đen biết máy mở chậm ở đâu
                    "tgMoApp" -> r.success(if (Build.VERSION.SDK_INT >= 24) (android.os.SystemClock.elapsedRealtime() - android.os.Process.getStartElapsedRealtime()).toInt() else 0)
                    "tatNhatKy" -> { NhatKy.tat(); r.success(true) }
                    // 1.7.7 xem live: nghe + dịch trước, khớp câu theo giờ thật đang chiếu
                    "liveBat" -> {
                        val ai = call.argument<String>("aiKhoa")?.takeIf { it.isNotBlank() }?.let {
                            AiDich.CauHinh(call.argument<String>("aiLoai") ?: "openai", call.argument<String>("aiUrl") ?: "", it, call.argument<String>("aiModel") ?: "") }
                        NgheLive.batDau(this, NgheLive.CauHinh(call.argument<String>("hls") ?: "", call.argument<String>("goc") ?: "en", call.argument<String>("dich") ?: "vi",
                            call.argument<String>("pd_khoaGroq") ?: "", ai, call.argument<String>("pd_skill") ?: "", call.argument<String>("pd_tuDien") ?: "",
                            khoaGemini = call.argument<String>("khoaGemini") ?: "", nguon = call.argument<String>("nguonNghe") ?: "",
                            quayVe = call.argument<Boolean>("quayVe") ?: true, vosk = call.argument<String>("vosk") ?: "",
                            thuMucVosk = MoHinh.thuMucVosk(this, call.argument<String>("vosk") ?: "_").absolutePath))
                        r.success(NgheLive.trangThai)
                    }
                    "liveDung" -> { NgheLive.dung(); r.success(true) }
                    // 1.7.8 nguồn nghe dự phòng
                    "liveNguon" -> { NgheLive.doiNguon(call.argument<String>("nguonNghe") ?: "", call.argument<Boolean>("quayVe") ?: true); r.success(true) }
                    "liveTaiGoi" -> { val v = call.argument<String>("vosk") ?: ""; MoHinh.taiChiVosk(this, v) { NgheLive.nguonSanSang(this, "may") }; r.success(true) }
                    "liveGoiTt" -> r.success(mapOf("dangTai" to MoHinh.dangTai, "phanTram" to MoHinh.phanTram, "loi" to MoHinh.loi,
                        "daCo" to MoHinh.daCoVosk(this, call.argument<String>("vosk") ?: "_")))
                    "liveTrangThai" -> {
                        val tt = TrinhPhatGoc.trangThai()
                        val gio = (tt["gio"] as? Long)?.takeIf { it > 0 } ?: (System.currentTimeMillis() - HlsLive.DO_TRE_MS)
                        r.success(NgheLive.moi() + mapOf("tre" to tt["tre"], "gio" to gio, "hetLive" to tt["hetLive"], "chay" to tt["chay"], "dem" to tt["dem"], "cau" to NgheLive.cauLuc(gio), "cauMoi" to NgheLive.cauMoi()))
                    }
                    "liveTrucTiep" -> { TrinhPhatGoc.veTrucTiep(); r.success(true) }
                    "liveKhop" -> { TrinhPhatGoc.khopPhuDe(); r.success(true) }
                    "liveDoc" -> { NgheLive.doc(this, call.argument<String>("cau") ?: ""); r.success(true) }
                    "liveNgungDoc" -> { NgheLive.ngungDoc(); r.success(true) }
                    // 1.7.6 đăng nhập Google
                    "tkDangNhap" -> DangNhapGoogle.mo(this) { kq -> lamMoiBanh(); r.success(kq) }
                    "tkTrangThai" -> { lamMoiBanh(); r.success(TaiKhoanYt.coDangNhap(banhNho)) }
                    "tkThongTin" -> { lamMoiBanh(); chayNen(r) { DangNhapGoogle.layThongTin() } }
                    "tkKenh" -> { lamMoiBanh(); chayNen(r) { DangNhapGoogle.layKenh() } }
                    "tkDangXuat" -> { DangNhapGoogle.dangXuat(); TaiKhoanYt.luon = false; TaiKhoanYt.thu = false; lamMoiBanh(); r.success(true) }
                    "tkCheDo" -> { TaiKhoanYt.luon = call.argument<Boolean>("luon") == true; lamMoiBanh(); r.success(true) }
                    "tkThu" -> { TaiKhoanYt.thu = call.argument<Boolean>("bat") == true; lamMoiBanh(); r.success(true) }   // bản phát hành: tắt hẳn hộp đen phía lõi
                    "ytKhoiDong" -> chayNen(r) { NguonYoutube.khoiDong(); true }
                    "ytChuanBi" -> chayNen(r) { NguonYoutube.chuanBi(call.argument("id") ?: ""); true }
                    "ytThongTin" -> chayNenLoi(r, ten = "ytThongTin", viec = { NguonYoutube.thongTin(call.argument("id") ?: "") })
                    "ytKenh" -> chayNenLoi(r, ten = "ytKenh", viec = { NguonYoutube.kenh(call.argument("url") ?: "", call.argument("trang")) })
                    "ytTheKenh" -> chayNenLoi(r, ten = "ytTheKenh", viec = { NguonYoutube.theKenh(call.argument("ma") ?: "", call.argument("trang")) })
                    "ytDanhSach" -> chayNenLoi(r) { NguonYoutube.danhSachPhat(call.argument("url") ?: "", call.argument("trang")) }
                    "chiaSe" -> {
                        val i = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, call.argument<String>("chu") ?: "")
                        startActivity(Intent.createChooser(i, null)); r.success(null)
                    }
                    // ---- 1.6.6.1 ----
                    "ytThich" -> chayNenLoi(r) { NguonYoutube.thichKhong(call.argument("id") ?: "") ?: mapOf("loi" to "không có") }
                    "dichTieuDe" -> chayNenLoi(r) {
                        val ds = call.argument<List<String>>("ds") ?: emptyList()
                        val kq = ArrayList<String>()
                        for (lo in ds.chunked(20)) {
                            val gop = BoDich.dichOnline(lo.joinToString("\n") { it.replace('\n', ' ') }, "", "auto", call.argument<String>("dich") ?: "vi")?.lines()?.map { it.trim() }?.filter { it.isNotEmpty() }
                            if (gop != null && gop.size == lo.size) kq += gop else kq += lo.map { "" }
                        }
                        mapOf("ds" to kq)
                    }
                    "sangManHinh" -> {
                        val gt = call.argument<Number>("gt")?.toFloat()
                        val lp = window.attributes
                        if (gt != null) { lp.screenBrightness = gt.coerceIn(0.01f, 1f); window.attributes = lp }
                        val hien = if (lp.screenBrightness >= 0) lp.screenBrightness else try { android.provider.Settings.System.getInt(contentResolver, android.provider.Settings.System.SCREEN_BRIGHTNESS) / 255f } catch (_: Throwable) { 0.5f }
                        r.success(hien.toDouble())
                    }
                    "amLuongMay" -> {
                        val am = getSystemService(AUDIO_SERVICE) as android.media.AudioManager
                        val max = am.getStreamMaxVolume(android.media.AudioManager.STREAM_MUSIC)
                        call.argument<Number>("gt")?.toFloat()?.let { am.setStreamVolume(android.media.AudioManager.STREAM_MUSIC, (it.coerceIn(0f, 1f) * max).roundToInt(), 0) }
                        r.success(am.getStreamVolume(android.media.AudioManager.STREAM_MUSIC).toDouble() / max)
                    }
                    // 1.6.7: lồng tiếng
                    "ltBat" -> { LongTieng.batDau(this, call.argument("id") ?: "", call.argument("goc") ?: "en", call.argument("dich") ?: "vi"); r.success(true) }
                    "ltTat" -> { LongTieng.dung("người dùng tắt"); r.success(true) }
                    "ltTrangThai" -> r.success(LongTieng.trangThai())
                    "ltNgheThu" -> LongTieng.ngheThu(this, call.argument<String>("giong") ?: LongTieng.giongChon) { loi -> r.success(loi) }   // "" = được
                    "ltDsGiong" -> chayNen(r) { LongTieng.dsGiongMay(this) } // soát code: lỗi không làm văng app / treo chờ
                    "ltCauHinh" -> {
                        call.argument<String>("giong")?.let { LongTieng.datGiong(it) }
                        call.argument<List<String>>("vong")?.let { LongTieng.vongDat = it }
                        call.argument<Boolean>("tuOnDinh")?.let { LongTieng.tuOnDinh = it }
                        call.argument<String>("khoaGem")?.let { LongTieng.khoaGem = it }
                        call.argument<String>("modelGem")?.let { LongTieng.modelGem = it }
                        call.argument<Number>("toc")?.let { LongTieng.tocGiong = it.toFloat().coerceIn(0.8f, 1.2f) }
                        call.argument<Number>("amGiong")?.let { LongTieng.amGiong = it.toFloat().coerceIn(0f, 1f) }
                        call.argument<Number>("gocNoi")?.let { LongTieng.gocKhiNoi = it.toFloat().coerceIn(0f, 1f) }
                        call.argument<Number>("gocIm")?.let { LongTieng.gocLucIm = it.toFloat().coerceIn(0f, 1f) }
                        r.success(true)
                    }
                    "moYoutube" -> {   // 1.6.6.2: mở thẳng video trên app YouTube (đúng giây đang xem)
                        val u = android.net.Uri.parse(call.argument<String>("url")?.takeIf { it.startsWith("https://www.youtube.com/") }   // kênh, bài đăng
                            ?: "https://www.youtube.com/watch?v=${call.argument<String>("id") ?: ""}&t=${call.argument<Number>("giay")?.toInt() ?: 0}s")
                        val i = Intent(Intent.ACTION_VIEW, u).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        val ok = try { startActivity(Intent(i).setPackage("com.google.android.youtube")); "youtube" } catch (_: Throwable) {
                            try { startActivity(i); "trinhDuyet" } catch (e: Throwable) { NhatKy.loi("Mở YouTube", e); "loi" } }
                        NhatKy.tt("Mở trên YouTube: $u → $ok"); r.success(ok)
                    }
                    // 1.8.0 đợt 1
                    "pgBoIm" -> { TrinhPhatGoc.boQuaIm(call.argument<Boolean>("co") == true); r.success(null) }
                    "pgLechTieng" -> { TrinhPhatGoc.lechTieng(call.argument<Number>("ms")?.toInt() ?: 0); r.success(null) }
                    "pgChup" -> TrinhPhatGoc.chup(this) { m -> r.success(m) }
                    "pgLuuAnh" -> {   // 1.9.5 CK6: lưu ảnh khung video do app vẽ lại (khi PixelCopy lỗi)
                        val anh = call.argument<ByteArray>("anh"); val id = call.argument<String>("id") ?: ""; val ms = (call.argument<Number>("ms") ?: 0).toLong()
                        if (anh == null) r.success(mapOf("loi" to "anhHong"))
                        else Thread { val m = ChupKhung.luuTuAnh(this, anh, id, ms); runOnUiThread { r.success(m) } }.start()
                    }
                    "anhXem" -> { ChupKhung.xem(this, call.argument("uri") ?: ""); r.success(null) }
                    "anhChiaSe" -> { ChupKhung.chiaSe(this, call.argument("uri") ?: ""); r.success(null) }
                    "mangDiDong" -> r.success(try {
                        val cm = getSystemService(CONNECTIVITY_SERVICE) as android.net.ConnectivityManager
                        cm.getNetworkCapabilities(cm.activeNetwork)?.hasTransport(android.net.NetworkCapabilities.TRANSPORT_CELLULAR) == true
                    } catch (_: Throwable) { false })
                    "pgCanBang" -> { TrinhPhatGoc.canBang(call.argument<Boolean>("co") ?: false); r.success(null) }
                    "pgTocDo" -> { TrinhPhatGoc.tocDo((call.argument<Number>("tocDo") ?: 1).toFloat()); r.success(null) }
                    "pgMo" -> {
                        val tex = TrinhPhatGoc.beVe(this, flutterEngine.renderer)
                        val vid = call.argument<String>("id") ?: ""
                        luotMoPg = call.argument<Int>("luot") ?: -1   // 1.9.9 L12
                        if (KhoTep.laTep(vid)) TrinhPhatGoc.moTepPhat(this, vid, (call.argument<Number>("ms") ?: 0).toLong()) { m -> r.success(m + ("tex" to tex)) }   // 1.9.0
                        else TrinhPhatGoc.mo(this, vid, (call.argument<Number>("ms") ?: 0).toLong()) { m -> r.success(m + ("tex" to tex)) }
                    }
                    "pgTrangThai" -> r.success(TrinhPhatGoc.trangThai() + ("thuNho" to (Build.VERSION.SDK_INT >= 24 && isInPictureInPictureMode)))
                    "pgTua" -> { TrinhPhatGoc.tua((call.argument<Number>("ms") ?: 0).toLong()); r.success(null) }
                    "pgChay" -> { TrinhPhatGoc.chay(call.argument<Boolean>("co") ?: true); r.success(null) }
                    "pgAmLuong" -> { TrinhPhatGoc.amLuong(call.argument<Number>("phanTram")?.toInt() ?: 100); r.success(null) }
                    "pgNen" -> { TrinhPhatGoc.datNen(this, call.argument<Boolean>("co") ?: false); r.success(null) }
                    "pgDong" -> { val l = call.argument<Int>("luot"); if (l == null || luotMoPg < 0 || l == luotMoPg) TrinhPhatGoc.dong(this) else NhatKy.tt("Bỏ lệnh đóng tới muộn (lượt $l, đang mở lượt $luotMoPg)"); r.success(null) }   // 1.9.9 L12
                    // 1.7.3
                    "pgDoNet" -> { NguonYoutube.caoChon = call.argument<Number>("cao")?.toInt() ?: 0; r.success(null) }      // A6 (giao diện mở lại đúng chỗ)
                    "xoayNgang" -> { requestedOrientation = if (call.argument<Boolean>("co") == true) android.content.pm.ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
                                     else android.content.pm.ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED; r.success(null) }   // A5: xoay theo cảm biến cả 2 chiều
                    "dichChu" -> chayNenLoi(r) {      // 1.7.3 B5/B10/B11: dịch mô tả, bình luận, một từ (Google Dịch online)
                        val chu = call.argument<String>("chu") ?: ""
                        mapOf("kq" to (if (chu.isBlank()) "" else BoDich.dichOnline(chu, "", call.argument("goc") ?: "auto", call.argument("dich") ?: "vi") ?: ""))
                    }
                    "aiViet" -> chayNenLoi(r) {       // 1.7.3 B8/B9: tóm tắt, chia chương bằng khoá AI của người dùng (chỉ khi bấm)
                        val loi = arrayOf("")
                        val kq = AiDich.goiTho(aiTu(call), call.argument("he") ?: "", call.argument("nd") ?: "", loi, null, call.argument<Number>("toiDa")?.toInt() ?: 900)
                        if (kq == null) mapOf("loi" to loi[0].ifEmpty { "AI không trả lời" }) else mapOf("kq" to kq)
                    }
                    "docTu" -> { docTu(call.argument("chu") ?: "", call.argument("ngonNgu") ?: "en"); r.success(null) }   // 1.7.3 B11
                    "ytBinhLuan" -> chayNenLoi(r) { NguonYoutube.binhLuan(call.argument("id") ?: "", call.argument("trang")) }
                    "taiBatDau" -> r.success(TaiVideo.batDau(this, call.argument("id") ?: "", call.argument("loai") ?: "video", call.argument("ten") ?: ""))
                    "taiHuy" -> { TaiVideo.huy(call.argument("ma") ?: ""); r.success(null) }
                    "taiTienDo" -> r.success(TaiVideo.tienDo())
                    "taiXoa" -> r.success(TaiVideo.xoa(this, call.argument("uri") ?: ""))
                    "phatTep" -> { luotMoPg = -1; TrinhPhatGoc.moTep(this, call.argument("uri") ?: "", call.argument("ten") ?: "", (call.argument<Number>("ms") ?: 0).toLong()); r.success(null) }
                    "dsBanDich" -> chayNen(r) { (ChayDichBai.thuMuc(this).listFiles() ?: emptyArray()).filter { it.name.endsWith(".json") }
                        .map { mapOf("ten" to it.name, "id" to it.name.take(11), "byte" to it.length(), "sua" to it.lastModified()) } }
                    "xoaBanDich" -> chayNen(r) {
                        val dsTen = call.argument<List<String>>("ds") ?: emptyList(); var byte = 0L; var n = 0
                        for (t in dsTen) { val f = java.io.File(ChayDichBai.thuMuc(this), t); if (!t.contains('/') && f.isFile) { val b = f.length(); if (f.delete()) { byte += b; n++ } } }
                        NhatKy.tt("Tự dọn: xoá $n bản dịch, ${byte / 1024} KB"); mapOf("so" to n, "byte" to byte)
                    }
                    "maHoaKhoa" -> r.success(KhoKhoa.maHoa(call.argument<String>("v") ?: ""))     // 1.6.14 E
                    "giaiMaKhoa" -> r.success(KhoKhoa.giaiMa(call.argument<String>("v") ?: ""))   // 1.6.14 E
                    "phatAm" -> chayNen(r) { phatAm(call.argument<ByteArray>("byte") ?: ByteArray(0)) }   // 1.6.13 CO1 tiếng vỗ tay
                    "dungAm" -> { dungAm(); r.success(true) }                                                  // 1.6.13 CO3
                    "luuAnh" -> chayNen(r) { luuAnh(call.argument<String>("ten") ?: "anh.png", call.argument<ByteArray>("byte") ?: ByteArray(0)) }   // 1.6.11 U3
                    "thuNho" -> r.success(thuNho((call.argument<Number>("rong") ?: 16).toInt(), (call.argument<Number>("cao") ?: 9).toInt()))
                    else -> r.notImplemented()
                }
            } catch (e: Throwable) {
                NhatKy.loi("Kênh ${call.method}", e)
                r.error("loi", e.message, null)
            }
        }
    }

    private fun thongTinMay(): String {
        val pi = packageManager.getPackageInfo(packageName, 0)
        @Suppress("DEPRECATION")
        val so = if (Build.VERSION.SDK_INT >= 28) pi.longVersionCode else pi.versionCode.toLong()
        return "App ${pi.versionName} ($so) | ${Build.MANUFACTURER} ${Build.MODEL} | Android ${Build.VERSION.RELEASE} (SDK ${Build.VERSION.SDK_INT})"
    }

    private fun batDau(call: MethodCall, r: MethodChannel.Result) {
        if (DichService.dangChay) { r.success("ok"); return }
        val nguon = call.argument<String>("nguon") ?: "app"
        val vosk = call.argument<String>("vosk") ?: ""
        if (nguon == "app" && Build.VERSION.SDK_INT < 29) { r.success("canAndroid10"); return }
        val nghe = call.argument<String>("pd_nghe") ?: "vosk"
        val canVosk = nghe != "whisper"; val canMlKit = call.argument<String>("cachDich") == "offline"
        if ((canVosk && !MoHinh.daCoVosk(this, vosk)) || (canMlKit && !MoHinh.daCoDich(this, call.argument("goc")!!, call.argument("dich")!!))) { r.success("canTai"); return }
        if (Build.VERSION.SDK_INT >= 23 && !Settings.canDrawOverlays(this)) {
            NhatKy.tt("Mở cài đặt quyền hiển thị trên app khác")
            startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")))
            r.success("canQuyenNoi"); return
        }
        choKetQua = r; choThamSo = call
        val can = mutableListOf<String>()
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) can += Manifest.permission.RECORD_AUDIO
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) can += Manifest.permission.POST_NOTIFICATIONS
        if (can.isNotEmpty()) { requestPermissions(can.toTypedArray(), maQuyen); return }
        buocChup()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (cauTv.ketQuaQuyen(requestCode)) return
        if (requestCode != maQuyen) return
        val coMic = checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
        NhatKy.tt("Quyền ghi âm: $coMic")
        if (!coMic) { tra("canMic"); return }
        buocChup()
    }

    private fun buocChup() {
        val call = choThamSo ?: return
        if (call.argument<String>("nguon") == "app") {
            val mpm = getSystemService(MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            @Suppress("DEPRECATION")
            startActivityForResult(mpm.createScreenCaptureIntent(), maChup)
        } else {
            batService(0, null); tra("ok")
        }
    }

    // ---- 1.7.3.8 (6): tìm bằng giọng nói (bộ nhận giọng của máy) ----
    private val maGiong = 4472
    private var choGiong: MethodChannel.Result? = null
    private fun ngheGiong(r: MethodChannel.Result) {
        val i = Intent(android.speech.RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(android.speech.RecognizerIntent.EXTRA_LANGUAGE_MODEL, android.speech.RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            .putExtra(android.speech.RecognizerIntent.EXTRA_PROMPT, "Nói điều bạn muốn tìm")
        try { choGiong?.success(null); choGiong = r; @Suppress("DEPRECATION") startActivityForResult(i, maGiong) }
        catch (e: Throwable) { NhatKy.loi("Nhận giọng", e); choGiong = null; r.success(mapOf("loi" to "Máy chưa có bộ nhận giọng nói (Google)")) }
    }

    // ---- 1.7.3.8 (14): chọn file (Takeout subscriptions.csv) → trả nội dung chữ ----
    private val maTep = 4473
    private var choTep: MethodChannel.Result? = null
    private fun chonTepChu(r: MethodChannel.Result) {
        val i = Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*")
            .putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("text/csv", "text/comma-separated-values", "text/plain", "application/json", "application/octet-stream"))
        try { choTep?.success(null); choTep = r; @Suppress("DEPRECATION") startActivityForResult(i, maTep) }
        catch (e: Throwable) { NhatKy.loi("Chọn file", e); choTep = null; r.success(mapOf("loi" to "Không mở được trình chọn file")) }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (cauTv.ketQua(requestCode, resultCode, data)) return
        if (requestCode == maGiong) {
            val chu = data?.getStringArrayListExtra(android.speech.RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
            choGiong?.success(if (resultCode == RESULT_OK && chu != null) mapOf("chu" to chu) else mapOf("huy" to true)); choGiong = null
            return
        }
        if (requestCode == maTep) {
            val r = choTep; choTep = null
            val uri = data?.data
            if (resultCode != RESULT_OK || uri == null) { r?.success(mapOf("huy" to true)); return }
            Thread {
                val kq: Map<String, Any?> = try {
                    val chu = contentResolver.openInputStream(uri)?.use { DocTep.chu(it) } ?: ""
                    mapOf("chu" to chu)
                } catch (e: Throwable) { NhatKy.loi("Đọc file", e); mapOf("loi" to "${e.javaClass.simpleName}") }
                runOnUiThread { r?.success(kq) }
            }.start()
            return
        }
        if (requestCode != maChup) return
        if (resultCode != RESULT_OK || data == null) { NhatKy.tt("Từ chối chia sẻ"); tra("tuChoiChup"); return }
        batService(resultCode, data); tra("ok")
    }

    private fun batService(ma: Int, du: Intent?) {
        val c = choThamSo ?: return
        DichService.bat(this, c.argument("nguon")!!, c.argument("goc")!!, c.argument("vosk")!!, c.argument("dich")!!,
            c.argument<String>("cachDich") ?: "online",
            (c.argument<Double>("coChu") ?: 18.0).toFloat(),
            c.argument<Boolean>("docTo") ?: false, (c.argument<Double>("tocDo") ?: 1.1).toFloat(),
            c.argument<String>("cheDoTieng") ?: "dung", c.argument<Int>("phanTramGoc") ?: 15, (c.argument<Double>("amLuongDoc") ?: 1.0).toFloat(),
            if (c.argument<String>("cachDich") == "ai") aiTu(c) else null, giongTu(c),
            listOf("nghe", "khoaGroq", "skill", "theLoai", "xungHo", "tuDien", "luuSrt").associateWith { k -> c.argument<String>("pd_$k") ?: "" }, ma, du)
    }

    private fun giongTu(c: MethodCall) = CauHinhGiong(
        c.argument("gMay") ?: "heThong", c.argument("gNu") ?: "", c.argument("gNam") ?: "",
        c.argument("gKhoaGemini") ?: "", c.argument("gModelGemini") ?: "", c.argument("gKhoaEleven") ?: "", c.argument("gModelEleven") ?: "",
        c.argument<Boolean>("gNguDieu") ?: true, c.argument<Boolean>("gTuDoi") ?: true)

    /** Danh sách giọng của máy cho một ngôn ngữ: tên, có cần mạng không, chất lượng. */
    private fun dsGiongMay(ngonNgu: String, r: MethodChannel.Result) {
        ttsThu?.shutdown()
        ttsThu = DocDich.taoTts(this) { t, st ->
            runOnUiThread {
                if (t == null || st != android.speech.tts.TextToSpeech.SUCCESS) { r.success(emptyList<Map<String, Any>>()); return@runOnUiThread }
                val ds = try {
                    t.voices.orEmpty().filter { it.locale.language == java.util.Locale.forLanguageTag(ngonNgu).language }
                        .sortedWith(compareBy({ it.isNetworkConnectionRequired }, { -it.quality }, { it.name }))
                        .map { mapOf("ten" to it.name, "mang" to it.isNetworkConnectionRequired, "chatLuong" to it.quality,
                            "thieu" to (it.features?.contains(android.speech.tts.TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED) == true)) }
                } catch (e: Throwable) { NhatKy.loi("Danh sách giọng máy", e); emptyList() }
                NhatKy.tt("Giọng máy cho $ngonNgu: ${ds.size}")
                r.success(ds)
            }
        }
    }

    private var mpThu: android.media.MediaPlayer? = null

    /** Nghe thử một giọng (máy hoặc mạng) với câu mẫu có cảm xúc. */
    private fun ngheThuGiong(c: MethodCall, r: MethodChannel.Result) {
        val g = giongTu(c); val ten = c.argument<String>("giong") ?: ""; val nn = c.argument<String>("ngonNgu") ?: "vi"
        val cx = NguDieu.CamXuc.tu(c.argument<String>("camXuc")); val toc = (c.argument<Double>("tocDo") ?: 1.0).toFloat()
        val cau = c.argument<String>("cau") ?: "Xin chào!"
        NhatKy.tt("Nghe thử giọng máy=${g.may} giọng=$ten cảm xúc=${cx.ma}")
        if (g.may == "heThong") {
            ttsThu?.shutdown()
            ttsThu = DocDich.taoTts(this) { t, st ->
                runOnUiThread {
                    if (t == null || st != android.speech.tts.TextToSpeech.SUCCESS) { r.success("Máy chưa có bộ giọng đọc"); return@runOnUiThread }
                    val kq = t.setLanguage(java.util.Locale.forLanguageTag(nn))
                    if (kq == android.speech.tts.TextToSpeech.LANG_MISSING_DATA || kq == android.speech.tts.TextToSpeech.LANG_NOT_SUPPORTED) { r.success("thieuGiong"); return@runOnUiThread }
                    t.setAudioAttributes(DocDich.thuocTinh("giam"))
                    DocDich.apGiongHeThong(t, nn, ten, cx, g.nguDieu, toc)
                    t.speak(cau, android.speech.tts.TextToSpeech.QUEUE_FLUSH, null, "thu")
                    r.success("ok")
                }
            }
            return
        }
        Thread {
            val loi = arrayOf("")
            val a = try { DocDich.tongHopMang(g, ten, cau, cx, nn, loi) } catch (e: Throwable) { NhatKy.loi("Nghe thử giọng", e); loi[0] = e.javaClass.simpleName; null }
            runOnUiThread {
                if (a == null) { r.success(loi[0].ifBlank { "Lỗi" }); return@runOnUiThread }
                try {
                    val f = java.io.File(cacheDir, "thu.${a.duoi}").apply { writeBytes(a.du) }
                    mpThu?.release()
                    mpThu = DocDich.phatFile(f, DocDich.thuocTinh("giam"), toc, 1f) {}
                    r.success("ok")
                } catch (e: Throwable) { NhatKy.loi("Phát thử giọng", e); r.success("Lỗi phát: ${e.javaClass.simpleName}") }
            }
        }.start()
    }

    private fun aiTu(c: MethodCall) = AiDich.CauHinh(c.argument("aiLoai") ?: "openai", c.argument("aiUrl") ?: "", c.argument("aiKhoa") ?: "", c.argument("aiModel") ?: "")

    /** Chạy việc mạng ở luồng phụ, trả kết quả về luồng chính. */
    // 1.7.6: cookie tài khoản nhớ sẵn cho luồng nền (TK5: không ghi ra hộp đen)
    @Volatile private var banhNho: String? = null
    private fun lamMoiBanh() { banhNho = DangNhapGoogle.banh() }
    // Google đổi cookie định kỳ → đọc lại mỗi 5 phút trên luồng chính
    private val nhipBanh = object : Runnable {
        override fun run() { lamMoiBanh(); android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(this, 300_000) }
    }

    private fun chayNen(r: MethodChannel.Result, viec: () -> Any?) {
        Thread {
            val kq = try { viec() } catch (e: Throwable) { NhatKy.loi("Việc nền", e); null }
            runOnUiThread { r.success(kq) }
        }.start()
    }

    /** Như chayNen nhưng lỗi trả về {"loi": ...} để giao diện báo bằng lời (Y1). */
    private fun chayNenLoi(r: MethodChannel.Result, ten: String = "YouTube", viec: () -> Map<String, Any?>) {
        Thread {
            val t0 = System.currentTimeMillis()
            val kq = try { viec() } catch (e: Throwable) { NhatKy.loi(ten, e); mapOf("loi" to "${e.javaClass.simpleName} ${e.message ?: ""}".take(200)) }
            val ms = System.currentTimeMillis() - t0
            // 1.7.3.6: việc YouTube chậm (≥ 4 giây) ghi vào hộp đen để biết chậm ở đâu
            if (ms >= 4000) NhatKy.tt("$ten chậm: ${ms}ms${if (kq.containsKey("loi")) " (lỗi: ${kq["loi"]})" else ""}")
            runOnUiThread { r.success(kq) }
        }.start()
    }

    // ---- 1.6.5: cửa sổ nhỏ (Picture-in-Picture) ----
    /** Trả về "ok" / "khongHoTro". Tỉ lệ khung bị giới hạn trong [1:2,39 .. 2,39:1] theo quy định của Android. */
    private fun thuNho(rong: Int, cao: Int): String {
        if (Build.VERSION.SDK_INT < 26 || !packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)) { NhatKy.tt("Máy không hỗ trợ cửa sổ nhỏ"); return "khongHoTro" }
        val r = (rong.toDouble() / cao.coerceAtLeast(1)).coerceIn(1 / 2.39, 2.39)
        val tl = android.util.Rational((r * 1000).toInt(), 1000)
        return try {
            enterPictureInPictureMode(android.app.PictureInPictureParams.Builder().setAspectRatio(tl).build())
            NhatKy.tt("Vào cửa sổ nhỏ"); "ok"
        } catch (e: Throwable) { NhatKy.loi("Cửa sổ nhỏ", e); "khongHoTro" }
    }

    /** 1.6.11 U3: lưu ảnh (mã QR ủng hộ) vào thư viện ảnh Pictures/NgheDich01. Android 10+ không cần xin quyền. */
    // ---------- 1.6.13: tiếng vỗ tay khi cảm ơn ----------
    //  CO6 máy đang im lặng / rung → không phát; phát theo âm lượng nhạc
    //  CO3 gọi dungAm hoặc phát lần mới → dừng tiếng cũ, giải phóng MediaPlayer
    private var amCamOn: android.media.MediaPlayer? = null
    //  CO8 xin quyền âm thanh tạm thời có hạ âm (lồng tiếng/nhạc đang phát nhỏ lại, không dừng); có cuộc gọi đến → tắt vỗ tay (Perplexity, ChatGPT soát)
    private var tieuDiemCamOn: android.media.AudioFocusRequest? = null
    private val ngheTieuDiem = android.media.AudioManager.OnAudioFocusChangeListener { c ->
        if (c == android.media.AudioManager.AUDIOFOCUS_LOSS || c == android.media.AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) runOnUiThread { giaiPhongAm() }
    }

    private fun xinTieuDiem(am: android.media.AudioManager, aa: android.media.AudioAttributes): Boolean =
        if (Build.VERSION.SDK_INT >= 26) {
            val y = android.media.AudioFocusRequest.Builder(android.media.AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(aa).setOnAudioFocusChangeListener(ngheTieuDiem).build()
            tieuDiemCamOn = y
            am.requestAudioFocus(y) == android.media.AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(ngheTieuDiem, android.media.AudioManager.STREAM_MUSIC, android.media.AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK) == android.media.AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        }

    private fun traTieuDiem() {
        val am = getSystemService(AUDIO_SERVICE) as android.media.AudioManager
        if (Build.VERSION.SDK_INT >= 26) tieuDiemCamOn?.let { am.abandonAudioFocusRequest(it) }
        else @Suppress("DEPRECATION") am.abandonAudioFocus(ngheTieuDiem)
        tieuDiemCamOn = null
    }

    //  CO10 bấm Đóng ngay khi vừa mở → lượt phát cũ bị huỷ, không kêu sót (DeepSeek soát)
    private val luotAm = java.util.concurrent.atomic.AtomicInteger(0)

    private fun phatAm(b: ByteArray): String {
        if (b.isEmpty()) return "khong"
        val luot = luotAm.incrementAndGet()
        val am = getSystemService(AUDIO_SERVICE) as android.media.AudioManager
        // 1.9.6 (người dùng chọn A): kêu cả khi máy để im lặng / rung — theo âm lượng nhạc, không theo chuông
        if (am.getStreamVolume(android.media.AudioManager.STREAM_MUSIC) == 0) NhatKy.tt("Cảm ơn: âm lượng nhạc đang ở 0 nên không nghe thấy")
        else if (am.ringerMode != android.media.AudioManager.RINGER_MODE_NORMAL) NhatKy.tt("Cảm ơn: máy để im lặng, vẫn phát theo âm lượng nhạc")
        val f = java.io.File(cacheDir, "tieng_cam_on.mp3")   // 1.7.4: tiếng cảm ơn mới (mp3), thay vo_tay.ogg
        if (!f.exists() || f.length() != b.size.toLong()) f.writeBytes(b)
        runOnUiThread {
            if (luot != luotAm.get()) return@runOnUiThread       // đã bị Đóng / có lượt mới
            giaiPhongAm()
            val aa = android.media.AudioAttributes.Builder().setUsage(android.media.AudioAttributes.USAGE_MEDIA)
                .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
            if (!xinTieuDiem(am, aa)) { NhatKy.tt("Cảm ơn: đang có cuộc gọi/âm thanh ưu tiên, không phát tiếng"); return@runOnUiThread }
            val mp = android.media.MediaPlayer()
            try {
                mp.setAudioAttributes(aa)
                mp.setDataSource(f.absolutePath)
                mp.setOnCompletionListener { giaiPhongAm() }
                mp.prepare(); mp.start()
                amCamOn = mp
            } catch (e: Throwable) {
                NhatKy.loi("Cảm ơn: không phát được tiếng: ${e.message}")
                try { mp.release() } catch (_: Throwable) {}   // không rò bộ giải mã
                traTieuDiem()
            }
        }
        return "ok"
    }

    /** Đóng hoạt ảnh / ra nền: huỷ cả lượt đang chờ phát. */
    private fun dungAm() {
        luotAm.incrementAndGet()
        giaiPhongAm()
    }

    private fun giaiPhongAm() {
        amCamOn?.let { mp -> try { if (mp.isPlaying) mp.stop() } catch (_: Throwable) {}; try { mp.release() } catch (_: Throwable) {} }
        amCamOn = null
        traTieuDiem()
    }

    private fun luuAnh(ten: String, b: ByteArray): String {
        if (b.isEmpty() || Build.VERSION.SDK_INT < 29) return "khong"
        val v = android.content.ContentValues().apply {
            put(android.provider.MediaStore.Images.Media.DISPLAY_NAME, ten)
            put(android.provider.MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(android.provider.MediaStore.Images.Media.RELATIVE_PATH, "Pictures/NgheDich01")
            put(android.provider.MediaStore.Images.Media.IS_PENDING, 1)              // DeepSeek soát: ghi xong mới hiện trong thư viện
        }
        val u = contentResolver.insert(android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI, v) ?: return "loi"
        val ok = try { contentResolver.openOutputStream(u)?.use { it.write(b) } != null } catch (_: Throwable) { false }
        if (!ok) { contentResolver.delete(u, null, null); return "loi" }                  // không để lại ảnh hỏng
        val xong = try { contentResolver.update(u, android.content.ContentValues().apply { put(android.provider.MediaStore.Images.Media.IS_PENDING, 0) }, null, null) > 0 } catch (_: Throwable) { false }
        if (!xong) { contentResolver.delete(u, null, null); return "loi" }        // DeepSeek soát 1.6.12.3: chưa bỏ được cờ chờ → ảnh không hiện, coi như lỗi
        NhatKy.tt("Lưu ảnh $ten (${b.size / 1024} KB)")
        return "ok"
    }

    override fun onPictureInPictureModeChanged(dangNho: Boolean, cfg: android.content.res.Configuration) {
        super.onPictureInPictureModeChanged(dangNho, cfg)
        kenh?.invokeMethod("thuNho", dangNho)
        if (!dangNho) NhatKy.tt("Ra khỏi cửa sổ nhỏ")
    }

    override fun onStart() {
        super.onStart()
        TrinhPhatGoc.vaoLai()          // 1.7.3 A1
    }

    override fun onStop() {
        super.onStop()
        // Đang ở cửa sổ nhỏ thì activity chỉ "pause", không "stop"; onStop lúc đó nghĩa là người dùng đã bấm X đóng cửa sổ nhỏ
        // → coi như ra nền: chưa bật Phát nền thì dừng tiếng (soát qua Nối: DeepSeek).
        TrinhPhatGoc.raNen(false)    // 1.7.3 A1: đang phát thì phát tiếp chỉ tiếng
        dungAm()                     // 1.6.13 CO9: khoá màn hình / ra nền → tắt tiếng vỗ tay
    }

    // ---- 1.6.0: nhận link chia sẻ từ YouTube ----
    private var kenh: MethodChannel? = null
    private var linkCho: String? = null

    /** App đang mở mà được chia sẻ thêm link → báo giao diện ngay; app mới mở → giao diện tự hỏi "linkChiaSe". */
    private fun nhanChiaSe(i: Intent?, baoGiaoDien: Boolean) {
        if (i?.action != Intent.ACTION_SEND) return
        val chu = i.getStringExtra(Intent.EXTRA_TEXT) ?: return
        i.action = null                                               // xoay màn hình không nhận lại lần nữa
        val id = PhuDeYoutube.layId(chu)
        NhatKy.tt("Nhận chia sẻ: ${if (id != null) "video $id" else "không phải link YouTube (${chu.length} ký tự)"}")
        linkCho = chu
        if (baoGiaoDien) kenh?.invokeMethod("coLinkMoi", null)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        nhanChiaSe(intent, baoGiaoDien = true)
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        if (!DichService.dangChay) DocDich.khoiPhucNeuCan(this)   // lần trước tắt đột ngột giữa lúc lồng tiếng
        // 1.7.3 A4: đang phát video thì giữ màn hình sáng, dừng thì trả lại cho máy
        TrinhPhatGoc.doiChay = { chay -> runOnUiThread {
            if (chay) window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            else window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } }
    }


    private var ttsThu: android.speech.tts.TextToSpeech? = null

    /** Nghe thử giọng đọc. Trả về: ok / thieuGiong / khongCo. */
    private fun thuGiongDoc(ngonNgu: String, tocDo: Float, r: MethodChannel.Result) {
        ttsThu?.shutdown()
        ttsThu = DocDich.taoTts(this) { t, st ->
            runOnUiThread {
                if (t == null || st != android.speech.tts.TextToSpeech.SUCCESS) { NhatKy.loi("Thử giọng: không khởi động $st"); r.success("khongCo"); return@runOnUiThread }
                val kq = t.setLanguage(java.util.Locale.forLanguageTag(ngonNgu))
                NhatKy.tt("Thử giọng: máy=${t.defaultEngine} google=${DocDich.coGoogleTts(this)} ngôn ngữ=$ngonNgu kết quả=$kq")
                if (kq == android.speech.tts.TextToSpeech.LANG_MISSING_DATA || kq == android.speech.tts.TextToSpeech.LANG_NOT_SUPPORTED) { r.success("thieuGiong"); return@runOnUiThread }
                t.setAudioAttributes(DocDich.thuocTinh("giam"))
                t.setSpeechRate(tocDo)
                val mau = mapOf("vi" to "Xin chào, đây là giọng đọc bản dịch.", "en" to "Hello, this is the translation voice.")
                t.speak(mau[ngonNgu] ?: mau["en"], android.speech.tts.TextToSpeech.QUEUE_FLUSH, null, "thu")
                r.success("ok")
            }
        }
    }

    /** 1.7.3 B11: đọc một từ / câu ngắn (phát âm). */
    private fun docTu(chu: String, ngonNgu: String) {
        val t0 = ttsThu
        val noi = { t: android.speech.tts.TextToSpeech ->
            t.setLanguage(java.util.Locale.forLanguageTag(ngonNgu)); t.setSpeechRate(0.9f)
            t.speak(chu.take(200), android.speech.tts.TextToSpeech.QUEUE_FLUSH, null, "tu")
        }
        if (t0 != null) { noi(t0); return }
        ttsThu = DocDich.taoTts(this) { t, st -> runOnUiThread { if (t != null && st == android.speech.tts.TextToSpeech.SUCCESS) noi(t) else NhatKy.loi("Phát âm: không khởi động $st") } }
    }

    /** Mở trang cài giọng đọc (Dịch vụ lời nói của Google). */
    private fun caiGiongDoc() {
        NhatKy.tt("Mở cài giọng đọc, có Google TTS=${DocDich.coGoogleTts(this)}")
        val ds = listOf(
            if (DocDich.coGoogleTts(this)) Intent(android.speech.tts.TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA).setPackage(DocDich.GOOGLE_TTS) else null,
            Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=${DocDich.GOOGLE_TTS}")),
            Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=${DocDich.GOOGLE_TTS}")),
        )
        for (i in ds.filterNotNull()) {
            try { startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); return } catch (e: Exception) { NhatKy.loi("Mở ${i.action}", e) }
        }
    }

    override fun onDestroy() { TrinhPhatGoc.doiChay = null; ttsThu?.shutdown(); ttsThu = null; mpThu?.release(); mpThu = null; dungAm(); super.onDestroy() }

    private fun tra(s: String) { choKetQua?.success(s); choKetQua = null; choThamSo = null }
}
