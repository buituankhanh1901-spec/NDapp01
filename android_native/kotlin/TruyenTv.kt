package com.dichsongngu.dich_song_ngu

// 1.9.0 PHÁT LÊN TV (người dùng chọn làm CẢ HAI loại):
//  - Chromecast / Android TV / Google TV: nói chuyện thẳng bằng giao thức Cast (CASTV2, tự viết, không dùng bộ công cụ đóng của Google)
//    → mở trình phát mặc định của TV (CC1AD845), video + phụ đề tiếng Việt (WebVTT) lấy từ máy chủ nội bộ của điện thoại
//  - Samsung / LG / TV khác: DLNA (UPnP AVTransport) — tìm bằng SSDP, điều khiển bằng SOAP; phụ đề kiểu Samsung (SRT)
// Giọng lồng tiếng vẫn phát ở loa điện thoại; TV nhận hình, tiếng gốc, phụ đề.
// LỖI DỰ KIẾN (bài kiểm tra: TruyenTvTest cho phần thuần):
//  TT1 gói Cast: độ dài 4 byte + protobuf CastMessage; đọc / ghi đúng cả chuỗi dài > 127 byte (varint nhiều byte)
//  TT2 TV trả PING → trả PONG; 5 giây gửi PING một lần, 15 giây không nghe gì → coi như mất kết nối
//  TT3 DLNA: đọc LOCATION từ trả lời SSDP; tên TV + địa chỉ điều khiển AVTransport từ file mô tả (địa chỉ tương đối → ghép với LOCATION)
//  TT4 giờ DLNA "H:MM:SS(.mmm)" ↔ ms
//  TT5 phụ đề: WebVTT (Cast) / SRT (DLNA) từ bản dịch; câu chưa dịch → bỏ
//  TT6 video trên mạng: Cast dùng bản kê DASH gộp hình + tiếng (tới 1080p); DLNA chỉ phát được luồng gộp sẵn (thường 360p)
//  TT7 TV tắt / mạng đứt → trạng thái "mat", giao diện quay về phát trên điện thoại ở đúng chỗ
// 1.9.1:
//  TT8 DLNA + video trên mạng: ghép hình H.264 + tiếng AAC thành MPEG-TS (TsGhep) → tới 1080p; tua = mở lại luồng từ giây mới
//  TT9 giọng lồng tiếng phát trên điện thoại theo đúng giờ TV (LongTieng đọc giờ từ đây khi đang phát lên TV)

import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.net.wifi.WifiManager
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.DataInputStream
import java.io.InputStream
import java.io.OutputStream
import java.net.DatagramPacket
import java.net.HttpURLConnection
import java.net.InetAddress
import java.net.MulticastSocket
import java.net.URL
import java.security.cert.X509Certificate
import java.util.concurrent.ConcurrentHashMap
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLSocket
import javax.net.ssl.TrustManager
import javax.net.ssl.X509TrustManager

/** Phần thuần để test. */
object TvThuan {
    // ---------- TT1: CastMessage ----------
    data class GoiCast(val nguon: String, val dich: String, val khong: String, val chu: String)

    private fun varint(o: ByteArrayOutputStream, v0: Long) { var v = v0; while (v >= 0x80) { o.write(((v and 0x7f) or 0x80).toInt()); v = v ushr 7 }; o.write(v.toInt()) }
    private fun chuoi(o: ByteArrayOutputStream, the: Int, s: String) { val b = s.toByteArray(); o.write(the); varint(o, b.size.toLong()); o.write(b) }

    fun ghiGoi(g: GoiCast): ByteArray {
        val o = ByteArrayOutputStream()
        o.write(0x08); o.write(0)                    // protocol_version = CASTV2_1_0
        chuoi(o, 0x12, g.nguon); chuoi(o, 0x1a, g.dich); chuoi(o, 0x22, g.khong)
        o.write(0x28); o.write(0)                    // payload_type = STRING
        chuoi(o, 0x32, g.chu)
        val than = o.toByteArray()
        val n = than.size
        return byteArrayOf((n ushr 24).toByte(), (n ushr 16).toByte(), (n ushr 8).toByte(), n.toByte()) + than
    }

    fun docGoi(than: ByteArray): GoiCast {
        var i = 0; var nguon = ""; var dich = ""; var khong = ""; var chu = ""
        fun vi(): Long { var kq = 0L; var dich2 = 0; while (true) { val b = than[i++].toInt() and 0xff; kq = kq or ((b and 0x7f).toLong() shl dich2); if (b < 0x80) return kq; dich2 += 7 } }
        while (i < than.size) {
            val the = vi().toInt(); val truong = the ushr 3
            when (the and 7) {
                0 -> vi()
                2 -> { val n = vi().toInt(); val s = String(than, i, n); i += n
                    when (truong) { 2 -> nguon = s; 3 -> dich = s; 4 -> khong = s; 6 -> chu = s } }
                else -> return GoiCast(nguon, dich, khong, chu)
            }
        }
        return GoiCast(nguon, dich, khong, chu)
    }

    // ---------- TT3: DLNA ----------
    fun location(traLoi: String): String? = traLoi.lineSequence().firstOrNull { it.startsWith("location:", true) }?.substringAfter(':')?.trim()
    data class MoTaTv(val ten: String, val dieuKhien: String)
    fun docMoTa(xml: String, location: String): MoTaTv? {
        val ten = Regex("<friendlyName>(.*?)</friendlyName>", RegexOption.DOT_MATCHES_ALL).find(xml)?.groupValues?.get(1)?.trim() ?: "TV"
        val dv = Regex("<service>(.*?)</service>", RegexOption.DOT_MATCHES_ALL).findAll(xml).map { it.groupValues[1] }
            .firstOrNull { it.contains("urn:schemas-upnp-org:service:AVTransport:") } ?: return null
        val u = Regex("<controlURL>(.*?)</controlURL>", RegexOption.DOT_MATCHES_ALL).find(dv)?.groupValues?.get(1)?.trim() ?: return null
        return MoTaTv(boXml(ten), URL(URL(location), u).toString())
    }
    fun boXml(s: String) = s.replace("&amp;", "&").replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", "\"").replace("&apos;", "'")
    fun xml(s: String) = s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;")

    fun soap(lenh: String, thamSo: List<Pair<String, String>>): String =
        "<?xml version=\"1.0\" encoding=\"utf-8\"?><s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\">" +
        "<s:Body><u:$lenh xmlns:u=\"urn:schemas-upnp-org:service:AVTransport:1\"><InstanceID>0</InstanceID>" +
        thamSo.joinToString("") { (k, v) -> "<$k>${xml(v)}</$k>" } + "</u:$lenh></s:Body></s:Envelope>"

    fun didl(ten: String, url: String, mime: String, phuDe: String?): String =
        "<DIDL-Lite xmlns=\"urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/\" xmlns:dc=\"http://purl.org/dc/elements/1.1/\" xmlns:upnp=\"urn:schemas-upnp-org:metadata-1-0/upnp/\" xmlns:sec=\"http://www.sec.co.kr/\">" +
        "<item id=\"0\" parentID=\"-1\" restricted=\"1\"><dc:title>${xml(ten)}</dc:title><upnp:class>object.item.videoItem</upnp:class>" +
        "<res protocolInfo=\"http-get:*:$mime:*\">${xml(url)}</res>" +
        (phuDe?.let { "<sec:CaptionInfoEx sec:type=\"srt\">${xml(it)}</sec:CaptionInfoEx><sec:CaptionInfo sec:type=\"srt\">${xml(it)}</sec:CaptionInfo>" } ?: "") +
        "</item></DIDL-Lite>"

    // ---------- TT4 ----------
    fun gioDlna(ms: Long): String { val s = ms / 1000; return "%d:%02d:%02d".format(s / 3600, s / 60 % 60, s % 60) }
    fun msDlna(g: String?): Long {
        val p = (g ?: "").trim().split(':'); if (p.size != 3) return 0
        return try { ((p[0].toLong() * 3600 + p[1].toLong() * 60) * 1000 + (p[2].toDouble() * 1000).toLong()) } catch (_: Throwable) { 0 }
    }

    // ---------- TT5 ----------
    private fun moc(ms: Long, phay: Char) = "%02d:%02d:%02d%c%03d".format(ms / 3_600_000, ms / 60_000 % 60, ms / 1000 % 60, phay, ms % 1000)
    fun vtt(cau: List<Triple<Long, Long, String>>): String =
        "WEBVTT\n\n" + cau.filter { it.third.isNotBlank() }.joinToString("\n") { "${moc(it.first, '.')} --> ${moc(it.second, '.')}\n${it.third}\n" }
    fun srt(cau: List<Triple<Long, Long, String>>): String =
        cau.filter { it.third.isNotBlank() }.mapIndexed { i, c -> "${i + 1}\n${moc(c.first, ',')} --> ${moc(c.second, ',')}\n${c.third}\n" }.joinToString("\n")

    // ---------- TT6 ----------
    /** Gộp bản kê DASH hình + tiếng (NewPipe tạo riêng từng cái) thành một, BaseURL trỏ về điện thoại. */
    fun gopMpd(hinh: String, tieng: String, linkHinh: String, linkTieng: String): String {
        val doi = { s: String, l: String -> s.replace(Regex("<BaseURL>.*?</BaseURL>", RegexOption.DOT_MATCHES_ALL), "<BaseURL>${xml(l)}</BaseURL>") }
        val h = doi(hinh, linkHinh); val t = doi(tieng, linkTieng)
        val ad = Regex("<AdaptationSet.*?</AdaptationSet>", RegexOption.DOT_MATCHES_ALL).find(t)?.value ?: return h
        val i = h.lastIndexOf("</Period>"); if (i < 0) return h
        return h.substring(0, i) + ad + h.substring(i)
    }
}

object TruyenTv {
    data class Tv(val ma: String, val ten: String, val loai: String, val host: String, val cong: Int, val dieuKhien: String = "")
    val ds = ConcurrentHashMap<String, Tv>()
    @Volatile var tt: Map<String, Any?> = mapOf("dang" to false); private set
    private var nsd: NsdManager? = null
    private var ngheNsd: NsdManager.DiscoveryListener? = null
    private var khoaDa: WifiManager.MulticastLock? = null
    private var cast: PhienCast? = null
    private var dlna: Tv? = null
    @Volatile private var nhipDlna: Thread? = null

    // ---------- tìm ----------
    /** 1.9.5 (hộp đen 17/12: "sendto failed: EPERM" khi máy đang dùng 4G): có nối Wi-Fi / mạng dây không. */
    fun coMangNha(ctx: Context): Boolean = try {
        val cm = ctx.getSystemService(Context.CONNECTIVITY_SERVICE) as android.net.ConnectivityManager
        val k = cm.getNetworkCapabilities(cm.activeNetwork)
        k != null && (k.hasTransport(android.net.NetworkCapabilities.TRANSPORT_WIFI) || k.hasTransport(android.net.NetworkCapabilities.TRANSPORT_ETHERNET))
    } catch (_: Throwable) { true }

    fun tim(ctx: Context) {
        dungTim()
        if (!coMangNha(ctx)) { NhatKy.tt("Tìm TV: máy chưa nối Wi-Fi → không tìm"); return }
        val w = ctx.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
        khoaDa = w.createMulticastLock("tim-tv").apply { setReferenceCounted(false); acquire() }
        val m = ctx.getSystemService(Context.NSD_SERVICE) as NsdManager; nsd = m
        val hang = java.util.concurrent.LinkedBlockingQueue<NsdServiceInfo>()
        val l = object : NsdManager.DiscoveryListener {
            override fun onDiscoveryStarted(t: String) {}
            override fun onDiscoveryStopped(t: String) {}
            override fun onStartDiscoveryFailed(t: String, e: Int) {}
            override fun onStopDiscoveryFailed(t: String, e: Int) {}
            override fun onServiceLost(s: NsdServiceInfo) {}
            override fun onServiceFound(s: NsdServiceInfo) { hang.offer(s) }
        }
        ngheNsd = l
        try { m.discoverServices("_googlecast._tcp", NsdManager.PROTOCOL_DNS_SD, l) } catch (e: Throwable) { NhatKy.loi("Tìm Chromecast", e) }
        Thread({                                                                                    // máy cũ: chỉ giải từng cái một
            val het = System.currentTimeMillis() + 12_000
            while (System.currentTimeMillis() < het) {
                val s = hang.poll(500, java.util.concurrent.TimeUnit.MILLISECONDS) ?: continue
                val xong = java.util.concurrent.CountDownLatch(1)
                @Suppress("DEPRECATION")
                m.resolveService(s, object : NsdManager.ResolveListener {
                    override fun onResolveFailed(x: NsdServiceInfo, e: Int) { xong.countDown() }
                    override fun onServiceResolved(x: NsdServiceInfo) {
                        val ten = x.attributes["fn"]?.let { String(it) } ?: x.serviceName
                        val h = x.host?.hostAddress ?: return xong.countDown()
                        ds["cast:$h"] = Tv("cast:$h", ten, "cast", h, x.port); xong.countDown()
                    }
                })
                xong.await(4, java.util.concurrent.TimeUnit.SECONDS)
            }
        }, "tim-cast").start()
        Thread({ timDlna() }, "tim-dlna").start()
    }

    fun dungTim() {
        try { ngheNsd?.let { nsd?.stopServiceDiscovery(it) } } catch (_: Throwable) {}
        ngheNsd = null
    }

    fun dsMap() = ds.values.sortedBy { it.ten }.map { mapOf("ma" to it.ma, "ten" to it.ten, "loai" to it.loai) }

    private fun timDlna() {
        try {
            MulticastSocket().use { s ->
                s.soTimeout = 800
                val hoi = "M-SEARCH * HTTP/1.1\r\nHOST: 239.255.255.250:1900\r\nMAN: \"ssdp:discover\"\r\nMX: 2\r\nST: urn:schemas-upnp-org:service:AVTransport:1\r\n\r\n".toByteArray()
                val nhom = InetAddress.getByName("239.255.255.250")
                repeat(2) { s.send(DatagramPacket(hoi, hoi.size, nhom, 1900)) }
                val daCo = HashSet<String>()
                val het = System.currentTimeMillis() + 4000
                val b = ByteArray(2048)
                while (System.currentTimeMillis() < het) {
                    val p = DatagramPacket(b, b.size)
                    try { s.receive(p) } catch (_: java.net.SocketTimeoutException) { continue }
                    val loc = TvThuan.location(String(p.data, 0, p.length)) ?: continue
                    if (!daCo.add(loc)) continue
                    Thread {
                        try {
                            // 1.9.7 C1: TV trong mạng nhà chỉ có http → gửi qua Socket (cấu hình mạng chặn http của hệ thống)
                            val xml = if (HttpLan.dungDuongNay(loc)) HttpLan.goi(loc, choMs = 3000).let { if (it.ma in 200..299) it.than else throw IllegalStateException("mô tả TV: ${it.ma}") }
                                      else (URL(loc).openConnection() as HttpURLConnection).let { c -> c.connectTimeout = 3000; c.readTimeout = 3000; c.inputStream.bufferedReader().use { it.readText() } }
                            val mt = TvThuan.docMoTa(xml, loc) ?: return@Thread
                            val u = URL(loc)
                            ds["dlna:${u.host}"] = Tv("dlna:${u.host}", mt.ten, "dlna", u.host, u.port, mt.dieuKhien)
                        } catch (e: Throwable) { NhatKy.tt("Tìm TV DLNA: bỏ qua một máy (${e.javaClass.simpleName})") }   // 1.9.7: không nuốt im nữa
                    }.start()
                }
            }
        } catch (e: Throwable) { NhatKy.loi("Tìm TV DLNA", e) }
    }

    // ---------- chuẩn bị link cho TV ----------
    private fun chuyenTiep(url: String): NguonPhat {
        val clen = Regex("[?&]clen=(\\d+)").find(url)?.groupValues?.get(1)?.toLongOrNull() ?: -1L
        return object : NguonPhat {
            override val kichThuoc = clen
            override val mime = if (url.contains("mime=audio")) "audio/mp4" else "video/mp4"
            override fun mo(tu: Long): InputStream {
                val c = URL(url).openConnection() as HttpURLConnection
                c.setRequestProperty("User-Agent", NguonYoutube.UA); if (tu > 0) c.setRequestProperty("Range", "bytes=$tu-")
                c.connectTimeout = 10_000; c.readTimeout = 30_000
                return c.inputStream
            }
        }
    }

    class ChuanBi(val link: String, val mime: String, val vtt: String?, val srt: String?, val taoLink: ((Long) -> String)? = null)

    /** TT5, TT6, TT8 */
    fun chuanBi(ctx: Context, loai: String, id: String, goc: String, dich: String, phuDe: Boolean, ms: Long): ChuanBi? {
        var link: String; var mime: String; var taoLink: ((Long) -> String)? = null
        if (KhoTep.laTep(id)) {
            val t = KhoTep.lay(ctx, id) ?: return null
            link = KhoTep.linkTv(ctx, t); mime = KetRieng.mime(t.ten)
        } else {
            val ph = TrinhPhatGoc.phatCuoi?.takeIf { it.id == id } ?: return null
            val h = ph.hinh; val tg = ph.tieng
            if (loai == "cast" && h?.dash != null && tg?.dash != null) {
                val lh = MayChu.choTv(MayChu.dangKy("y/$id/h") { chuyenTiep(h.url) })
                val lt = MayChu.choTv(MayChu.dangKy("y/$id/t") { chuyenTiep(tg.url) })
                val mpd = TvThuan.gopMpd(h.dash, tg.dash, lh, lt)
                link = MayChu.choTv(MayChu.dangKy("y/$id.mpd") { NguonChu(mpd, "application/dash+xml") }); mime = "application/dash+xml"
            } else if (loai == "dlna" && ph.hinhAvc != null && ph.tiengAac != null) {
                val ha = ph.hinhAvc.url; val ta = ph.tiengAac.url
                val tao = { tu: Long ->
                    MayChu.choTv(MayChu.dangKy("y/$id/ts$tu.ts") {
                        object : NguonPhat {
                            override val kichThuoc = -1L
                            override val mime = "video/mp2t"
                            override fun mo(tu2: Long) = TsGhep(ha, ta, tu, mapOf("User-Agent" to NguonYoutube.UA)).mo()
                        }
                    })
                }
                taoLink = tao; link = tao(ms); mime = "video/mp2t"
            } else {
                val g = ph.gop ?: return null
                link = MayChu.choTv(MayChu.dangKy("y/$id/g") { chuyenTiep(g.url) }); mime = "video/mp4"
            }
        }
        var vtt: String? = null; var srt: String? = null
        if (phuDe) {
            val b = ChayDichBai.banDich(ctx, id, if (KhoTep.laTep(id)) "auto" else goc, dich)
            @Suppress("UNCHECKED_CAST")
            if (b != null) {
                val bd = b["bd"] as List<Long>; val kt = b["kt"] as List<Long>; val vi = b["dich"] as List<String>
                val cau = bd.indices.map { Triple(bd[it], kt[it], vi[it].split("|").map { x -> x.trim() }.filter { x -> x.isNotEmpty() }.joinToString(" ")) }
                val v = TvThuan.vtt(cau); val s2 = TvThuan.srt(cau)
                vtt = MayChu.choTv(MayChu.dangKy("p/$id.vtt") { NguonChu(v, "text/vtt; charset=utf-8") })
                srt = MayChu.choTv(MayChu.dangKy("p/$id.srt") { NguonChu(s2, "application/x-subrip; charset=utf-8") })
            }
        }
        return ChuanBi(link, mime, vtt, srt, taoLink)
    }

    // ---------- phát ----------
    /** link: video (http, TV mở được); vtt/srt: phụ đề (có thể null). */
    @Volatile private var taoLinkDlna: ((Long) -> String)? = null
    @Volatile private var lechDlna = 0L
    @Volatile private var tenDlna = ""; @Volatile private var srtDlna: String? = null

    /** TT9: giờ đang chiếu trên TV (đoán tiếp giữa hai lần hỏi), -1 = không phát lên TV. */
    @Volatile private var msTv = -1L; @Volatile private var lucTv = 0L; @Volatile private var chayTv = false
    fun gioTv(): Long = if (msTv < 0) -1 else msTv + (if (chayTv) android.os.SystemClock.elapsedRealtime() - lucTv else 0)
    fun dangChayTv() = msTv >= 0 && chayTv
    private fun ghiGio(ms: Long, chay: Boolean) { msTv = ms; chayTv = chay; lucTv = android.os.SystemClock.elapsedRealtime() }

    fun phat(ma: String, ten: String, cb: ChuanBi, ms: Long): String = phat(ma, ten, cb.link, cb.mime, cb.vtt, cb.srt, ms, cb.taoLink)

    fun phat(ma: String, ten: String, link: String, mime: String, vtt: String?, srt: String?, ms: Long, taoLink: ((Long) -> String)? = null): String {
        val tv = ds[ma] ?: return "khongThay"
        dungPhien()   // 1.9.7: không đóng cổng TV ở đây — link vừa chuẩn bị đang dùng cổng đó
        taoLinkDlna = taoLink; lechDlna = if (taoLink != null) ms else 0; tenDlna = ten; srtDlna = srt
        tt = mapOf("dang" to true, "ma" to ma, "ten" to tv.ten, "loai" to tv.loai, "noi" to true)
        return try {
            if (tv.loai == "cast") {
                val p = PhienCast(tv.host, tv.cong); cast = p
                p.mo(link, mime, ten, vtt, ms)
            } else {
                dlna = tv
                dlnaLenh(tv, "Stop", emptyList())
                dlnaLenh(tv, "SetAVTransportURI", listOf("CurrentURI" to link, "CurrentURIMetaData" to TvThuan.didl(ten, link, mime, srt)))
                dlnaLenh(tv, "Play", listOf("Speed" to "1"))
                if (ms > 3000 && taoLink == null) { Thread.sleep(1500); dlnaLenh(tv, "Seek", listOf("Unit" to "REL_TIME", "Target" to TvThuan.gioDlna(ms))) }
                batNhipDlna(tv)
            }
            NhatKy.tt("Phát lên TV (${tv.loai}) từ ${ms / 1000}s")
            tt = tt + ("noi" to false); ghiGio(ms, true)
            "ok"
        } catch (e: Throwable) { NhatKy.loi("Phát lên TV", e); tt = mapOf("dang" to false, "loi" to "khongNoi"); "khongNoi" }
    }

    fun lenh(l: String, ms: Long) {
        Thread {
            try {
                cast?.lenh(l, ms)
                dlna?.let { tv ->
                    when (l) {
                        "chay" -> dlnaLenh(tv, "Play", listOf("Speed" to "1"))
                        "dung" -> dlnaLenh(tv, "Pause", emptyList())
                        "tua" -> {
                            val tao = taoLinkDlna
                            if (tao != null) {                                                                     // TT8: luồng ghép không tua được → mở lại từ giây mới
                                val l = tao(ms); lechDlna = ms
                                dlnaLenh(tv, "Stop", emptyList())
                                dlnaLenh(tv, "SetAVTransportURI", listOf("CurrentURI" to l, "CurrentURIMetaData" to TvThuan.didl(tenDlna, l, "video/mp2t", srtDlna)))
                                dlnaLenh(tv, "Play", listOf("Speed" to "1"))
                            } else dlnaLenh(tv, "Seek", listOf("Unit" to "REL_TIME", "Target" to TvThuan.gioDlna(ms)))
                            ghiGio(ms, chayTv)
                        }
                    }
                }
            } catch (e: Throwable) { NhatKy.loi("Lệnh TV $l", e) }
        }.start()
    }

    /** Người dùng ngắt TV: dừng phiên + đóng cổng Wi-Fi của máy chủ (MC7). */
    fun ngat() { dungPhien(); MayChu.tatTv() }

    private fun dungPhien() {
        cast?.dong(); cast = null
        dlna?.let { tv -> Thread { try { dlnaLenh(tv, "Stop", emptyList()) } catch (_: Throwable) {} }.start() }
        dlna = null; nhipDlna?.interrupt(); nhipDlna = null; taoLinkDlna = null; msTv = -1
        tt = mapOf("dang" to false)
    }

    fun trangThai(): Map<String, Any?> {
        val m = cast?.let { tt + it.tt } ?: tt
        if (m["dang"] == true && m["ms"] is Long) ghiGio(m["ms"] as Long, m["chay"] == true)                 // TT9
        return m
    }

    private fun batNhipDlna(tv: Tv) {
        nhipDlna = Thread {
            var hong = 0
            while (!Thread.currentThread().isInterrupted && dlna == tv) {
                try {
                    val r = dlnaLenh(tv, "GetPositionInfo", emptyList())
                    val ms = lechDlna + TvThuan.msDlna(Regex("<RelTime>(.*?)</RelTime>").find(r)?.groupValues?.get(1))
                    val tong = TvThuan.msDlna(Regex("<TrackDuration>(.*?)</TrackDuration>").find(r)?.groupValues?.get(1))
                    val ti = dlnaLenh(tv, "GetTransportInfo", emptyList())
                    val st = Regex("<CurrentTransportState>(.*?)</CurrentTransportState>").find(ti)?.groupValues?.get(1) ?: ""
                    tt = tt + mapOf("ms" to ms, "tong" to tong, "chay" to (st == "PLAYING"), "het" to (st == "STOPPED" && tong > 0 && ms == 0L))
                    hong = 0
                } catch (_: InterruptedException) { break } catch (_: Throwable) { if (++hong >= 4) { tt = mapOf("dang" to false, "loi" to "mat"); break } }   // TT7
                try { Thread.sleep(1000) } catch (_: InterruptedException) { break }
            }
        }.also { it.start() }
    }

    private fun dlnaLenh(tv: Tv, lenh: String, ts: List<Pair<String, String>>): String {
        if (HttpLan.dungDuongNay(tv.dieuKhien)) {                                                       // 1.9.7 C1
            val r = HttpLan.goi(tv.dieuKhien, "POST", mapOf("Content-Type" to "text/xml; charset=\"utf-8\"",
                "SOAPACTION" to "\"urn:schemas-upnp-org:service:AVTransport:1#$lenh\""), TvThuan.soap(lenh, ts).toByteArray(), 6000)
            if (r.ma !in 200..299 && lenh != "Stop") throw IllegalStateException("DLNA $lenh: ${r.ma}")
            return r.than
        }
        val c = URL(tv.dieuKhien).openConnection() as HttpURLConnection
        c.connectTimeout = 4000; c.readTimeout = 6000; c.requestMethod = "POST"; c.doOutput = true
        c.setRequestProperty("Content-Type", "text/xml; charset=\"utf-8\"")
        c.setRequestProperty("SOAPACTION", "\"urn:schemas-upnp-org:service:AVTransport:1#$lenh\"")
        c.outputStream.use { it.write(TvThuan.soap(lenh, ts).toByteArray()) }
        val ma = c.responseCode
        val s = (if (ma in 200..299) c.inputStream else c.errorStream)?.bufferedReader()?.use { it.readText() } ?: ""
        if (ma !in 200..299 && lenh != "Stop") throw IllegalStateException("DLNA $lenh: $ma")
        return s
    }
}

/** Một phiên Cast tới một TV. */
class PhienCast(private val host: String, private val cong: Int) {
    private lateinit var s: SSLSocket
    private lateinit var ra: OutputStream
    @Volatile var tt: Map<String, Any?> = emptyMap(); private set
    @Volatile private var song = true
    @Volatile private var nghe = System.currentTimeMillis()
    @Volatile private var maPhien = -1
    @Volatile private var dich = ""
    private var soYc = 1
    private val choApp = java.util.concurrent.CountDownLatch(1)

    private fun guiGoi(nguon: String, toi: String, khong: String, o: JSONObject) {
        val b = TvThuan.ghiGoi(TvThuan.GoiCast(nguon, toi, khong, o.toString()))
        synchronized(this) { ra.write(b); ra.flush() }
    }
    private fun guiMedia(o: JSONObject) = guiGoi("sender-0", dich, NS_MEDIA, o.put("requestId", ++soYc))

    fun mo(link: String, mime: String, ten: String, vtt: String?, ms: Long) {
        val tin = arrayOf<TrustManager>(object : X509TrustManager {                   // TV dùng chứng chỉ tự ký
            override fun checkClientTrusted(c: Array<X509Certificate>, a: String) {}
            override fun checkServerTrusted(c: Array<X509Certificate>, a: String) {}
            override fun getAcceptedIssuers() = arrayOf<X509Certificate>()
        })
        val sc = SSLContext.getInstance("TLS").apply { init(null, tin, null) }
        s = sc.socketFactory.createSocket(host, cong) as SSLSocket
        s.soTimeout = 0; ra = s.outputStream
        Thread({ doc(s.inputStream) }, "cast-doc").start()
        Thread({ nhip() }, "cast-nhip").start()
        guiGoi("sender-0", "receiver-0", NS_KN, JSONObject().put("type", "CONNECT"))
        guiGoi("sender-0", "receiver-0", NS_NHAN, JSONObject().put("type", "LAUNCH").put("appId", APP).put("requestId", ++soYc))
        if (!choApp.await(15, java.util.concurrent.TimeUnit.SECONDS)) throw IllegalStateException("TV không mở trình phát")
        guiGoi("sender-0", dich, NS_KN, JSONObject().put("type", "CONNECT"))
        val media = JSONObject().put("contentId", link).put("contentType", mime).put("streamType", "BUFFERED")
            .put("metadata", JSONObject().put("metadataType", 0).put("title", ten))
        val lenh = JSONObject().put("type", "LOAD").put("media", media).put("autoplay", true).put("currentTime", ms / 1000.0)
        if (vtt != null) {
            media.put("tracks", org.json.JSONArray().put(JSONObject().put("trackId", 1).put("type", "TEXT").put("subtype", "SUBTITLES")
                .put("trackContentId", vtt).put("trackContentType", "text/vtt").put("language", "vi").put("name", "Tiếng Việt")))
            media.put("textTrackStyle", JSONObject().put("foregroundColor", "#FFE27AFF").put("backgroundColor", "#000000A0").put("fontScale", 1.1))
            lenh.put("activeTrackIds", org.json.JSONArray().put(1))
        }
        guiMedia(lenh)
    }

    fun lenh(l: String, ms: Long) {
        if (maPhien < 0) return
        val o = JSONObject().put("mediaSessionId", maPhien)
        when (l) {
            "chay" -> guiMedia(o.put("type", "PLAY"))
            "dung" -> guiMedia(o.put("type", "PAUSE"))
            "tua" -> guiMedia(o.put("type", "SEEK").put("currentTime", ms / 1000.0))
        }
    }

    fun dong() {
        song = false
        try { if (maPhien >= 0) guiMedia(JSONObject().put("type", "STOP").put("mediaSessionId", maPhien)) } catch (_: Throwable) {}
        try { s.close() } catch (_: Throwable) {}
    }

    private fun nhip() {                                                                      // TT2
        while (song) {
            try { Thread.sleep(5000) } catch (_: InterruptedException) { break }
            try {
                guiGoi("sender-0", "receiver-0", NS_NHIP, JSONObject().put("type", "PING"))
                if (maPhien >= 0) guiMedia(JSONObject().put("type", "GET_STATUS").put("mediaSessionId", maPhien))
            } catch (_: Throwable) {}
            if (System.currentTimeMillis() - nghe > 15_000) { tt = tt + mapOf("dang" to false, "loi" to "mat"); song = false }   // TT7
        }
    }

    private fun doc(v: InputStream) {
        val d = DataInputStream(v)
        try {
            while (song) {
                val n = d.readInt(); if (n <= 0 || n > 1_000_000) break
                val b = ByteArray(n); d.readFully(b); nghe = System.currentTimeMillis()
                val g = TvThuan.docGoi(b)
                val o = try { JSONObject(g.chu) } catch (_: Throwable) { continue }
                when (o.optString("type")) {
                    "PING" -> guiGoi("sender-0", g.nguon, NS_NHIP, JSONObject().put("type", "PONG"))
                    "RECEIVER_STATUS" -> o.optJSONObject("status")?.optJSONArray("applications")?.let { a ->
                        for (i in 0 until a.length()) { val x = a.getJSONObject(i); if (x.optString("appId") == APP) { dich = x.optString("transportId"); choApp.countDown() } }
                    }
                    "MEDIA_STATUS" -> o.optJSONArray("status")?.optJSONObject(0)?.let { st ->
                        maPhien = st.optInt("mediaSessionId", maPhien)
                        val tong = st.optJSONObject("media")?.optDouble("duration", 0.0) ?: (tt["tong"] as? Long ?: 0L) / 1000.0
                        tt = tt + mapOf("ms" to (st.optDouble("currentTime") * 1000).toLong(), "tong" to (tong * 1000).toLong(),
                            "chay" to (st.optString("playerState") == "PLAYING" || st.optString("playerState") == "BUFFERING"),
                            "het" to (st.optString("idleReason") == "FINISHED"))
                    }
                    "CLOSE" -> { tt = tt + mapOf("dang" to false, "loi" to "mat"); song = false }
                }
            }
        } catch (_: Throwable) { if (song) tt = tt + mapOf("dang" to false, "loi" to "mat") }
    }

    companion object {
        const val APP = "CC1AD845"
        const val NS_KN = "urn:x-cast:com.google.cast.tp.connection"
        const val NS_NHIP = "urn:x-cast:com.google.cast.tp.heartbeat"
        const val NS_NHAN = "urn:x-cast:com.google.cast.receiver"
        const val NS_MEDIA = "urn:x-cast:com.google.cast.media"
    }
}
