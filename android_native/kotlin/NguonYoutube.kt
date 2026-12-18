package com.dichsongngu.dich_song_ngu

// NGUỒN YOUTUBE (1.6.5): tìm kiếm, gợi ý, thịnh hành, lấy luồng phát — dùng NewPipe Extractor
// (github.com/TeamNewPipe/NewPipeExtractor, GPL-3.0), không cần khoá, không quảng cáo. Phần này không dùng gì của Android
// nên chạy kiểm tra trên máy tính được (NguonYoutubeTest, gọi YouTube thật).
//
// LỖI DỰ KIẾN (mỗi lỗi một mã, ghi vào hộp đen khi gặp):
//  Y1 mạng lỗi / YouTube chặn (429, captcha) → báo lỗi bằng lời, KHÔNG văng app; màn phát chuyển sang trình phát chính thức
//  Y2 link dán vào có dạng lạ (youtu.be, shorts, m.youtube, có &t=) → vẫn lấy đúng mã video 11 ký tự
//  Y3 video có nhiều tiếng (YouTube tự lồng tiếng) → luôn chọn tiếng GỐC, không lấy tiếng lồng
//  Y4 không có luồng hình riêng ≤ 720p → lấy luồng gộp (hình + tiếng); không có gì → lỗi để dùng trình phát chính thức
//  Y5 trang sau của kết quả tìm / thịnh hành: giữ "mã trang" trong bộ nhớ, mã hết hạn → trả danh sách rỗng, không lỗi
//  Y6 video trực tiếp (live) → 1.7.7: phát bằng HLS (Phat.hls), không có HLS thì báo lỗi để dùng trình phát chính thức
//  Y7 gọi lần đầu từ nhiều luồng cùng lúc → chỉ khởi động NewPipe một lần
//  Y8 (1.6.6) thông tin video (kênh, video liên quan) dùng lại kết quả vừa lấy khi mở trình phát → không gọi YouTube 2 lần
//  Y9 (1.6.6) trang kênh: tab "videos"; kênh không có tab đó → tab đầu tiên
//  Y10 (1.6.6) đoạn tài trợ (SponsorBlock): mạng lỗi / video chưa ai đánh dấu → danh sách rỗng, không lỗi
//  Y11 (1.6.6.1) Shorts: đánh dấu "ngan" (NewPipe báo là Shorts, hoặc dài ≤ 60 giây) để giao diện ẩn được
//  Y12 (1.6.6.1) lượt thích / không thích (Return YouTube Dislike): lỗi → null, giao diện không hiện
//  Y13 (1.6.6.1) DeArrow — ĐÃ BỎ ở 1.6.14 (dữ liệu phi thương mại, người dùng chọn bỏ)
//      (votes ≥ 0, không bị khoá ngược); tiêu đề có ">" ở đầu = tự viết hoa kiểu thường → bỏ dấu ">"
import org.schabi.newpipe.extractor.InfoItem
import org.schabi.newpipe.extractor.MediaFormat
import org.schabi.newpipe.extractor.NewPipe
import org.schabi.newpipe.extractor.Page
import org.schabi.newpipe.extractor.ServiceList
import org.schabi.newpipe.extractor.downloader.Downloader
import org.schabi.newpipe.extractor.downloader.Request
import org.schabi.newpipe.extractor.downloader.Response
import org.schabi.newpipe.extractor.exceptions.ReCaptchaException
import org.schabi.newpipe.extractor.kiosk.KioskInfo
import org.schabi.newpipe.extractor.localization.ContentCountry
import org.schabi.newpipe.extractor.localization.Localization
import org.schabi.newpipe.extractor.search.SearchInfo
import org.schabi.newpipe.extractor.services.youtube.dashmanifestcreators.YoutubeProgressiveDashManifestCreator
import org.schabi.newpipe.extractor.stream.AudioStream
import org.schabi.newpipe.extractor.stream.AudioTrackType
import org.schabi.newpipe.extractor.stream.DeliveryMethod
import org.schabi.newpipe.extractor.stream.StreamInfo
import org.schabi.newpipe.extractor.stream.StreamInfoItem
import org.schabi.newpipe.extractor.stream.StreamType
import org.schabi.newpipe.extractor.stream.VideoStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicInteger

object NguonYoutube {
    const val UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:153.0) Gecko/20100101 Firefox/153.0"
    const val CAO_TOI_DA = 720
    /** 1.7.3 A6: độ nét người dùng chọn khi xem (0 = tự động: cao nhất tới 1080p). Tải về luôn khoá 720p (TaiVideo). */
    @Volatile var caoChon = 0
    const val CAO_TU_DONG = 1080

    /** Tải trang cho NewPipe bằng HttpURLConnection (không thêm thư viện). */
    class TaiTrang : Downloader() {
        override fun execute(r: Request): Response {
            // 1.7.6 tài khoản: gửi kèm cookie khi được phép (TaiKhoanYt TK1–TK3); bị từ chối → gửi lại không cookie (TK4)
            val tk = TaiKhoanYt.dauThem(r.url())
            if (tk.isEmpty()) return goi(r, emptyMap())
            val kq = goi(r, tk)
            if (kq.responseCode() in setOf(400, 401, 403)) {
                NhatKy.tt("Tài khoản: máy chủ từ chối (${kq.responseCode()}) → gửi lại không tài khoản")
                return goi(r, emptyMap())
            }
            return kq
        }

        private fun goi(r: Request, them: Map<String, String>): Response {
            val t0 = System.currentTimeMillis()
            val c = URL(r.url()).openConnection() as HttpURLConnection
            try {
                c.connectTimeout = 15_000; c.readTimeout = 20_000
                c.requestMethod = r.httpMethod()
                c.setRequestProperty("User-Agent", UA)
                r.headers().forEach { (k, ds) -> c.setRequestProperty(k, ds.joinToString(", ")) }
                them.forEach { (k, v) -> c.setRequestProperty(k, v) }   // TK5: không ghi giá trị này ra đâu cả
                val gui = LocTim.sua(r.url(), r.dataToSend())   // 1.7.3.8: bộ lọc tìm → thay "params" của lượt tìm đầu
                gui?.let { b -> c.doOutput = true; c.outputStream.use { it.write(b) } }
                val ma = c.responseCode
                if (ma == 429) throw ReCaptchaException("Máy chủ video tạm chặn (429)", r.url())    // Y1
                val than = (if (ma >= 400) c.errorStream else c.inputStream)?.bufferedReader()?.use { it.readText() } ?: ""
                // 1.7.3.7: mạng chậm → ghi tốc độ thật vào hộp đen (biết là do mạng hay do YouTube)
                val ms = System.currentTimeMillis() - t0
                if (ms >= 3000) {
                    val kb = than.length / 1024
                    NhatKy.tt("Mạng tới ${URL(r.url()).host}: ${kb} KB trong ${ms / 1000}s (${if (ms > 0) kb * 1000 / ms else 0} KB/s), mã $ma")
                }
                val dau = c.headerFields.filterKeys { it != null }
                return Response(ma, c.responseMessage ?: "", dau, than, c.url.toString())
            } finally { c.disconnect() }
        }
    }

    @Volatile private var daBat = false
    @Synchronized fun bat() {                                                       // Y7
        if (daBat) return
        NewPipe.init(TaiTrang(), Localization("vi", "VN"), ContentCountry("VN"))
        // 1.7.4.1 chống chặn (hướng A): gửi kèm poToken từ BotGuard khi lấy luồng video
        org.schabi.newpipe.extractor.services.youtube.extractors.YoutubeStreamExtractor.setPoTokenProvider(ChongChan)
        daBat = true
    }

    private val yt get() = ServiceList.YouTube

    // ---------- Y2: mã video từ link ----------
    private val MA = Regex("""(?:v=|/shorts/|youtu\.be/|/embed/|/live/|/v/)([A-Za-z0-9_-]{11})""")
    fun maVideo(chu: String): String? {
        val s = chu.trim()
        if (Regex("^[A-Za-z0-9_-]{11}$").matches(s)) return s
        return MA.find(s)?.groupValues?.get(1)
    }

    // ---------- danh sách video ----------
    data class Muc(val id: String, val ten: String, val kenh: String, val luotXem: Long, val luc: String, val giay: Long, val anh: String, val ngan: Boolean = false, val kenhUrl: String = "", val live: Boolean = false) {
        fun map(): Map<String, Any?> = mapOf("id" to id, "ten" to ten, "kenh" to kenh, "xem" to luotXem, "luc" to luc, "giay" to giay, "anh" to anh, "ngan" to ngan, "kenhUrl" to kenhUrl, "live" to live)
    }
    data class Trang(val muc: List<Muc>, val tiep: String?)

    private val trangSau = ConcurrentHashMap<String, Pair<Any, Page>>()            // Y5: mã trang → (truy vấn hoặc url kiosk, trang)
    private val dem = AtomicInteger()
    private fun giuTrang(khoa: Any, p: Page?): String? {
        if (p == null) return null
        if (trangSau.size > 50) trangSau.clear()
        val ma = "t" + dem.incrementAndGet(); trangSau[ma] = khoa to p; return ma
    }

    private fun anhNho(ds: List<org.schabi.newpipe.extractor.Image>): String =
        ds.filter { it.height in 1..400 }.maxByOrNull { it.height }?.url ?: ds.firstOrNull()?.url ?: ""

    private fun doi(ds: List<InfoItem>): List<Muc> = ds.filterIsInstance<StreamInfoItem>()
        .filter { it.streamType == StreamType.VIDEO_STREAM || it.streamType == StreamType.POST_LIVE_STREAM || it.streamType == StreamType.LIVE_STREAM }
        .mapNotNull { v -> maVideo(v.url)?.let { Muc(it, v.name, v.uploaderName ?: "", v.viewCount, lucViet(v.textualUploadDate ?: ""), v.duration, anhNho(v.thumbnails),
                (try { v.isShortFormContent } catch (_: Throwable) { false }) || v.duration in 1..60 || "/shorts/" in v.url,
                v.uploaderUrl ?: "", live = v.streamType == StreamType.LIVE_STREAM) } }   // Y11; kenhUrl cho Clip (1.7.3.1); 1.7.7 live

    private val DON_VI = mapOf("second" to "giây", "minute" to "phút", "hour" to "giờ", "day" to "ngày", "week" to "tuần", "month" to "tháng", "year" to "năm")
    /** "3 days ago" → "3 ngày trước"; "Streamed 2 hours ago" → "Phát trực tiếp 2 giờ trước"; dạng khác giữ nguyên. */
    fun lucViet(s: String): String {
        lucTuNgay(s)?.let { return it }   // 1.7.4.1: ngày dạng 2026-12-04T02:02:05-08:00 → "3 ngày trước"
        val m = Regex("""^(Streamed )?(\d+) (second|minute|hour|day|week|month|year)s? ago$""").find(s.trim()) ?: return s
        return (if (m.groupValues[1].isNotEmpty()) "Phát trực tiếp " else "") + m.groupValues[2] + " " + DON_VI[m.groupValues[3]] + " trước"
    }

    /** Ngày ISO (có hoặc không có giờ) → "x phút/giờ/ngày/tuần/tháng/năm trước". Không phải ngày ISO → null. */
    fun lucTuNgay(s: String, bayGio: java.time.Instant = java.time.Instant.now()): String? {
        val t = s.trim()
        if (!Regex("""^\d{4}-\d{2}-\d{2}""").containsMatchIn(t)) return null
        val luc = try { java.time.OffsetDateTime.parse(t).toInstant() } catch (_: Exception) {
            try { java.time.LocalDate.parse(t.take(10)).atStartOfDay(java.time.ZoneOffset.UTC).toInstant() } catch (_: Exception) { return null }
        }
        val giay = java.time.Duration.between(luc, bayGio).seconds.coerceAtLeast(0)
        val (so, dv) = when {
            giay < 3600 -> maxOf(1, giay / 60) to "phút"
            giay < 86400 -> giay / 3600 to "giờ"
            giay < 7 * 86400 -> giay / 86400 to "ngày"
            giay < 30 * 86400 -> giay / (7 * 86400) to "tuần"
            giay < 365 * 86400 -> giay / (30 * 86400) to "tháng"
            else -> giay / (365 * 86400) to "năm"
        }
        return "$so $dv trước"
    }

    fun timKiem(q: String, maTrang: String? = null): Trang {
        bat()
        if (maTrang != null) {
            val (k, p) = trangSau[maTrang] ?: return Trang(emptyList(), null)
            val r = SearchInfo.getMoreItems(yt, k as org.schabi.newpipe.extractor.linkhandler.SearchQueryHandler, p)
            return Trang(doi(r.items), giuTrang(k, r.nextPage))
        }
        val (qh, r, _) = timNho(q, listOf("videos"), null)
        return Trang(doi(r.relatedItems), giuTrang(qh, r.nextPage)).also { t -> taiSan(t.muc.filter { !it.live }.map { it.id }) }
    }

    // 1.9.7 TÌM BỊ CHẶN TUỔI (hộp đen 18/12: "lĩnh nam chích quái" 0 kết quả, YouTube trên điện thoại vẫn ra):
    //  khi chưa đăng nhập, YouTube trả NGẪU NHIÊN trang "Confirm your age / These results may be inappropriate"
    //  thay cho kết quả (đo 18/12: ~60% lượt với từ khoá này, mọi client WEB/MWEB/ANDROID như nhau) → NewPipe báo
    //  NothingFoundException, 0 video. Mỗi lượt độc lập nên thử lại là cách chắc nhất.
    //  TB1 đã đăng nhập Google (mà chưa bật "Luôn dùng") → lượt 2 dùng tài khoản (YouTube không hỏi tuổi người đã đăng nhập)
    //  TB2 tối đa 6 lượt, xen kẽ có dấu / không dấu (hai lượt bị chặn độc lập)   TB3 vẫn bị → loi "chanTuoi" để giao diện báo đúng
    fun biChanTuoi(r: SearchInfo) = r.relatedItems.isEmpty() && r.errors.any { it.javaClass.simpleName == "NothingFoundException" }

    fun boDauTim(s: String): String = java.text.Normalizer.normalize(s, java.text.Normalizer.Form.NFD)
        .replace(Regex("\\p{Mn}+"), "").replace('đ', 'd').replace('Đ', 'D')

    @Volatile var choThuLai = 250L   // bài kiểm tra đặt 0
    private val khoaTaiKhoan = Any()
    private val boTim = java.util.concurrent.Executors.newFixedThreadPool(3) { r -> Thread(r, "timSongSong").apply { isDaemon = true } }

    // 1.9.8 TB5: nhớ kết quả tìm 5 phút (tìm lại, quay lại trang tìm → ra ngay). Không nhớ lượt bị đòi xác nhận tuổi.
    private class DaTim(val luc: Long, val qh: org.schabi.newpipe.extractor.linkhandler.SearchQueryHandler, val r: SearchInfo)
    private val nhoTim = object : LinkedHashMap<String, DaTim>(16, 0.75f, true) {
        override fun removeEldestEntry(e: MutableMap.MutableEntry<String, DaTim>?) = size > 20
    }
    @Volatile var nhoTimMs = 5 * 60_000L   // bài kiểm tra đặt 0 để luôn tìm mới
    private fun timNho(q: String, loai: List<String>, sp: String?): Triple<org.schabi.newpipe.extractor.linkhandler.SearchQueryHandler, SearchInfo, Boolean> {
        val khoa = "$q\u0000${loai.joinToString()}\u0000${sp ?: ""}"
        val t0 = System.currentTimeMillis()
        synchronized(nhoTim) { nhoTim[khoa]?.takeIf { t0 - it.luc < nhoTimMs } }?.let { NhatKy.tt("Tìm: lấy kết quả đã nhớ (0ms)"); return Triple(it.qh, it.r, false) }
        val kq = timDau(q, loai, sp)
        NhatKy.tt("Tìm xong sau ${System.currentTimeMillis() - t0}ms: ${kq.second.relatedItems.size} mục")
        if (!kq.third && kq.second.relatedItems.isNotEmpty()) synchronized(nhoTim) { nhoTim[khoa] = DaTim(t0, kq.first, kq.second) }
        return kq
    }

    private fun timDau(q: String, loai: List<String>, sp: String?): Triple<org.schabi.newpipe.extractor.linkhandler.SearchQueryHandler, SearchInfo, Boolean> {
        fun mot(qq: String, taiKhoan: Boolean = false): Pair<org.schabi.newpipe.extractor.linkhandler.SearchQueryHandler, SearchInfo> {
            val qh = yt.searchQHFactory.fromQuery(qq, loai, "")
            if (!taiKhoan) { LocTim.dat(sp); try { return qh to SearchInfo.getInfo(yt, qh) } finally { LocTim.dat(null) } }
            // cờ "thu" dùng chung toàn app → mỗi lúc chỉ một lượt tìm bằng tài khoản, trả lại đúng giá trị cũ (soát chéo DeepSeek 18/12)
            synchronized(khoaTaiKhoan) {
                val cu = TaiKhoanYt.thu
                TaiKhoanYt.thu = true
                LocTim.dat(sp)
                try { return qh to SearchInfo.getInfo(yt, qh) } finally { LocTim.dat(null); TaiKhoanYt.thu = cu }
            }
        }
        var kq = mot(q)
        if (!biChanTuoi(kq.second)) return Triple(kq.first, kq.second, false)
        val kd = boDauTim(q)
        var con = 5                                                                                     // tổng tối đa 6 lượt như trước
        if (TaiKhoanYt.coDangNhap() && !TaiKhoanYt.luon) {                                              // TB1: chạy riêng (cờ tài khoản dùng chung)
            con--
            val k = mot(q, true)
            if (!biChanTuoi(k.second)) { NhatKy.tt("Tìm: YouTube đòi xác nhận tuổi → lượt tài khoản Google ra kết quả"); return Triple(k.first, k.second, false) }
            kq = k
        }
        // TB2 (1.9.8 TB4): các lượt ẩn danh chạy SONG SONG từng đợt tối đa 3, lượt nào ra kết quả trước thì lấy ngay
        val an = List(con) { i -> if (kd != q && i % 2 == 0) kd else q }
        var daChay = 0
        for ((d, dot) in an.chunked(3).withIndex()) {
            if (d > 0 && choThuLai > 0) Thread.sleep(choThuLai * 2)                                     // đợt sau giãn ra: lượt bị chặn hay đi thành chùm
            val cs = java.util.concurrent.ExecutorCompletionService<Pair<org.schabi.newpipe.extractor.linkhandler.SearchQueryHandler, SearchInfo>>(boTim)
            val fs = dot.map { qq -> cs.submit { mot(qq) } }
            var loiDau: Throwable? = null
            var coKq = false
            try {
                repeat(fs.size) {
                    val k = try { cs.take().get() } catch (e: java.util.concurrent.ExecutionException) { loiDau = loiDau ?: e.cause; null }
                    if (k != null) {
                        coKq = true
                        if (!biChanTuoi(k.second)) {
                            NhatKy.tt("Tìm: YouTube đòi xác nhận tuổi → đợt ${d + 1} (${dot.size} lượt cùng lúc) ra kết quả")
                            return Triple(k.first, k.second, false)
                        }
                        kq = k
                    }
                }
            } finally { fs.forEach { it.cancel(true) } }
            daChay += dot.size
            if (!coKq && loiDau != null) throw loiDau!!                                                 // cả đợt lỗi mạng → báo lỗi như trước
        }
        NhatKy.tt("Tìm: YouTube đòi xác nhận tuổi cả ${daChay + 1 + (5 - con)} lượt")
        return Triple(kq.first, kq.second, true)                                                       // TB3
    }

    /** 1.7.3.8 (1–5): tìm có bộ lọc của chính YouTube (mã sp). Trả cả video, kênh, danh sách phát. */
    fun timLoc(q: String, loc: Map<String, Any?>?, maTrang: String? = null): Map<String, Any?> {
        bat()
        var chan = false
        val (items, tiep) = if (maTrang != null) {
            val (k, p) = trangSau[maTrang] ?: return mapOf("muc" to emptyList<Any>(), "kenh" to emptyList<Any>(), "ds" to emptyList<Any>(), "tiep" to null)
            val r = SearchInfo.getMoreItems(yt, k as org.schabi.newpipe.extractor.linkhandler.SearchQueryHandler, p)
            r.items to giuTrang(k, r.nextPage)
        } else {
            val (qh, r, c) = timNho(q, listOf("all"), LocTim.ma(loc))   // 1.9.7: chống trang đòi xác nhận tuổi
            chan = c
            r.relatedItems to giuTrang(qh, r.nextPage)
        }
        val kenh = items.filterIsInstance<org.schabi.newpipe.extractor.channel.ChannelInfoItem>().map {
            mapOf("url" to it.url, "ten" to it.name, "anh" to anhNho(it.thumbnails), "sub" to it.subscriberCount, "so" to it.streamCount)
        }
        if (chan) return mapOf("muc" to emptyList<Any>(), "kenh" to emptyList<Any>(), "ds" to emptyList<Any>(), "tiep" to null, "loi" to "chanTuoi")
        val muc = doiCoTruc(items).distinctBy { it["id"] }
        if (maTrang == null) taiSan(muc.filter { it["live"] != true && it["truc"] != true }.mapNotNull { it["id"] as? String })   // TS1
        return mapOf("muc" to muc, "kenh" to kenh, "ds" to doiDs(items), "tiep" to tiep)
    }

    /** 1.7.3.8 (16): ảnh xem trước khi kéo thanh tua (bảng ảnh nhỏ của YouTube). Lấy bộ nét nhất ≤ 180px. */
    fun anhTua(id: String): Map<String, Any?> {
        bat()
        val fs = info(id).previewFrames
        val f = fs.filter { it.frameWidth <= 180 }.maxByOrNull { it.frameWidth } ?: fs.firstOrNull() ?: return mapOf("co" to false)
        return mapOf("co" to true, "urls" to f.urls, "rong" to f.frameWidth, "cao" to f.frameHeight, "x" to f.framesPerPageX, "y" to f.framesPerPageY,
            "tong" to f.totalCount, "msMoi" to f.durationPerFrame)
    }

    fun goiY(q: String): List<String> { bat(); return yt.suggestionExtractor.suggestionList(q) }

    /** Thịnh hành: thử lần lượt các mục của YouTube (YouTube đổi trang Thịnh hành năm 2025), mục nào có video thì dùng. */
    fun thinhHanh(maTrang: String? = null): Trang {
        bat()
        if (maTrang != null) {
            val (k, p) = trangSau[maTrang] ?: return Trang(emptyList(), null)
            val r = KioskInfo.getMoreItems(yt, k as String, p)
            return Trang(doi(r.items), giuTrang(k, r.nextPage))
        }
        val ds = yt.kioskList
        val thu = (listOf("Trending", "trending_podcasts_episodes", ds.defaultKioskId) + ds.availableKiosks).distinct().filter { it in ds.availableKiosks && it != "live" }
        var loi: Throwable? = null
        for (id in thu) try {
            val url = ds.getListLinkHandlerFactoryByType(id).fromId(id).url
            val r = KioskInfo.getInfo(yt, url)
            val m = doi(r.relatedItems)
            if (m.isNotEmpty()) return Trang(m, giuTrang(url, r.nextPage))
        } catch (e: Throwable) { loi = e }
        loi?.let { throw it }
        return Trang(emptyList(), null)
    }

    // ---------- luồng phát ----------
    /** Một luồng đã chọn. dash = bản kê DASH tự dựng (tua nhanh, không bị bóp tốc độ); null = phát thẳng url. */
    data class Luong(val url: String, val dash: String?, val moTa: String)
    data class Phat(val id: String, val ten: String, val kenh: String, val giay: Long, val anh: String, val hinh: Luong?, val tieng: Luong?, val gop: Luong?,
                    val doNet: List<Int> = emptyList(), val cao: Int = 0, val hls: String? = null,
                    val hinhAvc: Luong? = null, val tiengAac: Luong? = null) {   // 1.9.1: TV DLNA ghép TS (H.264 + AAC)
        fun moTa() = "hình ${hinh?.moTa ?: "-"}, tiếng ${tieng?.moTa ?: "-"}, gộp ${gop?.moTa ?: "-"}"
    }

    private fun dash(s: org.schabi.newpipe.extractor.stream.Stream, giay: Long): String? = try {
        if (s.deliveryMethod == DeliveryMethod.PROGRESSIVE_HTTP && s.itagItem != null)
            YoutubeProgressiveDashManifestCreator.fromProgressiveStreamingUrl(s.content, s.itagItem!!, giay) else null
    } catch (_: Throwable) { null }

    /** Y3: tiếng gốc trước; trong đó ưu tiên m4a (máy nào cũng giải được), bitrate cao. */
    fun chonTieng(ds: List<AudioStream>): AudioStream? {
        val ok = ds.filter { it.deliveryMethod == DeliveryMethod.PROGRESSIVE_HTTP }
        val goc = ok.filter { it.audioTrackType == null || it.audioTrackType == AudioTrackType.ORIGINAL }.ifEmpty { ok }
        return goc.sortedWith(compareByDescending<AudioStream> { it.format == MediaFormat.M4A }.thenByDescending { it.averageBitrate }).firstOrNull()
    }

    /** Hình riêng ≤ caoToiDa: cao nhất, cùng độ cao thì bitrate cao nhất (1.7.3 A6), rồi ưu tiên mp4. */
    fun chonHinh(ds: List<VideoStream>, caoToiDa: Int = CAO_TOI_DA, hdr: Boolean = uuTienHdr && mayHdr): VideoStream? =
        ds.filter { it.isVideoOnly && it.deliveryMethod == DeliveryMethod.PROGRESSIVE_HTTP && it.height in 1..caoToiDa && (hdr || !laHdr(it.itagItem?.id ?: 0)) }
            .sortedWith(compareByDescending<VideoStream> { it.height }.thenByDescending { hdr && laHdr(it.itagItem?.id ?: 0) }
                .thenByDescending { it.bitrate }.thenByDescending { it.format == MediaFormat.MPEG_4 }).firstOrNull()

    /** 1.9.0 G2: luồng HDR (VP9.2 330–337, AV1 694–702). Tắt Ưu tiên HDR hoặc máy không có HDR → không chọn (tránh màu nhạt / màn đen). */
    fun laHdr(itag: Int) = itag in 330..337 || itag in 694..702
    @Volatile var uuTienHdr = true
    @Volatile var mayHdr = false

    /** 1.7.3 A6: các độ nét video có (cao nhất trước, không trùng). */
    fun dsDoNet(ds: List<VideoStream>): List<Int> =
        ds.filter { it.isVideoOnly && it.deliveryMethod == DeliveryMethod.PROGRESSIVE_HTTP && it.height > 0 }.map { it.height }.distinct().sortedDescending()

    /** 1.7.3 D1: hình để TẢI: avc1 (H.264, MediaMuxer ghép được) cao nhất ≤ 720p. */
    fun chonHinhTai(ds: List<VideoStream>): VideoStream? =
        ds.filter { it.isVideoOnly && it.deliveryMethod == DeliveryMethod.PROGRESSIVE_HTTP && it.height in 1..CAO_TOI_DA &&
                it.format == MediaFormat.MPEG_4 && (it.codec ?: "").startsWith("avc") }
            .sortedWith(compareByDescending<VideoStream> { it.height }.thenByDescending { it.bitrate }).firstOrNull()

    /** 1.7.3 D3: tiếng để tải: m4a (AAC) tốt nhất. */
    fun chonTiengTai(ds: List<AudioStream>): AudioStream? =
        ds.filter { it.deliveryMethod == DeliveryMethod.PROGRESSIVE_HTTP && it.format == MediaFormat.M4A &&
                (it.audioTrackType == null || it.audioTrackType == AudioTrackType.ORIGINAL) }.maxByOrNull { it.averageBitrate }
            ?: ds.filter { it.deliveryMethod == DeliveryMethod.PROGRESSIVE_HTTP && it.format == MediaFormat.M4A }.maxByOrNull { it.averageBitrate }

    // ---------- Y8: thông tin video + video liên quan ----------
    private val boNho = object : LinkedHashMap<String, Pair<Long, StreamInfo>>(16, 0.75f, true) {
        override fun removeEldestEntry(e: MutableMap.MutableEntry<String, Pair<Long, StreamInfo>>?) = size > 8
    }
    @Synchronized private fun ghiNho(id: String, i: StreamInfo) { boNho[id] = System.currentTimeMillis() to i }
    @Synchronized private fun docNho(id: String): StreamInfo? = boNho[id]?.takeIf { System.currentTimeMillis() - it.first < 30 * 60_000 }?.second
    /** 1.7.3 D: cho TaiVideo dùng chung bộ nhớ đệm. */
    fun layInfo(id: String): StreamInfo { bat(); return info(id) }
    /** 1.9.5: lấy mới (bỏ bộ nhớ đệm) — dùng khi đường dẫn cũ bị 403 lúc tải. */
    fun layInfoMoi(id: String): StreamInfo { bat(); return StreamInfo.getInfo(yt, "https://www.youtube.com/watch?v=$id").also { ghiNho(id, it) } }
    /** 1.9.8 DL1: mọi link luồng mới của video (để đổi link khi đang phát bị 403). */
    fun dsLinkMoi(id: String): List<String> = layInfoMoi(id).let { i -> (i.videoOnlyStreams + i.audioStreams + i.videoStreams).map { it.content } }
    private fun info(id: String): StreamInfo = docNho(id) ?: StreamInfo.getInfo(yt, "https://www.youtube.com/watch?v=$id").also { ghiNho(id, it) }

    fun khoiDong() { val t0 = System.currentTimeMillis(); bat(); NhatKy.tt("Khởi động thư viện video: ${System.currentTimeMillis() - t0}ms") }
    /** Tải sẵn thông tin một video (bỏ qua nếu đã có trong bộ nhớ đệm). Lỗi không sao: lần mở thật sẽ tải lại. */
    fun chuanBi(id: String) {
        if (id.length != 11) return
        sanLuong[id]?.let { if (System.currentTimeMillis() - it.first < SAN_MS) return }
        bat(); val t0 = System.currentTimeMillis()
        try {
            val i = StreamInfo.getInfo(yt, "https://www.youtube.com/watch?v=$id").also { ghiNho(id, it) }
            if (sanLuong.size > 12) sanLuong.clear()
            sanLuong[id] = System.currentTimeMillis() to i
            NhatKy.tt("Chuẩn bị trước $id: ${System.currentTimeMillis() - t0}ms")
        } catch (e: Throwable) { NhatKy.tt("Chuẩn bị trước $id lỗi: ${e.javaClass.simpleName}") }
    }

    // 1.9.8 TS1: thông tin video tải sẵn (video kế tiếp, 2 video đầu kết quả tìm) được lần mở ĐẦU TIÊN dùng luôn → bấm là phát,
    //  không chờ lấy thông tin. Chỉ dùng MỘT lần: lần mở lại (đổi độ nét, G6 sau 403) luôn lấy mới.
    const val SAN_MS = 4 * 60_000L
    private val sanLuong = ConcurrentHashMap<String, Pair<Long, StreamInfo>>()
    private val boSan = java.util.concurrent.Executors.newSingleThreadExecutor { r -> Thread(r, "taiSan").apply { isDaemon = true; priority = Thread.MIN_PRIORITY } }
    @Volatile var taiSanBat = true   // bài kiểm tra đặt false
    /** Tải sẵn nền vài video đầu (không chặn, lỗi bỏ qua). */
    fun taiSan(ids: List<String>) {
        if (!taiSanBat) return
        for (id in ids.distinct().take(2)) boSan.execute { chuanBi(id) }
    }

    fun thongTin(id: String): Map<String, Any?> {
        bat()
        val i = info(id)
        return mapOf("moTa" to moTaChu(i.description?.content() ?: "", i.description?.type() == org.schabi.newpipe.extractor.stream.Description.Type.HTML), "luc" to lucViet(i.textualUploadDate ?: ""),
            "chuong" to i.streamSegments.map { mapOf("ms" to it.startTimeSeconds * 1000L, "ten" to it.title) },
            "thich" to i.likeCount, "the" to i.tags.take(6), "id" to id, "ten" to i.name, "kenh" to (i.uploaderName ?: ""), "kenhUrl" to (i.uploaderUrl ?: ""),
            "kenhAnh" to anhNho(i.uploaderAvatars), "kenhSub" to i.uploaderSubscriberCount, "giay" to i.duration,
            "xem" to i.viewCount, "anh" to anhNho(i.thumbnails), "lienQuan" to doi(i.relatedItems).map { it.map() })
    }

    /** 1.7.3 B5: mô tả về chữ thường (mô tả YouTube có thể là HTML: <br>, <a>…). */
    fun moTaChu(noiDung: String, laHtml: Boolean): String {
        if (!laHtml) return noiDung.trim()
        return noiDung.replace(Regex("(?i)<br\\s*/?>"), "\n").replace(Regex("<[^>]+>"), "")
            .replace("&amp;", "&").replace("&quot;", "\"").replace("&#39;", "'").replace("&lt;", "<").replace("&gt;", ">").replace("&nbsp;", " ").trim()
    }

    // ---------- 1.7.3 B10: bình luận ----------
    private val trangBl = java.util.concurrent.ConcurrentHashMap<String, Pair<String, Page>>()
    fun binhLuan(id: String, maTrang: String? = null): Map<String, Any?> {
        bat()
        val url = "https://www.youtube.com/watch?v=$id"
        val (ds, tiep, tat) = if (maTrang == null) {
            val c = org.schabi.newpipe.extractor.comments.CommentsInfo.getInfo(yt, url)
            Triple(c.relatedItems, c.nextPage, c.isCommentsDisabled)
        } else {
            val (u, pg) = trangBl[maTrang] ?: throw IllegalStateException("hết hạn trang bình luận")
            val c = org.schabi.newpipe.extractor.comments.CommentsInfo.getMoreItems(yt, u, pg)
            Triple(c.items, c.nextPage, false)
        }
        val ma = tiep?.let { val k = "bl" + System.nanoTime(); trangBl[k] = url to it; k }
        return mapOf("tat" to tat, "tiep" to ma, "ds" to ds.map { c ->
            mapOf("ten" to (c.uploaderName ?: ""), "anh" to anhNho(c.uploaderAvatars), "chu" to moTaChu(c.commentText?.content() ?: "", c.commentText?.type() == org.schabi.newpipe.extractor.stream.Description.Type.HTML),
                "thich" to c.likeCount, "luc" to (c.textualUploadDate ?: ""), "ghim" to c.isPinned, "tim" to c.isHeartedByUploader, "traLoi" to c.replyCount)
        })
    }

    // ---------- Y9: trang kênh ----------
    fun kenh(url: String, maTrang: String? = null): Map<String, Any?> {
        bat()
        if (maTrang != null) {
            val (k, p) = trangSau[maTrang] ?: return mapOf("muc" to emptyList<Any>(), "tiep" to null)
            val r = org.schabi.newpipe.extractor.channel.tabs.ChannelTabInfo.getMoreItems(yt, k as org.schabi.newpipe.extractor.linkhandler.ListLinkHandler, p)
            return mapOf("muc" to doi(r.items).map { it.map() }, "tiep" to giuTrang(k, r.nextPage))
        }
        val c = org.schabi.newpipe.extractor.channel.ChannelInfo.getInfo(yt, url)
        val tab = c.tabs.firstOrNull { "videos" in it.contentFilters } ?: c.tabs.firstOrNull()
        val t = tab?.let { org.schabi.newpipe.extractor.channel.tabs.ChannelTabInfo.getInfo(yt, it) }
        // Y14 (1.6.6.2): các thẻ của kênh như YouTube (Video, Shorts, Trực tiếp, Danh sách phát)
        val the = c.tabs.mapNotNull { h -> LOAI_THE.firstOrNull { it in h.contentFilters }?.let { mapOf("loai" to it, "ma" to giuThe(h)) } }
        val handle = Regex("youtube\\.com/(@[^/?#]+)").find(c.originalUrl ?: "")?.groupValues?.get(1) ?: ""
        return mapOf("url" to url, "ten" to c.name, "anh" to anhNho(c.avatars), "bia" to (c.banners.maxByOrNull { it.width }?.url ?: ""),
            "sub" to c.subscriberCount, "muc" to (t?.let { doi(it.relatedItems).map { m -> m.map() } } ?: emptyList()),
            "tiep" to (if (t != null && tab != null) giuTrang(tab, t.nextPage) else null),
            "mota" to (c.description ?: ""), "xacMinh" to c.isVerified, "the" to the, "handle" to handle)
    }

    // ---------- Y14: thẻ kênh + danh sách phát ----------
    private val LOAI_THE = listOf("videos", "shorts", "livestreams", "playlists")
    private val theKenh = ConcurrentHashMap<String, org.schabi.newpipe.extractor.linkhandler.ListLinkHandler>()
    private fun giuThe(h: org.schabi.newpipe.extractor.linkhandler.ListLinkHandler): String {
        if (theKenh.size > 60) theKenh.clear()
        val ma = "k" + dem.incrementAndGet(); theKenh[ma] = h; return ma
    }

    /** Một danh sách phát dạng thẻ (ảnh, tên, số video). */
    private fun doiDs(ds: List<InfoItem>): List<Map<String, Any?>> = ds.filterIsInstance<org.schabi.newpipe.extractor.playlist.PlaylistInfoItem>()
        .map { mapOf("url" to it.url, "ten" to it.name, "kenh" to (it.uploaderName ?: ""), "so" to it.streamCount, "anh" to anhNho(it.thumbnails)) }

    /** Video có cả video đang phát trực tiếp (thẻ Trực tiếp) — đánh dấu truc=true. */
    private fun doiCoTruc(ds: List<InfoItem>): List<Map<String, Any?>> = doi(ds).map { if (it.live) it.map() + ("truc" to true) else it.map() }   // 1.7.7: doi() đã có live

    /** Mở một thẻ kênh (ma từ kenh().the) hoặc trang sau của nó. */
    fun theKenh(ma: String, maTrang: String? = null): Map<String, Any?> {
        bat()
        if (maTrang != null) {
            val (k, p) = trangSau[maTrang] ?: return mapOf("muc" to emptyList<Any>(), "ds" to emptyList<Any>(), "tiep" to null)
            val r = org.schabi.newpipe.extractor.channel.tabs.ChannelTabInfo.getMoreItems(yt, k as org.schabi.newpipe.extractor.linkhandler.ListLinkHandler, p)
            return mapOf("muc" to doiCoTruc(r.items), "ds" to doiDs(r.items), "tiep" to giuTrang(k, r.nextPage))
        }
        val h = theKenh[ma] ?: return mapOf("loi" to "hết hạn")
        val t = org.schabi.newpipe.extractor.channel.tabs.ChannelTabInfo.getInfo(yt, h)
        return mapOf("muc" to doiCoTruc(t.relatedItems), "ds" to doiDs(t.relatedItems), "tiep" to giuTrang(h, t.nextPage))
    }

    /** Video trong một danh sách phát. */
    fun danhSachPhat(url: String, maTrang: String? = null): Map<String, Any?> {
        bat()
        if (maTrang != null) {
            val (k, p) = trangSau[maTrang] ?: return mapOf("muc" to emptyList<Any>(), "tiep" to null)
            val r = org.schabi.newpipe.extractor.playlist.PlaylistInfo.getMoreItems(yt, k as String, p)
            return mapOf("muc" to doi(r.items).map { it.map() }, "tiep" to giuTrang(k, r.nextPage))
        }
        val d = org.schabi.newpipe.extractor.playlist.PlaylistInfo.getInfo(yt, url)
        return mapOf("ten" to d.name, "kenh" to (d.uploaderName ?: ""), "so" to d.streamCount,
            "muc" to doi(d.relatedItems).map { it.map() }, "tiep" to giuTrang(url, d.nextPage))
    }

    private fun docJson(url: String): String? = try {
        val c = URL(url).openConnection() as HttpURLConnection
        c.connectTimeout = 8_000; c.readTimeout = 8_000; c.setRequestProperty("User-Agent", "DichSongNgu")
        try { if (c.responseCode == 200) c.inputStream.bufferedReader().use { it.readText() } else null } finally { c.disconnect() }
    } catch (_: Throwable) { null }

    /** Y12: lượt thích / không thích (returnyoutubedislikeapi.com — ước tính từ cộng đồng). */
    fun thichKhong(id: String): Map<String, Long>? = docJson("https://returnyoutubedislikeapi.com/votes?videoId=$id")?.let {
        try { val o = org.json.JSONObject(it); mapOf("thich" to o.optLong("likes"), "khong" to o.optLong("dislikes")) } catch (_: Throwable) { null }
    }

    fun layLuong(id: String): Phat {
        bat()
        val san = sanLuong.remove(id)?.takeIf { System.currentTimeMillis() - it.first < SAN_MS }?.second   // TS1
        if (san != null) NhatKy.tt("Mở $id bằng thông tin tải sẵn")
        val i = san ?: StreamInfo.getInfo(yt, "https://www.youtube.com/watch?v=$id").also { ghiNho(id, it) }
        if (i.streamType == StreamType.LIVE_STREAM || i.streamType == StreamType.AUDIO_LIVE_STREAM) {               // Y6 (1.7.7)
            val hls = i.hlsUrl?.takeIf { it.isNotEmpty() } ?: throw IllegalStateException("video trực tiếp")
            return Phat(id, i.name, i.uploaderName ?: "", 0, anhNho(i.thumbnails), null, null, null, hls = hls)
        }
        val g = i.duration
        val h = chonHinh(i.videoOnlyStreams, if (caoChon > 0) caoChon else CAO_TU_DONG); val t = chonTieng(i.audioStreams)
        val gop = i.videoStreams.filter { !it.isVideoOnly && it.deliveryMethod == DeliveryMethod.PROGRESSIVE_HTTP }.maxByOrNull { it.height }
        val p = Phat(id, i.name, i.uploaderName ?: "", g, anhNho(i.thumbnails),
            h?.let { Luong(it.content, dash(it, g), "${it.height}p ${it.format?.name ?: ""} ${it.codec ?: ""}".trim()) },
            t?.let { Luong(it.content, dash(it, g), "${it.averageBitrate}kbps ${it.format?.name ?: ""}") },
            gop?.let { Luong(it.content, null, "${it.height}p") }, dsDoNet(i.videoOnlyStreams), h?.height ?: gop?.height ?: 0,
            hinhAvc = chonHinhTai(i.videoOnlyStreams)?.let { Luong(it.content, null, "${it.height}p avc") },
            tiengAac = chonTiengTai(i.audioStreams)?.let { Luong(it.content, null, "aac") })
        if ((p.hinh == null || p.tieng == null) && p.gop == null) throw IllegalStateException("không có luồng phát")   // Y4
        return p
    }
}
