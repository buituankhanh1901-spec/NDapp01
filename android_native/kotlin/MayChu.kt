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

import java.io.InputStream
import java.io.OutputStream
import java.net.Inet4Address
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

    val ma: String = ByteArray(9).also { SecureRandom().nextBytes(it) }.joinToString("") { "%02x".format(it) }   // MC2
    private val bang = ConcurrentHashMap<String, () -> NguonPhat?>()
    @Volatile private var sv: ServerSocket? = null
    private val tho = Executors.newCachedThreadPool()
    var cong = 0; private set

    /** Đăng ký đường dẫn (không có mã); trả lại đường dẫn đầy đủ trên máy này. */
    fun dangKy(duong: String, nguon: () -> NguonPhat?): String { bat(); bang[duong.trimStart('/')] = nguon; return "http://127.0.0.1:$cong/$ma/${duong.trimStart('/')}" }
    fun boDangKy(duong: String) { bang.remove(duong.trimStart('/')) }
    /** Cùng đường dẫn nhưng TV trong mạng Wi-Fi mở được. */
    fun choTv(link: String): String = ipWifi()?.let { link.replace("127.0.0.1", it) } ?: link

    @Synchronized fun bat() {
        if (sv?.isClosed == false) return
        val s = try { ServerSocket(47801) } catch (_: Throwable) { ServerSocket(0) }   // MC4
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

    private fun phucVu(k: Socket) {
        k.use { s ->
            try {
                s.soTimeout = 30_000
                val vao = s.getInputStream().buffered()
                val dong1 = docDong(vao) ?: return
                val dau = HashMap<String, String>()
                while (true) { val d = docDong(vao) ?: break; if (d.isEmpty()) break; val i = d.indexOf(':'); if (i > 0) dau[d.substring(0, i).trim().lowercase()] = d.substring(i + 1).trim() }
                val p = dong1.split(' '); if (p.size < 2) return
                val phuongThuc = p[0]; val duong = java.net.URLDecoder.decode(p[1].substringBefore('?'), "UTF-8").trimStart('/')
                val ra = s.getOutputStream()
                if (!duong.startsWith("$ma/")) return traLoi(ra, 404, "Not Found")                          // MC2
                val n = try { bang[duong.removePrefix("$ma/")]?.invoke() } catch (e: Throwable) { NhatKy.loi("Máy chủ: mở $duong", e); null }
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
