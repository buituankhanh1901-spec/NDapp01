package com.dichsongngu.dich_song_ngu

// 1.9.7 HTTP TRONG MẠNG NHÀ (báo cáo quét 18/12, lỗi C1):
// network_security_config cấm http (trừ localhost) để mọi kết nối ra Internet phải là https. Nhưng TV DLNA và
// máy chạy AI trong nhà (192.168.x.x, 10.x, 172.16–31.x) chỉ nói http, và cấu hình không khai được theo dải IP
// → HttpURLConnection bị Android chặn (UnknownServiceException CLEARTEXT…), DLNA không bao giờ chạy.
// Cách sửa: riêng địa chỉ trong mạng nhà thì tự gửi HTTP/1.1 qua Socket (Android chỉ chặn ở tầng HTTP của hệ thống).
// Internet vẫn bắt buộc https như cũ.
// LỖI DỰ KIẾN (bài kiểm tra: HttpLanTest):
//  HL1 chỉ nhận http:// tới IP mạng nhà; tên miền / IP công cộng / https → không dùng đường này
//  HL2 đọc đúng thân trả về: Content-Length, chunked, hoặc đọc tới khi đóng
//  HL3 trả cả mã lỗi (4xx/5xx) + thân, không ném lỗi
//  HL4 thân trả về quá 4 MB → cắt (máy lạ trong mạng không làm tràn bộ nhớ)
import java.io.InputStream
import java.net.InetSocketAddress
import java.net.Socket
import java.net.URI

object HttpLan {
    data class TraLoi(val ma: Int, val than: String, val dau: Map<String, String>)
    private const val TOI_DA = 4 * 1024 * 1024

    /** HL1 */
    fun dungDuongNay(url: String): Boolean {
        val u = try { URI(url.trim()) } catch (_: Throwable) { return false }
        if (!u.scheme.equals("http", true)) return false
        val h = u.host ?: return false
        if (h == "localhost" || h.startsWith("127.")) return false     // localhost đã được phép trong cấu hình mạng
        return laMayNoiBo(url)
    }

    fun goi(url: String, phuongThuc: String = "GET", dau: Map<String, String> = emptyMap(), than: ByteArray? = null, choMs: Int = 6000): TraLoi {
        val u = URI(url.trim())
        val cong = if (u.port > 0) u.port else 80
        val duong = (u.rawPath?.ifEmpty { "/" } ?: "/") + (u.rawQuery?.let { "?$it" } ?: "")
        Socket().use { s ->
            s.connect(InetSocketAddress(u.host, cong), choMs); s.soTimeout = choMs
            val sb = StringBuilder("$phuongThuc $duong HTTP/1.1\r\nHost: ${u.host}:$cong\r\nConnection: close\r\nUser-Agent: NgheDich01\r\n")
            dau.forEach { (k, v) -> if (!k.equals("host", true) && !k.equals("connection", true) && !k.equals("content-length", true)) sb.append("$k: $v\r\n") }
            if (than != null) sb.append("Content-Length: ${than.size}\r\n")
            sb.append("\r\n")
            val ra = s.getOutputStream(); ra.write(sb.toString().toByteArray(Charsets.UTF_8)); than?.let { ra.write(it) }; ra.flush()
            return docTraLoi(s.getInputStream().buffered())
        }
    }

    /** HL2–HL4 (tách ra để kiểm tra). */
    fun docTraLoi(v: InputStream): TraLoi {
        val dong1 = docDong(v) ?: throw java.io.IOException("máy trong mạng không trả lời")
        val ma = dong1.split(' ').getOrNull(1)?.toIntOrNull() ?: throw java.io.IOException("trả lời lạ")
        val dau = LinkedHashMap<String, String>()
        var n = 0
        while (n++ < 200) { val d = docDong(v) ?: break; if (d.isEmpty()) break; val i = d.indexOf(':'); if (i > 0) dau[d.substring(0, i).trim().lowercase()] = d.substring(i + 1).trim() }
        val b = java.io.ByteArrayOutputStream()
        val dai = dau["content-length"]?.toLongOrNull()
        when {
            dau["transfer-encoding"]?.contains("chunked", true) == true -> {
                while (b.size() < TOI_DA) {
                    val kc = docDong(v)?.substringBefore(';')?.trim()?.toIntOrNull(16) ?: break
                    if (kc <= 0) break
                    chep(v, b, kc.toLong()); docDong(v)
                }
            }
            dai != null -> chep(v, b, dai)
            else -> chep(v, b, Long.MAX_VALUE)
        }
        return TraLoi(ma, b.toString(Charsets.UTF_8.name()), dau)
    }

    private fun chep(v: InputStream, b: java.io.ByteArrayOutputStream, can: Long) {
        val dem = ByteArray(16 * 1024); var con = can
        while (con > 0 && b.size() < TOI_DA) {
            val r = v.read(dem, 0, minOf(dem.size.toLong(), con, (TOI_DA - b.size()).toLong()).toInt()); if (r <= 0) break
            b.write(dem, 0, r); con -= r
        }
    }

    private fun docDong(v: InputStream): String? {
        val sb = StringBuilder()
        while (true) {
            val c = v.read(); if (c < 0) return if (sb.isEmpty()) null else sb.toString()
            if (c == '\n'.code) return sb.toString().trimEnd('\r')
            sb.append(c.toChar()); if (sb.length > 8192) return sb.toString()
        }
    }
}
