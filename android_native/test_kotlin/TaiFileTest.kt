package com.dichsongngu.dich_song_ngu

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.net.ServerSocket
import kotlin.concurrent.thread
import kotlin.random.Random

/** Máy chủ giả (socket thuần): các lần đầu cắt kết nối giữa chừng, lần sau trả nốt phần còn lại theo Range. */
class TaiFileTest {
    private val du = Random(1).nextBytes(3_000_000)

    class MayChu(val ss: ServerSocket, val nhatKy: MutableList<String>) {
        val port get() = ss.localPort
        fun stop() = ss.close()
    }

    private fun mayChu(soLanCat: Int, choNoi: Boolean = true): MayChu {
        val nhatKy = mutableListOf<String>()
        val ss = ServerSocket(0)
        thread(isDaemon = true) {
            var lan = 0
            while (!ss.isClosed) {
                val sk = try { ss.accept() } catch (e: Exception) { break }
                lan++
                val vao = sk.getInputStream().bufferedReader()
                var range: String? = null
                while (true) {
                    val dong = vao.readLine() ?: break
                    if (dong.isEmpty()) break
                    if (dong.startsWith("Range:", true)) range = dong.substringAfter(":").trim()
                }
                synchronized(nhatKy) { nhatKy += "lan$lan range=$range" }
                val tu = if (choNoi && range != null) range.removePrefix("bytes=").removeSuffix("-").toInt() else 0
                val phan = du.copyOfRange(tu, du.size)
                val dau = if (tu > 0) "HTTP/1.1 206 Partial Content\r\nContent-Range: bytes $tu-${du.size - 1}/${du.size}\r\n"
                          else "HTTP/1.1 200 OK\r\n"
                val ra = sk.getOutputStream()
                ra.write((dau + "Content-Length: ${phan.size}\r\nConnection: close\r\n\r\n").toByteArray())
                if (lan <= soLanCat) ra.write(phan, 0, phan.size / 3) else ra.write(phan)
                ra.flush(); sk.close()
            }
        }
        return MayChu(ss, nhatKy)
    }

    @Test fun mangDut_haiLan_vanTaiDu_vaNoiTiep() {
        val s = mayChu(2); val nk = s.nhatKy
        val f = File.createTempFile("tai", ".zip").apply { delete() }
        val ghi = mutableListOf<String>()
        TaiFile.tai("http://127.0.0.1:${s.port}/m.zip", f, ghi = { ghi += it }, cho = {})
        s.stop()
        assertArrayEquals(du, f.readBytes())
        assertTrue("phải nối tiếp bằng Range: $nk", nk[1].contains("range=bytes=") && nk[2].contains("range=bytes="))
        assertTrue(ghi.any { it.contains("Thử lại lần 3") })
    }

    @Test fun mayChuKhongChoNoi_taiLaiTuDau_vanDung() {
        val s = mayChu(1, choNoi = false)
        val f = File.createTempFile("tai", ".zip").apply { delete() }
        TaiFile.tai("http://127.0.0.1:${s.port}/m.zip", f, cho = {})
        s.stop()
        assertArrayEquals(du, f.readBytes())
    }

    @Test(expected = java.io.IOException::class) fun datQuaSoLan_thiBaoLoi() {
        val s = mayChu(99)
        val f = File.createTempFile("tai", ".zip").apply { delete() }
        try { TaiFile.tai("http://127.0.0.1:${s.port}/m.zip", f, soLan = 3, cho = {}) } finally { s.stop() }
    }
}
