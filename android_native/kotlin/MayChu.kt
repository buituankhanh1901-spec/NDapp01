package com.dichsongngu.dich_song_ngu

// 1.9.0 MÁY CHỦ NỘI BỘ (mẫu đã duyệt C6MDLLGJy87WMjX6M71CpN): một máy chủ HTTP nhỏ trong app để
//  - trình phát trong máy đọc file ổ mạng / file Riêng tư (giải mã khi đọc) như một link http
//  - TV (Chromecast, DLNA) lấy được video, phụ đề, ảnh từ điện thoại qua Wi-Fi
//  - giao diện lấy ảnh nhỏ của video trong máy bằng Image.network
// LỖI DỰ KIẾN (bài kiểm tra: MayChuTest):
//  MC1 Range "bytes=a-b", "bytes=a-", "bytes=-n" → trả 206 đúng đoạn; Range sai / ngoài file → 416
//  MC2 đường dẫn phải có mã bí mật ngẫu nhiên (máy khác trong mạng không đoán được), sai → 404
//  MC3 TV ngắt giữa chừng (tua, tắt) → đóng luồng, không văng, không rò luồng
//  MC4 cổng 47801 bận → lấy cổng ngẫu nhiên
//  MC5 HEAD → chỉ trả đầu (TV hay hỏi trước kích thước)
// 1.9.7 (báo cáo quét 18/12, T3 + T6):
//  MC6 bình thường chỉ nghe ở 127.0.0.1 (máy khác trong Wi-Fi không vào được)
//  MC7 chỉ khi phát lên TV mới mở thêm cổng ra Wi-Fi, với MÃ RIÊNG mỗi lần phát, và chỉ trả đúng các đường đã đưa cho TV;
//      ngắt TV → đóng cổng Wi-Fi, mã cũ hết hiệu lực
//  MC8 khoá két Riêng tư → gỡ mọi đường "r/…" (ảnh, video Riêng tư)
//  MC9 giới hạn: tối đa 16 luồng trong máy + 6 luồng cho TV, tối đa 100 dòng đầu mỗi yêu cầu (chống làm quá tải)

import java.io.InputStream
import java.io.OutputStream
import java.net.Inet4Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.NetworkInterface
import java.net.ServerSocket
import java.net.Socket
import java.security.SecureRandom
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

/** Một thứ phát được qua máy chủ. */
interface NguonPhat {
    val kichThuoc: Long          // -1 = không biết (luồng chữ / chuyển tiếp)
    val mime: String
    fun mo(tu: Long): InputStream
}

class NguonChu(private val chu: String, override val mime: String) : NguonPhat {
    private val b = chu.toByteArray()
    override val kichThuoc get() = b.size.toLong()
    override fun mo(tu: Long): InputStream = b.inputStream().also { it.skip(tu) }
}

object MayChu {
    data class Doan(val tu: Long, val den: Long)   // gồm cả hai đầu

    /** MC1: null = không có Range (trả cả file); Doan(-1,-1) = Range hỏng / ngoài file (416). Tách ra để test. */
    fun docRange(h: String?, tong: Long): Doan? {
        if (h.isNullOrBlank()) return null
        val m = Regex("""bytes\s*=\s*(\d*)\s*-\s*(\d*)""").find(h) ?: return Doan(-1, -1)
        val a = m.groupValues[1]; val b = m.groupValues[2]
        if (tong <= 0) return Doan(-1, -1)
        return when {
            a.isEmpty() && b.isEmpty() -> Doan(-1, -1)
            a.isEmpty() -> { val n = b.toLong().coerceAtMost(tong); if (n <= 0) Doan(-1, -1) else Doan(tong - n, tong - 1) }
            else -> {
                val tu = a.toLong(); val den = if (b.isEmpty()) tong - 1 else minOf(b.toLong(), tong - 1)
                if (tu >= tong || den < tu) Doan(-1, -1) else Doan(tu, den)
            }
        }
    }

    private fun maMoi() = ByteArray(9).also { SecureRandom().nextBytes(it) }.joinToString("") { "%02x".format(it) }
    val ma: String = maMoi()   // MC2
    private val bang = ConcurrentHashMap<String, () -> NguonPhat?>()
    @Volatile private var sv: ServerSocket? = null
    private val tho = Executors.newFixedThreadPool(16)                                              // MC9
    var cong = 0; private set
    // MC7: cổng ra Wi-Fi chỉ trong lúc phát lên TV
    @Volatile private var svTv: ServerSocket? = null
    private val thoTv = Executors.newFixedThreadPool(6)
    @Volatile private var maTv: String = maMoi()
    private val choTvDuong: MutableSet<String> = ConcurrentHashMap.newKeySet()
    @Volatile var congTv = 0; private set
    private val ketNoiTv: MutableSet<Socket> = ConcurrentHashMap.newKeySet()   // 1.9.7: ngắt TV thì cắt cả các luồng TV đang tải

    /** Đăng ký đường dẫn (không có mã); trả lại đường dẫn đầy đủ trên máy này. */
    fun dangKy(duong: String, nguon: () -> NguonPhat?): String { bat(); bang[duong.trimStart('/')] = nguon; return "http://127.0.0.1:$cong/$ma/${duong.trimStart('/')}" }
    fun boDangKy(duong: String) { bang.remove(duong.trimStart('/')) }
    /** MC8 */
    fun boTheoDau(dau: String) { bang.keys.removeAll { it.startsWith(dau) }; choTvDuong.removeAll { it.startsWith(dau) } }

    /** MC7: đường dẫn cho TV trong Wi-Fi (mở cổng Wi-Fi nếu chưa mở). Không có Wi-Fi → trả lại link trong máy. */
    fun choTv(link: String): String {
        val ip = ipWifi() ?: return link
        val duong = link.substringAfter("/$ma/", "").ifEmpty { return link }
        if (!batTv(ip)) return link
        choTvDuong.add(duong)
        return "http://$ip:$congTv/$maTv/$duong"
    }

    @Synchronized private fun batTv(ip: String): Boolean {
        if (svTv?.isClosed == false) return true
        val s = try { ServerSocket().apply { reuseAddress = true; bind(InetSocketAddress(InetAddress.getByName(ip), 47802)) } }
                catch (_: Throwable) { try { ServerSocket(0, 50, InetAddress.getByName(ip)) } catch (e: Throwable) { NhatKy.loi("Mở cổng cho TV", e); return false } }
        svTv = s; congTv = s.localPort
        Thread({
            while (!s.isClosed) {
                val k = try { s.accept() } catch (_: Throwable) { break }
                ketNoiTv.add(k)
                thoTv.execute { try { phucVu(k, choTv = true) } finally { ketNoiTv.remove(k) } }
            }
        }, "may-chu-tv").apply { isDaemon = true; start() }
        NhatKy.tt("Mở cổng cho TV trong Wi-Fi")
        return true
    }

    /** MC7: ngắt TV → đóng cổng Wi-Fi, đổi mã. */
    @Synchronized fun tatTv() {
        val s = svTv ?: return
        try { s.close() } catch (_: Throwable) {}
        ketNoiTv.forEach { try { it.close() } catch (_: Throwable) {} }; ketNoiTv.clear()
        svTv = null; congTv = 0; choTvDuong.clear(); maTv = maMoi()
        NhatKy.tt("Đóng cổng cho TV")
    }

    @Synchronized fun bat() {
        if (sv?.isClosed == false) return
        val lo = InetAddress.getByName("127.0.0.1")                                                // MC6
        val s = try { ServerSocket(47801, 50, lo) } catch (_: Throwable) { ServerSocket(0, 50, lo) }   // MC4
        sv = s; cong = s.localPort
        Thread({
            while (!s.isClosed) {
                val k = try { s.accept() } catch (_: Throwable) { break }
                tho.execute { phucVu(k) }
            }
        }, "may-chu").apply { isDaemon = true; start() }
        NhatKy.tt("Máy chủ nội bộ chạy ở cổng $cong")
    }

    fun ipWifi(): String? = try {
        NetworkInterface.getNetworkInterfaces().toList().filter { it.isUp && !it.isLoopback && (it.name.startsWith("wlan") || it.name.startsWith("eth") || it.name.startsWith("ap")) }
            .flatMap { it.inetAddresses.toList() }.firstOrNull { it is Inet4Address && !it.isLoopbackAddress }?.hostAddress
    } catch (_: Throwable) { null }

    private fun phucVu(k: Socket, choTv: Boolean = false) {
        k.use { s ->
            try {
                s.soTimeout = 30_000
                val vao = s.getInputStream().buffered()
                val dong1 = docDong(vao) ?: return
                val dau = HashMap<String, String>()
                var soDong = 0
                while (soDong++ < 100) { val d = docDong(vao) ?: break; if (d.isEmpty()) break; val i = d.indexOf(':'); if (i > 0) dau[d.substring(0, i).trim().lowercase()] = d.substring(i + 1).trim() }   // MC9
                val p = dong1.split(' '); if (p.size < 2) return
                val phuongThuc = p[0]; val duong = java.net.URLDecoder.decode(p[1].substringBefore('?'), "UTF-8").trimStart('/')
                val ra = s.getOutputStream()
                val khoa = if (choTv) maTv else ma
                if (!duong.startsWith("$khoa/")) return traLoi(ra, 404, "Not Found")                        // MC2
                val con = duong.removePrefix("$khoa/")
                if (choTv && con !in choTvDuong) return traLoi(ra, 404, "Not Found")                         // MC7
                val n = try { bang[con]?.invoke() } catch (e: Throwable) { NhatKy.loi("Máy chủ: mở $duong", e); null }
                    ?: return traLoi(ra, 404, "Not Found")
                gui(ra, n, dau["range"], phuongThuc == "HEAD")
            } catch (_: java.net.SocketException) {                                                    // MC3
            } catch (e: Throwable) { NhatKy.loi("Máy chủ nội bộ", e) }
        }
    }

    private fun gui(ra: OutputStream, n: NguonPhat, range: String?, chiDau: Boolean) {
        val tong = n.kichThuoc
        val d = if (tong > 0) docRange(range, tong) else null
        if (d != null && d.tu < 0) return traLoi(ra, 416, "Range Not Satisfiable", "Content-Range: bytes */$tong\r\n")
        val tu = d?.tu ?: 0L; val den = d?.den ?: (tong - 1)
        val sb = StringBuilder(if (d != null) "HTTP/1.1 206 Partial Content\r\n" else "HTTP/1.1 200 OK\r\n")
        sb.append("Content-Type: ${n.mime}\r\nAccept-Ranges: bytes\r\nAccess-Control-Allow-Origin: *\r\nConnection: close\r\n")
        sb.append("transferMode.dlna.org: Streaming\r\ncontentFeatures.dlna.org: DLNA.ORG_OP=01;DLNA.ORG_FLAGS=01700000000000000000000000000000\r\n")
        if (tong > 0) sb.append("Content-Length: ${den - tu + 1}\r\n")
        if (d != null) sb.append("Content-Range: bytes $tu-$den/$tong\r\n")
        sb.append("\r\n")
        ra.write(sb.toString().toByteArray()); if (chiDau) { ra.flush(); return }                      // MC5
        n.mo(tu).use { v ->
            val dem = ByteArray(64 * 1024)
            var con = if (tong > 0) den - tu + 1 else Long.MAX_VALUE
            while (con > 0) {
                val r = v.read(dem, 0, minOf(dem.size.toLong(), con).toInt()); if (r <= 0) break
                ra.write(dem, 0, r); con -= r
            }
        }
        ra.flush()
    }

    private fun traLoi(ra: OutputStream, ma: Int, chu: String, them: String = "") {
        ra.write("HTTP/1.1 $ma $chu\r\nContent-Length: 0\r\nConnection: close\r\n$them\r\n".toByteArray()); ra.flush()
    }

    private fun docDong(v: InputStream): String? {
        val sb = StringBuilder()
        while (true) {
            val c = v.read(); if (c < 0) return if (sb.isEmpty()) null else sb.toString()
            if (c == '\n'.code) return sb.toString().trimEnd('\r')
            sb.append(c.toChar()); if (sb.length > 8192) return null
        }
    }
}
