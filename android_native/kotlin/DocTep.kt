package com.dichsongngu.dich_song_ngu

import java.io.InputStream
import java.util.zip.ZipInputStream

/** 1.7.3.8 soát code: đọc file chữ an toàn cho mục 14 (Takeout).
 *  DT1 chỉ đọc tối đa [tran] byte (file lớn chọn nhầm không làm hết bộ nhớ)
 *  DT2 file .zip của Google Takeout → tự tìm subscriptions.csv bên trong (tên tiếng Việt "kênh đăng ký" cũng nhận) */
object DocTep {
    fun chu(vao: InputStream, tran: Int = 5_000_000): String {
        val b = java.io.BufferedInputStream(vao)
        b.mark(4)
        val dau = ByteArray(4); val n = b.read(dau); b.reset()
        if (n == 4 && dau[0] == 0x50.toByte() && dau[1] == 0x4B.toByte() && dau[2] == 3.toByte() && dau[3] == 4.toByte()) {
            ZipInputStream(b).use { z ->
                while (true) {
                    val e = z.nextEntry ?: break
                    val ten = e.name.lowercase()
                    if (!e.isDirectory && ten.endsWith(".csv") && (ten.contains("subscription") || ten.contains("đăng ký") || ten.contains("dang ky") || ten.contains("abonnement"))) return docGioiHan(z, tran)
                }
            }
            return ""
        }
        return docGioiHan(b, tran)
    }

    private fun docGioiHan(vao: InputStream, tran: Int): String {
        val o = java.io.ByteArrayOutputStream()
        val dem = ByteArray(16 * 1024)
        while (o.size() < tran) {
            val n = vao.read(dem, 0, minOf(dem.size, tran - o.size()))
            if (n <= 0) break
            o.write(dem, 0, n)
        }
        return o.toString("UTF-8")
    }
}
