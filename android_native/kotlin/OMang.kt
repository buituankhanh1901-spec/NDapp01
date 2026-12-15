package com.dichsongngu.dich_song_ngu

// 1.9.0 MÁY TÍNH, Ổ MẠNG (SMB 2/3 qua thư viện jcifs-ng, LGPL-2.1).
// LỖI DỰ KIẾN (bài kiểm tra: OMangTest cho phần thuần):
//  OM1 tìm máy: quét mạng Wi-Fi /24 cổng 445 (Windows, NAS, Mac đều mở cổng này), hỏi tên NetBIOS; không có tên → hiện IP
//  OM2 sai mật khẩu / không có quyền → "saiMatKhau"; máy tắt / sai địa chỉ → "khongKetNoi"; không văng
//  OM3 mật khẩu cất bằng KhoKhoa (Keystore), không bao giờ ghi vào hộp đen
//  OM4 để trống tên đăng nhập → thử vào kiểu khách (guest)
//  OM5 chỉ hiện thư mục và file video; file ẩn ($ ở cuối, chấm đầu) bị bỏ
//  OM6 đọc từ giữa file (tua) không tải lại từ đầu

import android.content.Context
import jcifs.CIFSContext
import jcifs.config.PropertyConfiguration
import jcifs.context.BaseContext
import jcifs.smb.NtlmPasswordAuthenticator
import jcifs.smb.SmbException
import jcifs.smb.SmbFile
import org.json.JSONArray
import org.json.JSONObject
import java.io.InputStream
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.Socket
import java.util.Properties
import java.util.concurrent.Callable
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/** Phần thuần để test. */
object OMangThuan {
    val DUOI_VIDEO = setOf("mp4", "mkv", "avi", "mov", "webm", "m4v", "ts", "m2ts", "wmv", "flv", "3gp", "mpg", "mpeg")
    fun laVideo(ten: String) = ten.substringAfterLast('.', "").lowercase() in DUOI_VIDEO
    /** OM5 */
    fun an(ten: String) = ten.trimEnd('/').let { it.startsWith(".") || it.endsWith("$") }

    /** Gói hỏi tên NetBIOS (node status, tên "*"). */
    fun goiHoiTen(ma: Int): ByteArray {
        val b = ByteArray(50)
        b[0] = (ma shr 8).toByte(); b[1] = ma.toByte(); b[5] = 1            // 1 câu hỏi
        b[12] = 0x20; b[13] = 'C'.code.toByte(); b[14] = 'K'.code.toByte()  // "*" + 15 số 0 mã hoá kiểu NetBIOS
        for (i in 15 until 45) b[i] = 'A'.code.toByte()
        b[46] = 0; b[47] = 0x21; b[48] = 0; b[49] = 1                         // NBSTAT, IN
        return b
    }

    /** Lấy tên máy (loại 0x00, không phải tên nhóm) từ gói trả lời. */
    fun docTen(b: ByteArray, n: Int): String? {
        if (n < 57) return null
        val so = b[56].toInt() and 0xff
        for (i in 0 until so) {
            val o = 57 + i * 18; if (o + 18 > n) break
            val ten = String(b, o, 15, Charsets.ISO_8859_1).trim()
            val loai = b[o + 15].toInt() and 0xff
            val nhom = (b[o + 16].toInt() and 0x80) != 0
            if (loai == 0 && !nhom && ten.isNotEmpty()) return ten
        }
        return null
    }

    /** "\\192.168.1.5\Phim" / "smb://192.168.1.5/Phim" / "192.168.1.5" → host, đường dẫn. */
    fun tach(s: String): Pair<String, String> {
        val t = s.trim().replace('\\', '/').removePrefix("smb:").trimStart('/')
        val host = t.substringBefore('/'); val duong = t.substringAfter('/', "").trim('/')
        return host to duong
    }
}

object OMang {
    data class May(val ten: String, val host: String, val user: String, val matKhau: String)
    private fun cd(ctx: Context) = ctx.getSharedPreferences("omang", Context.MODE_PRIVATE)
    private var ctxApp: Context? = null
    fun gan(ctx: Context) { ctxApp = ctx.applicationContext }

    fun dsMay(ctx: Context): List<May> = try {
        val a = JSONArray(cd(ctx).getString("ds", "[]"))
        (0 until a.length()).map { val o = a.getJSONObject(it); May(o.getString("ten"), o.getString("host"), o.optString("user"), KhoKhoa.giaiMa(o.optString("mk")) ?: "") }
    } catch (_: Throwable) { emptyList() }

    private fun ghiDs(ctx: Context, ds: List<May>) {
        val a = JSONArray(); ds.forEach { a.put(JSONObject().put("ten", it.ten).put("host", it.host).put("user", it.user).put("mk", if (it.matKhau.isEmpty()) "" else KhoKhoa.maHoa(it.matKhau) ?: "")) }  // OM3
        cd(ctx).edit().putString("ds", a.toString()).apply()
    }
    fun xoaMay(ctx: Context, host: String) = ghiDs(ctx, dsMay(ctx).filter { it.host != host })

    private fun ngucanh(m: May?): CIFSContext {
        val p = Properties().apply {
            setProperty("jcifs.smb.client.minVersion", "SMB202"); setProperty("jcifs.smb.client.maxVersion", "SMB311")
            setProperty("jcifs.smb.client.responseTimeout", "15000"); setProperty("jcifs.smb.client.connTimeout", "6000")
            setProperty("jcifs.resolveOrder", "DNS,BCAST")
        }
        val b = BaseContext(PropertyConfiguration(p))
        return if (m == null || m.user.isBlank()) b.withGuestCrendentials()                     // OM4
               else b.withCredentials(NtlmPasswordAuthenticator(null, m.user, m.matKhau))
    }

    private fun mayCua(host: String): May? = ctxApp?.let { c -> dsMay(c).firstOrNull { it.host.equals(host, true) } }

    /** Kết nối thử + lưu máy. */
    fun them(ctx: Context, diaChi: String, user: String, matKhau: String, ten: String): Map<String, Any?> {
        val (host, _) = OMangThuan.tach(diaChi)
        if (host.isBlank()) return mapOf("loi" to "khongKetNoi")
        val m = May(ten.ifBlank { host }, host, user.trim(), matKhau)
        return try {
            SmbFile("smb://$host/", ngucanh(m)).list()
            ghiDs(ctx, dsMay(ctx).filter { it.host != host } + m)
            NhatKy.tt("Ổ mạng: đã thêm một máy")
            mapOf("ok" to true, "host" to host)
        } catch (e: Throwable) { mapOf("loi" to maLoi(e)) }
    }

    private fun maLoi(e: Throwable): String {
        val s = (e.message ?: "") + " " + (e.cause?.message ?: "")
        return if (e is SmbException && (s.contains("Logon failure", true) || s.contains("Access is denied", true) || s.contains("ACCESS_DENIED", true) || s.contains("LOGON_FAILURE", true))) "saiMatKhau"
               else "khongKetNoi"                                                                 // OM2
    }

    /** Liệt kê: duong rỗng = danh sách thư mục chia sẻ. */
    fun ds(host: String, duong: String): Map<String, Any?> = try {
        val goc = "smb://$host/" + (if (duong.isBlank()) "" else duong.trim('/') + "/")
        val f = SmbFile(goc, ngucanh(mayCua(host)))
        val ds = f.listFiles().filter { !OMangThuan.an(it.name) }.mapNotNull { x ->
            val thu = x.isDirectory
            if (!thu && !OMangThuan.laVideo(x.name)) null
            else mapOf("ten" to x.name.trimEnd('/'), "thu" to thu, "kt" to (if (thu) 0L else x.length()), "uri" to x.url.toString())
        }.sortedWith(compareByDescending<Map<String, Any?>> { it["thu"] as Boolean }.thenBy { (it["ten"] as String).lowercase() })
        mapOf("ds" to ds)
    } catch (e: Throwable) { NhatKy.loi("Ổ mạng: liệt kê", e); mapOf("loi" to maLoi(e)) }

    /** OM6 */
    fun nguon(uri: String): NguonPhat? = try {
        val host = OMangThuan.tach(uri).first
        val f = SmbFile(uri, ngucanh(mayCua(host)))
        val kt = f.length()
        object : NguonPhat {
            override val kichThuoc = kt
            override val mime = KetRieng.mime(uri)
            override fun mo(tu: Long): InputStream {
                val r = jcifs.smb.SmbRandomAccessFile(f, "r"); r.seek(tu)
                return object : InputStream() {
                    override fun read(): Int = r.read()
                    override fun read(b: ByteArray, o: Int, n: Int): Int = r.read(b, o, n)
                    override fun close() { r.close() }
                }
            }
        }
    } catch (e: Throwable) { NhatKy.loi("Ổ mạng: mở file", e); null }

    /** OM1 */
    fun quet(): List<Map<String, String>> {
        val ip = MayChu.ipWifi() ?: return emptyList()
        val dau = ip.substringBeforeLast('.')
        val tho = Executors.newFixedThreadPool(48)
        try {
            val viec = (1..254).map { i -> "$dau.$i" }.filter { it != ip }.map { h ->
                tho.submit(Callable {
                    try { Socket().use { it.connect(InetSocketAddress(h, 445), 300) }; h } catch (_: Throwable) { null }
                })
            }
            val co = viec.mapNotNull { try { it.get(4, TimeUnit.SECONDS) } catch (_: Throwable) { null } }
            return co.map { h -> mapOf("host" to h, "ten" to (tenNetbios(h) ?: h)) }
        } finally { tho.shutdownNow() }
    }

    private fun tenNetbios(h: String): String? = try {
        DatagramSocket().use { s ->
            s.soTimeout = 500
            val g = OMangThuan.goiHoiTen(0x4E44)
            s.send(DatagramPacket(g, g.size, InetAddress.getByName(h), 137))
            val b = ByteArray(1024); val p = DatagramPacket(b, b.size); s.receive(p)
            OMangThuan.docTen(b, p.length)
        }
    } catch (_: Throwable) { null }
}
