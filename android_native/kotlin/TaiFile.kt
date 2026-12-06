package com.dichsongngu.dich_song_ngu

import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/** Tải file có nối tiếp: mạng đứt thì đợi rồi tải tiếp từ chỗ đang dở, không tải lại từ đầu.
 *  Không dùng gì của Android nên kiểm tra được trên máy tính (TaiFileTest). */
object TaiFile {
    const val SO_LAN_THU = 6

    fun tai(
        url: String, dich: File,
        capNhat: (Long, Long) -> Unit = { _, _ -> },
        ghi: (String) -> Unit = {},
        soLan: Int = SO_LAN_THU,
        cho: (Int) -> Unit = { Thread.sleep(3_000L * it) },
    ) {
        var lan = 0
        while (true) {
            lan++
            try {
                val daCo = if (dich.exists()) dich.length() else 0L
                val c = URL(url).openConnection() as HttpURLConnection
                c.connectTimeout = 20_000; c.readTimeout = 30_000
                if (daCo > 0) c.setRequestProperty("Range", "bytes=$daCo-")
                val ma = c.responseCode
                if (ma == 416) { dich.delete(); throw IOException("Mã 416, tải lại từ đầu") }
                if (ma != 200 && ma != 206) throw Exception("Máy chủ trả mã $ma")
                val noiTiep = ma == 206
                val batDau = if (noiTiep) daCo else 0L
                val tong = batDau + c.contentLengthLong.coerceAtLeast(0)
                if (lan > 1) ghi("Thử lại lần $lan, nối từ ${batDau / 1_000_000} MB")
                var da = batDau
                c.inputStream.use { vao ->
                    FileOutputStream(dich, noiTiep).use { ra ->
                        val buf = ByteArray(64 * 1024)
                        while (true) {
                            val n = vao.read(buf); if (n < 0) break
                            ra.write(buf, 0, n); da += n
                            capNhat(da, tong)
                        }
                    }
                }
                if (tong > batDau && da < tong) throw IOException("Mới tải $da/$tong byte")
                return
            } catch (e: IOException) {
                ghi("Tải lần $lan bị đứt: ${e.javaClass.simpleName} ${e.message}")
                if (lan >= soLan) throw e
                cho(lan)
            }
        }
    }
}
